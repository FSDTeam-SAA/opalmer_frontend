import 'package:opalmer_education/library/exemplar_library_screen.dart';
import 'package:opalmer_education/library/library_screen.dart';
import 'package:opalmer_education/library/library_widgets.dart';
import 'package:opalmer_education/parent_role/LearningTipsScreen/learning_tips_screen.dart';
import 'package:opalmer_education/core/widgets/whole_word_text.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import '../../core/widgets/dashboard_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/models/student_models.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/providers/notification_provider.dart';
import 'package:opalmer_education/core/providers/student_provider.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/student_role/Subjects/widgets/subject_card.dart';
import 'package:opalmer_education/notification/notification.dart';
import '../Quizzes/quiz_summary_card.dart';
import '../Quizzes/student_quiz_main_screen.dart';
import '../Subjects/subjects_screen.dart';
import 'student_home_cards.dart';
import '../Work/work_home_sections.dart';

class StudentHomeDashboard extends ConsumerWidget {
  final VoidCallback? onOpenMenu;
  const StudentHomeDashboard({super.key, this.onOpenMenu});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider);
    final studentName = user?.username ?? "Student";

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(
              context,
              studentName,
              ref.watch(unreadNotificationCountProvider),
            ),
            ResponsiveBody(
              maxWidth: Responsive.dashboardMaxWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  const StudentHomeCards(),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: ResponsiveWrapGrid(
                      minTileWidth: 300,
                      maxColumns: 2,
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        DashboardLinkCard(
                          icon: Icons.local_library_outlined,
                          title: 'Resources',
                          detail:
                              'Videos, worksheets, reading and practice, Pre-K to 12',
                          page: () => const LibraryScreen(),
                        ),
                        DashboardLinkCard(
                          icon: Icons.star_outline,
                          title: 'Exemplar Library',
                          detail: 'See it. Understand it. Achieve it.',
                          page: () => const ExemplarLibraryScreen(),
                        ),
                        DashboardLinkCard(
                          icon: Icons.lightbulb_outline,
                          title: 'Learning Tips',
                          detail: 'Advice and study ideas from your school',
                          page: () => const LearningTipsScreen(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Client: dedicated Assignments and Homework sections on
                  // the home page (current, upcoming, previous, due dates).
                  const WorkHomeSections(),
                  const SizedBox(height: 4),
                  _buildSectionHeader(context, ref, "Classes"),
                  const SizedBox(height: 16),
                  _buildClassesList(ref),
                  const SizedBox(height: 18),
                  _buildSectionHeader(context, ref, "Assessments"),
                  const SizedBox(height: 16),
                  _buildQuizzesList(ref),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, String studentName, int unread) =>
      DashboardHeader(
        name: studentName,
        unreadCount: unread,
        workspace: 'Student workspace',
        subtitle: 'Ready to learn something new today?',
        onOpenMenu: onOpenMenu,
        onNotifications: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const NotificationScreen())),
      );

  Widget _buildSectionHeader(
    BuildContext context,
    WidgetRef ref,
    String title,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: WholeWordText(
              title,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => title == "Classes"
                      ? const SubjectsScreen()
                      : const StudentQuizMainScreen(),
                ),
              );
            },
            child: const Text(
              "View All",
              style: TextStyle(
                color: AppColors.primaryMid,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassesList(WidgetRef ref) {
    final classesAsync = ref.watch(studentClassesProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: classesAsync.when(
        data: (classes) {
          if (classes.isEmpty) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  "No classes found",
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: ResponsiveWrapGrid(
              minTileWidth: 420,
              maxColumns: 2,
              spacing: 14,
              runSpacing: 14,
              children: [
                for (final studentClass in classes.take(3))
                  SubjectCard(
                    width: double.infinity,
                    studentClass: studentClass,
                    subjectName: studentClass.subject,
                  ),
              ],
            ),
          );
        },
        loading: () => const SizedBox(
          height: 120,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (err, stack) {
          if (err.toString().contains('401')) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 28),
                  const SizedBox(height: 8),
                  const Text(
                    'Session expired. Please log in again.',
                    style: TextStyle(color: Colors.red),
                  ),
                  TextButton(
                    onPressed: () {
                      ref.read(authServiceProvider).logout();
                      ref.read(authStateProvider.notifier).state = null;
                    },
                    child: const Text('Log Out'),
                  ),
                ],
              ),
            );
          }
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                'Failed to load classes. Please try again later.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildQuizzesList(WidgetRef ref) {
    final quizzesAsync = ref.watch(studentQuizzesProvider);
    final resultsAsync = ref.watch(studentQuizResultsProvider);

    return quizzesAsync.when(
      data: (quizzes) {
        if (quizzes.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Text(
                "No assessments available",
                style: TextStyle(color: Colors.grey),
              ),
            ),
          );
        }

        final results = resultsAsync.asData?.value ?? [];

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ResponsiveWrapGrid(
            minTileWidth: 300,
            maxColumns: 3,
            children: [
              for (final quiz in quizzes.take(3))
                QuizSummaryCard(
                  quiz: quiz,
                  // Only released results are exposed by this provider.
                  result: results.cast<QuizResultModel?>().firstWhere(
                    (r) => r?.quizId == quiz.id,
                    orElse: () => null,
                  ),
                ),
            ],
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, stack) {
        if (err.toString().contains('401')) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 28),
                  const SizedBox(height: 8),
                  const Text(
                    'Session expired. Please log in again.',
                    style: TextStyle(color: Colors.red),
                  ),
                  TextButton(
                    onPressed: () {
                      ref.read(authServiceProvider).logout();
                      ref.read(authStateProvider.notifier).state = null;
                    },
                    child: const Text('Log Out'),
                  ),
                ],
              ),
            ),
          );
        }
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'Failed to load assessments. Please try again later.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ),
        );
      },
    );
  }
}
