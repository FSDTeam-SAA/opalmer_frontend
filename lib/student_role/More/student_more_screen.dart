import 'package:opalmer_education/library/exemplar_library_screen.dart';
import 'package:opalmer_education/library/library_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/notification/notification.dart';
import 'package:opalmer_education/parent_role/LearningTipsScreen/learning_tips_screen.dart';
import 'package:opalmer_education/student_role/Achievements/student_achievements_screen.dart';
import 'package:opalmer_education/student_role/Feed/student_announcements_screen.dart';
import 'package:opalmer_education/student_role/Feed/student_resources_screen.dart';
import 'package:opalmer_education/student_role/Profile/student_profile_screen.dart';
import 'package:opalmer_education/student_role/Quizzes/student_quiz_main_screen.dart';
import 'package:opalmer_education/student_role/Subjects/student_attendance_screen.dart';
import 'package:opalmer_education/student_role/Subjects/student_lessons_screen.dart';
import 'package:opalmer_education/student_role/Subjects/subjects_screen.dart';
import 'package:opalmer_education/student_role/widgets/student_page.dart';
import 'package:opalmer_education/student_role/Grades/all_grades_screen.dart';
import 'package:opalmer_education/student_role/Work/work_item.dart';
import 'package:opalmer_education/student_role/Work/work_list_screen.dart';

class StudentMoreItem {
  final String label;
  final IconData icon;
  final Widget Function() page;
  const StudentMoreItem(this.label, this.icon, this.page);
}

final studentMoreItems = <StudentMoreItem>[
  StudentMoreItem(
    'Assessments',
    Icons.quiz_outlined,
    () => const StudentQuizMainScreen(),
  ),
  // Assignments and Homework are separate (client request).
  StudentMoreItem(
    'Assignments',
    Icons.assignment_outlined,
    () => const WorkListScreen(kind: WorkKind.assignment),
  ),
  StudentMoreItem(
    'Homework',
    Icons.home_work_outlined,
    () => const WorkListScreen(kind: WorkKind.homework),
  ),
  StudentMoreItem(
    'Daily Lessons',
    Icons.menu_book_outlined,
    () => const StudentLessonsScreen(),
  ),
  StudentMoreItem(
    'All Grades',
    Icons.table_chart_outlined,
    () => const AllGradesScreen(),
  ),
  StudentMoreItem(
    'My Classes',
    Icons.school_outlined,
    () => const SubjectsScreen(),
  ),
  StudentMoreItem(
    'Attendance',
    Icons.how_to_reg_outlined,
    () => const StudentAttendanceScreen(),
  ),
  StudentMoreItem(
    'Resources',
    Icons.local_library_outlined,
    () => const LibraryScreen(),
  ),
  StudentMoreItem(
    'Exemplar Library',
    Icons.star_outline,
    () => const ExemplarLibraryScreen(),
  ),
  StudentMoreItem(
    'Class Resources',
    Icons.folder_open_outlined,
    () => const StudentResourcesScreen(),
  ),
  StudentMoreItem(
    'Announcements',
    Icons.campaign_outlined,
    () => const StudentAnnouncementsScreen(),
  ),
  StudentMoreItem(
    'Learning Tips',
    Icons.lightbulb_outline,
    () => const LearningTipsScreen(),
  ),
  StudentMoreItem(
    'Homework Help',
    Icons.support_outlined,
    () => const StudentHomeworkHelpScreen(),
  ),
  StudentMoreItem(
    'Achievements',
    Icons.workspace_premium_outlined,
    () => const StudentAchievementsScreen(),
  ),
  StudentMoreItem(
    'Notifications',
    Icons.notifications_none_outlined,
    () => const NotificationScreen(),
  ),
  StudentMoreItem(
    'Profile & Settings',
    Icons.settings_outlined,
    () => const StudentProfileScreen(),
  ),
];

class StudentMoreScreen extends StatelessWidget {
  const StudentMoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: studentAppBar('More'),
      body: ResponsiveBody(
        child: ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: studentMoreItems.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final item = studentMoreItems[i];
            return Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                leading: Icon(item.icon, color: AppColors.primaryMid),
                title: Text(
                  item.label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => item.page())),
              ),
            );
          },
        ),
      ),
    );
  }
}
