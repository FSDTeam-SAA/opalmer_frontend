import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/models/student_models.dart';
import 'package:opalmer_education/core/providers/student_provider.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/student_role/Quizzes/student_quiz_review_screen.dart';
import 'package:opalmer_education/student_role/widgets/student_page.dart';
import 'all_grades_screen.dart';

/// Released grades, newest first. The results endpoint only returns released
/// grades to students; the filter keeps that true if the payload changes.
List<QuizResultModel> releasedGrades(List<QuizResultModel> results) {
  final released = results.where((r) {
    final status = r.raw['gradeStatus']?.toString();
    return status == null || status == 'released';
  }).toList();
  released.sort((a, b) {
    final da = a.createdAt, db = b.createdAt;
    if (da == null && db == null) return 0;
    if (da == null) return 1;
    if (db == null) return -1;
    return db.compareTo(da);
  });
  return released;
}

class StudentGradesScreen extends ConsumerWidget {
  const StudentGradesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(studentQuizResultsProvider);
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: studentAppBar('Grades'),
      body: ResponsiveBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AllGradesLink(padding: EdgeInsets.fromLTRB(20, 12, 20, 0)),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primaryMid,
                onRefresh: () async {
                  ref.invalidate(studentQuizResultsProvider);
                  try {
                    await ref.read(studentQuizResultsProvider.future);
                  } catch (_) {}
                },
                child: async.when(
                  data: (results) {
                    final grades = releasedGrades(results);
                    if (grades.isEmpty) {
                      return const StudentStateMessage(
                        icon: Icons.grading_outlined,
                        message:
                            'No released grades yet. Grades appear here once your teacher publishes them, or right away for auto-graded assessments.',
                      );
                    }
                    return ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(20),
                      itemCount: grades.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (_, i) => _GradeCard(grades[i]),
                    );
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => StudentStateMessage.error(
                    error,
                    fallback: 'Could not load your grades. Please try again.',
                    onRetry: () => ref.invalidate(studentQuizResultsProvider),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GradeCard extends StatelessWidget {
  final QuizResultModel grade;
  const _GradeCard(this.grade);

  @override
  Widget build(BuildContext context) {
    final detail = QuizSubmissionResult.fromJson(grade.raw);
    final percent = (grade.percentage * 100).round();
    final color = percent >= 80
        ? const Color(0xFF4AA678)
        : percent >= 50
        ? const Color(0xFFFEBD43)
        : Colors.red;
    final subtitle = [
      if (detail.totalQuestions > 0) studentScoreLabel(detail),
      if (grade.createdAt != null) studentDate(grade.createdAt),
    ].join(' · ');
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                StudentQuizReviewScreen(result: detail, title: grade.quizTitle),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: grade.percentage.clamp(0.0, 1.0),
                      strokeWidth: 5,
                      color: color,
                      backgroundColor: color.withValues(alpha: .15),
                    ),
                    Text(
                      '$percent%',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      grade.quizTitle,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}
