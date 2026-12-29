import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/navigation/app_navigator.dart';
import 'package:opalmer_education/core/navigation/role_navigation.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/providers/role_provider.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/add_child.dart';

import 'link_child_link.dart';

/// Where incoming app links come from. Overridable in tests.
abstract class AppLinkSource {
  Future<Uri?> initialLink();
  Stream<Uri> get links;
}

class _PluginAppLinkSource implements AppLinkSource {
  final _appLinks = AppLinks();
  @override
  Future<Uri?> initialLink() => _appLinks.getInitialLink();
  @override
  Stream<Uri> get links => _appLinks.uriLinkStream;
}

final appLinkSourceProvider = Provider<AppLinkSource>(
  (ref) => _PluginAppLinkSource(),
);

/// Receives `achieverplus://link-child?sid=..&code=..` links (cold start and
/// while running) and opens the parent's Link Student form prefilled once a
/// parent is signed in. Other links are ignored.
class LinkChildLinkListener extends ConsumerStatefulWidget {
  final Widget child;
  const LinkChildLinkListener({super.key, required this.child});

  @override
  ConsumerState<LinkChildLinkListener> createState() =>
      _LinkChildLinkListenerState();
}

class _LinkChildLinkListenerState extends ConsumerState<LinkChildLinkListener> {
  StreamSubscription<Uri>? _subscription;
  bool _showing = false;

  /// Avoids repeating the same hint on every navigation change.
  String? _hinted;

  /// The launch link can arrive from both getInitialLink and the stream.
  LinkChildInvite? _lastInvite;
  DateTime? _lastAt;

  @override
  void initState() {
    super.initState();
    roleNavigation.changed.addListener(_evaluate);
    final source = ref.read(appLinkSourceProvider);
    try {
      _subscription = source.links.listen(_receive, onError: (_) {});
      source.initialLink().then(_receive, onError: (_) {});
    } catch (_) {
      // No link support on this platform; nothing to receive.
    }
  }

  @override
  void dispose() {
    roleNavigation.changed.removeListener(_evaluate);
    _subscription?.cancel();
    super.dispose();
  }

  void _receive(Uri? uri) {
    final invite = parseLinkChildUri(uri);
    if (invite == null || !mounted) return;
    final now = DateTime.now();
    final pending = ref.read(pendingLinkChildProvider.notifier);
    final repeated =
        invite == _lastInvite &&
        now.difference(_lastAt!) < const Duration(seconds: 3);
    _lastInvite = invite;
    _lastAt = now;
    if (pending.state == invite || repeated) return;
    pending.state = invite;
    _hinted = null;
    _evaluate();
  }

  void _evaluate() {
    if (!mounted || _showing) return;
    final invite = ref.read(pendingLinkChildProvider);
    if (invite == null) return;
    final user = ref.read(authStateProvider);
    final action = linkChildActionFor(
      signedInRole: user == null ? null : (user.type ?? user.role),
      selectedRole: ref.read(roleProvider),
    );
    switch (action) {
      case LinkChildAction.openForm:
        _open(invite);
      case LinkChildAction.wait:
        break;
      case LinkChildAction.askParentSignIn:
        _hint(invite, action, askParentSignInMessage);
      case LinkChildAction.wrongAccount:
        _hint(invite, action, wrongAccountMessage);
    }
  }

  void _hint(LinkChildInvite invite, LinkChildAction action, String message) {
    final key = '${invite.hashCode}:${action.name}';
    if (_hinted == key) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    _hinted = key;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open(LinkChildInvite invite) async {
    final navContext = appNavigatorKey.currentContext;
    if (navContext == null) return;
    ref.read(pendingLinkChildProvider.notifier).state = null;
    _showing = true;
    try {
      await showLinkStudentDialog(
        navContext,
        ref,
        initialStudentId: invite.studentId,
        initialCode: invite.code,
      );
    } finally {
      _showing = false;
    }
    // Another link may have arrived while the form was open.
    if (mounted) _evaluate();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<UserRole>(roleProvider, (_, _) => _evaluate());
    return widget.child;
  }
}
