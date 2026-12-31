import 'package:material_ui/material_ui.dart';

class ChatMessageInputBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;
  final bool enabled;
  final bool isSending;

  /// Shows a translate button that previews the message in another language.
  final VoidCallback? onTranslate;
  final bool isTranslating;

  const ChatMessageInputBar({
    super.key,
    required this.controller,
    required this.onSend,
    this.enabled = true,
    this.isSending = false,
    this.onTranslate,
    this.isTranslating = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      color: Colors.white,
      child: Row(
        children: [
          if (onTranslate != null)
            IconButton(
              tooltip: 'Translate my message',
              onPressed: enabled && !isSending && !isTranslating
                  ? onTranslate
                  : null,
              icon: isTranslating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.translate, color: Color(0xFF871DAD)),
            ),
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled && !isSending,
              maxLength: 5000,
              decoration: InputDecoration(
                hintText: 'Type a message',
                counterText: '',
              ),
              onSubmitted: (_) => onSend(),
            ),
          ),
          const SizedBox(width: 12),
          IconButton.filled(
            tooltip: 'Send message',
            onPressed: enabled && !isSending ? onSend : null,
            icon: isSending
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_outlined),
          ),
        ],
      ),
    );
  }
}
