import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/utils/date_format.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:opalmer_education/parent_role/widgets/parent_child_selector.dart';
import 'package:opalmer_education/student_role/Work/work_repository.dart';

/// "All Grades": one table of every assignment, homework and assessment with
/// class, lesson, date, score, percent and status. Filter by class, lesson
/// and type. Students see their own; parents the selected child.
class AllGradesScreen extends ConsumerStatefulWidget {
  const AllGradesScreen({super.key});

  @override
  ConsumerState<AllGradesScreen> createState() => _AllGradesScreenState();
}

class _AllGradesScreenState extends ConsumerState<AllGradesScreen> {
  String? _classId;
  String? _lessonId;
  String? _kind;

  static Color _percentColor(int? percent) {
    if (percent == null) return Colors.grey;
    if (percent >= 90) return const Color(0xFF4AA678);
    if (percent >= 80) return const Color(0xFF3F99B4);
    if (percent >= 70) return const Color(0xFFE0A030);
    return const Color(0xFFE25C5C);
  }

  static Color _statusColor(GradeRow row) => switch (row.status) {
    'graded' => const Color(0xFF4AA678),
    'missing' => const Color(0xFFE25C5C),
    'submitted' => row.late ? const Color(0xFFE0A030) : AppColors.primaryMid,
    _ => Colors.grey.shade600,
  };

  @override
  Widget build(BuildContext context) {
    final studentId = ref.watch(workStudentIdProvider);
    final isParent = ref.watch(workIsParentProvider);
    final async = studentId.isEmpty
        ? null
        : ref.watch(allGradesProvider(studentId));
    final data = async?.valueOrNull;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('All Grades'),
        actions: const [AppHomeButton()],
      ),
      body: ResponsiveBody(
        child: RefreshIndicator(
          onRefresh: () async {
            if (studentId.isEmpty) return;
            ref.invalidate(allGradesProvider(studentId));
            try {
              await ref.read(allGradesProvider(studentId).future);
            } catch (_) {}
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              if (isParent) ...[
                const ParentChildSelector(),
                const SizedBox(height: 12),
              ],
              if (async == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Text(
                    isParent
                        ? 'Select a student to see their grades.'
                        : 'Sign in to see your grades.',
                    textAlign: TextAlign.center,
                  ),
                )
              else if (data == null && async.isLoading)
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
                          fallback: 'Could not load grades.',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: () =>
                            ref.invalidate(allGradesProvider(studentId)),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else
                ..._content(data ?? const AllGradesData()),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(AllGradesData data) {
    final lessons = <String, String>{};
    for (final row in data.rows) {
      if (row.lessonId != null &&
          (_classId == null || row.classId == _classId)) {
        lessons[row.lessonId!] =
            row.lessonTitle ?? data.lessons[row.lessonId] ?? 'Lesson';
      }
    }
    final rows = data.rows
        .where(
          (row) =>
              (_classId == null || row.classId == _classId) &&
              (_lessonId == null || row.lessonId == _lessonId) &&
              (_kind == null || row.kind == _kind),
        )
        .toList();
    final graded = rows.where((row) => row.percentage != null).toList();
    final average = graded.isEmpty
        ? null
        : (graded.fold<int>(0, (sum, row) => sum + row.percentage!) /
                  graded.length)
              .round();
    final missing = rows.where((row) => row.status == 'missing').length;

    return [
      Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String?>(
              key: const ValueKey('grades-class'),
              isExpanded: true,
              initialValue: data.classes.any((c) => c.id == _classId)
                  ? _classId
                  : null,
              decoration: const InputDecoration(
                labelText: 'Class',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All classes'),
                ),
                for (final cls in data.classes)
                  DropdownMenuItem<String?>(
                    value: cls.id,
                    child: Text(cls.subject, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) => setState(() {
                _classId = value;
                _lessonId = null;
              }),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonFormField<String?>(
              key: ValueKey('grades-lesson-$_classId'),
              isExpanded: true,
              initialValue: lessons.containsKey(_lessonId) ? _lessonId : null,
              decoration: const InputDecoration(
                labelText: 'Lesson',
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
              onChanged: (value) => setState(() => _lessonId = value),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final (key, label) in [
            (null, 'All'),
            ('assignment', 'Assignments'),
            ('homework', 'Homework'),
            ('assessment', 'Assessments'),
          ])
            ChoiceChip(
              key: ValueKey('grades-type-${key ?? 'all'}'),
              label: Text(label),
              selected: _kind == key,
              onSelected: (_) => setState(() => _kind = key),
            ),
        ],
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Expanded(
              child: _Stat(
                label: 'Average',
                value: average == null ? '—' : '$average%',
                color: _percentColor(average),
                valueKey: const ValueKey('grades-average'),
              ),
            ),
            Expanded(
              child: _Stat(
                label: 'Graded',
                value: '${graded.length}',
                color: AppColors.textPrimary,
              ),
            ),
            Expanded(
              child: _Stat(
                label: 'Missing',
                value: '$missing',
                color: missing > 0
                    ? const Color(0xFFE25C5C)
                    : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (rows.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Text(
            data.rows.isEmpty
                ? 'No graded work yet.'
                : 'No work matches these filters.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
        )
      else
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: SingleChildScrollView(
            key: const ValueKey('grades-table-scroll'),
            scrollDirection: Axis.horizontal,
            child: DataTable(
              key: const ValueKey('grades-table'),
              headingRowHeight: 40,
              dataRowMinHeight: 44,
              dataRowMaxHeight: 60,
              columnSpacing: 18,
              horizontalMargin: 12,
              headingTextStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: AppColors.textPrimary,
              ),
              dataTextStyle: const TextStyle(
                fontSize: 12,
                color: AppColors.textPrimary,
              ),
              columns: const [
                DataColumn(label: Text('Date')),
                DataColumn(label: Text('Type')),
                DataColumn(label: Text('Title')),
                DataColumn(label: Text('Class')),
                DataColumn(label: Text('Lesson')),
                DataColumn(label: Text('Score'), numeric: true),
                DataColumn(label: Text('Percent'), numeric: true),
                DataColumn(label: Text('Status')),
              ],
              rows: [
                for (final row in rows)
                  DataRow(
                    cells: [
                      DataCell(Text(formatDate(row.date))),
                      DataCell(Text(row.kindLabel)),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 180),
                          child: Text(
                            row.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 140),
                          child: Text(
                            row.subject.isEmpty ? '—' : row.subject,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      DataCell(
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 140),
                          child: Text(
                            row.lessonTitle ?? '—',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      DataCell(Text(row.scoreLabel)),
                      DataCell(
                        Text(
                          row.percentage == null ? '—' : '${row.percentage}%',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _percentColor(row.percentage),
                          ),
                        ),
                      ),
                      DataCell(
                        Text(
                          row.statusLabel,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: _statusColor(row),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
    ];
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Key? valueKey;
  const _Stat({
    required this.label,
    required this.value,
    required this.color,
    this.valueKey,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        key: valueKey,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
      const SizedBox(height: 2),
      Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
    ],
  );
}

/// Button that opens [AllGradesScreen]; used on the Grades tabs.
class AllGradesLink extends StatelessWidget {
  final EdgeInsetsGeometry padding;
  const AllGradesLink({super.key, this.padding = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: OutlinedButton.icon(
      key: const ValueKey('open-all-grades'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryMid,
        side: const BorderSide(color: AppColors.primaryMid),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      ),
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const AllGradesScreen())),
      icon: const Icon(Icons.table_chart_outlined, size: 18),
      label: const Text(
        'All Grades: assignments, homework and assessments',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}
