import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/chat/models/chat_session_model.dart';
import 'package:opalmer_education/chat/providers/chat_provider.dart';
import 'package:opalmer_education/core/models/student_models.dart';
import 'package:opalmer_education/core/providers/navigation_provider.dart';
import 'package:opalmer_education/core/providers/student_provider.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/student_role/Feed/student_feed.dart';
import 'package:opalmer_education/student_role/Feed/student_resources_screen.dart';
import 'package:opalmer_education/student_role/Grades/student_grades_screen.dart';
import 'package:opalmer_education/student_role/Quizzes/student_quiz_review_screen.dart';

/// Assignments whose due date is today (local time).
List<HomeworkModel> dueToday(List<HomeworkModel> homework, DateTime now) =>
    homework.where((h) {
      final due = h.dueDate?.toLocal();
      return !h.archived &&
          due != null &&
          due.year == now.year &&
          due.month == now.month &&
          due.day == now.day;
    }).toList();

/// The chat room with the most recent message, if any.
ChatSessionModel? latestRoom(List<ChatSessionModel> rooms) {
  ChatSessionModel? latest;
  for (final room in rooms) {
    if (room.subtitle.trim().isEmpty && room.lastMessageAt == null) continue;
    final at = room.lastMessageAt ?? room.updatedAt;
    final best = latest?.lastMessageAt ?? latest?.updatedAt;
    if (best == null || at.isAfter(best)) latest = room;
  }
  return latest;
}

/// Home cards: Due Today, New Grade, Help, Message.
class StudentHomeCards extends ConsumerWidget {
  const StudentHomeCards({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void goTab(int index) =>
        ref.read(studentTabIndexProvider.notifier).state = index;

    // Due Today
    final homeworkAsync = ref.watch(studentHomeworkProvider);
    final due = homeworkAsync.whenOrNull(
      data: (list) => dueToday(list, DateTime.now()),
    );
    final dueValue = homeworkAsync.isLoading && due == null
        ? '…'
        : '${due?.length ?? 0}';
    final dueDetail = homeworkAsync.hasError && due == null
        ? 'Could not load work due today'
        : (due == null || due.isEmpty)
        ? 'Nothing due today'
        : due.map((h) => h.title).take(2).join(', ');

    // New Grade
    final gradesAsync = ref.watch(studentQuizResultsProvider);
    final grades = releasedGrades(gradesAsync.asData?.value ?? const []);
    final latestGrade = grades.isEmpty ? null : grades.first;
    final gradeDetail = latestGrade == null
        ? null
        : QuizSubmissionResult.fromJson(latestGrade.raw);

    // Help
    final helpAsync = ref.watch(studentHomeworkHelpProvider);
    final help = helpAsync.asData?.value;

    // Message
    final room = latestRoom(ref.watch(chatRoomsProvider));

    final cards = [
      _HomeCard(
        key: const ValueKey('home-card-due-today'),
        title: 'Due Today',
        value: dueValue,
        detail: dueDetail,
        icon: Icons.event_available_outlined,
        color: const Color(0xFFE67E22),
        onTap: () => goTab(1),
      ),
      _HomeCard(
        key: const ValueKey('home-card-new-grade'),
        title: 'New Grade',
        value: latestGrade == null
            ? '—'
            : '${(latestGrade.percentage * 100).round()}%',
        detail: latestGrade == null
            ? 'No released grades yet'
            : [
                latestGrade.quizTitle,
                if (gradeDetail != null && gradeDetail.totalQuestions > 0)
                  studentScoreLabel(gradeDetail),
              ].join(' · '),
        icon: Icons.grading_outlined,
        color: const Color(0xFF4AA678),
        onTap: latestGrade == null || gradeDetail == null
            ? () => goTab(2)
            : () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => StudentQuizReviewScreen(
                    result: gradeDetail,
                    title: latestGrade.quizTitle,
                  ),
                ),
              ),
      ),
      _HomeCard(
        key: const ValueKey('home-card-help'),
        title: 'Help',
        value: help == null ? '…' : '${help.length}',
        detail: helpAsync.hasError
            ? 'Homework help is unavailable right now'
            : help == null
            ? 'Loading homework help'
            : help.isEmpty
            ? 'No homework help shared yet'
            : 'Homework help resources',
        icon: Icons.support_outlined,
        color: const Color(0xFF4A90E2),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const StudentHomeworkHelpScreen()),
        ),
      ),
      _HomeCard(
        key: const ValueKey('home-card-message'),
        title: 'Message',
        value: room == null ? '—' : '1',
        detail: room == null
            ? 'No messages yet'
            : '${room.title}: ${room.subtitle.trim().isEmpty ? 'New message' : room.subtitle}',
        icon: Icons.chat_bubble_outline_rounded,
        color: AppColors.primaryMid,
        onTap: () => goTab(3),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: ResponsiveWrapGrid(
        minTileWidth: 150,
        maxColumns: 4,
        spacing: 12,
        runSpacing: 12,
        children: cards,
      ),
    );
  }
}

class _HomeCard extends StatelessWidget {
  final String title;
  final String value;
  final String detail;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _HomeCard({
    super.key,
    required this.title,
    required this.value,
    required this.detail,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 128,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: .25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 20),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
