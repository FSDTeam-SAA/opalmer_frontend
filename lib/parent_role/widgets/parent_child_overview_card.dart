import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:opalmer_education/chat/models/chat_role.dart';
import 'package:opalmer_education/chat/providers/chat_provider.dart';
import 'package:opalmer_education/chat/screens/chat_screen.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/data_avatar.dart';
import 'package:opalmer_education/core/widgets/grade_style.dart';
import 'package:opalmer_education/parent_role/SubjectsScreen/grading_progress_screen.dart';
import 'package:opalmer_education/parent_role/SubjectsScreen/homework_screen.dart';
import 'package:opalmer_education/parent_role/SubjectsScreen/subjects_screen.dart';
import '../providers/parent_children_provider.dart';

/// One card per child on the parent home: grades, behavior, a Message button
/// and an Assignments button, all without leaving the screen (client request).
/// Data comes from GET /parent/child/summary and reloads on realtime events.
class ParentChildOverviewCard extends ConsumerStatefulWidget {
  final String childId;
  final String childName;
  final String? avatarUrl;

  const ParentChildOverviewCard({
    super.key,
    required this.childId,
    required this.childName,
    this.avatarUrl,
  });

  @override
  ConsumerState<ParentChildOverviewCard> createState() =>
      _ParentChildOverviewCardState();
}

class _ParentChildOverviewCardState
    extends ConsumerState<ParentChildOverviewCard> {
  final ApiClient _api = ApiClient();
  Map<String, dynamic>? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final response = await _api.get(
        '/parent/child/summary',
        queryParameters: {'childId': widget.childId},
      );
      final data = response.data is Map ? response.data['data'] : null;
      if (!mounted) return;
      setState(() {
        _data = data is Map ? Map<String, dynamic>.from(data) : null;
        _error = _data == null ? 'Could not load this student.' : null;
      });
    } catch (e) {
      debugPrint('Parent child summary failed: $e');
      if (!mounted) return;
      if (!silent || _data == null) {
        setState(() => _error = 'Could not load this student.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> _list(dynamic value) => value is List
      ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : const [];

  String _date(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    return parsed == null ? '' : DateFormat('MMM d').format(parsed);
  }

  @override
  Widget build(BuildContext context) {
    // Realtime: socket events bump this revision (see notification_provider).
    ref.listen(parentChildrenRevisionProvider, (_, _) => _load(silent: true));

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEDE7F3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            offset: const Offset(0, 4),
            blurRadius: 12,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(),
            const SizedBox(height: 12),
            if (_loading && _data == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primaryMid),
                ),
              )
            else if (_error != null && _data == null)
              Center(
                child: TextButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: Text('$_error Retry'),
                ),
              )
            else ...[
              _sectionTitle('Grades'),
              _grades(),
              const SizedBox(height: 14),
              _sectionTitle('Behavior'),
              _behavior(),
              const SizedBox(height: 16),
              _actions(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _header() {
    final overall = _data?['overall'];
    final percentage = overall is Map
        ? GradeStyle.readPercentage(overall['percentage'])
        : null;
    final child = _data?['child'];
    final gradeLevel = child is Map ? child['gradeLevel']?.toString() : null;
    return Row(
      children: [
        DataAvatar(url: widget.avatarUrl, radius: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.childName,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              if (gradeLevel != null && gradeLevel.isNotEmpty)
                Text(
                  'Grade $gradeLevel',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textTertiary,
                  ),
                ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Text(
              'Average',
              style: TextStyle(fontSize: 11, color: AppColors.textTertiary),
            ),
            const SizedBox(height: 2),
            GradePill(percentage: percentage, emptyLabel: 'No grades'),
          ],
        ),
      ],
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: AppColors.textSecondary,
      ),
    ),
  );

  Widget _grades() {
    final subjects = _list(_data?['subjects']);
    if (subjects.isEmpty) {
      return const Text(
        'No classes yet.',
        style: TextStyle(color: AppColors.textTertiary),
      );
    }
    return Column(
      children: [
        for (final subject in subjects)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => GradingProgressScreen(
                  subjectName: subject['subject']?.toString() ?? 'Subject',
                  childId: widget.childId,
                  classId: subject['classId']?.toString() ?? '',
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject['subject']?.toString() ?? 'Subject',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          _subjectSubtitle(subject),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GradePill(
                    percentage: GradeStyle.readPercentage(subject['average']),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: AppColors.textTertiary,
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 6),
        const GradeLegend(),
      ],
    );
  }

  String _subjectSubtitle(Map<String, dynamic> subject) {
    final parts = <String>[];
    final teacher = subject['teacher'];
    if (teacher is Map && teacher['username'] != null) {
      parts.add(teacher['username'].toString());
    }
    final attendance = subject['attendance'];
    if (attendance is Map && attendance['percentage'] != null) {
      parts.add('Attendance ${attendance['percentage']}%');
    }
    return parts.join(' · ');
  }

  Widget _behavior() {
    final behaviors = _list(_data?['behaviors']);
    final summary = _data?['behaviorSummary'];
    if (behaviors.isEmpty) {
      return const Text(
        'No behavior records yet.',
        style: TextStyle(color: AppColors.textTertiary),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (summary is Map)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              '${summary['positive'] ?? 0} positive · ${summary['negative'] ?? 0} needs attention',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textTertiary,
              ),
            ),
          ),
        for (final behavior in behaviors) _behaviorRow(behavior),
      ],
    );
  }

  Widget _behaviorRow(Map<String, dynamic> behavior) {
    final code = int.tryParse(behavior['code']?.toString() ?? '');
    final label = behavior['codeLabel']?.toString();
    final message = behavior['message']?.toString() ?? '';
    final state = behavior['state']?.toString();
    final meta = [
      behavior['subject']?.toString(),
      _date(behavior['created_at']),
    ].where((part) => part != null && part.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BehaviorCodeBadge(
            code: code,
            label: code == null
                ? (BehaviorStyle.isPositive(state) ? 'Positive' : 'Note')
                : label,
            state: state,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (message.isNotEmpty && message != label)
                  Text(
                    message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                if (meta.isNotEmpty)
                  Text(
                    meta,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textTertiary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actions() {
    final assignments = _data?['assignments'];
    final openCount = assignments is Map
        ? int.tryParse(assignments['openCount']?.toString() ?? '') ?? 0
        : 0;
    final lateCount = assignments is Map
        ? int.tryParse(assignments['lateCount']?.toString() ?? '') ?? 0
        : 0;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryMid,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _openMessage,
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Message'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryMid,
                  side: const BorderSide(color: AppColors.primaryMid),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _openAssignments,
                icon: const Icon(Icons.assignment_outlined, size: 18),
                label: Text(
                  openCount > 0 ? 'Assignments ($openCount)' : 'Assignments',
                ),
              ),
            ),
          ],
        ),
        if (lateCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '$lateCount assignment${lateCount == 1 ? '' : 's'} past due',
              style: const TextStyle(
                fontSize: 12,
                color: GradeStyle.low,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SubjectsScreen(
                  initialChildId: widget.childId,
                  initialChildName: widget.childName,
                ),
              ),
            ),
            child: const Text('More details'),
          ),
        ),
      ],
    );
  }

  /// Teachers of this child's classes, one entry per teacher.
  List<Map<String, String>> _teachers() {
    final seen = <String>{};
    final result = <Map<String, String>>[];
    for (final subject in _list(_data?['subjects'])) {
      final teacher = subject['teacher'];
      if (teacher is! Map) continue;
      final id = teacher['_id']?.toString() ?? '';
      if (id.isEmpty || !seen.add(id)) continue;
      result.add({
        'id': id,
        'name': teacher['username']?.toString() ?? 'Teacher',
        'subject': subject['subject']?.toString() ?? '',
      });
    }
    return result;
  }

  Future<void> _openMessage() async {
    final teachers = _teachers();
    if (teachers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No teacher to message yet.')),
      );
      return;
    }
    final teacher = teachers.length == 1
        ? teachers.first
        : await showModalBottomSheet<Map<String, String>>(
            context: context,
            showDragHandle: true,
            builder: (sheetContext) => SafeArea(
              child: ListView(
                shrinkWrap: true,
                children: [
                  const ListTile(
                    title: Text(
                      'Message a teacher',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  for (final item in teachers)
                    ListTile(
                      leading: const Icon(Icons.person_outline),
                      title: Text(item['name']!),
                      subtitle: Text(item['subject']!),
                      onTap: () => Navigator.pop(sheetContext, item),
                    ),
                ],
              ),
            ),
          );
    if (teacher == null || !mounted) return;
    try {
      final room = await ref
          .read(chatNotifierProvider.notifier)
          .getOrCreateDirectRoom(teacher['id']!);
      if (!mounted) return;
      if (room == null) throw Exception('No room');
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(session: room, role: ChatRole.parent),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to open the chat. Try again.')),
      );
    }
  }

  void _openHomework(String classId, String subjectName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HomeworkScreen(
          childId: widget.childId,
          classId: classId,
          subjectName: subjectName,
        ),
      ),
    );
  }

  Future<void> _openAssignments() async {
    final assignments = _data?['assignments'];
    final open = _list(assignments is Map ? assignments['open'] : null);
    final subjects = _list(_data?['subjects']);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.75,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              ListTile(
                title: Text(
                  '${widget.childName} – Assignments',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  open.isEmpty
                      ? 'Nothing open right now.'
                      : '${open.length} not turned in yet',
                ),
              ),
              for (final item in open)
                ListTile(
                  leading: Icon(
                    item['late'] == true
                        ? Icons.warning_amber_rounded
                        : Icons.assignment_outlined,
                    color: item['late'] == true
                        ? GradeStyle.low
                        : AppColors.primaryMid,
                  ),
                  title: Text(item['title']?.toString() ?? 'Assignment'),
                  subtitle: Text(_assignmentSubtitle(item)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openHomework(
                      item['classId']?.toString() ?? '',
                      item['subject']?.toString() ?? 'Subject',
                    );
                  },
                ),
              if (subjects.isNotEmpty) ...[
                const Divider(),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Text(
                    'All assignments by subject',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                for (final subject in subjects)
                  ListTile(
                    dense: true,
                    title: Text(subject['subject']?.toString() ?? 'Subject'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      _openHomework(
                        subject['classId']?.toString() ?? '',
                        subject['subject']?.toString() ?? 'Subject',
                      );
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _assignmentSubtitle(Map<String, dynamic> item) {
    final parts = <String>[];
    final subject = item['subject']?.toString();
    if (subject != null && subject.isNotEmpty) parts.add(subject);
    final due = _date(item['dueDate']);
    if (due.isNotEmpty) {
      parts.add(item['late'] == true ? 'Past due $due' : 'Due $due');
    }
    final standards = item['standards'];
    if (standards is List && standards.isNotEmpty) {
      parts.add(standards.take(2).join(', '));
    }
    return parts.join(' · ');
  }
}
