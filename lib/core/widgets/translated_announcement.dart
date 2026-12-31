import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/chat/providers/translation_settings_provider.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';

typedef AnnouncementTranslation = ({
  String title,
  String message,
  String sourceLang,
});

/// Up to ten announcements translated in one request. [ids] is a
/// comma-separated list, so equal batches share one answer.
typedef AnnouncementBatch = ({String ids, String studentId, String lang});

final announcementTranslationsProvider = FutureProvider.autoDispose
    .family<Map<String, AnnouncementTranslation>, AnnouncementBatch>((
      ref,
      batch,
    ) async {
      final response = await ref
          .read(apiClientProvider)
          .post(
            '/feed/announcements/translate',
            data: {
              'announcementIds': batch.ids.split(','),
              'lang': batch.lang,
              if (batch.studentId.isNotEmpty) 'studentId': batch.studentId,
            },
          );
      final data = response.data is Map ? response.data['data'] : null;
      final items = data is Map && data['items'] is List
          ? data['items'] as List
          : const [];
      return {
        for (final item in items.whereType<Map>())
          '${item['announcementId']}': (
            title: '${item['title'] ?? ''}',
            message: '${item['message'] ?? ''}',
            sourceLang: '${item['sourceLang'] ?? ''}',
          ),
      };
    });

/// The batch that the announcement at [index] of [ids] is translated with.
String announcementBatchIds(List<String> ids, int index) {
  final start = index ~/ 10 * 10;
  return ids.skip(start).take(10).where((id) => id.isNotEmpty).join(',');
}

/// Builds an announcement in the reader's language. [builder] receives the
/// title and message to show, and the line that switches to the original.
class TranslatedAnnouncement extends ConsumerStatefulWidget {
  final String id;
  final String title;
  final String message;
  final String batchIds;
  final String studentId;
  final Widget Function(String title, String message, Widget? action) builder;
  const TranslatedAnnouncement({
    super.key,
    required this.id,
    required this.title,
    required this.message,
    required this.batchIds,
    required this.builder,
    this.studentId = '',
  });

  @override
  ConsumerState<TranslatedAnnouncement> createState() =>
      _TranslatedAnnouncementState();
}

class _TranslatedAnnouncementState
    extends ConsumerState<TranslatedAnnouncement> {
  bool _original = false;
  bool _requested = false;

  Widget _link(String text, VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.translate, size: 14, color: AppColors.primaryMid),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, color: AppColors.primaryMid),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(translationSettingsProvider).valueOrNull;
    Widget original([Widget? action]) =>
        widget.builder(widget.title, widget.message, action);
    if (settings == null || widget.id.isEmpty) return original();
    if (!settings.autoTranslate && !_requested) {
      return original(
        _link('Translate', () => setState(() => _requested = true)),
      );
    }
    final batch = (
      ids: widget.batchIds,
      studentId: widget.studentId,
      lang: settings.language,
    );
    final result = ref.watch(announcementTranslationsProvider(batch));
    if (result.isLoading) {
      return original(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Text(
            'Translating…',
            style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
          ),
        ),
      );
    }
    if (result.hasError) {
      final reason = ApiClient.errorMessage(
        result.error!,
        fallback: 'This could not be translated.',
      );
      return original(
        _link(
          '$reason Tap to try again.',
          () => ref.invalidate(announcementTranslationsProvider(batch)),
        ),
      );
    }
    final translated = result.value?[widget.id];
    if (translated == null ||
        (translated.title.trim() == widget.title.trim() &&
            translated.message.trim() == widget.message.trim())) {
      return original();
    }
    if (_original) {
      return original(
        _link(
          'Original · Show translation',
          () => setState(() => _original = false),
        ),
      );
    }
    final from = translated.sourceLang.isEmpty
        ? ''
        : ' from ${ref.watch(chatLanguagesProvider).valueOrNull?.nameOf(translated.sourceLang) ?? translated.sourceLang}';
    return widget.builder(
      translated.title,
      translated.message,
      _link(
        'Translated$from · Show original',
        () => setState(() => _original = true),
      ),
    );
  }
}
