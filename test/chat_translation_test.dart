import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opalmer_education/chat/models/message_model.dart';
import 'package:opalmer_education/chat/providers/chat_translation_provider.dart';
import 'package:opalmer_education/chat/widgets/chat_message_bubble.dart';
import 'package:opalmer_education/chat/widgets/chat_messages_panel.dart';

const me = 'me';
const teacher = 'teacher';

MessageModel message(String id, String sender, String text) => MessageModel(
  id: id,
  chatSessionId: 'room',
  senderId: sender,
  text: text,
  timestamp: DateTime(2026, 12, 28, 9, 5),
);

Widget panel(
  List<MessageModel> messages,
  ChatTranslationState state, {
  ValueChanged<String>? onToggle,
}) => MaterialApp(
  home: Scaffold(
    body: ChatMessagesPanel(
      isLoading: false,
      error: null,
      messages: messages,
      currentUserId: me,
      scrollController: ScrollController(),
      translationOf: state.translationFor,
      isShowingOriginal: state.isShowingOriginal,
      onToggleTranslation: onToggle,
    ),
  ),
);

void main() {
  testWidgets('bubble shows the translation and toggles to the original', (
    tester,
  ) async {
    var showOriginal = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ChatMessageBubble(
              text: 'Homework is due Friday',
              time: '9:05',
              isMe: false,
              status: MessageDeliveryStatus.sent,
              translatedText: 'La tarea es para el viernes',
              showOriginal: showOriginal,
              onToggleTranslation: () =>
                  setState(() => showOriginal = !showOriginal),
            ),
          ),
        ),
      ),
    );
    expect(find.text('La tarea es para el viernes'), findsOneWidget);
    expect(find.text('Homework is due Friday'), findsNothing);
    expect(find.text('Translated · Show original'), findsOneWidget);

    await tester.tap(find.text('Translated · Show original'));
    await tester.pump();
    expect(find.text('Homework is due Friday'), findsOneWidget);
    expect(find.text('Original · Show translation'), findsOneWidget);
  });

  testWidgets('own messages and untranslated messages have no label', (
    tester,
  ) async {
    final state = ChatTranslationState(
      byId: {
        'mine': const MessageTranslation(source: 'Hi', text: 'Hola'),
        'edited': const MessageTranslation(source: 'Old', text: 'Viejo'),
      },
    );
    await tester.pumpWidget(
      panel([
        message('mine', me, 'Hi'),
        message('plain', teacher, 'Hello there'),
        message('edited', teacher, 'New text'),
      ], state),
    );
    expect(find.text('Hi'), findsOneWidget);
    expect(find.text('Hola'), findsNothing);
    expect(find.text('Hello there'), findsOneWidget);
    expect(find.text('New text'), findsOneWidget, reason: 'stale after edit');
    expect(find.textContaining('Translated'), findsNothing);
  });

  group('ChatTranslationNotifier', () {
    test('translates only incoming messages, once, and drops same-text '
        'replies', () async {
      final calls = <List<String>>[];
      final notifier = ChatTranslationNotifier((ids) async {
        calls.add(ids);
        return {
          't1': const TranslatedText('Hola', sourceLang: 'en'),
          't2': const TranslatedText('Already Spanish', sourceLang: 'es'),
        };
      });
      final messages = [
        message('m1', me, 'My own'),
        message('t1', teacher, 'Hello'),
        message('t2', teacher, 'Already Spanish'),
        message('t3', teacher, '   '),
        message('t4', teacher, 'gone').copyWith(isDeleted: true),
      ];
      await notifier.translateIncoming(messages, me);
      expect(calls, [
        ['t1', 't2'],
      ]);
      expect(notifier.state.translationFor(messages[1]), 'Hola');
      expect(notifier.state.translationFor(messages[2]), isNull);
      expect(notifier.state.translationFor(messages[0]), isNull);

      await notifier.translateIncoming(messages, me);
      expect(calls, hasLength(1), reason: 'cached in memory');

      notifier.toggleOriginal('t1');
      expect(notifier.state.isShowingOriginal('t1'), isTrue);

      notifier.languageChanged();
      expect(notifier.state.translationFor(messages[1]), isNull);
      await notifier.translateIncoming(messages, me);
      expect(calls, hasLength(2), reason: 'new language translates again');
    });

    test('batches by 20', () async {
      final sizes = <int>[];
      final notifier = ChatTranslationNotifier((ids) async {
        sizes.add(ids.length);
        return {};
      });
      await notifier.translateIncoming([
        for (var i = 0; i < 45; i++) message('t$i', teacher, 'Hi $i'),
      ], me);
      expect(sizes, [20, 20, 5]);
    });

    test(
      'a 503 shows the originals with a notice, pauses, and Try again works',
      () async {
        var calls = 0;
        final notifier = ChatTranslationNotifier((ids) async {
          calls++;
          final options = RequestOptions(path: '/message/translate');
          throw DioException(
            requestOptions: options,
            response: Response(requestOptions: options, statusCode: 503),
          );
        });
        final first = message('t1', teacher, 'Hello');
        await notifier.translateIncoming([first], me);
        expect(notifier.state.translationFor(first), isNull);
        await notifier.translateIncoming([message('t2', teacher, 'Bye')], me);
        expect(calls, 1, reason: 'no retry spam while unavailable');
        expect(notifier.state.problem, contains('not available'));
        await notifier.translateIncoming([first], me, retry: true);
        expect(calls, 2, reason: 'a failed message is asked for again');
      },
    );

    test('a network error leaves the original text', () async {
      final notifier = ChatTranslationNotifier(
        (ids) async => throw Exception('offline'),
      );
      final incoming = message('t1', teacher, 'Hello');
      await notifier.translateIncoming([incoming], me);
      expect(notifier.state.byId, isEmpty);
    });
  });

  testWidgets('panel falls back to the original when translation failed', (
    tester,
  ) async {
    await tester.pumpWidget(
      panel([message('t1', teacher, 'Hello')], const ChatTranslationState()),
    );
    expect(find.text('Hello'), findsOneWidget);
    expect(find.textContaining('Translated'), findsNothing);
  });
}
