import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';

import 'chat_translation_provider.dart';

class ChatLanguage {
  final String code;
  final String name;

  /// full | basic | limited: how well the language is supported.
  final String quality;
  const ChatLanguage(this.code, this.name, {this.quality = 'full'});
}

class ChatLanguages {
  /// False when the server has no working translation service set up.
  final bool available;
  final List<ChatLanguage> items;

  /// Names of every known language, also ones that cannot be chosen, to say
  /// what a message was written in.
  final Map<String, String> names;
  const ChatLanguages({
    required this.available,
    required this.items,
    this.names = const {},
  });

  String nameOf(String code) =>
      items.where((item) => item.code == code).firstOrNull?.name ??
      names[code] ??
      code;
}

/// GET /message/languages: every language the server can translate.
final chatLanguagesProvider = FutureProvider<ChatLanguages>((ref) async {
  final response = await ref.read(apiClientProvider).get('/message/languages');
  final data = response.data is Map ? response.data['data'] : null;
  final rows = data is Map && data['languages'] is List
      ? data['languages'] as List
      : const [];
  final items = [
    for (final row in rows.whereType<Map>())
      ChatLanguage(
        '${row['code']}',
        '${row['name']}',
        quality: '${row['quality'] ?? 'full'}',
      ),
  ]..sort((a, b) => a.name.compareTo(b.name));
  return ChatLanguages(
    available: data is Map && data['available'] == true,
    items: items,
    names: {
      if (data is Map && data['names'] is Map)
        for (final entry in (data['names'] as Map).entries)
          '${entry.key}': '${entry.value}',
    },
  );
});

class TranslationSettings {
  final String language;
  final bool autoTranslate;

  /// The account's other communication preferences, kept when saving.
  final Map<String, dynamic> preferences;
  const TranslationSettings({
    this.language = 'en',
    this.autoTranslate = true,
    this.preferences = const {},
  });

  factory TranslationSettings.fromUser(Map user) {
    final raw = user['communicationPreferences'];
    final preferences = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    final code = user['language']?.toString() ?? '';
    return TranslationSettings(
      // Codes saved by older app versions.
      language: switch (code) {
        '' || 'en_us' || 'en_uk' || 'en-GB' => 'en',
        _ => code,
      },
      autoTranslate: preferences['autoTranslate'] != false,
      preferences: preferences,
    );
  }
}

/// The signed-in person's message language and auto-translate choice, saved
/// on their account so it follows them to every device.
class TranslationSettingsNotifier extends AsyncNotifier<TranslationSettings> {
  @override
  Future<TranslationSettings> build() async {
    final userId = ref.watch(authStateProvider.select((user) => user?.id));
    if (userId == null) return const TranslationSettings();
    final response = await ref.read(apiClientProvider).get('/users/me');
    final data = response.data is Map ? response.data['data'] : null;
    return TranslationSettings.fromUser(data is Map ? data : const {});
  }

  Future<void> save({String? language, bool? autoTranslate}) async {
    final userId = ref.read(authStateProvider)?.id;
    if (userId == null) throw StateError('Sign in required');
    final current = await future;
    final preferences = {
      ...current.preferences,
      'autoTranslate': autoTranslate ?? current.autoTranslate,
    };
    final next = TranslationSettings(
      language: language ?? current.language,
      autoTranslate: preferences['autoTranslate'] as bool,
      preferences: preferences,
    );
    await ref
        .read(apiClientProvider)
        .put(
          '/users/$userId',
          data: {
            if (language != null) 'language': next.language,
            if (autoTranslate != null) 'communicationPreferences': preferences,
          },
        );
    if (ref.read(authStateProvider)?.id != userId) return;
    state = AsyncData(next);
    // Everything on screen is translated again with the new choice.
    ref.read(chatTranslationProvider.notifier).languageChanged();
  }
}

final translationSettingsProvider =
    AsyncNotifierProvider<TranslationSettingsNotifier, TranslationSettings>(
      TranslationSettingsNotifier.new,
    );
