import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../chat/models/chat_role.dart';
import '../../chat/models/chat_session_model.dart';
import '../../chat/providers/chat_provider.dart';
import '../../chat/screens/chat_dashboard.dart';
import '../../chat/screens/chat_screen.dart';
import '../../core/models/teacher_class_model.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/assignment_details_screen.dart';
import '../Quiz_Screen/quiz_results.dart';
import '../Quiz_Screen/student_detail.dart';
import '../teacher_tools_api.dart';

/// "Math · Grade 6" (or "Math, Science · Grades 6, 7") for the home header,
/// from the home endpoint's classes or, failing that, the class list.
String teacherSubjectLine(
  Map<String, dynamic>? home,
  List<TeacherClassModel> classes,
) {
  final subjects = <String>{};
  final grades = <String>{};
  final teacher = home?['teacher'];
  final rows = teacher is Map ? teacher['classes'] : null;
  if (rows is List && rows.isNotEmpty) {
    for (final row in rows.whereType<Map>()) {
      final subject = '${row['subject'] ?? ''}'.trim();
      final grade = '${row['gradeLevel'] ?? row['grade'] ?? ''}'.trim();
      if (subject.isNotEmpty) subjects.add(subject);
      if (grade.isNotEmpty) grades.add(grade);
    }
  } else {
    for (final cls in classes) {
      if (cls.subject.trim().isNotEmpty) subjects.add(cls.subject.trim());
      if (cls.grade > 0) grades.add('${cls.grade}');
    }
  }
  final extra = teacher is Map ? teacher['subjects'] : null;
  if (subjects.isEmpty && extra is List) {
    subjects.addAll(extra.map((s) => '$s').where((s) => s.trim().isNotEmpty));
  }
  return [
    if (subjects.isNotEmpty) subjects.join(', '),
    if (grades.isNotEmpty)
      grades.length == 1
          ? 'Grade ${grades.first}'
          : 'Grades ${grades.join(', ')}',
  ].join(' · ');
}

/// Home sections fed by `GET /teacher-tools/home`: recent submissions,
/// auto-graded results and recent messages, each with an empty state.
class TeacherHomeFeed extends ConsumerWidget {
  const TeacherHomeFeed({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(teacherHomeProvider);
    return homeAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: LinearProgressIndicator(),
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: TextButton(
          onPressed: () => ref.invalidate(teacherHomeProvider),
          child: Text(
            '${ApiClient.errorMessage(error, fallback: 'Unable to load recent activity.')} Retry',
            textAlign: TextAlign.center,
          ),
        ),
      ),
      data: (home) {
        final counts = home['counts'] is Map ? home['counts'] as Map : const {};
        List<Map> list(String key) =>
            (home[key] as List? ?? const []).whereType<Map>().toList();
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Section(
                title: 'Recent Submissions',
                badge: counts['ungradedSubmissions'],
                badgeLabel: 'ungraded',
                empty: 'No new submissions.',
                children: [
                  for (final item in list('recentSubmissions'))
                    _submissionTile(context, ref, item),
                ],
              ),
              _Section(
                title: 'Auto-Graded',
                badge: counts['pendingReview'],
                badgeLabel: 'to review',
                empty: 'No auto-graded results waiting.',
                children: [
                  for (final item in list('autoGraded'))
                    _autoGradedTile(context, ref, item),
                ],
              ),
              _Section(
                title: 'Recent Messages',
                badge: counts['unreadMessages'],
                badgeLabel: 'unread',
                empty: 'No recent messages.',
                children: [
                  for (final item in list('recentMessages'))
                    _messageTile(context, ref, item),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static String _when(Object? value) {
    final date = DateTime.tryParse('${value ?? ''}')?.toLocal();
    return date == null ? '' : DateFormat('MMM d, h:mm a').format(date);
  }

  Future<void> _open(BuildContext context, WidgetRef ref, Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    ref.invalidate(teacherHomeProvider);
  }

  Widget _submissionTile(BuildContext context, WidgetRef ref, Map item) {
    final student = item['student'];
    final studentId = student is Map ? student['_id']?.toString() : null;
    final isQuiz = item['kind'] == 'quiz';
    // `id` is the submission (homework) or QuizResult (quiz) id.
    final resultId = isQuiz ? '${item['resultId'] ?? item['id'] ?? ''}' : '';
    final homeworkRef = item['homeworkId'];
    final homeworkId =
        '${(homeworkRef is Map ? homeworkRef['_id'] : homeworkRef) ?? ''}';
    final id = isQuiz ? resultId : homeworkId;
    return _FeedTile(
      icon: isQuiz ? Icons.quiz_outlined : Icons.assignment_turned_in_outlined,
      title: '${item['title'] ?? (isQuiz ? 'Assessment' : 'Assignment')}',
      subtitle: [
        studentNameWithId(student),
        if (_when(item['submittedAt']).isNotEmpty) _when(item['submittedAt']),
      ].join('\n'),
      onTap: id.isEmpty
          ? null
          : () => _open(
              context,
              ref,
              isQuiz
                  ? StudentDetailScreen(resultId: resultId)
                  : AssignmentDetailsScreen(
                      homeworkId: homeworkId,
                      studentId: studentId,
                    ),
            ),
    );
  }

  Widget _autoGradedTile(BuildContext context, WidgetRef ref, Map item) {
    final resultId = '${item['resultId'] ?? item['_id'] ?? ''}';
    final label = resultStatusLabel({
      'gradeStatus': item['gradeStatus'] ?? 'pending_review',
    });
    return _FeedTile(
      icon: Icons.auto_awesome_outlined,
      title: '${item['quizTitle'] ?? 'Assessment'}',
      subtitle: [
        studentNameWithId(item['student']),
        '${item['score'] ?? 0}/${item['total'] ?? '?'} · $label',
      ].join('\n'),
      trailingColor: QuizResultsScreen.statusColor(label),
      onTap: resultId.isEmpty
          ? null
          : () => _open(context, ref, StudentDetailScreen(resultId: resultId)),
    );
  }

  Widget _messageTile(BuildContext context, WidgetRef ref, Map item) {
    final roomId = '${item['roomId'] ?? item['conversationId'] ?? ''}';
    return _FeedTile(
      icon: Icons.chat_bubble_outline_rounded,
      title: studentNameWithId(item['from'], fallback: 'Someone'),
      subtitle: [
        '${item['text'] ?? ''}'.trim().isEmpty
            ? 'Attachment'
            : '${item['text']}'.trim(),
        if (_when(item['createdAt']).isNotEmpty) _when(item['createdAt']),
      ].join('\n'),
      onTap: () => _openChat(context, ref, roomId),
    );
  }

  Future<void> _openChat(
    BuildContext context,
    WidgetRef ref,
    String roomId,
  ) async {
    ChatSessionModel? find() => ref
        .read(chatNotifierProvider)
        .rooms
        .where((room) => room.id == roomId)
        .firstOrNull;
    var room = roomId.isEmpty ? null : find();
    if (room == null && roomId.isNotEmpty) {
      await ref.read(chatNotifierProvider.notifier).loadRooms();
      room = find();
    }
    if (!context.mounted) return;
    await _open(
      context,
      ref,
      room == null
          ? const ChatDashboard(role: ChatRole.teacher)
          : ChatScreen(session: room, role: ChatRole.teacher),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Object? badge;
  final String badgeLabel;
  final String empty;
  final List<Widget> children;
  const _Section({
    required this.title,
    required this.badge,
    required this.badgeLabel,
    required this.empty,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final count = badge is num ? (badge as num).toInt() : 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (count > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryVeryLight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '$count $badgeLabel',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryMid,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (children.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFEDE9F0)),
              ),
              child: Text(
                empty,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            )
          else
            ...children,
        ],
      ),
    );
  }
}

class _FeedTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color? trailingColor;
  final VoidCallback? onTap;
  const _FeedTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailingColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 8),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Color(0xFFEDE9F0)),
    ),
    child: ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: AppColors.primaryVeryLight,
        child: Icon(icon, color: AppColors.primaryMid, size: 20),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12.5),
      ),
      trailing: Icon(
        trailingColor == null ? Icons.chevron_right : Icons.circle,
        size: trailingColor == null ? 20 : 10,
        color: trailingColor ?? const Color(0xFFB9B3C1),
      ),
    ),
  );
}
