import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../chat/models/chat_role.dart';
import '../chat/models/chat_session_model.dart';
import '../chat/screens/chat_screen.dart';
import '../core/models/notification_model.dart';
import '../core/models/student_models.dart';
import '../core/models/teacher_class_model.dart';
import '../core/providers/auth_provider.dart';
import '../core/providers/notification_provider.dart';
import '../core/providers/teacher_provider.dart';
import '../core/services/api_client.dart';
import '../core/widgets/assignment_details_screen.dart';
import '../parent_role/Feed/homework_help_screen.dart';
import '../parent_role/Feed/parent_announcements_screen.dart';
import '../parent_role/SubjectsScreen/attendance_screen.dart';
import '../parent_role/SubjectsScreen/behavior_record_screen.dart' as parent;
import '../parent_role/SubjectsScreen/grading_progress_screen.dart';
import '../parent_role/SubjectsScreen/subjects_screen.dart' as parent;
import '../parent_role/providers/selected_child_provider.dart';
import '../student_role/Feed/student_announcements_screen.dart';
import '../student_role/Feed/student_resources_screen.dart';
import '../student_role/Quizzes/student_quiz_main_screen.dart';
import '../student_role/Quizzes/student_quiz_result_screen.dart';
import '../student_role/Subjects/student_attendance_screen.dart' as student;
import '../student_role/Work/work_item_detail_screen.dart';
import '../teacher_role/Classes_Screen/behavior_record.dart' as teacher;
import '../teacher_role/Classes_Screen/student_attendence.dart' as teacher;
import '../teacher_role/Quiz_Screen/student_detail.dart';
import '../teacher_role/navigation/teacher_materials.dart';
import 'notification_details.dart';

const _contractKinds = {
  'grade',
  'homework',
  'message',
  'announcement',
  'attendance',
  'behavior',
  'quiz',
  'resource',
};

/// Deep-link kind of a notification (contract §6): the server's `category`
/// when present, else derived from the legacy `type`. Returns other values
/// (e.g. `lesson`, `other`) unchanged; those open the generic details page.
String notificationKind(NotificationModel n) {
  final category = n.category?.trim().toLowerCase() ?? '';
  if (_contractKinds.contains(category)) return category;
  final t = n.type.trim().toLowerCase();
  switch (t) {
    case 'quiz_result':
    case 'assignment_grade':
      return 'grade';
    case 'submission':
      return 'homework';
    case 'homework_help':
      return 'resource';
    case 'admin_announcement':
      return 'announcement';
    default:
      return t;
  }
}

/// Opens the screen a notification points at, based on its kind, reference
/// id and the user's role. For parents it first switches the selected child
/// to the notification's student. Marks the notification read.
Future<void> openNotification(
  BuildContext context,
  WidgetRef ref,
  NotificationModel notification,
) async {
  final user = ref.read(authStateProvider);
  if (user == null) return;
  final role = (user.type ?? user.role).toLowerCase();
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);

  // Mark read first so the badge updates even if the target fails to open.
  ref
      .read(notificationsProvider.notifier)
      .markAsRead(notification.id)
      .catchError((Object e) => debugPrint('markAsRead failed: $e'));

  final studentId = notification.studentId ?? '';
  final linked =
      ref
          .read(linkedChildrenProvider)
          .valueOrNull
          ?.any((child) => child.mongoId == studentId) ??
      false;
  // An old notification for a child that is no longer linked must not
  // replace the parent's saved choice.
  if (role == 'parent' && studentId.isNotEmpty && linked) {
    await ref.read(selectedChildIdProvider.notifier).select(studentId);
  }

  try {
    final page = await _pageFor(ref, role, notification, user.id);
    await navigator.push(MaterialPageRoute(builder: (_) => page));
  } catch (e) {
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          ApiClient.errorMessage(
            e,
            fallback:
                'This item is unavailable or you no longer have access. '
                'Please refresh and retry.',
          ),
        ),
      ),
    );
  }
}

/// GET /notifications/:id/destination → `{ kind, record, studentId, classId }`.
Future<Map<String, dynamic>> _record(
  WidgetRef ref,
  NotificationModel notification,
) async {
  final destination = await ref
      .read(notificationServiceProvider)
      .destination(notification.id);
  final record = destination['record'];
  if (record is! Map) throw StateError('No record');
  return Map<String, dynamic>.from(record);
}

Future<Widget> _details(WidgetRef ref, NotificationModel n) async =>
    NotificationDetails(title: n.title, record: await _record(ref, n));

Future<Widget> _chat(
  WidgetRef ref,
  NotificationModel n,
  String userId,
  ChatRole role,
) async => ChatScreen(
  session: ChatSessionModel.fromJson(await _record(ref, n), userId),
  role: role,
);

Future<Widget> _quizResult(WidgetRef ref, NotificationModel n) async =>
    StudentQuizResultScreen(
      result: QuizSubmissionResult.fromJson(await _record(ref, n)),
    );

/// Assignment-grade and homework-help notifications reference a homework.
bool _isHomeworkGrade(NotificationModel n) =>
    n.type.toLowerCase() == 'assignment_grade';
bool _isHomeworkHelp(NotificationModel n) =>
    n.type.toLowerCase() == 'homework_help';

Future<TeacherClassModel?> _teacherClass(WidgetRef ref, String? classId) async {
  if (classId == null || classId.isEmpty) return null;
  final classes = await ref.read(teacherClassesProvider.future);
  for (final c in classes) {
    if (c.id == classId) return c;
  }
  return null;
}

Future<Widget> _pageFor(
  WidgetRef ref,
  String role,
  NotificationModel n,
  String userId,
) {
  final kind = notificationKind(n);
  final refId = n.refId ?? '';
  switch (role) {
    case 'parent':
      return _parentPage(ref, kind, refId, n, userId);
    case 'student':
      return _studentPage(ref, kind, refId, n, userId);
    case 'teacher':
      return _teacherPage(ref, kind, refId, n, userId);
  }
  return _details(ref, n);
}

Future<Widget> _parentPage(
  WidgetRef ref,
  String kind,
  String refId,
  NotificationModel n,
  String userId,
) async {
  final child = ref.read(selectedChildProvider);
  final childId = (n.studentId ?? '').isNotEmpty
      ? n.studentId!
      : (child?.mongoId ?? '');
  final childName = child?.mongoId == childId ? child!.name : '';
  final classId = n.classId ?? '';
  switch (kind) {
    case 'grade':
      if (_isHomeworkGrade(n)) {
        return WorkItemDetailScreen(
          homeworkId: refId,
          childId: childId.isEmpty ? null : childId,
        );
      }
      return _quizResult(ref, n);
    case 'homework':
      return WorkItemDetailScreen(
        homeworkId: refId,
        childId: childId.isEmpty ? null : childId,
      );
    case 'message':
      return _chat(ref, n, userId, ChatRole.parent);
    case 'announcement':
      if (n.type.toLowerCase() == 'admin_announcement') {
        // School-wide announcements are not in the class feed.
        return _details(ref, n);
      }
      return ParentAnnouncementsScreen(highlightId: refId);
    case 'attendance':
      if (classId.isNotEmpty && childId.isNotEmpty) {
        return AttendanceScreen(
          subjectName: 'Attendance',
          classId: classId,
          studentId: childId,
          studentName: childName,
        );
      }
      return const parent.SubjectsScreen(
        feature: parent.ParentStudyFeature.attendance,
      );
    case 'behavior':
      if (childId.isEmpty) {
        return const parent.SubjectsScreen(
          feature: parent.ParentStudyFeature.behavior,
        );
      }
      return parent.BehaviorRecordScreen(
        subjectName: 'Behavior',
        childId: childId,
        childName: childName,
      );
    case 'quiz':
      // Parents do not take quizzes; show the child's grades for the class.
      if (classId.isNotEmpty && childId.isNotEmpty) {
        return GradingProgressScreen(
          subjectName: 'Grades & Progress',
          childId: childId,
          classId: classId,
        );
      }
      return const parent.SubjectsScreen(
        feature: parent.ParentStudyFeature.grades,
      );
    case 'resource':
      return _isHomeworkHelp(n)
          ? const HomeworkHelpScreen()
          : const HomeworkHelpScreen.resources();
  }
  return _details(ref, n);
}

Future<Widget> _studentPage(
  WidgetRef ref,
  String kind,
  String refId,
  NotificationModel n,
  String userId,
) async {
  switch (kind) {
    case 'grade':
      if (_isHomeworkGrade(n)) {
        return WorkItemDetailScreen(homeworkId: refId);
      }
      return _quizResult(ref, n);
    case 'homework':
      return WorkItemDetailScreen(homeworkId: refId);
    case 'message':
      return _chat(ref, n, userId, ChatRole.student);
    case 'announcement':
      if (n.type.toLowerCase() == 'admin_announcement') return _details(ref, n);
      return const StudentAnnouncementsScreen();
    case 'attendance':
      return const student.StudentAttendanceScreen();
    case 'behavior':
      // TODO(student-behavior): there is no student behavior screen yet; show
      // the record itself until one exists.
      return _details(ref, n);
    case 'quiz':
      // The overview shows submitted/result state; opening the questions
      // screen directly would start the timed attempt.
      return const StudentQuizMainScreen();
    case 'resource':
      return _isHomeworkHelp(n)
          ? const StudentHomeworkHelpScreen()
          : const StudentResourcesScreen();
  }
  return _details(ref, n);
}

Future<Widget> _teacherPage(
  WidgetRef ref,
  String kind,
  String refId,
  NotificationModel n,
  String userId,
) async {
  switch (kind) {
    case 'grade':
      if (_isHomeworkGrade(n)) {
        return AssignmentDetailsScreen(homeworkId: refId);
      }
      return StudentDetailScreen(resultId: refId);
    case 'homework':
      return AssignmentDetailsScreen(homeworkId: refId);
    case 'message':
      return _chat(ref, n, userId, ChatRole.teacher);
    case 'announcement':
      if (n.type.toLowerCase() == 'admin_announcement') return _details(ref, n);
      return TeacherAnnouncementsScreen(
        classData: await _teacherClass(ref, n.classId),
      );
    case 'attendance':
      final cls = await _teacherClass(ref, n.classId);
      if (cls != null) {
        return teacher.StudentAttendanceScreen(
          classData: cls,
          studentId: n.studentId,
        );
      }
      break;
    case 'behavior':
      if ((n.studentId ?? '').isNotEmpty) {
        return teacher.BehaviorRecordScreen(
          studentId: n.studentId!,
          classId: n.classId,
        );
      }
      break;
    case 'resource':
      final cls = await _teacherClass(ref, n.classId);
      if (cls != null) return TeacherMaterialsScreen(classData: cls);
      break;
  }
  return _details(ref, n);
}
