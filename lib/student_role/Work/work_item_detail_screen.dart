import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/services/attachment_service.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/utils/date_format.dart';
import 'package:opalmer_education/core/utils/document_kind.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:opalmer_education/teacher_role/navigation/teacher_materials.dart';
import 'package:url_launcher/url_launcher.dart';
import 'work_item.dart';
import 'work_repository.dart';
import 'work_widgets.dart';

/// Opens a link or file outside the app (YouTube app / browser / viewer).
Future<void> openWorkUrl(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  final ok =
      uri != null &&
      (uri.isScheme('https') || uri.isScheme('http')) &&
      await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Could not open this link.')));
  }
}

/// Assignment / Homework detail for students and parents: instructions,
/// attachments, YouTube and other links, the lesson, assigned and due dates.
/// Students can turn work in after the due date; it is labelled "Late".
class WorkItemDetailScreen extends ConsumerStatefulWidget {
  final String homeworkId;

  /// Already-loaded row (shown while the full item loads).
  final WorkItem? initial;

  /// Set when a parent views a child's work.
  final String? childId;

  /// The Homework Help panel loads its own data; tests switch it off.
  final bool showHomeworkHelp;

  const WorkItemDetailScreen({
    super.key,
    required this.homeworkId,
    this.initial,
    this.childId,
    this.showHomeworkHelp = true,
  });

  @override
  ConsumerState<WorkItemDetailScreen> createState() =>
      _WorkItemDetailScreenState();
}

class _WorkItemDetailScreenState extends ConsumerState<WorkItemDetailScreen> {
  final _response = TextEditingController();
  WorkItem? _item;
  Map<String, dynamic>? _submission;
  List<PlatformFile> _files = [];
  bool _busy = false;
  bool _loading = true;
  String? _error;

  bool get _student => ref.read(authStateProvider)?.type == 'student';

  @override
  void initState() {
    super.initState();
    _item = widget.initial;
    _load();
  }

  @override
  void dispose() {
    _response.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = ref.read(workRepositoryProvider);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final item = await repo.item(widget.homeworkId, childId: widget.childId);
      Map<String, dynamic>? submission;
      try {
        submission = await repo.submission(
          widget.homeworkId,
          childId: widget.childId,
        );
      } catch (_) {
        submission = null;
      }
      if (!mounted) return;
      final initial = widget.initial;
      setState(() {
        // Keep the class/lesson names the list already resolved.
        _item = initial == null
            ? item
            : WorkItem(
                id: item.id,
                kind: item.kind,
                title: item.title,
                description: item.description,
                classId: item.classId,
                subject: item.subject.isNotEmpty
                    ? item.subject
                    : initial.subject,
                lessonId: item.lessonId ?? initial.lessonId,
                lessonTitle: item.lessonTitle ?? initial.lessonTitle,
                lessonDate: item.lessonDate ?? initial.lessonDate,
                assignedDate: item.assignedDate ?? initial.assignedDate,
                dueDate: item.dueDate,
                attachments: item.attachments,
                links: item.links,
                archived: item.archived,
                pointsPossible: item.pointsPossible,
              );
        _submission = submission;
        _response.text = submission?['response']?.toString() ?? '';
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = ApiClient.errorMessage(
            e,
            fallback: 'Unable to load this item. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save(bool submit) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(workRepositoryProvider)
          .saveSubmission(
            widget.homeworkId,
            response: _response.text,
            submit: submit,
            files: _files,
          );
      _files = [];
      await _load();
      if (mounted) {
        final late = _item?.isPastDue(DateTime.now()) ?? false;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              submit
                  ? (late ? 'Turned in (Late)' : 'Turned in')
                  : 'Draft saved',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = ApiClient.errorMessage(
            e,
            fallback:
                'Unable to save. Your response is still here; please retry.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _statusText(Map<String, dynamic>? submission, bool pastDue) {
    final status = submission?['status']?.toString();
    final late = submission?['late'] == true;
    return switch (status) {
      'submitted' || 'reviewed' => late ? 'Turned in · Late' : 'Turned in',
      'released' => late ? 'Graded · Late' : 'Graded',
      'draft' => pastDue ? 'Draft · Late' : 'Draft saved',
      _ => pastDue ? 'Not turned in · Late' : 'Not turned in yet',
    };
  }

  @override
  Widget build(BuildContext context) {
    final item = _item;
    final title = item?.kind.singular ?? 'Assignment';
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: Text(title), actions: const [AppHomeButton()]),
      body: ResponsiveBody(
        child: item == null
            ? Center(
                child: _loading
                    ? const CircularProgressIndicator()
                    : Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error ?? 'Not found',
                              textAlign: TextAlign.center,
                            ),
                            TextButton(
                              onPressed: _load,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
              )
            : RefreshIndicator(onRefresh: _load, child: _body(context, item)),
      ),
    );
  }

  Widget _body(BuildContext context, WorkItem item) {
    final now = DateTime.now();
    final pastDue = item.isPastDue(now);
    final status = _submission?['status']?.toString();
    final editable = _student && (status == null || status == 'draft');
    final grade = status == 'released' ? (_submission?['score']) : null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(children: [WorkKindBadge(item.kind)]),
        const SizedBox(height: 8),
        Text(
          item.title,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        _InfoCard(
          rows: [
            if (item.subject.isNotEmpty)
              (Icons.school_outlined, 'Class', item.subject),
            (
              Icons.menu_book_outlined,
              'Lesson',
              (item.lessonTitle ?? '').isEmpty
                  ? 'Not linked to a lesson'
                  : [
                      item.lessonTitle!,
                      if (item.lessonDate != null) formatDate(item.lessonDate),
                    ].join(' · '),
            ),
            (
              Icons.event_note_outlined,
              'Assigned',
              formatDate(item.assignedDate),
            ),
            (
              Icons.event_available_outlined,
              'Due',
              item.dueDate == null
                  ? 'No due date'
                  : formatDateTime(item.dueDate),
            ),
            if (item.pointsPossible != null)
              (Icons.grade_outlined, 'Points', '${item.pointsPossible}'),
          ],
        ),
        if (pastDue && (status == null || status == 'draft')) ...[
          const SizedBox(height: 10),
          Container(
            key: const ValueKey('work-late-banner'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: kLateColor.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.schedule, color: kLateColor, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _student
                        ? 'Late: the due date has passed. You can still turn it in; it will be marked Late.'
                        : 'Late: the due date has passed. Your student can still turn it in.',
                    style: const TextStyle(color: kLateColor, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        const _Heading('Instructions'),
        Text(
          item.description.trim().isEmpty
              ? 'No written instructions.'
              : item.description,
          style: const TextStyle(fontSize: 14, height: 1.45),
        ),
        if (item.attachments.isNotEmpty) ...[
          const SizedBox(height: 18),
          _Heading('Attachments (${item.attachments.length})'),
          for (final file in item.attachments)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(file.icon, color: AppColors.primaryMid),
                title: Text(
                  file.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => openWorkUrl(context, file.url),
              ),
            ),
        ],
        if (item.links.isNotEmpty) ...[
          const SizedBox(height: 18),
          _Heading('Videos & links (${item.links.length})'),
          for (final link in item.links)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                key: ValueKey('work-link-${link.url}'),
                leading: Icon(
                  link.isYoutube ? Icons.play_circle_fill : Icons.link,
                  color: link.isYoutube ? Colors.red : AppColors.primaryMid,
                ),
                title: Text(
                  link.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  link.isYoutube ? 'YouTube video' : link.url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => openWorkUrl(context, link.url),
              ),
            ),
        ],
        if (widget.showHomeworkHelp)
          HomeworkHelpPanel(
            homeworkId: widget.homeworkId,
            studentId: widget.childId,
          ),
        const SizedBox(height: 18),
        _Heading(_student ? 'Your work' : 'Student work'),
        Text(
          _statusText(_submission, pastDue),
          key: const ValueKey('work-status'),
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: _statusText(_submission, pastDue).contains('Late')
                ? kLateColor
                : AppColors.textPrimary,
          ),
        ),
        if (grade != null) ...[
          const SizedBox(height: 4),
          Text(
            'Grade: $grade / ${item.pointsPossible ?? 100}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if ((_submission?['feedback']?.toString() ?? '').isNotEmpty)
            Text('Feedback: ${_submission!['feedback']}'),
        ],
        const SizedBox(height: 10),
        if (_student || _response.text.isNotEmpty)
          TextField(
            controller: _response,
            readOnly: !editable,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Response',
              border: OutlineInputBorder(),
            ),
          ),
        for (final file in (_submission?['files'] as List?) ?? const [])
          if (file is Map)
            TextButton.icon(
              onPressed: () =>
                  openWorkUrl(context, '${file['downloadUrl'] ?? file['url']}'),
              icon: const Icon(Icons.attach_file, size: 18),
              label: Text(
                '${file['filename'] ?? 'Attachment'}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
        if (editable) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      final picked = await FilePicker.platform.pickFiles(
                        allowMultiple: true,
                        withData: true,
                        type: FileType.custom,
                        allowedExtensions: submissionAttachmentExtensions,
                      );
                      if (!mounted || picked == null) return;
                      for (final file in picked.files) {
                        final error = AttachmentService.validate(
                          file,
                          extensions: submissionAttachmentExtensions,
                        );
                        if (error != null) {
                          ScaffoldMessenger.of(
                            this.context,
                          ).showSnackBar(SnackBar(content: Text(error)));
                          return;
                        }
                      }
                      setState(() => _files = picked.files);
                    },
              icon: const Icon(Icons.attach_file),
              label: Text(
                _files.isEmpty
                    ? 'Attach files'
                    : '${_files.length} file(s) selected',
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : () => _save(false),
                  child: const Text('Save draft'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  key: const ValueKey('work-submit'),
                  onPressed: _busy ? null : () => _save(true),
                  child: Text(
                    pastDue ? 'Turn in (Late)' : 'Turn in',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Colors.red)),
        ],
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: AppColors.textPrimary,
      ),
    ),
  );
}

class _InfoCard extends StatelessWidget {
  final List<(IconData, String, String)> rows;
  const _InfoCard({required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          for (final (icon, label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 18, color: AppColors.primaryMid),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 72,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      value,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
