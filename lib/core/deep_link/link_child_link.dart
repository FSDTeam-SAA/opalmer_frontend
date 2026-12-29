import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/providers/role_provider.dart';

/// Student ID + Invitation Code carried by
/// `achieverplus://link-child?sid=<Student ID>&code=<Invitation Code>`, the
/// link the invitation email's "Open in AchieverPlus" page opens.
class LinkChildInvite {
  final String studentId;
  final String code;
  const LinkChildInvite({required this.studentId, required this.code});

  @override
  bool operator ==(Object other) =>
      other is LinkChildInvite &&
      other.studentId == studentId &&
      other.code == code;

  @override
  int get hashCode => Object.hash(studentId, code);

  @override
  String toString() => 'LinkChildInvite($studentId)';
}

const linkChildScheme = 'achieverplus';
const linkChildHost = 'link-child';

final _studentId = RegExp(r'^[A-Za-z0-9._@+-]{1,64}$');
final _code = RegExp(r'^[A-Za-z0-9]{1,32}$');

/// Parses an app link. Returns null for anything that is not a well-formed
/// link-child link (other schemes/hosts, missing or malformed values); extra
/// query parameters are ignored.
LinkChildInvite? parseLinkChildUri(Uri? uri) {
  if (uri == null ||
      uri.scheme.toLowerCase() != linkChildScheme ||
      uri.host.toLowerCase() != linkChildHost) {
    return null;
  }
  final Map<String, List<String>> params;
  try {
    params = uri.queryParametersAll;
  } on FormatException {
    return null;
  }
  final sid = params['sid'];
  final code = params['code'];
  if (sid == null || code == null || sid.length != 1 || code.length != 1) {
    return null;
  }
  final studentId = sid.single.trim();
  final invitation = code.single.trim().toUpperCase();
  if (!_studentId.hasMatch(studentId) || !_code.hasMatch(invitation)) {
    return null;
  }
  return LinkChildInvite(studentId: studentId, code: invitation);
}

/// Link waiting to be shown on the parent's Link Student form. Kept in memory
/// until a parent is signed in (cleared on app restart).
final pendingLinkChildProvider = StateProvider<LinkChildInvite?>((ref) => null);

enum LinkChildAction {
  /// Signed in as a parent: open the Link Student form prefilled.
  openForm,

  /// Not signed in yet: keep the link until a parent signs in.
  wait,

  /// Not signed in and a non-parent role is selected on the role screen.
  askParentSignIn,

  /// Signed in as a teacher or student.
  wrongAccount,
}

const askParentSignInMessage = 'Sign in as a parent to link your child.';
const wrongAccountMessage =
    'Sign in with your parent account to link this child.';

/// [signedInRole] is the signed-in user's type ("parent", "teacher", ...) or
/// null when nobody is signed in; [selectedRole] is the role chosen on the
/// role screen before signing in.
LinkChildAction linkChildActionFor({
  required String? signedInRole,
  required UserRole selectedRole,
}) {
  final role = signedInRole?.trim().toLowerCase() ?? '';
  if (role == 'parent') return LinkChildAction.openForm;
  if (role.isNotEmpty) return LinkChildAction.wrongAccount;
  if (selectedRole == UserRole.teacher || selectedRole == UserRole.student) {
    return LinkChildAction.askParentSignIn;
  }
  return LinkChildAction.wait;
}
