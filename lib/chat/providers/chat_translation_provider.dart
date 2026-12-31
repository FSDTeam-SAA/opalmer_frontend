import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/models/user_model.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';

import '../models/message_model.dart';
import '../services/chat_api_service.dart';

/// A translated text and the language it was written in ('' when unknown).
class TranslatedText {
  final String text;
  final String sourceLang;
  const TranslatedText(this.text, {this.sourceLang = ''});
}

/// Sends message ids to the server and returns messageId -> translation.
typedef TranslateMessagesFn =
    Future<Map<String, TranslatedText>> Function(List<String> messageIds);

/// Overridable in tests.
final translateMessagesFnProvider = Provider<TranslateMessagesFn>((ref) {
  final api = ChatApiService();
  return (ids) => api.translateMessages(ids);
});

/// Translates the reader's own draft before it is sent. Overridable in tests.
final translateDraftFnProvider =
    Provider<Future<String> Function(String text, String lang)>((ref) {
      final api = ChatApiService();
      return api.translateDraft;
    });

class MessageTranslation {
  /// The original text this translation was made from. If the message is
  /// edited the translation no longer applies.
  final String source;
  final String text;
  final String sourceLang;
  const MessageTranslation({
    required this.source,
    required this.text,
    this.sourceLang = '',
  });
}

class ChatTranslationState {
  final Map<String, MessageTranslation> byId;
  final Set<String> showingOriginal;

  /// Bumped when the reader's language changes so screens translate again.
  final int generation;

  /// Shown above the messages when translating failed; null when all is well.
  final String? problem;

  const ChatTranslationState({
    this.byId = const {},
    this.showingOriginal = const {},
    this.generation = 0,
    this.problem,
  });

  ChatTranslationState _with({
    Map<String, MessageTranslation>? byId,
    Set<String>? showingOriginal,
    String? problem,
  }) => ChatTranslationState(
    byId: byId ?? this.byId,
    showingOriginal: showingOriginal ?? this.showingOriginal,
    generation: generation,
    problem: problem,
  );

  MessageTranslation? _entry(MessageModel message) {
    final entry = byId[message.id];
    return entry == null || entry.source != message.text ? null : entry;
  }

  /// The translated text to display for [message], or null to show the
  /// original (no translation, or the text was edited since).
  String? translationFor(MessageModel message) {
    final entry = _entry(message);
    // Same text back means it was already in the reader's language.
    if (entry == null || entry.text.trim() == message.text.trim()) return null;
    return entry.text;
  }

  String sourceLangFor(MessageModel message) =>
      _entry(message)?.sourceLang ?? '';

  /// True once the server has answered for this message.
  bool isDone(MessageModel message) => _entry(message) != null;

  bool isShowingOriginal(String messageId) =>
      showingOriginal.contains(messageId);
}

/// Translation of chat messages from other people into the reader's saved
/// language. Originals stay visible while a problem is shown, and messages
/// that failed are tried again.
class ChatTranslationNotifier extends StateNotifier<ChatTranslationState> {
  ChatTranslationNotifier(this._translate, {Ref? ref})
    : super(const ChatTranslationState()) {
    ref?.listen<UserModel?>(authStateProvider, (previous, next) {
      if (previous?.id != next?.id) languageChanged();
    });
  }

  static const batchSize = 20;
  static const pauseAfterUnavailable = Duration(minutes: 1);

  final TranslateMessagesFn _translate;

  /// Asked for already: waiting for, or received, an answer.
  final Set<String> _attempted = {};
  DateTime? _pausedUntil;

  static String _key(MessageModel message) => '${message.id}\n${message.text}';

  static String _problemFor(Object error) {
    final status = error is DioException ? error.response?.statusCode : null;
    return switch (status) {
      503 => 'Translation is not available right now. Showing the originals.',
      429 => 'Translation is busy. Showing the originals for now.',
      _ => 'Messages could not be translated. Showing the originals.',
    };
  }

  /// Translates incoming messages (not the reader's own) that have not been
  /// answered yet, in batches of [batchSize]. With [retry] a pause after an
  /// earlier failure is ignored.
  Future<void> translateIncoming(
    Iterable<MessageModel> messages,
    String? currentUserId, {
    bool retry = false,
  }) async {
    if (currentUserId == null || currentUserId.isEmpty) return;
    if (retry) _pausedUntil = null;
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
      Map<String, TranslatedText> result;
      try {
        result = await _translate(batch.map((m) => m.id).toList());
      } catch (error) {
        if (!mounted || generation != state.generation) return;
        // Not answered: these messages are asked for again later.
        _attempted.removeAll(pending.sublist(start).map(_key));
        _pausedUntil = DateTime.now().add(pauseAfterUnavailable);
        state = state._with(problem: _problemFor(error));
        return;
      }
      if (!mounted || generation != state.generation) return;
      final updated = {...state.byId};
      for (final message in batch) {
        final translated = result[message.id];
        updated[message.id] = MessageTranslation(
          source: message.text,
          text: translated?.text ?? message.text,
          sourceLang: translated?.sourceLang ?? '',
        );
      }
      state = state._with(byId: updated);
    }
  }

  void toggleOriginal(String messageId) {
    final showing = {...state.showingOriginal};
    if (!showing.remove(messageId)) showing.add(messageId);
    state = state._with(showingOriginal: showing, problem: state.problem);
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
