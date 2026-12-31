import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/chat/models/chat_role.dart';
import 'package:opalmer_education/chat/models/chat_session_model.dart';
import 'package:opalmer_education/chat/models/message_model.dart';
import 'package:opalmer_education/chat/providers/chat_provider.dart';
import 'package:opalmer_education/chat/providers/chat_translation_provider.dart';
import 'package:opalmer_education/chat/screens/chat_screen.dart';
import 'package:opalmer_education/chat/widgets/language_picker.dart';
import 'package:opalmer_education/student_role/Feed/student_announcements_screen.dart';
import 'package:opalmer_education/student_role/Feed/student_feed.dart';

import 'support_fake_api.dart';

class FakeChat extends StateNotifier<ChatState> implements ChatNotifier {
  FakeChat(List<MessageModel> messages) : super(ChatState(messages: messages));
  final List<({String text, String? original})> sent = [];

  @override
  Future<void> loadMessages(String roomId) async {}
  @override
  Future<bool> sendMessage(
    String roomId,
    String text, {
    String? originalText,
  }) async {
    sent.add((text: text, original: originalText));
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A server that stores this account's language settings.
class Account {
  String language = 'es';
  Map<String, dynamic> preferences = {'quietHours': '22-7'};

  dynamic call(String path, dynamic data) {
    if (path == '/message/languages') return testLanguages;
    if (path == '/users/me') {
      return {
        'data': {'language': language, 'communicationPreferences': preferences},
      };
    }
    if (path == '/users/student-1') {
      language = data['language'] ?? language;
      preferences = data['communicationPreferences'] ?? preferences;
      return {'success': true};
    }
    throw 404;
  }
}

void main() {
  testWidgets(
    'the four languages, the choice and the automatic switch are saved to '
    'the account without losing other preferences',
    (tester) async {
      final account = Account();
      final api = FakeApi(account.call);
      await tester.pumpWidget(
        testApp(api, const Scaffold(body: TranslationSettingsPanel())),
      );
      await tester.pumpAndSettle();
      expect(find.text('Spanish'), findsOneWidget);

      for (final name in ['English', 'French', 'Afrikaans']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('language-search')), findsNothing);
      await tester.tap(find.text('Afrikaans'));
      await tester.pumpAndSettle();
      expect(account.language, 'af');
      expect(find.textContaining('shown in Afrikaans'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('auto-translate')));
      await tester.pumpAndSettle();
      expect(account.preferences, {
        'quietHours': '22-7',
        'autoTranslate': false,
      });
    },
  );

  group('chat screen', () {
    final messages = [
      MessageModel(
        id: 'in',
        chatSessionId: 'room',
        senderId: 'teacher-1',
        text: 'Good morning',
        timestamp: DateTime(2026, 12, 30, 9),
      ),
      MessageModel(
        id: 'out',
        chatSessionId: 'room',
        senderId: 'student-1',
        text: 'Thank you',
        originalText: 'Gracias',
        timestamp: DateTime(2026, 12, 30, 10),
      ),
    ];
    final session = ChatSessionModel(
      id: 'room',
      type: ChatSessionType.direct,
      title: 'Teacher',
      subtitle: '',
      updatedAt: DateTime(2026, 12, 30),
      participantIds: const ['teacher-1', 'student-1'],
    );

    Future<FakeChat> open(
      WidgetTester tester,
      Account account,
      TranslateMessagesFn translate,
    ) async {
      final chat = FakeChat(messages);
      await tester.pumpWidget(
        testApp(
          FakeApi(account.call),
          ChatScreen(session: session, role: ChatRole.student),
          overrides: [
            chatNotifierProvider.overrideWith((ref) => chat),
            translateMessagesFnProvider.overrideWithValue(translate),
            translateDraftFnProvider.overrideWithValue(
              (text, lang) async => '[$lang] $text',
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      return chat;
    }

    Future<Map<String, TranslatedText>> spanish(List<String> ids) async => {
      for (final id in ids)
        id: const TranslatedText('Buenos días', sourceLang: 'en'),
    };

    testWidgets('incoming is translated on its own; both sides can show the '
        'other text', (tester) async {
      await open(tester, Account(), spanish);
      expect(find.text('Buenos días'), findsOneWidget);
      await tester.tap(find.text('Translated from English · Show original'));
      await tester.pumpAndSettle();
      expect(find.text('Good morning'), findsOneWidget);

      expect(find.text('Thank you'), findsOneWidget);
      await tester.tap(find.text('Sent translated · Show what you wrote'));
      await tester.pumpAndSettle();
      expect(find.text('Gracias'), findsOneWidget);
    });

    testWidgets('with automatic translation off nothing is sent for '
        'translation until Translate is tapped', (tester) async {
      var asked = 0;
      final account = Account()..preferences = {'autoTranslate': false};
      await open(tester, account, (ids) {
        asked++;
        return spanish(ids);
      });
      expect(asked, 0);
      expect(find.text('Good morning'), findsOneWidget);
      await tester.tap(find.text('Translate'));
      await tester.pumpAndSettle();
      expect(asked, 1);
      expect(find.text('Buenos días'), findsOneWidget);
    });

    testWidgets('a failure is shown and Try again translates', (tester) async {
      var fail = true;
      await open(tester, Account(), (ids) {
        if (fail) throw Exception('offline');
        return spanish(ids);
      });
      expect(find.textContaining('could not be translated'), findsOneWidget);
      expect(find.text('Good morning'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Buenos días'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('an outgoing message is previewed in the chosen language and '
        'sent with the original', (tester) async {
      final chat = await open(tester, Account(), spanish);
      await tester.enterText(find.byType(TextField), 'Hola');
      await tester.tap(find.byTooltip('Translate my message'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text('[en] Hola'), findsOneWidget);
      expect(chat.sent, isEmpty, reason: 'nothing is sent before approval');

      // Changing the wording drops the outdated preview.
      await tester.enterText(find.byType(TextField), 'Hola a todos');
      await tester.pumpAndSettle();
      expect(find.text('[en] Hola'), findsNothing);
      await tester.tap(find.byTooltip('Translate my message'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send this translation'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(chat.sent, [
        (text: '[en] Hola a todos', original: 'Hola a todos'),
      ]);
      expect(find.byKey(const ValueKey('outgoing-translation')), findsNothing);
    });

    testWidgets('the language list opens inside the chat', (tester) async {
      await open(tester, Account(), spanish);
      await tester.tap(find.byIcon(Icons.language));
      await tester.pumpAndSettle();
      expect(find.byType(ChatScreen), findsOneWidget);
      expect(find.byType(LanguageList), findsOneWidget);
      expect(find.text('Afrikaans'), findsOneWidget);
    });
  });

  testWidgets('announcements are translated in one request with the original '
      'one tap away, and a failure is visible', (tester) async {
    final account = Account();
    var fail = true;
    final api = FakeApi((path, data) {
      if (path != '/feed/announcements/translate') return account(path, data);
      if (fail) throw 503;
      return {
        'data': {
          'items': [
            for (final id in data['announcementIds'])
              {
                'announcementId': id,
                'title': 'Título $id',
                'message': 'Mañana no hay clases',
                'sourceLang': 'en',
              },
          ],
        },
      };
    });
    await tester.pumpWidget(
      testApp(
        api,
        const StudentAnnouncementsScreen(),
        overrides: [
          studentAnnouncementsProvider.overrideWith(
            (ref) async => const [
              FeedAnnouncement(id: 'a', title: 'One', message: 'No class'),
              FeedAnnouncement(id: 'b', title: 'Two', message: 'No class'),
            ],
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('One'), findsOneWidget);
    expect(find.textContaining('Tap to try again'), findsNWidgets(2));
    fail = false;
    await tester.tap(find.textContaining('Tap to try again').first);
    await tester.pumpAndSettle();
    expect(find.text('Título a'), findsOneWidget);
    expect(find.text('Título b'), findsOneWidget);
    expect(api.sent('POST', '/feed/announcements/translate'), hasLength(2));
    await tester.tap(
      find.text('Translated from English · Show original').first,
    );
    await tester.pumpAndSettle();
    expect(find.text('One'), findsOneWidget);
    expect(find.text('Título b'), findsOneWidget);
  });
}
