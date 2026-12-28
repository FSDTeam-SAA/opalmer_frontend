import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/student_models.dart';
import '../../../core/providers/teacher_provider.dart';
import '../../../core/services/api_client.dart';
import '../../../core/widgets/assignment_details_screen.dart';
import '../../navigation/teacher_workspace.dart';
import '../add_homework_screen.dart';
import 'class_content_shared.dart';
import 'package:opalmer_education/core/utils/date_format.dart';

/// Filters for the teacher's Assignments / Homework history. They mirror the
/// backend list filters (kind, lessonId, from/to, q).
class WorkFilter {
  /// `null` = both kinds.
  final String? kind;
  final String? lessonId;
  final DateTimeRange? range;
  final String query;
  const WorkFilter({this.kind, this.lessonId, this.range, this.query = ''});

  bool matches(Map row) {
    if (kind != null && workKind(row) != kind) return false;
    if (lessonId != null && idOf(row['lessonId']) != lessonId) return false;
    final range = this.range;
    if (range != null) {
      final date = workDate(row);
      if (date == null) return false;
      final start = DateTime(
        range.start.year,
        range.start.month,
        range.start.day,
      );
      final end = DateTime(
        range.end.year,
        range.end.month,
        range.end.day,
      ).add(const Duration(days: 1));
      if (date.isBefore(start) || !date.isBefore(end)) return false;
    }
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty) {
      final text = '${row['title'] ?? ''}\n${row['description'] ?? ''}'
          .toLowerCase();
      if (!text.contains(q)) return false;
    }
    return true;
  }
}

/// Assignments or Homework of one class, newest first and grouped by date,
/// with filters for date range, lesson, search text and kind.
class TeacherAssignmentList extends ConsumerStatefulWidget {
  final String classId;

  /// `assignment` or `homework`: what this list shows first and what (+) creates.
  final String kind;

  /// Hidden inside the class hub, which has its own (+) button.
  final bool showAddButton;
  const TeacherAssignmentList({
    super.key,
    required this.classId,
    this.kind = HomeworkModel.kindAssignment,
    this.showAddButton = true,
  });
  @override
  ConsumerState<TeacherAssignmentList> createState() =>
      _TeacherAssignmentListState();
}

class _TeacherAssignmentListState extends ConsumerState<TeacherAssignmentList> {
  bool _archived = false;
  final Set<String> _busy = {};
  late String? _kind = widget.kind;
  String? _lessonId;
  DateTimeRange? _range;
  final _search = TextEditingController();

  bool get _isHomework => widget.kind == HomeworkModel.kindHomework;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _filtered =>
      _lessonId != null ||
      _range != null ||
      _search.text.trim().isNotEmpty ||
      _kind != widget.kind;

  void _clearFilters() => setState(() {
    _lessonId = null;
    _range = null;
    _search.clear();
    _kind = widget.kind;
  });

  Future<void> _edit([
    Map<String, dynamic>? homework,
    Map<String, dynamic>? copyFrom,
  ]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherContextFrame.carry(
          context,
          AddHomeworkScreen(
            classId: widget.classId,
            homework: homework,
            copyFrom: copyFrom,
            kind: widget.kind,
          ),
        ),
      ),
    );
    if (mounted) ref.invalidate(classHomeworkProvider(widget.classId));
  }

  Future<void> _change(
    Map<String, dynamic> homework, {
    bool delete = false,
  }) async {
    final id = homework['_id'].toString();
    if (_busy.contains(id)) return;
    final label = workKindLabel(workKind(homework)).toLowerCase();
    if (delete) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text('Delete $label?'),
          content: Text(
            'Delete "${homework['title']}"? This cannot be undone.',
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
    try {
      final api = ref.read(apiClientProvider);
      if (delete) {
        await api.delete('/homework/delete/$id');
      } else {
        await api.patch(
          '/homework/archive/$id',
          data: {'archived': !_archived},
        );
      }
      ref.invalidate(classHomeworkProvider(widget.classId));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ApiClient.errorMessage(
                error,
                fallback: 'Unable to update the $label. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now.add(const Duration(days: 730)),
      initialDateRange: _range,
    );
    if (mounted && picked != null) setState(() => _range = picked);
  }

  Widget _filters(List<Map<String, dynamic>> lessons) {
    final lessonIds = lessons.map(idOf).toSet();
    if (_lessonId != null && !lessonIds.contains(_lessonId)) {
      lessons = [
        {'_id': _lessonId, 'title': 'Selected lesson'},
        ...lessons,
      ];
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const ValueKey('work-filter-search'),
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: const Icon(Icons.search),
            hintText: _isHomework ? 'Search homework' : 'Search assignments',
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(_search.clear),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final option in const [
              (null, 'All'),
              (HomeworkModel.kindAssignment, 'Assignments'),
              (HomeworkModel.kindHomework, 'Homework'),
            ])
              ChoiceChip(
                key: ValueKey('work-filter-kind-${option.$1 ?? 'all'}'),
                label: Text(option.$2),
                selected: _kind == option.$1,
                onSelected: (_) => setState(() => _kind = option.$1),
              ),
            ActionChip(
              key: const ValueKey('work-filter-dates'),
              avatar: const Icon(Icons.date_range, size: 18),
              label: Text(
                _range == null
                    ? 'Any date'
                    : '${formatDate(_range!.start)} - ${formatDate(_range!.end)}',
              ),
              onPressed: _pickRange,
            ),
            if (_range != null)
              IconButton(
                tooltip: 'Clear dates',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => setState(() => _range = null),
              ),
          ],
        ),
        if (lessons.isNotEmpty)
          DropdownButton<String?>(
            key: const ValueKey('work-filter-lesson'),
            isExpanded: true,
            value: _lessonId,
            hint: const Text('All lessons'),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('All lessons'),
              ),
              ...lessons.map(
                (lesson) => DropdownMenuItem<String?>(
                  value: idOf(lesson),
                  child: Text(
                    '${formatDate(lessonDay(lesson), fallback: '')}${lessonDay(lesson) == null ? '' : ' · '}${lesson['title'] ?? 'Lesson'}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
            onChanged: (value) => setState(() => _lessonId = value),
          ),
        if (_filtered)
          TextButton.icon(
            onPressed: _clearFilters,
            icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
            label: const Text('Clear filters'),
          ),
      ],
    );
  }

  String _lessonTitle(Map hw, Map<String, Map<String, dynamic>> lessons) {
    final lesson = hw['lessonId'];
    if (lesson is Map && lesson['title'] != null) {
      return lesson['title'].toString();
    }
    final id = idOf(lesson);
    if (id.isEmpty) return '';
    return lessons[id]?['title']?.toString() ?? 'Linked lesson';
  }

  @override
  Widget build(BuildContext context) {
    final homework = ref.watch(classHomeworkProvider(widget.classId));
    final lessonRows =
        ref.watch(classLessonsProvider(widget.classId)).valueOrNull ?? const [];
    final lessons = sortNewestFirst(lessonRows, lessonDay);
    final lessonsById = {for (final lesson in lessons) idOf(lesson): lesson};
    final filter = WorkFilter(
      kind: _kind,
      lessonId: _lessonId,
      range: _range,
      query: _search.text,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
      children: [
        if (widget.showAddButton) ...[
          FilledButton.icon(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add),
            label: Text(_isHomework ? 'Add homework' : 'Add assignment'),
          ),
          const SizedBox(height: 16),
        ],
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Active')),
            ButtonSegment(value: true, label: Text('Archived')),
          ],
          selected: {_archived},
          onSelectionChanged: (value) =>
              setState(() => _archived = value.first),
        ),
        const SizedBox(height: 12),
        _filters(lessons),
        const SizedBox(height: 8),
        homework.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => TextButton(
            onPressed: () =>
                ref.invalidate(classHomeworkProvider(widget.classId)),
            child: Text(
              _isHomework
                  ? 'Unable to load homework. Retry'
                  : 'Unable to load assignments. Retry',
            ),
          ),
          data: (items) {
            final visible = sortNewestFirst(
              items.where(
                (item) =>
                    item is Map &&
                    (item['archived'] == true) == _archived &&
                    filter.matches(item),
              ),
              workDate,
            );
            if (visible.isEmpty) {
              final noun = _kind == null
                  ? 'assignments or homework'
                  : _kind == HomeworkModel.kindHomework
                  ? 'homework'
                  : 'assignments';
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _filtered
                      ? 'No $noun match these filters.'
                      : _archived
                      ? 'No archived $noun.'
                      : 'No active $noun.',
                ),
              );
            }
            final children = <Widget>[];
            DateTime? previous;
            for (final hw in visible) {
              final day = workDate(hw);
              if (children.isEmpty || !sameDay(day, previous)) {
                children.add(DateHeader(day));
              }
              previous = day;
              children.add(_card(hw, lessonsById));
            }
            return Column(children: children);
          },
        ),
      ],
    );
  }

  Widget _card(
    Map<String, dynamic> hw,
    Map<String, Map<String, dynamic>> lessonsById,
  ) {
    final busy = _busy.contains(hw['_id'].toString());
    final due = DateTime.tryParse(hw['dueDate']?.toString() ?? '')?.toLocal();
    final kind = workKind(hw);
    final lessonTitle = _lessonTitle(hw, lessonsById);
    final files = (hw['file'] as List? ?? const []).length;
    final links = HomeworkLink.listFrom(hw['links']);
    final standards = hw['standards'] is List
        ? (hw['standards'] as List).length
        : 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(hw['title']?.toString() ?? workKindLabel(kind)),
              subtitle: Text(
                hw['description']?.toString() ?? '',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: ContentBadge(
                workKindLabel(kind),
                color: workKindColor(kind),
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TeacherContextFrame.carry(
                    context,
                    AssignmentDetailsScreen(homeworkId: hw['_id'].toString()),
                  ),
                ),
              ),
            ),
            Text(
              'Assigned ${formatDate(workDate(hw))}${due == null ? '' : ' · Due ${formatDate(due)}'} · ${hw['status'] == 'draft' ? 'Draft' : 'Published'} · ${hw['pointsPossible'] ?? 100} points${standards > 0 ? ' · $standards standard(s)' : ''}${files > 0 ? ' · $files file(s)' : ''}',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            if (lessonTitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.today_outlined,
                      size: 14,
                      color: Colors.black54,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Lesson: $lessonTitle',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (links.isNotEmpty) ...[
              const SizedBox(height: 6),
              ContentLinkChips(links: links),
            ],
            const Divider(),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: busy ? null : () => _edit(hw),
                  child: const Text('Edit'),
                ),
                // Client: add the same standards daily.
                TextButton(
                  onPressed: busy ? null : () => _edit(null, hw),
                  child: const Text('Duplicate for today'),
                ),
                TextButton(
                  onPressed: busy ? null : () => _change(hw),
                  child: Text(_archived ? 'Restore' : 'Archive'),
                ),
                TextButton(
                  onPressed: busy ? null : () => _change(hw, delete: true),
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
