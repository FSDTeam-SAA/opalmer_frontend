import 'package:material_ui/material_ui.dart';

import '../models/message_model.dart';
import 'chat_message_bubble.dart';

class ChatMessagesPanel extends StatelessWidget {
  final bool isLoading;
  final String? error;
  final List<MessageModel> messages;
  final String? currentUserId;
  final ScrollController scrollController;

  /// Translated text to show for another person's message, or null.
  final String? Function(MessageModel message)? translationOf;
  final bool Function(String messageId)? isShowingOriginal;
  final ValueChanged<String>? onToggleTranslation;
  final String Function(MessageModel message)? sourceLanguageOf;

  /// Null when [message] needs no "Translate" link.
  final VoidCallback? Function(MessageModel message)? onTranslateOf;

  const ChatMessagesPanel({
    super.key,
    required this.isLoading,
    required this.error,
    required this.messages,
    required this.currentUserId,
    required this.scrollController,
    this.translationOf,
    this.isShowingOriginal,
    this.onToggleTranslation,
    this.sourceLanguageOf,
    this.onTranslateOf,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading && messages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (error != null && messages.isEmpty) {
      return Center(
        child: Text('Error: $error', style: const TextStyle(color: Colors.red)),
      );
    }

    if (messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.chat_bubble_outline,
              size: 64,
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 16),
            Text(
              'No messages yet',
              style: TextStyle(color: Colors.grey.shade400),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: scrollController,
      reverse: true,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[messages.length - 1 - index];
        final isMe = message.senderId == currentUserId;
        return ChatMessageBubble(
          text: message.isDeleted ? 'This message was deleted' : message.text,
          time:
              '${message.timestamp.hour}:${message.timestamp.minute.toString().padLeft(2, '0')}',
          isMe: isMe,
          status: message.deliveryStatus,
          translatedText: isMe || message.isDeleted
              ? null
              : translationOf?.call(message),
          sourceLanguage: sourceLanguageOf?.call(message) ?? '',
          originalText: message.isDeleted ? '' : message.originalText,
          onTranslate: isMe || message.isDeleted || message.text.trim().isEmpty
              ? null
              : onTranslateOf?.call(message),
          showOriginal: isShowingOriginal?.call(message.id) ?? false,
          onToggleTranslation: onToggleTranslation == null
              ? null
              : () => onToggleTranslation!(message.id),
        );
      },
    );
  }
}
