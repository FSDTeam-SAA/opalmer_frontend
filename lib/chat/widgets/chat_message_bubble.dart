import 'package:material_ui/material_ui.dart';

import '../models/message_model.dart';

class ChatMessageBubble extends StatelessWidget {
  final String text;
  final String time;
  final bool isMe;
  final MessageDeliveryStatus status;

  /// Automatic translation of [text] into the reader's language. Only used
  /// for other people's messages.
  final String? translatedText;
  final bool showOriginal;
  final VoidCallback? onToggleTranslation;

  /// Name of the language [text] was written in, when known.
  final String sourceLanguage;

  /// For the sender's own message sent as a translation: what they typed.
  final String originalText;

  /// Offers a translation when automatic translation is off.
  final VoidCallback? onTranslate;

  const ChatMessageBubble({
    super.key,
    required this.text,
    required this.time,
    required this.isMe,
    required this.status,
    this.translatedText,
    this.showOriginal = false,
    this.onToggleTranslation,
    this.sourceLanguage = '',
    this.originalText = '',
    this.onTranslate,
  });

  bool get _translated => !isMe && translatedText != null;
  bool get _sentAsTranslation =>
      isMe && originalText.isNotEmpty && originalText != text;

  String get _shown {
    if (_translated) return showOriginal ? text : translatedText!;
    return _sentAsTranslation && showOriginal ? originalText : text;
  }

  /// The small line under the message, or null when there is nothing to offer.
  (String, VoidCallback?)? get _action {
    if (_translated) {
      final from = sourceLanguage.isEmpty ? '' : ' from $sourceLanguage';
      return (
        showOriginal
            ? 'Original · Show translation'
            : 'Translated$from · Show original',
        onToggleTranslation,
      );
    }
    if (_sentAsTranslation) {
      return (
        showOriginal
            ? 'What you wrote · Show what was sent'
            : 'Sent translated · Show what you wrote',
        onToggleTranslation,
      );
    }
    if (!isMe && onTranslate != null) return ('Translate', onTranslate);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final action = _action;
    final quiet = isMe ? Colors.grey.shade600 : Colors.white70;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        mainAxisAlignment: isMe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Flexible(
            child: CustomPaint(
              painter: UnifiedBubblePainter(
                isMe: isMe,
                color: isMe ? const Color(0xFFF1F0F0) : const Color(0xFF871DAD),
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _shown,
                      style: TextStyle(
                        fontSize: 15,
                        color: isMe ? const Color(0xFF222222) : Colors.white,
                        height: 1.4,
                      ),
                    ),
                    if (action != null) ...[
                      const SizedBox(height: 4),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: action.$2,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.translate, size: 12, color: quiet),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  action.$1,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: quiet,
                                    decoration: TextDecoration.underline,
                                    decorationColor: quiet,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          time,
                          style: TextStyle(
                            fontSize: 10,
                            color: isMe ? Colors.grey.shade400 : Colors.white70,
                          ),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 4),
                          Icon(
                            status == MessageDeliveryStatus.read
                                ? Icons.done_all
                                : Icons.done,
                            size: 14,
                            color: status == MessageDeliveryStatus.read
                                ? const Color(0xFF4FA0F3)
                                : Colors.grey.shade400,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class UnifiedBubblePainter extends CustomPainter {
  final bool isMe;
  final Color color;

  UnifiedBubblePainter({required this.isMe, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path();
    const r = 16.0;
    final w = size.width;
    final h = size.height;

    if (isMe) {
      path.moveTo(r, 0);
      path.lineTo(w - r, 0);
      path.quadraticBezierTo(w, 0, w, r);
      path.lineTo(w, h - 8);
      path.lineTo(w + 8, h);
      path.lineTo(w - r, h);
      path.quadraticBezierTo(w - r - 4, h, w - r - 4, h);
      path.lineTo(r, h);
      path.quadraticBezierTo(0, h, 0, h - r);
      path.lineTo(0, r);
      path.quadraticBezierTo(0, 0, r, 0);
    } else {
      path.moveTo(r, 0);
      path.lineTo(w - r, 0);
      path.quadraticBezierTo(w, 0, w, r);
      path.lineTo(w, h - r);
      path.quadraticBezierTo(w, h, w - r, h);
      path.lineTo(r, h);
      path.lineTo(-8, h);
      path.lineTo(0, h - 8);
      path.lineTo(0, r);
      path.quadraticBezierTo(0, 0, r, 0);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
