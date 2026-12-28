import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/models/user_model.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';

import '../models/message_model.dart';
import '../services/chat_api_service.dart';

/// Sends message ids to the server and returns messageId -> translated text.
typedef TranslateMessagesFn =
    Future<Map<String, String>> Function(List<String> messageIds);

/// Overridable in tests.
final translateMessagesFnProvider = Provider<TranslateMessagesFn>((ref) {
  final api = ChatApiService();
  return (ids) => api.translateMessages(ids);
});

class MessageTranslation {
  /// The original text this translation was made from. If the message is
  /// edited the translation no longer applies.
  final String source;
  final String text;
  const MessageTranslation({required this.source, required this.text});
}

class ChatTranslationState {
  final Map<String, MessageTranslation> byId;
  final Set<String> showingOriginal;

  /// Bumped when the reader's language changes so screens translate again.
  final int generation;

  const ChatTranslationState({
    this.byId = const {},
    this.showingOriginal = const {},
    this.generation = 0,
  });

  /// The translated text to display for [message], or null to show the
  /// original (no translation, or the text was edited since).
  String? translationFor(MessageModel message) {
    final entry = byId[message.id];
    if (entry == null || entry.source != message.text) return null;
    return entry.text;
  }

  bool isShowingOriginal(String messageId) =>
      showingOriginal.contains(messageId);
}

/// Automatic display translation of chat messages from other people into the
/// reader's saved language. Failures are silent: originals stay visible.
class ChatTranslationNotifier extends StateNotifier<ChatTranslationState> {
  ChatTranslationNotifier(this._translate, {Ref? ref})
    : super(const ChatTranslationState()) {
    ref?.listen<UserModel?>(authStateProvider, (previous, next) {
      if (previous?.id != next?.id) languageChanged();
    });
  }

  static const batchSize = 20;
  static const pauseAfterUnavailable = Duration(minutes: 5);

  final TranslateMessagesFn _translate;
  final Set<String> _attempted = {};
  DateTime? _pausedUntil;

  static String _key(MessageModel message) => '${message.id}\n${message.text}';

  /// Translates incoming messages (not the reader's own) that have not been
  /// tried yet, in batches of [batchSize].
  Future<void> translateIncoming(
    Iterable<MessageModel> messages,
    String? currentUserId,
  ) async {
    if (currentUserId == null || currentUserId.isEmpty) return;
    final paused = _pausedUntil;
    if (paused != null && DateTime.now().isBefore(paused)) return;
    final pending = messages
        .where(
          (message) =>
              message.id.isNotEmpty &&
              message.senderId != currentUserId &&
              !message.isDeleted &&
              message.text.trim().isNotEmpty &&
              !_attempted.contains(_key(message)),
        )
        .toList();
    if (pending.isEmpty) return;
    _attempted.addAll(pending.map(_key));
    final generation = state.generation;

    for (var start = 0; start < pending.length; start += batchSize) {
      final batch = pending.sublist(
        start,
        (start + batchSize).clamp(0, pending.length),
      );
      Map<String, String> result;
      try {
        result = await _translate(batch.map((m) => m.id).toList());
      } catch (error) {
        // 503 (not configured) / 429 (busy): stop asking for a while.
        final status = error is DioException
            ? error.response?.statusCode
            : null;
        if (status == 503 || status == 429) {
          _pausedUntil = DateTime.now().add(pauseAfterUnavailable);
        }
        return;
      }
      if (!mounted || generation != state.generation) return;
      final updated = {...state.byId};
      for (final message in batch) {
        final text = result[message.id];
        // Same text back means it was already in the reader's language.
        if (text == null || text.trim() == message.text.trim()) continue;
        updated[message.id] = MessageTranslation(
          source: message.text,
          text: text,
        );
      }
      state = ChatTranslationState(
        byId: updated,
        showingOriginal: state.showingOriginal,
        generation: state.generation,
      );
    }
  }

  void toggleOriginal(String messageId) {
    final showing = {...state.showingOriginal};
    if (!showing.remove(messageId)) showing.add(messageId);
    state = ChatTranslationState(
      byId: state.byId,
      showingOriginal: showing,
      generation: state.generation,
    );
  }

  /// Drops every translation; screens translate again in the new language.
  void languageChanged() {
    _attempted.clear();
    _pausedUntil = null;
    state = ChatTranslationState(generation: state.generation + 1);
  }
}

final chatTranslationProvider =
    StateNotifierProvider<ChatTranslationNotifier, ChatTranslationState>(
      (ref) => ChatTranslationNotifier(
        ref.watch(translateMessagesFnProvider),
        ref: ref,
      ),
    );
