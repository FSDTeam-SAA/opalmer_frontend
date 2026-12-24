import 'package:opalmer_education/core/services/api_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/teacher_class_model.dart';
import '../../core/providers/teacher_provider.dart';
import '../../core/widgets/assignment_details_screen.dart';
import '../../core/widgets/grade_style.dart';
import '../Quiz_Screen/student_detail.dart';
import 'grade_entry_sheet.dart';
import 'teacher_workspace.dart' show TeacherContextFrame;
import 'package:opalmer_education/core/utils/date_format.dart';

/// Colored gradebook like the client's picture: one row per student, one
/// column per assignment or assessment, scores colored by band, and an
/// average column that combines assignments and assessments.
/// Updates in real time (notification_provider invalidates it).
///
/// This is the one place teachers add grades: tap any assignment cell to
/// grade that student (handed in online or not), tap a quiz cell to review
/// the attempt, and publish an assignment's draft grades from its column.
class GradebookGrid extends ConsumerWidget {
  final TeacherClassModel classData;
  const GradebookGrid({super.key, required this.classData});

  static const double _rowHeight = 48;
  static const double _nameWidth = 150;
  static const double _avgWidth = 72;
  static const double _cellWidth = 76;
  // Title, kind/date and an optional "Publish N" line.
  static const double _headerHeight = 66;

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
          'Tap any cell to grade it, including work handed in on paper.',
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
                        for (final column in columns)
                          _columnHeader(context, ref, column, students),
                      ],
                    ),
                    for (final student in students)
                      SizedBox(
                        height: _rowHeight,
                        child: Row(
                          children: [
                            for (final column in columns)
                              _cell(context, ref, student, column),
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
        const SizedBox(height: 6),
        const Row(
          children: [
            _DraftMark(),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                'Draft grade: counted here, not visible to students or parents until published.',
                style: TextStyle(fontSize: 11, color: Color(0xFF777777)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Map<String, dynamic>? _cellOf(
    Map<String, dynamic> student,
    Map<String, dynamic> column,
  ) {
    final cells = student['cells'];
    final cell = cells is Map ? cells[column['itemId']] : null;
    return cell is Map ? Map<String, dynamic>.from(cell) : null;
  }

  /// Graded but not published, for one assignment column.
  int _draftCount(
    List<Map<String, dynamic>> students,
    Map<String, dynamic> column,
  ) => students.where((student) {
    final cell = _cellOf(student, column);
    return cell?['status'] == 'graded' && cell?['released'] != true;
  }).length;

  Future<void> _publishColumn(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> column,
    int count,
  ) async {
    final title = column['title']?.toString() ?? 'this assignment';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Publish grades?'),
        content: Text(
          '$count draft ${count == 1 ? 'grade' : 'grades'} for "$title" will '
          'become visible to the students and their parents.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Publish'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(apiClientProvider)
          .post('/homework/${column['itemId']}/release');
      ref.invalidate(classGradebookProvider(classData.id));
      messenger.showSnackBar(
        SnackBar(content: Text('Grades for "$title" published.')),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ApiClient.errorMessage(
              error,
              fallback: 'Could not publish grades. Retry.',
            ),
          ),
        ),
      );
    }
  }

  void _openSubmission(BuildContext context, Map<String, dynamic> column) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherContextFrame(
          classData: classData,
          child: AssignmentDetailsScreen(
            homeworkId: column['itemId'].toString(),
          ),
        ),
      ),
    );
  }

  Future<void> _onCellTap(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> student,
    Map<String, dynamic> column,
    Map<String, dynamic>? cell,
  ) async {
    final resultId = cell?['resultId']?.toString();
    if (column['kind'] == 'assessment') {
      if (resultId == null || resultId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('This student has not taken this assessment yet.'),
          ),
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => StudentDetailScreen(resultId: resultId),
        ),
      );
      ref.invalidate(classGradebookProvider(classData.id));
      return;
    }
    final points = column['pointsPossible'];
    final saved = await showGradeEntrySheet(
      context,
      homeworkId: column['itemId'].toString(),
      assignmentTitle: column['title']?.toString() ?? 'Assignment',
      studentId: student['_id'].toString(),
      studentName: student['username']?.toString() ?? 'Student',
      pointsPossible: points is num && points > 0 ? points : 100,
      onOpenSubmission: () => _openSubmission(context, column),
      api: ref.read(apiClientProvider),
    );
    if (saved) ref.invalidate(classGradebookProvider(classData.id));
  }

  Widget _headerCell(String text, {required double width}) => SizedBox(
    width: width,
    height: _headerHeight,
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

  Widget _columnHeader(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> column,
    List<Map<String, dynamic>> students,
  ) {
    final isAssessment = column['kind'] == 'assessment';
    final date = DateTime.tryParse(column['date']?.toString() ?? '')?.toLocal();
    final drafts = isAssessment ? 0 : _draftCount(students, column);
    return SizedBox(
      width: _cellWidth,
      height: _headerHeight,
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
                isAssessment ? 'Assess.' : 'Assign.',
                if (date != null) formatMonthDay(date),
              ].join(' · '),
              style: const TextStyle(fontSize: 10, color: Color(0xFF888888)),
            ),
            if (drafts > 0)
              InkWell(
                onTap: () => _publishColumn(context, ref, column, drafts),
                child: Text(
                  'Publish $drafts',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF871DAD),
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> student,
    Map<String, dynamic> column,
  ) {
    final cell = _cellOf(student, column);
    final status = cell?['status']?.toString();
    final percentage = cell == null
        ? null
        : GradeStyle.readPercentage(cell['percentage']);

    Widget content;
    switch (status) {
      case 'graded':
        final pill = GradePill(
          percentage: percentage,
          fontSize: 12,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        );
        content = cell?['released'] == true
            ? pill
            : Tooltip(
                message: 'Draft grade, not published yet',
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Opacity(opacity: 0.6, child: pill),
                    const Positioned(right: -4, top: -4, child: _DraftMark()),
                  ],
                ),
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
      case 'not_assigned':
        content = const Tooltip(
          message: 'Not assigned to this student',
          child: Text(
            'n/a',
            style: TextStyle(fontSize: 11, color: Color(0xFFBBBBBB)),
          ),
        );
      default:
        content = const Text('', style: TextStyle(fontSize: 11));
    }

    final canOpen = status != 'not_assigned';
    return SizedBox(
      width: _cellWidth,
      height: _rowHeight,
      child: InkWell(
        onTap: canOpen
            ? () => _onCellTap(context, ref, student, column, cell)
            : null,
        child: Center(child: content),
      ),
    );
  }
}

/// Small "not published yet" marker used on draft grades and in the legend.
class _DraftMark extends StatelessWidget {
  const _DraftMark();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(2),
    decoration: const BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
    ),
    child: const Icon(Icons.visibility_off, size: 11, color: Color(0xFF8D6E00)),
  );
}
