import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/deep_link/link_child_link.dart';
import 'package:opalmer_education/core/deep_link/link_child_link_listener.dart';
import 'package:opalmer_education/core/models/user_model.dart';
import 'package:opalmer_education/core/navigation/app_navigator.dart';
import 'package:opalmer_education/core/navigation/role_navigation.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/providers/role_provider.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart'
    show apiClientProvider;
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/add_child.dart';

class FakeLinks implements AppLinkSource {
  final controller = StreamController<Uri>.broadcast();
  Uri? initial;
  @override
  Future<Uri?> initialLink() async => initial;
  @override
  Stream<Uri> get links => controller.stream;
}

class NoApi implements ApiClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

UserModel user(String type) => UserModel(
  id: '$type-1',
  username: 'User',
  role: 'user',
  type: type,
  email: '$type@example.com',
);

String fieldText(WidgetTester tester, String key) =>
    tester.widget<TextFormField>(find.byKey(Key(key))).controller!.text;

void main() {
  group('parseLinkChildUri', () {
    test('reads Student ID and Invitation Code', () {
      expect(
        parseLinkChildUri(
          Uri.parse('achieverplus://link-child?sid=6812047&code=ABC123DEF456'),
        ),
        const LinkChildInvite(studentId: '6812047', code: 'ABC123DEF456'),
      );
    });

    test('decodes values, upper-cases the code and ignores extra params', () {
      expect(
        parseLinkChildUri(
          Uri.parse(
            'ACHIEVERPLUS://link-child?utm=mail&sid=stu%2B1&code=abc123&x=1',
          ),
        ),
        const LinkChildInvite(studentId: 'stu+1', code: 'ABC123'),
      );
    });

    for (final link in [
      null,
      'https://api.classpulse.info/link-child?sid=1&code=ABC',
      'achieverplus://other?sid=1&code=ABC',
      'otherapp://link-child?sid=1&code=ABC',
      'achieverplus://link-child?sid=1',
      'achieverplus://link-child?code=ABC',
      'achieverplus://link-child?sid=&code=ABC',
      'achieverplus://link-child?sid=1&code=AB-C',
      'achieverplus://link-child?sid=a%20b&code=ABC',
      'achieverplus://link-child?sid=%3Cscript%3E&code=ABC',
      'achieverplus://link-child?sid=1&sid=2&code=ABC',
      'achieverplus://link-child?sid=1&code=${'A' * 33}',
      'achieverplus://link-child?sid=${'1' * 65}&code=ABC',
    ]) {
      test('ignores $link', () {
        expect(
          parseLinkChildUri(link == null ? null : Uri.parse(link)),
          isNull,
        );
      });
    }
  });

  test('linkChildActionFor covers every sign-in state', () {
    LinkChildAction act(String? signedIn, UserRole selected) =>
        linkChildActionFor(signedInRole: signedIn, selectedRole: selected);
    expect(act('parent', UserRole.guest), LinkChildAction.openForm);
    expect(act('Parent', UserRole.teacher), LinkChildAction.openForm);
    expect(act('teacher', UserRole.teacher), LinkChildAction.wrongAccount);
    expect(act('student', UserRole.parent), LinkChildAction.wrongAccount);
    expect(act(null, UserRole.guest), LinkChildAction.wait);
    expect(act(null, UserRole.parent), LinkChildAction.wait);
    expect(act(null, UserRole.teacher), LinkChildAction.askParentSignIn);
    expect(act(null, UserRole.student), LinkChildAction.askParentSignIn);
  });

  testWidgets('Link Student dialog shows prefilled values without submitting', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AddChildDialog(
            apiClient: NoApi(),
            initialStudentId: '6812047',
            initialCode: 'abc123def456',
          ),
        ),
      ),
    );
    expect(fieldText(tester, 'link-student-id'), '6812047');
    expect(fieldText(tester, 'link-invitation-code'), 'ABC123DEF456');
    expect(find.text('Link Student'), findsOneWidget);
  });

  group('LinkChildLinkListener', () {
    late FakeLinks links;
    late ProviderContainer container;

    Future<void> pumpApp(WidgetTester tester, {Uri? initial}) async {
      links = FakeLinks()..initial = initial;
      container = ProviderContainer(
        overrides: [
          appLinkSourceProvider.overrideWithValue(links),
          apiClientProvider.overrideWithValue(NoApi()),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            navigatorKey: appNavigatorKey,
            builder: (context, child) => LinkChildLinkListener(child: child!),
            home: const Scaffold(body: Text('home')),
          ),
        ),
      );
    }

    Future<void> receive(WidgetTester tester, String link) async {
      links.controller.add(Uri.parse(link));
      await tester.pumpAndSettle();
    }

    const link = 'achieverplus://link-child?sid=6812047&code=ABC123DEF456';

    testWidgets('signed-in parent gets the prefilled form', (tester) async {
      await pumpApp(tester);
      container.read(authStateProvider.notifier).state = user('parent');
      await receive(tester, link);
      expect(find.byType(AddChildDialog), findsOneWidget);
      expect(fieldText(tester, 'link-student-id'), '6812047');
      expect(fieldText(tester, 'link-invitation-code'), 'ABC123DEF456');
      expect(container.read(pendingLinkChildProvider), isNull);
    });

    testWidgets('link waits until a parent signs in', (tester) async {
      await pumpApp(tester);
      await receive(tester, link);
      expect(find.byType(AddChildDialog), findsNothing);
      expect(container.read(pendingLinkChildProvider), isNotNull);

      // Selecting a non-parent role on the role screen asks for a parent.
      container.read(roleProvider.notifier).setRole(UserRole.teacher);
      await tester.pumpAndSettle();
      expect(find.text(askParentSignInMessage), findsOneWidget);
      expect(container.read(pendingLinkChildProvider), isNotNull);

      // Parent signs in; the dashboard route change opens the form.
      container.read(roleProvider.notifier).setRole(UserRole.parent);
      container.read(authStateProvider.notifier).state = user('parent');
      roleNavigation.changed.value++;
      await tester.pumpAndSettle();
      expect(find.byType(AddChildDialog), findsOneWidget);
      expect(fieldText(tester, 'link-student-id'), '6812047');
      expect(container.read(pendingLinkChildProvider), isNull);
    });

    testWidgets('teacher or student account is told to use a parent account', (
      tester,
    ) async {
      await pumpApp(tester);
      container.read(authStateProvider.notifier).state = user('teacher');
      await receive(tester, link);
      expect(find.byType(AddChildDialog), findsNothing);
      expect(find.text(wrongAccountMessage), findsOneWidget);
    });

    testWidgets('cold-start link opens once for a signed-in parent', (
      tester,
    ) async {
      await pumpApp(tester, initial: Uri.parse(link));
      await tester.pumpAndSettle();
      expect(container.read(pendingLinkChildProvider), isNotNull);
      container.read(authStateProvider.notifier).state = user('parent');
      roleNavigation.changed.value++;
      await tester.pumpAndSettle();
      expect(find.byType(AddChildDialog), findsOneWidget);
      // The same link repeated by the stream does not stack a second form.
      await receive(tester, link);
      expect(find.byType(AddChildDialog), findsOneWidget);
    });

    testWidgets('unknown links are ignored', (tester) async {
      await pumpApp(tester);
      await receive(tester, 'achieverplus://something-else?sid=1&code=A');
      await receive(tester, 'https://example.com/link-child?sid=1&code=A');
      expect(container.read(pendingLinkChildProvider), isNull);
      expect(find.byType(SnackBar), findsNothing);
    });
  });
}
