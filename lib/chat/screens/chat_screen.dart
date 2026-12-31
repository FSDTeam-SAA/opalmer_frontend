import 'package:opalmer_education/core/responsive/responsive.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/chat/models/call_models.dart';
import 'package:opalmer_education/chat/widgets/chat_message_input_bar.dart';
import 'package:opalmer_education/chat/widgets/chat_messages_panel.dart';
import 'package:opalmer_education/chat/widgets/chat_screen_app_bar.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';

import '../models/chat_role.dart';
import '../models/chat_session_model.dart';
import '../models/message_model.dart';
import '../providers/chat_provider.dart';
import '../providers/chat_translation_provider.dart';
import '../providers/translation_settings_provider.dart';
import '../services/call_permission_service.dart';
import '../widgets/language_picker.dart';
import '../widgets/outgoing_translation_preview.dart';
import 'block_user.dart';
import 'call.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final ChatSessionModel session;
  final ChatRole role;

  const ChatScreen({super.key, required this.session, required this.role});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _sending = false;
  bool _translatingDraft = false;

  /// The language this person last translated an outgoing message into.
  ChatLanguage? _outgoingLanguage;
  ({String typed, String text})? _draftTranslation;

  @override
  void initState() {
    super.initState();
    _messageController.addListener(_onDraftChanged);
    Future.microtask(() async {
      _translate(ref.read(chatMessagesProvider(widget.session.id)));
      await ref
          .read(chatNotifierProvider.notifier)
          .loadMessages(widget.session.id);
      if (mounted) {
        _translate(ref.read(chatMessagesProvider(widget.session.id)));
      }
    });
  }

  /// Shows other people's messages in the reader's saved language, unless
  /// they switched automatic translation off.
  Future<void> _translate(
    List<MessageModel> messages, {
    bool retry = false,
  }) async {
    var automatic = true;
    try {
      automatic = (await ref.read(
        translationSettingsProvider.future,
      )).autoTranslate;
    } catch (_) {
      // The server still knows the reader's language.
    }
    if (!mounted || !automatic) return;
    await ref
        .read(chatTranslationProvider.notifier)
        .translateIncoming(
          messages,
          ref.read(authStateProvider)?.id,
          retry: retry,
        );
  }

  void _onDraftChanged() {
    final draft = _draftTranslation;
    // A preview of older wording must never be sent by mistake.
    if (draft != null && draft.typed != _messageController.text.trim()) {
      setState(() => _draftTranslation = null);
    }
  }

  Future<void> _translateDraft({bool chooseLanguage = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    final typed = _messageController.text.trim();
    if (typed.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Type your message first.')),
      );
      return;
    }
    if (_translatingDraft) return;
    var language = _outgoingLanguage;
    if (language == null || chooseLanguage) {
      language = await pickOutgoingLanguage(context, selected: language?.code);
      if (language == null || !mounted) return;
    }
    setState(() {
      _outgoingLanguage = language;
      _translatingDraft = true;
    });
    try {
      final text = await ref
          .read(translateDraftFnProvider)
          .call(typed, language.code);
      if (!mounted || _messageController.text.trim() != typed) return;
      setState(() => _draftTranslation = (typed: typed, text: text));
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ApiClient.errorMessage(
              error,
              fallback: 'Your message could not be translated.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _translatingDraft = false);
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage({bool translated = false}) async {
    final typed = _messageController.text.trim();
    final text = translated ? _draftTranslation?.text ?? '' : typed;
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);
    final sent = await ref
        .read(chatNotifierProvider.notifier)
        .sendMessage(
          widget.session.id,
          text,
          originalText: translated && text != typed ? typed : null,
        );
    if (!mounted) return;
    setState(() => _sending = false);
    if (!sent) return;
    _messageController.clear();

    Timer(const Duration(milliseconds: 300), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _startCall({
    required BuildContext context,
    required String? currentUserId,
    required CallMediaType callType,
  }) async {
    if (widget.session.type != ChatSessionType.direct) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Group calling is not available in this build yet.'),
        ),
      );
      return;
    }

    final peerId = widget.session.participantIds.firstWhere(
      (id) => id != currentUserId,
      orElse: () => '',
    );

    if (peerId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to determine who to call in this room.'),
        ),
      );
      return;
    }

    final permissionsGranted =
        await CallPermissionService.ensureCallPermissions(
          context,
          callType: callType,
        );
    if (!permissionsGranted || !context.mounted) {
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CallScreen(
          name: widget.session.title,
          imageUrl: widget.session.avatarUrl ?? '',
          roomId: widget.session.id,
          peerId: peerId,
          callType: callType,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(chatMessagesProvider(widget.session.id));
    final translations = ref.watch(chatTranslationProvider);
    final languages = ref.watch(chatLanguagesProvider).valueOrNull;
    final automatic =
        ref.watch(translationSettingsProvider).valueOrNull?.autoTranslate ??
        true;
    ref.listen<List<MessageModel>>(
      chatMessagesProvider(widget.session.id),
      (previous, next) => _translate(next),
    );
    ref.listen<int>(
      chatTranslationProvider.select((state) => state.generation),
      (previous, next) =>
          _translate(ref.read(chatMessagesProvider(widget.session.id))),
    );
    final currentUser = ref.watch(authStateProvider);
    final chatState = ref.watch(chatNotifierProvider);
    final room =
        chatState.rooms
            .where((room) => room.id == widget.session.id)
            .firstOrNull ??
        widget.session;
    final blocked = room.isBlocked || room.blockedBy.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: ChatScreenAppBar(
        title: widget.session.displayTitle,
        avatarUrl: widget.session.avatarUrl,
        showActions: widget.session.type == ChatSessionType.direct && !blocked,
        onBack: () => Navigator.pop(context),
        onOpenProfile: widget.session.type != ChatSessionType.direct
            ? null
            : () async {
                if (widget.session.type != ChatSessionType.direct) return;
                final changed = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (context) => BlockUserScreen(
                      userName: widget.session.title,
                      roomId: widget.session.id,
                      isBlocked: room.blockedBy.contains(currentUser?.id),
                    ),
                  ),
                );
                if (changed == true && mounted) {
                  await ref.read(chatNotifierProvider.notifier).loadRooms();
                }
              },
        onOpenLanguage: () => showChatLanguageSheet(context),
        onStartAudioCall: () {
          _startCall(
            context: context,
            currentUserId: currentUser?.id,
            callType: CallMediaType.audio,
          );
        },
        onStartVideoCall: () {
          _startCall(
            context: context,
            currentUserId: currentUser?.id,
            callType: CallMediaType.video,
          );
        },
        // onStartVideoCall: () {},
      ),
      body: ResponsiveBody(
        child: Column(
          children: [
            if (blocked)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Messaging is blocked in this conversation. Tap the name to manage your block.',
                ),
              ),
            if (chatState.error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  chatState.error!,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            if (translations.problem != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        translations.problem!,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _translate(messages, retry: true),
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ChatMessagesPanel(
                isLoading: chatState.isLoading,
                error: chatState.error,
                messages: messages,
                currentUserId: currentUser?.id,
                scrollController: _scrollController,
                translationOf: translations.translationFor,
                isShowingOriginal: translations.isShowingOriginal,
                sourceLanguageOf: (message) {
                  final code = translations.sourceLangFor(message);
                  return code.isEmpty ? '' : languages?.nameOf(code) ?? '';
                },
                onTranslateOf: (message) =>
                    automatic || translations.isDone(message)
                    ? null
                    : () => ref
                          .read(chatTranslationProvider.notifier)
                          .translateIncoming(
                            [message],
                            currentUser?.id,
                            retry: true,
                          ),
                onToggleTranslation: ref
                    .read(chatTranslationProvider.notifier)
                    .toggleOriginal,
              ),
            ),
            if (_draftTranslation != null)
              OutgoingTranslationPreview(
                language: _outgoingLanguage?.name ?? '',
                text: _draftTranslation!.text,
                sending: _sending,
                onSend: () => _sendMessage(translated: true),
                onChangeLanguage: () => _translateDraft(chooseLanguage: true),
                onCancel: () => setState(() => _draftTranslation = null),
              ),
            ChatMessageInputBar(
              onTranslate: _translateDraft,
              isTranslating: _translatingDraft,
              controller: _messageController,
              onSend: _sendMessage,
              enabled: !blocked,
              isSending: _sending,
            ),
          ],
        ),
      ),
    );
  }
}
