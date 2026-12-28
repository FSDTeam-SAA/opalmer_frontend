import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/student_models.dart';
import '../../../core/providers/teacher_provider.dart';
import '../../../core/services/api_client.dart';
import '../../../core/utils/date_format.dart';
import '../../navigation/teacher_workspace.dart';
import '../add_homework_screen.dart';
import '../create_lesson_screen.dart';
import '../lesson_overview_screen.dart';
import 'class_content_shared.dart';

/// Daily Lessons of one class: newest lesson day first, grouped by date,
/// with Archive / Restore. Archiving only hides the lesson from the active
/// list; its assignments, homework, assessments and files are kept.
class TeacherLessonList extends ConsumerStatefulWidget {
  final String classId;

  /// Hidden inside the class hub, which has its own (+) button.
  final bool showAddButton;
  const TeacherLessonList({
    super.key,
    required this.classId,
    this.showAddButton = true,
  });
  @override
  ConsumerState<TeacherLessonList> createState() => _TeacherLessonListState();
}

class _TeacherLessonListState extends ConsumerState<TeacherLessonList> {
  bool _archived = false;
  final _busy = <String>{};
  Future<void> _edit([Map<String, dynamic>? lesson]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherContextFrame.carry(
          context,
          CreateLessonScreen(classId: widget.classId, lesson: lesson),
        ),
      ),
    );
    if (mounted) ref.invalidate(classLessonsProvider(widget.classId));
  }

  Future<void> _addWork(Map<String, dynamic> lesson, String kind) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherContextFrame.carry(
          context,
          AddHomeworkScreen(
            classId: widget.classId,
            kind: kind,
            lessonId: idOf(lesson),
          ),
        ),
      ),
    );
    if (mounted) ref.invalidate(classHomeworkProvider(widget.classId));
  }

  Future<void> _change(
    Map<String, dynamic> lesson, {
    bool delete = false,
  }) async {
    final id = lesson['_id'].toString();
    if (_busy.contains(id)) return;
    if (delete) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Delete lesson?'),
          content: Text(
            'Delete "${lesson['title']}"? This cannot be undone. '
            'Its assignments and homework are kept. To hide the lesson '
            'without deleting it, use Archive instead.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() => _busy.add(id));
    final archiving = lesson['isArchived'] != true;
    try {
      final api = ref.read(apiClientProvider);
      if (delete) {
        await api.delete('/lessons/delete/$id');
      } else {
        await api.put(
          '/lessons/update-status/$id',
          data: {'archived': archiving},
        );
      }
      ref.invalidate(classLessonsProvider(widget.classId));
      if (!delete && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              archiving
                  ? 'Lesson archived. Its assignments, homework, assessments and resources are kept. Find it under Archived.'
                  : 'Lesson restored.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ApiClient.errorMessage(
                error,
                fallback: delete
                    ? 'Unable to delete the lesson. Please try again.'
                    : 'Unable to update the lesson. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final lessons = ref.watch(classLessonsProvider(widget.classId));
    final work = ref.watch(classHomeworkProvider(widget.classId)).valueOrNull;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
      children: [
        if (widget.showAddButton) ...[
          FilledButton.icon(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add),
            label: const Text('Add lesson'),
          ),
          const SizedBox(height: 16),
        ],
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
              value: false,
              label: Text('Active'),
              icon: Icon(Icons.menu_book_outlined),
            ),
            ButtonSegment(
              value: true,
              label: Text('Archived'),
              icon: Icon(Icons.inventory_2_outlined),
            ),
          ],
          selected: {_archived},
          onSelectionChanged: (value) =>
              setState(() => _archived = value.first),
        ),
        const SizedBox(height: 8),
        Text(
          _archived
              ? 'Archived lessons, newest first. Their assignments, homework, assessments and resources are kept. Tap Restore to bring a lesson back.'
              : 'Lessons by date, newest first. Archive a lesson to hide it without deleting anything.',
          style: const TextStyle(fontSize: 12.5, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        lessons.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => TextButton(
            onPressed: () =>
                ref.invalidate(classLessonsProvider(widget.classId)),
            child: const Text('Unable to load lessons. Retry'),
          ),
          data: (items) {
            final visible = sortNewestFirst(
              items.where(
                (item) =>
                    item is Map && (item['isArchived'] == true) == _archived,
              ),
              lessonDay,
            );
            if (visible.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _archived ? 'No archived lessons.' : 'No active lessons.',
                ),
              );
            }
            final children = <Widget>[];
            DateTime? previous;
            for (final lesson in visible) {
              final day = lessonDay(lesson);
              if (children.isEmpty || !sameDay(day, previous)) {
                children.add(DateHeader(day));
              }
              previous = day;
              children.add(_card(lesson, work));
            }
            return Column(children: children);
          },
        ),
      ],
    );
  }

  Widget _card(Map<String, dynamic> lesson, List<dynamic>? work) {
    final busy = _busy.contains(lesson['_id'].toString());
    final archived = lesson['isArchived'] == true;
    final linked = (work ?? const [])
        .whereType<Map>()
        .where((row) => idOf(row['lessonId']) == idOf(lesson))
        .toList();
    final linkedHomework = linked
        .where((row) => workKind(row) == HomeworkModel.kindHomework)
        .length;
    final linkedAssignments = linked.length - linkedHomework;
    final standard = lesson['standard']?.toString().trim() ?? '';
    final objective = lesson['objective']?.toString().trim() ?? '';
    final summary = lessonSummaryText(lesson).trim();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    lesson['title']?.toString() ?? 'Lesson',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  formatDate(lessonDay(lesson), fallback: 'No date'),
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
            if (standard.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Standard: $standard',
                style: const TextStyle(fontSize: 12.5),
              ),
            ],
            if (objective.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(objective),
            ],
            if (summary.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(summary, maxLines: 3, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 8),
            Text(
              linked.isEmpty
                  ? 'No linked assignments or homework yet'
                  : 'Linked: $linkedAssignments assignment(s), $linkedHomework homework${archived ? ' (kept while archived)' : ''}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const Divider(),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TeacherContextFrame.carry(
                        context,
                        LessonOverviewScreen(lesson: lesson),
                      ),
                    ),
                  ),
                  child: const Text('View'),
                ),
                TextButton(
                  onPressed: busy ? null : () => _edit(lesson),
                  child: const Text('Edit'),
                ),
                if (!archived)
                  TextButton.icon(
                    onPressed: busy
                        ? null
                        : () => _addWork(lesson, HomeworkModel.kindAssignment),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Assignment'),
                  ),
                OutlinedButton.icon(
                  key: ValueKey('lesson-archive-${lesson['_id']}'),
                  onPressed: busy ? null : () => _change(lesson),
                  icon: Icon(
                    archived
                        ? Icons.unarchive_outlined
                        : Icons.archive_outlined,
                    size: 18,
                  ),
                  label: Text(archived ? 'Restore' : 'Archive'),
                ),
                TextButton(
                  onPressed: busy ? null : () => _change(lesson, delete: true),
                  child: const Text(
                    'Delete',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
