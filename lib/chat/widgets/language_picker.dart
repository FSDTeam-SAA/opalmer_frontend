import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';

import '../providers/translation_settings_provider.dart';

/// The languages the server offers, with a search field when there are many.
class LanguageList extends ConsumerStatefulWidget {
  final String? selected;
  final ValueChanged<ChatLanguage> onSelected;
  final bool enabled;
  const LanguageList({
    super.key,
    required this.selected,
    required this.onSelected,
    this.enabled = true,
  });

  @override
  ConsumerState<LanguageList> createState() => _LanguageListState();
}

class _LanguageListState extends ConsumerState<LanguageList> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final languages = ref.watch(chatLanguagesProvider);
    return languages.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              ApiClient.errorMessage(
                error,
                fallback: 'Could not load the languages.',
              ),
              textAlign: TextAlign.center,
            ),
            TextButton(
              onPressed: () => ref.invalidate(chatLanguagesProvider),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
      data: (data) {
        final rows = data.items
            .where(
              (item) =>
                  item.name.toLowerCase().contains(_search) ||
                  item.code.toLowerCase() == _search,
            )
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!data.available)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  'Translation is not switched on for this school app yet. '
                  'You can still choose your language now.',
                  style: TextStyle(color: Color(0xFFB45309)),
                ),
              ),
            // A short list needs no search.
            if (data.items.length > 8)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  key: const ValueKey('language-search'),
                  decoration: const InputDecoration(
                    labelText: 'Find a language',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) =>
                      setState(() => _search = value.trim().toLowerCase()),
                ),
              ),
            Expanded(
              child: rows.isEmpty
                  ? const Center(child: Text('No language matches.'))
                  : ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, index) {
                        final item = rows[index];
                        final selected = item.code == widget.selected;
                        return ListTile(
                          key: ValueKey('language-${item.code}'),
                          title: Text(item.name),
                          subtitle: item.quality == 'limited'
                              ? const Text(
                                  'Translations may contain mistakes',
                                  style: TextStyle(fontSize: 12),
                                )
                              : null,
                          selected: selected,
                          trailing: Icon(
                            selected
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            color: selected ? AppColors.primaryMid : null,
                          ),
                          onTap: widget.enabled
                              ? () => widget.onSelected(item)
                              : null,
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// The reader's own language and the auto-translate switch. Used inside the
/// chat screen and on the settings page.
class TranslationSettingsPanel extends ConsumerStatefulWidget {
  const TranslationSettingsPanel({super.key});

  @override
  ConsumerState<TranslationSettingsPanel> createState() =>
      _TranslationSettingsPanelState();
}

class _TranslationSettingsPanelState
    extends ConsumerState<TranslationSettingsPanel> {
  bool _saving = false;
  String? _message;
  bool _failed = false;

  Future<void> _save({ChatLanguage? language, bool? autoTranslate}) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    try {
      await ref
          .read(translationSettingsProvider.notifier)
          .save(language: language?.code, autoTranslate: autoTranslate);
      _failed = false;
      _message = language != null
          ? 'Saved. Messages are shown in ${language.name}.'
          : 'Saved.';
    } catch (error) {
      _failed = true;
      _message = ApiClient.errorMessage(
        error,
        fallback: 'Unable to save. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(translationSettingsProvider);
    if (settings.hasError && !settings.hasValue) {
      return Center(
        child: TextButton(
          onPressed: () => ref.invalidate(translationSettingsProvider),
          child: const Text('Unable to load your language preference. Retry'),
        ),
      );
    }
    final value = settings.valueOrNull;
    if (value == null) return const Center(child: CircularProgressIndicator());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          key: const ValueKey('auto-translate'),
          title: const Text('Translate automatically'),
          subtitle: const Text(
            'Messages and announcements appear in your language. '
            'You can always see the original.',
          ),
          value: value.autoTranslate,
          onChanged: _saving ? null : (on) => _save(autoTranslate: on),
        ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              _message!,
              style: TextStyle(
                color: _failed ? Colors.red : const Color(0xFF166534),
              ),
            ),
          ),
        Expanded(
          child: LanguageList(
            selected: value.language,
            enabled: !_saving,
            onSelected: (language) => _save(language: language),
          ),
        ),
      ],
    );
  }
}

Future<T?> _sheet<T>(BuildContext context, String title, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
        child: SizedBox(
          height: MediaQuery.sizeOf(sheet).height * .8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );

/// Opens the reader's language settings on top of the conversation.
Future<void> showChatLanguageSheet(BuildContext context) =>
    _sheet<void>(context, 'Message language', const TranslationSettingsPanel());

/// Chooses the language an outgoing message is translated into.
Future<ChatLanguage?> pickOutgoingLanguage(
  BuildContext context, {
  String? selected,
}) => _sheet<ChatLanguage>(
  context,
  'Translate my message into',
  Builder(
    builder: (context) => LanguageList(
      selected: selected,
      onSelected: (language) => Navigator.pop(context, language),
    ),
  ),
);
