import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart'
    show apiClientProvider;
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/parent_role/providers/parent_children_provider.dart';
import 'package:opalmer_education/parent_role/providers/selected_child_provider.dart';

/// Student IDs never contain spaces; strip what copy/paste adds.
String normalizeStudentId(String value) => value.replaceAll(RegExp(r'\s+'), '');

/// Invitation codes are 12 upper-case letters/numbers. Accept them pasted
/// with spaces, line breaks, dashes or in lower case (the server does too).
String normalizeInvitationCode(String value) =>
    value.replaceAll(RegExp(r'[\s-]+'), '').toUpperCase();

/// Reads "Student ID: ..." and "Invitation Code: ..." out of text copied from
/// the invitation email (labels and values may be on separate lines).
({String? studentId, String? code}) parseInvitationText(String text) {
  String? find(String label) => RegExp(
    '$label\\s*:\\s*([A-Za-z0-9-]+)',
    caseSensitive: false,
  ).firstMatch(text)?.group(1);
  return (studentId: find(r'student\s*id'), code: find(r'invitation\s*code'));
}

/// Mongo id of the student the server just linked, from the response body.
String linkedChildIdFrom(dynamic body) {
  final data = body is Map ? body['data'] : null;
  final child = data is Map ? data['childId'] : null;
  final id = child is Map ? child['_id'] : child;
  return id?.toString() ?? '';
}

/// After a successful link: show the new student everywhere and reload lists.
void studentLinked(WidgetRef ref, String childId) {
  if (childId.isNotEmpty) {
    ref.read(selectedChildIdProvider.notifier).select(childId);
  }
  ref.read(parentChildrenRevisionProvider.notifier).state++;
}

/// Opens the Link Student form. Returns true when a student was linked; the
/// new student is then selected and every children list refreshed.
/// [initialStudentId] / [initialCode] prefill the form (invitation email
/// "Open in AchieverPlus" link); the parent still taps Link Student.
Future<bool> showLinkStudentDialog(
  BuildContext context,
  WidgetRef ref, {
  String? initialStudentId,
  String? initialCode,
}) async {
  final api = ref.read(apiClientProvider);
  final childId = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AddChildDialog(
      apiClient: api,
      initialStudentId: initialStudentId,
      initialCode: initialCode,
    ),
  );
  if (childId == null || !context.mounted) return false;
  studentLinked(ref, childId);
  return true;
}

/// Student ID + Invitation Code form used by the dialog and by the first
/// sign-in screen. Calls [onLinked] with the linked student's id.
class LinkStudentForm extends StatefulWidget {
  final ApiClient? apiClient;
  final ValueChanged<String> onLinked;
  final VoidCallback? onCancel;
  final String cancelLabel;
  final ValueChanged<bool>? onBusyChanged;

  /// Prefilled values, e.g. from the invitation email link. Never submitted
  /// automatically.
  final String? initialStudentId;
  final String? initialCode;
  const LinkStudentForm({
    super.key,
    this.apiClient,
    required this.onLinked,
    this.onCancel,
    this.cancelLabel = 'Cancel',
    this.onBusyChanged,
    this.initialStudentId,
    this.initialCode,
  });

  @override
  State<LinkStudentForm> createState() => _LinkStudentFormState();
}

class _LinkStudentFormState extends State<LinkStudentForm> {
  final _formKey = GlobalKey<FormState>();
  late final _student = TextEditingController(
    text: normalizeStudentId(widget.initialStudentId ?? ''),
  );
  late final _invitation = TextEditingController(
    text: normalizeInvitationCode(widget.initialCode ?? ''),
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _student.dispose();
    _invitation.dispose();
    super.dispose();
  }

  void _setBusy(bool value) {
    setState(() => _busy = value);
    widget.onBusyChanged?.call(value);
  }

  /// Text holding both labelled values (the email block) fills both fields.
  bool _fillBoth(String text) {
    final parsed = parseInvitationText(text);
    if (parsed.studentId == null || parsed.code == null) return false;
    _student.text = normalizeStudentId(parsed.studentId!);
    _invitation.text = normalizeInvitationCode(parsed.code!);
    return true;
  }

  void _onChanged(String value) {
    if (value.contains(':') && _fillBoth(value)) {
      setState(() => _error = null);
      return;
    }
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _paste(TextEditingController field) async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!mounted) return;
    if (text.trim().isEmpty) {
      setState(() => _error = 'Nothing to paste. Copy the value first.');
      return;
    }
    if (!_fillBoth(text)) {
      field.text = field == _invitation
          ? normalizeInvitationCode(text)
          : normalizeStudentId(text);
    }
    setState(() => _error = null);
  }

  Future<void> _link() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    _setBusy(true);
    setState(() => _error = null);
    try {
      final response = await (widget.apiClient ?? ApiClient()).post(
        '/parent/child',
        data: {
          'childId': normalizeStudentId(_student.text),
          'invitationCode': normalizeInvitationCode(_invitation.text),
        },
      );
      final body = response.data;
      if (body is! Map || body['success'] != true) {
        throw StateError('Unable to link student');
      }
      if (mounted) widget.onLinked(linkedChildIdFrom(body));
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = ApiClient.errorMessage(
            error,
            fallback: 'Unable to link student. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) _setBusy(false);
    }
  }

  InputDecoration _input(
    String hint,
    IconData icon,
    TextEditingController field,
    String pasteLabel,
  ) => InputDecoration(
    hintText: hint,
    prefixIcon: Icon(icon, size: 20, color: const Color(0xFF777777)),
    suffixIcon: IconButton(
      tooltip: pasteLabel,
      onPressed: _busy ? null : () => _paste(field),
      icon: const Icon(Icons.content_paste_rounded, size: 20),
      color: AppColors.primaryMid,
    ),
  );

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(fontSize: 14, fontWeight: FontWeight.w600);
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Student ID', style: label),
          const SizedBox(height: 8),
          TextFormField(
            key: const Key('link-student-id'),
            controller: _student,
            enabled: !_busy,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            enableSuggestions: false,
            decoration: _input(
              'Enter or paste the Student ID',
              Icons.badge_outlined,
              _student,
              'Paste Student ID',
            ),
            onChanged: _onChanged,
            validator: (value) => normalizeStudentId(value ?? '').isEmpty
                ? 'Enter the Student ID.'
                : null,
          ),
          const SizedBox(height: 18),
          const Text('Invitation Code', style: label),
          const SizedBox(height: 8),
          TextFormField(
            key: const Key('link-invitation-code'),
            controller: _invitation,
            enabled: !_busy,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            decoration: _input(
              'Enter or paste the Invitation Code',
              Icons.key_outlined,
              _invitation,
              'Paste Invitation Code',
            ),
            onChanged: _onChanged,
            validator: (value) => normalizeInvitationCode(value ?? '').isEmpty
                ? 'Enter the Invitation Code.'
                : null,
            onFieldSubmitted: (_) => _link(),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                _error!,
                key: const Key('link-student-error'),
                style: const TextStyle(color: Colors.red, fontSize: 13),
              ),
            ),
          const SizedBox(height: 24),
          SizedBox(
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryMid,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _busy ? null : _link,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Link Student',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
          if (widget.onCancel != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : widget.onCancel,
              child: Text(
                widget.cancelLabel,
                style: const TextStyle(color: Color(0xFF777777)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Link Student dialog opened from + on My Students. Pops with the linked
/// student's id (empty if the server did not return one), or null on cancel.
class AddChildDialog extends StatefulWidget {
  final ApiClient? apiClient;
  final String? initialStudentId;
  final String? initialCode;
  const AddChildDialog({
    super.key,
    this.apiClient,
    this.initialStudentId,
    this.initialCode,
  });
  @override
  State<AddChildDialog> createState() => _AddChildDialogState();
}

class _AddChildDialogState extends State<AddChildDialog> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const _LinkIcon(),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Color(0xFF777777)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Link Your Student',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF222222),
                  ),
                ),
                const SizedBox(height: 8),
                const _LinkHelp(),
                const SizedBox(height: 24),
                LinkStudentForm(
                  apiClient: widget.apiClient,
                  initialStudentId: widget.initialStudentId,
                  initialCode: widget.initialCode,
                  onBusyChanged: (busy) => setState(() => _busy = busy),
                  onLinked: (childId) => Navigator.pop(context, childId),
                  onCancel: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown inside the parent shell when a signed-in parent has no linked
/// students yet: link one now, or skip with "I'll do this later".
class ParentLinkStudentScreen extends ConsumerWidget {
  final VoidCallback onLater;
  const ParentLinkStudentScreen({super.key, required this.onLater});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: SafeArea(
        child: ResponsiveBody(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: _LinkIcon()),
                    const SizedBox(height: 16),
                    const Text(
                      'Welcome to AchieverPlus!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Link your student to get started. Enter or paste the '
                      'Student ID and Invitation Code from the email your '
                      'school sent you.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 28),
                    LinkStudentForm(
                      apiClient: ref.read(apiClientProvider),
                      onLinked: (childId) => studentLinked(ref, childId),
                      onCancel: onLater,
                      cancelLabel: "I'll do this later",
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinkIcon extends StatelessWidget {
  const _LinkIcon();

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: AppColors.primaryMid.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
    ),
    child: const Icon(
      Icons.family_restroom_outlined,
      color: AppColors.primaryMid,
      size: 26,
    ),
  );
}

class _LinkHelp extends StatelessWidget {
  const _LinkHelp();

  @override
  Widget build(BuildContext context) => const Text(
    'Enter or paste the Student ID and Invitation Code from the email your '
    'school sent you. The invitation must match your account email.',
    style: TextStyle(fontSize: 14, height: 1.5, color: Color(0xFF777777)),
  );
}
