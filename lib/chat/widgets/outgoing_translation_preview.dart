import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';

/// The translation of the message being written, shown before it is sent.
class OutgoingTranslationPreview extends StatelessWidget {
  final String language;
  final String text;
  final bool sending;
  final VoidCallback onSend;
  final VoidCallback onChangeLanguage;
  final VoidCallback onCancel;
  const OutgoingTranslationPreview({
    super.key,
    required this.language,
    required this.text,
    required this.sending,
    required this.onSend,
    required this.onChangeLanguage,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('outgoing-translation'),
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
    decoration: BoxDecoration(
      color: AppColors.primaryVeryLight,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'In $language',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryMid,
          ),
        ),
        const SizedBox(height: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 140),
          child: SingleChildScrollView(
            child: Text(text, style: const TextStyle(fontSize: 15)),
          ),
        ),
        Wrap(
          spacing: 4,
          children: [
            TextButton(
              onPressed: sending ? null : onSend,
              child: const Text('Send this translation'),
            ),
            TextButton(
              onPressed: sending ? null : onChangeLanguage,
              child: const Text('Other language'),
            ),
            TextButton(
              onPressed: sending ? null : onCancel,
              child: const Text('Cancel'),
            ),
          ],
        ),
      ],
    ),
  );
}
