import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/models/user_model.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/providers/notification_provider.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/add_child.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/childs_profiles_screen.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/models/child_profile.dart';
import 'package:opalmer_education/parent_role/parent_main_shell.dart';
import 'package:opalmer_education/parent_role/providers/parent_children_provider.dart';
import 'package:opalmer_education/parent_role/providers/selected_child_provider.dart';

const _emailText = '''
Student ID:
6812047

Invitation Code:
ABC123DEF456
''';

final _parent = UserModel(
  id: 'parent-1',
  username: 'Pat Parent',
  role: 'user',
  type: 'parent',
  email: 'pat@example.com',
);

/// Records link requests; answers with [reply] or throws [error].
class LinkApi implements ApiClient {
  final requests = <dynamic>[];
  Completer<Response>? pending;
  Object? error;
  @override
  Future<Response> post(String path, {dynamic data, Options? options}) async {
    requests.add(data);
    if (pending != null) return pending!.future;
    if (error != null) throw error!;
    return ok('maya-id');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Response ok(String childId) => Response(
  requestOptions: RequestOptions(path: '/parent/child'),
  statusCode: 201,
  data: {
    'success': true,
    'data': {'parentId': 'parent-1', 'childId': childId},
  },
);

DioException backendError(int status, String message) => DioException(
  requestOptions: RequestOptions(path: '/parent/child'),
  response: Response(
    requestOptions: RequestOptions(path: '/parent/child'),
    statusCode: status,
    data: {'success': false, 'message': message},
  ),
);

final _maya = ChildProfile.fromJson({
  '_id': 'maya-id',
  'username': 'Maya Thompson',
  'Id': '6812047',
});

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> fillAndLink(WidgetTester tester, String id, String code) async {
  await tester.enterText(find.byKey(const Key('link-student-id')), id);
  await tester.enterText(find.byKey(const Key('link-invitation-code')), code);
  await tester.tap(find.text('Link Student'));
  await tester.pump();
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('pasted values', () {
    test('Student ID and code are trimmed; the code ignores case', () {
      expect(normalizeStudentId(' 6812047\n'), '6812047');
      expect(normalizeInvitationCode(' abc123 def-456\n'), 'ABC123DEF456');
    });

    test('the copied email block fills both values', () {
      final parsed = parseInvitationText(_emailText);
      expect(parsed.studentId, '6812047');
      expect(parsed.code, 'ABC123DEF456');
      final step = parseInvitationText(
        'Enter or paste the Student ID and Invitation Code, then select Link Student.',
      );
      expect(step.studentId, isNull);
      expect(step.code, isNull);
    });

    test('linked student id is read from the relation', () {
      expect(linkedChildIdFrom(ok('maya-id').data), 'maya-id');
      expect(
        linkedChildIdFrom({
          'data': {
            'childId': {'_id': 'x'},
          },
        }),
        'x',
      );
      expect(linkedChildIdFrom(null), '');
    });
  });

  testWidgets('+ on My Students opens the Link Student form directly', (
    tester,
  ) async {
    final api = LinkApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(api)],
        child: const MaterialApp(home: ChildsProfilesScreen()),
      ),
    );
    await settle(tester);
    expect(
      find.text('No students linked yet.\nTap + to link your student.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Link student'));
    await settle(tester);
    expect(find.byType(LinkStudentForm), findsOneWidget);
    expect(find.text('Student ID'), findsOneWidget);
    expect(find.text('Invitation Code'), findsOneWidget);
    expect(find.text('Link Student'), findsOneWidget);
  });

  Widget shell(LinkApi api, {required bool Function() linked}) => ProviderScope(
    overrides: [
      authStateProvider.overrideWith((ref) => _parent),
      apiClientProvider.overrideWithValue(api),
      unreadNotificationCountProvider.overrideWithValue(0),
      userRoomsProvider.overrideWith((ref) async => []),
      linkedChildrenProvider.overrideWith((ref) async {
        ref.watch(parentChildrenRevisionProvider);
        return linked() ? [_maya] : const <ChildProfile>[];
      }),
    ],
    child: const MaterialApp(home: ParentMainShell()),
  );

  void ignoreNetworkErrors(WidgetTester tester) {
    // Home widgets call the real API, which fails in tests. Only layout
    // errors matter here.
    final error = tester.takeException();
    if (error is FlutterError) fail('$error');
  }

  testWidgets(
    'parent with no students sees the Link Student form after sign-in and can skip it',
    (tester) async {
      await tester.pumpWidget(shell(LinkApi(), linked: () => false));
      await settle(tester);
      expect(find.text('Welcome to AchieverPlus!'), findsOneWidget);
      expect(find.byType(LinkStudentForm), findsOneWidget);
      await tester.tap(find.text("I'll do this later"));
      await settle(tester);
      expect(find.byType(LinkStudentForm), findsNothing);
      expect(find.byType(ParentLinkStudentScreen), findsNothing);
      ignoreNetworkErrors(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets('successful link goes Home with the new student selected', (
    tester,
  ) async {
    var linked = false;
    final api = LinkApi()..pending = Completer<Response>();
    await tester.pumpWidget(shell(api, linked: () => linked));
    await settle(tester);
    await fillAndLink(tester, ' 6812047\n', ' abc123def456 ');
    expect(api.requests.single, {
      'childId': '6812047',
      'invitationCode': 'ABC123DEF456',
    });
    // Button and fields are disabled while sending.
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    await tester.tap(find.byType(FilledButton));
    expect(api.requests, hasLength(1));

    linked = true;
    api.pending!.complete(ok('maya-id'));
    await settle(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ParentMainShell)),
    );
    expect(container.read(selectedChildIdProvider).childId, 'maya-id');
    expect(container.read(selectedChildProvider)?.mongoId, 'maya-id');
    expect(find.byType(ParentLinkStudentScreen), findsNothing);
    ignoreNetworkErrors(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('backend error message is shown and the form stays usable', (
    tester,
  ) async {
    const message =
        'This invitation has expired. Ask the school to send you a new invitation.';
    final api = LinkApi()..error = backendError(410, message);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: LinkStudentForm(apiClient: api, onLinked: (_) {}),
          ),
        ),
      ),
    );
    await fillAndLink(tester, '6812047', 'ABC123DEF456');
    await tester.pump();
    expect(find.text(message), findsOneWidget);
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNotNull);

    api.error = DioException(
      requestOptions: RequestOptions(path: '/parent/child'),
      type: DioExceptionType.connectionError,
    );
    await tester.tap(find.text('Link Student'));
    await tester.pump();
    await tester.pump();
    expect(
      find.text('Unable to connect. Check your internet connection and retry.'),
      findsOneWidget,
    );
  });

  testWidgets('Paste fills both fields from the copied email block', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async =>
          call.method == 'Clipboard.getData' ? {'text': _emailText} : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final api = LinkApi();
    String? linkedId;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: LinkStudentForm(
              apiClient: api,
              onLinked: (id) => linkedId = id,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Paste Invitation Code'));
    await tester.pump();
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('link-student-id')))
          .controller!
          .text,
      '6812047',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('link-invitation-code')))
          .controller!
          .text,
      'ABC123DEF456',
    );
    await tester.tap(find.text('Link Student'));
    await tester.pump();
    expect(api.requests.single, {
      'childId': '6812047',
      'invitationCode': 'ABC123DEF456',
    });
    expect(linkedId, 'maya-id');
  });
}
