import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/models/teacher_class_model.dart';
import '../../core/providers/teacher_provider.dart';
import '../../core/widgets/assignment_details_screen.dart';
import '../../core/widgets/grade_style.dart';
import 'teacher_workspace.dart' show TeacherContextFrame;

/// Colored gradebook like the client's picture: one row per student, one
/// column per assignment or assessment, scores colored by band, and an
/// average column that combines assignments and assessments.
/// Updates in real time (notification_provider invalidates it).
class GradebookGrid extends ConsumerWidget {
  final TeacherClassModel classData;
  const GradebookGrid({super.key, required this.classData});

  static const double _rowHeight = 48;
  static const double _nameWidth = 150;
  static const double _avgWidth = 72;
  static const double _cellWidth = 76;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gradebook = ref.watch(classGradebookProvider(classData.id));
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE6E0EC)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: gradebook.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => Center(
            child: TextButton.icon(
              onPressed: () =>
                  ref.invalidate(classGradebookProvider(classData.id)),
              icon: const Icon(Icons.refresh),
              label: const Text('Could not load the gradebook. Retry'),
            ),
          ),
          data: (data) => _grid(context, ref, data),
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _list(dynamic value) => value is List
      ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : const [];

  Widget _grid(BuildContext context, WidgetRef ref, Map<String, dynamic> data) {
    final columns = _list(data['columns']);
    final students = _list(data['students']);
    final classAverage = GradeStyle.readPercentage(data['classAverage']);

    final header = Row(
      children: [
        const Expanded(
          child: Text(
            'Gradebook',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        const Text('Class avg ', style: TextStyle(color: Color(0xFF666666))),
        GradePill(percentage: classAverage),
      ],
    );

    if (students.isEmpty || columns.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const SizedBox(height: 12),
          Text(
            students.isEmpty
                ? 'No students in this class yet.'
                : 'No assignments or assessments yet. Grades appear here as you add them.',
            style: const TextStyle(color: Color(0xFF777777)),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        const SizedBox(height: 4),
        const Text(
          'Tap an assignment score to review or grade it.',
          style: TextStyle(fontSize: 12, color: Color(0xFF888888)),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Fixed left part: names and averages.
            Column(
              children: [
                _headerCell('Student', width: _nameWidth + _avgWidth),
                for (final student in students)
                  SizedBox(
                    height: _rowHeight,
                    child: Row(
                      children: [
                        SizedBox(
                          width: _nameWidth,
                          child: Text(
                            student['username']?.toString() ?? 'Student',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        SizedBox(
                          width: _avgWidth,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: GradePill(
                              percentage: GradeStyle.readPercentage(
                                student['average'],
                              ),
                              fontSize: 12,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            // Scrollable part: one column per graded item.
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        for (final column in columns) _columnHeader(column),
                      ],
                    ),
                    for (final student in students)
                      SizedBox(
                        height: _rowHeight,
                        child: Row(
                          children: [
                            for (final column in columns)
                              _cell(context, student, column),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const GradeLegend(),
      ],
    );
  }

  Widget _headerCell(String text, {required double width}) => SizedBox(
    width: width,
    height: 52,
    child: Align(
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Color(0xFF666666),
        ),
      ),
    ),
  );

  Widget _columnHeader(Map<String, dynamic> column) {
    final isAssessment = column['kind'] == 'assessment';
    final date = DateTime.tryParse(column['date']?.toString() ?? '')?.toLocal();
    return SizedBox(
      width: _cellWidth,
      height: 52,
      child: Tooltip(
        message: column['title']?.toString() ?? '',
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              column['title']?.toString() ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            Text(
              [
                isAssessment ? 'Quiz' : 'Assign.',
                if (date != null) DateFormat('M/d').format(date),
              ].join(' · '),
              style: const TextStyle(fontSize: 10, color: Color(0xFF888888)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    Map<String, dynamic> student,
    Map<String, dynamic> column,
  ) {
    final cells = student['cells'];
    final cell = cells is Map ? cells[column['itemId']] : null;
    final status = cell is Map ? cell['status']?.toString() : null;
    final percentage = cell is Map
        ? GradeStyle.readPercentage(cell['percentage'])
        : null;

    Widget content;
    switch (status) {
      case 'graded':
        content = GradePill(
          percentage: percentage,
          fontSize: 12,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        );
      case 'missing':
        content = const GradePill(
          percentage: null,
          band: 'missing',
          fontSize: 11,
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        );
      case 'pending':
        content = const Tooltip(
          message: 'Turned in, not graded yet',
          child: Icon(Icons.hourglass_top, size: 18, color: Color(0xFF8E7CC3)),
        );
      case 'upcoming':
        content = const Text('—', style: TextStyle(color: Color(0xFFAAAAAA)));
      default:
        content = const Text('', style: TextStyle(fontSize: 11));
    }

    final canOpen =
        column['kind'] == 'assignment' && status != 'not_assigned';
    return SizedBox(
      width: _cellWidth,
      height: _rowHeight,
      child: InkWell(
        onTap: canOpen
            ? () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TeacherContextFrame(
                    classData: classData,
                    child: AssignmentDetailsScreen(
                      homeworkId: column['itemId'].toString(),
                    ),
                  ),
                ),
              )
            : null,
        child: Center(child: content),
      ),
    );
  }
}
