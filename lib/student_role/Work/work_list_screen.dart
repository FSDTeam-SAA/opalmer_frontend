import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/utils/date_format.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:opalmer_education/parent_role/widgets/parent_child_selector.dart';
import 'work_item.dart';
import 'work_item_detail_screen.dart';
import 'work_repository.dart';
import 'work_widgets.dart';

/// Title for a list of [kind] (null = both).
String workListTitle(WorkKind? kind) => kind?.label ?? 'Assignments & Homework';

/// Full Assignments or Homework list for students and parents: Current,
/// Upcoming and Previous, organized by date (newest first), with search and
/// filters for date, subject, lesson topic and type.
class WorkListScreen extends ConsumerWidget {
  final WorkKind? kind;
  final String? classId;
  final WorkGroup? initialGroup;
  const WorkListScreen({super.key, this.kind, this.classId, this.initialGroup});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isParent = ref.watch(workIsParentProvider);
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Text(workListTitle(kind), overflow: TextOverflow.ellipsis),
        actions: const [AppHomeButton()],
      ),
      body: ResponsiveBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isParent)
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: ParentChildSelector(),
              ),
            Expanded(
              child: WorkListView(
                kind: kind,
                classId: classId,
                initialGroup: initialGroup,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The list itself, also embedded in the student Assignments tab.
class WorkListView extends ConsumerStatefulWidget {
  final WorkKind? kind;
  final String? classId;
  final WorkGroup? initialGroup;

  /// Lets the type filter switch between Assignments and Homework.
  final bool allowTypeChange;
  const WorkListView({
    super.key,
    this.kind,
    this.classId,
    this.initialGroup,
    this.allowTypeChange = true,
  });

  @override
  ConsumerState<WorkListView> createState() => _WorkListViewState();
}

class _WorkListViewState extends ConsumerState<WorkListView> {
  late WorkFilter _filter;
  WorkGroup? _group;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _filter = WorkFilter(kind: widget.kind, classId: widget.classId);
    _group = widget.initialGroup;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _filter.from != null && _filter.to != null
          ? DateTimeRange(start: _filter.from!, end: _filter.to!)
          : null,
    );
    if (range != null && mounted) {
      setState(
        () => _filter = _filter.copyWith(from: range.start, to: range.end),
      );
    }
  }

  void _clear() {
    _search.clear();
    setState(
      () => _filter = WorkFilter(kind: _filter.kind, classId: widget.classId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final studentId = ref.watch(workStudentIdProvider);
    final isParent = ref.watch(workIsParentProvider);
    if (studentId.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            isParent
                ? 'Select a student to see their work.'
                : 'Sign in to see your work.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final async = ref.watch(workDataProvider(studentId));
    final data = async.valueOrNull;
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(workDataProvider(studentId));
        try {
          await ref.read(workDataProvider(studentId).future);
        } catch (_) {}
      },
      child: ListView(
        key: const ValueKey('work-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          _filters(data),
          const SizedBox(height: 12),
          if (data == null && async.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 60),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (data == null && async.hasError)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(
                children: [
                  Text(
                    ApiClient.errorMessage(
                      async.error!,
                      fallback:
                          'Could not load ${workListTitle(_filter.kind).toLowerCase()}.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(workDataProvider(studentId)),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            )
          else
            ..._results(data ?? const WorkData(), studentId, isParent),
        ],
      ),
    );
  }

  Widget _filters(WorkData? data) {
    final classes = data?.classes ?? const <WorkClass>[];
    final lessons = <String, String>{};
    for (final item in data?.items ?? const <WorkItem>[]) {
      if (item.lessonId != null &&
          (_filter.classId == null || item.classId == _filter.classId)) {
        lessons[item.lessonId!] = item.lessonTitle ?? 'Lesson';
      }
    }
    final dateLabel = _filter.from == null
        ? 'Any date'
        : '${formatDate(_filter.from)} – ${formatDate(_filter.to)}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('work-search'),
          controller: _search,
          onChanged: (text) =>
              setState(() => _filter = _filter.copyWith(query: text)),
          decoration: InputDecoration(
            hintText: 'Search title, instructions or lesson',
            prefixIcon: const Icon(Icons.search_rounded),
            isDense: true,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
          ),
        ),
        if (widget.allowTypeChange) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final (key, label, kind) in [
                ('all', 'All types', null),
                ('assignment', 'Assignments', WorkKind.assignment),
                ('homework', 'Homework', WorkKind.homework),
              ])
                ChoiceChip(
                  key: ValueKey('work-type-$key'),
                  label: Text(label),
                  selected: _filter.kind == kind,
                  onSelected: (_) =>
                      setState(() => _filter = _filter.copyWith(kind: kind)),
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String?>(
                key: const ValueKey('work-subject'),
                isExpanded: true,
                initialValue: classes.any((c) => c.id == _filter.classId)
                    ? _filter.classId
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Subject',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All subjects'),
                  ),
                  for (final cls in classes)
                    DropdownMenuItem<String?>(
                      value: cls.id,
                      child: Text(cls.subject, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => setState(
                  () => _filter = _filter.copyWith(
                    classId: value,
                    lessonId: null,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String?>(
                key: ValueKey('work-lesson-${_filter.classId}'),
                isExpanded: true,
                initialValue: lessons.containsKey(_filter.lessonId)
                    ? _filter.lessonId
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Lesson topic',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('All lessons'),
                  ),
                  for (final entry in lessons.entries)
                    DropdownMenuItem<String?>(
                      value: entry.key,
                      child: Text(entry.value, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _filter = _filter.copyWith(lessonId: value)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const ValueKey('work-dates'),
                onPressed: _pickDates,
                icon: const Icon(Icons.date_range_outlined, size: 18),
                label: Text(dateLabel, overflow: TextOverflow.ellipsis),
              ),
            ),
            if (_filter.hasExtraFilters) ...[
              const SizedBox(width: 8),
              TextButton(
                key: const ValueKey('work-clear'),
                onPressed: _clear,
                child: const Text('Clear'),
              ),
            ],
          ],
        ),
      ],
    );
  }

  List<Widget> _results(WorkData data, String studentId, bool isParent) {
    final now = DateTime.now();
    final matches = _filter.apply(data.items);
    final groups = groupWork(matches, now);
    final title = workListTitle(_filter.kind);
    final shown = _group == null ? WorkGroup.values : [_group!];
    final widgets = <Widget>[
      // Wraps on phones so every group stays visible.
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          ChoiceChip(
            key: const ValueKey('work-group-all'),
            label: Text('All (${matches.length})'),
            selected: _group == null,
            onSelected: (_) => setState(() => _group = null),
          ),
          for (final group in WorkGroup.values)
            ChoiceChip(
              key: ValueKey('work-group-${group.name}'),
              label: Text('${group.label} (${groups[group]!.length})'),
              selected: _group == group,
              onSelected: (_) => setState(() => _group = group),
            ),
        ],
      ),
      const SizedBox(height: 8),
    ];
    if (shown.every((g) => groups[g]!.isEmpty)) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            children: [
              Icon(
                _filter.kind?.icon ?? Icons.assignment_outlined,
                size: 44,
                color: Colors.grey.shade300,
              ),
              const SizedBox(height: 12),
              Text(
                data.items.isEmpty
                    ? 'No ${title.toLowerCase()} yet.'
                    : 'No ${title.toLowerCase()} match these filters.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
      return widgets;
    }
    for (final group in shown) {
      final items = newestFirst(groups[group]!);
      if (items.isEmpty) continue;
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(
            '${group.label} (${items.length})',
            key: ValueKey('work-section-${group.name}'),
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      );
      String? lastDay;
      for (final item in items) {
        final day = item.date == null ? 'No date' : formatDate(item.date);
        if (day != lastDay) {
          lastDay = day;
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 6),
              child: Text(
                day,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .4,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
          );
        }
        widgets.add(
          WorkItemTile(
            item: item,
            now: now,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => WorkItemDetailScreen(
                  homeworkId: item.id,
                  initial: item,
                  childId: isParent ? studentId : null,
                ),
              ),
            ),
          ),
        );
      }
    }
    return widgets;
  }
}
