import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers/grading_provider.dart';
import '../../core/responsive/responsive.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_home_button.dart';
import '../Classes_Screen/scan_grade_screen.dart';
import '../teacher_tools_api.dart';
import 'student_detail.dart';

/// Every student's result for one assessment with its review state
/// (Needs review / Reviewed / Published / Auto-graded). Tapping a result
/// opens the review screen where the teacher can correct and publish it.
class QuizResultsScreen extends ConsumerWidget {
  final String sessionId;
  final String? title;
  const QuizResultsScreen({super.key, required this.sessionId, this.title});

  static Color statusColor(String label) => switch (label) {
    'Published' => AppColors.success,
    'Auto-graded' => const Color(0xFF4677B5),
    'Reviewed' => const Color(0xFF258679),
    'Needs review' => AppColors.warning,
    _ => AppColors.textTertiary,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultsAsync = ref.watch(
      attendedSubmittedStudentsProvider(sessionId),
    );
    final session = resultsAsync.valueOrNull?['session'];
    final classRef = session is Map ? session['classId'] : null;
    final classId = classRef is Map
        ? classRef['_id']?.toString()
        : classRef?.toString();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        actions: const [AppHomeButton()],
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          title == null ? 'Results' : '$title · Results',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'quiz-results-scan',
        backgroundColor: AppColors.primaryMid,
        foregroundColor: Colors.white,
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  ScanToGradeScreen(quizId: sessionId, classId: classId),
            ),
          );
          ref.invalidate(attendedSubmittedStudentsProvider(sessionId));
        },
        icon: const Icon(Icons.document_scanner_outlined),
        label: const Text('Scan sheet'),
      ),
      body: ResponsiveBody(
        child: resultsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: TextButton(
              onPressed: () =>
                  ref.invalidate(attendedSubmittedStudentsProvider(sessionId)),
              child: Text(
                '${ApiClient.errorMessage(error, fallback: 'Unable to load results.')} Retry',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          data: (data) {
            final results = (data['results'] as List? ?? const [])
                .whereType<Map>()
                .toList();
            final missing = (data['notAttendedStudents'] as List? ?? const [])
                .whereType<Map>()
                .toList();
            return RefreshIndicator(
              onRefresh: () => ref.refresh(
                attendedSubmittedStudentsProvider(sessionId).future,
              ),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  if (results.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        'No results yet. Students\' submissions and scanned '
                        'answer sheets will appear here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  for (final result in results)
                    _resultTile(context, ref, result),
                  if (missing.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(4, 20, 4, 6),
                      child: Text(
                        'NOT SUBMITTED',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ),
                    for (final student in missing)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.person_outline),
                        title: Text(studentNameWithId(student)),
                      ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _resultTile(BuildContext context, WidgetRef ref, Map result) {
    final completed = (result['status'] ?? 'completed') == 'completed';
    final resultId = result['_id']?.toString();
    // Result lists may omit the review state; read it from the result.
    final state = completed && result['gradeStatus'] == null && resultId != null
        ? ref.watch(resultReviewStateProvider(resultId)).valueOrNull
        : null;
    final label = resultStatusLabel({...result, ...?state});
    final color = statusColor(label);
    final total =
        result['totalQuestions'] ?? result['progress']?['totalQuestions'];
    return Card(
      elevation: 0,
      color: const Color(0xFFFAF8FC),
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        key: ValueKey('quiz-result-$resultId'),
        title: Text(
          studentNameWithId(result['studentId']),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          completed
              ? '${result['score'] ?? 0}/${total ?? '?'} · ${result['percentage'] ?? 0}%'
              : 'Not finished yet',
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
        onTap: resultId == null || !completed
            ? null
            : () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StudentDetailScreen(resultId: resultId),
                  ),
                );
                ref.invalidate(attendedSubmittedStudentsProvider(sessionId));
                ref.invalidate(resultReviewStateProvider(resultId));
              },
      ),
    );
  }
}
