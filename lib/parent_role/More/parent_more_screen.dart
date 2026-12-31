import 'package:opalmer_education/library/exemplar_library_screen.dart';
import 'package:opalmer_education/library/library_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/student_profile_screen.dart';
import 'package:opalmer_education/parent_role/Feed/homework_help_screen.dart';
import 'package:opalmer_education/parent_role/Feed/parent_announcements_screen.dart';
import 'package:opalmer_education/parent_role/LearningTipsScreen/learning_tips_screen.dart';
import 'package:opalmer_education/parent_role/ProfileScreen/parent_profile_screen.dart';
import 'package:opalmer_education/parent_role/SubjectsScreen/subjects_screen.dart';
import 'package:opalmer_education/parent_role/widgets/parent_page_header.dart';
import 'package:opalmer_education/student_role/Grades/all_grades_screen.dart';
import 'package:opalmer_education/student_role/Work/work_item.dart';
import 'package:opalmer_education/student_role/Work/work_list_screen.dart';

class ParentMoreItem {
  final String label;
  final IconData icon;
  final Widget Function() page;
  const ParentMoreItem(this.label, this.icon, this.page);
}

/// Items of the parent "More" tab, in display order.
final List<ParentMoreItem> parentMoreItems = [
  ParentMoreItem(
    'My Student',
    Icons.person_outline,
    () => const ParentStudentProfileScreen(),
  ),
  // Assignments and Homework are separate (client request).
  ParentMoreItem(
    'Assignments',
    Icons.assignment_outlined,
    () => const WorkListScreen(kind: WorkKind.assignment),
  ),
  ParentMoreItem(
    'Homework',
    Icons.home_work_outlined,
    () => const WorkListScreen(kind: WorkKind.homework),
  ),
  ParentMoreItem(
    'Daily Lessons',
    Icons.menu_book_outlined,
    () => const SubjectsScreen(feature: ParentStudyFeature.lessons),
  ),
  ParentMoreItem(
    'All Grades',
    Icons.table_chart_outlined,
    () => const AllGradesScreen(),
  ),
  ParentMoreItem(
    'Group Work',
    Icons.groups_outlined,
    () => const SubjectsScreen(feature: ParentStudyFeature.homework),
  ),
  ParentMoreItem(
    'Attendance',
    Icons.how_to_reg_outlined,
    () => const SubjectsScreen(feature: ParentStudyFeature.attendance),
  ),
  ParentMoreItem(
    'Behavior',
    Icons.star_outline,
    () => const SubjectsScreen(feature: ParentStudyFeature.behavior),
  ),
  ParentMoreItem(
    'Announcements',
    Icons.campaign_outlined,
    () => const ParentAnnouncementsScreen(),
  ),
  ParentMoreItem(
    'Homework Help',
    Icons.support_outlined,
    () => const HomeworkHelpScreen(),
  ),
  ParentMoreItem(
    'Academic Documents',
    Icons.folder_open_outlined,
    () => const SubjectsScreen(feature: ParentStudyFeature.documents),
  ),
  ParentMoreItem(
    'Resources',
    Icons.local_library_outlined,
    () => const LibraryScreen(),
  ),
  ParentMoreItem(
    'Exemplar Library',
    Icons.star_outline,
    () => const ExemplarLibraryScreen(),
  ),
  ParentMoreItem(
    'Learning Tips',
    Icons.lightbulb_outline,
    () => const LearningTipsScreen(),
  ),
  ParentMoreItem(
    'Settings & Profile',
    Icons.settings_outlined,
    () => const ParentProfileScreen(),
  ),
];

/// Fifth parent tab: everything that is not on the bottom bar.
class ParentMoreScreen extends StatelessWidget {
  const ParentMoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: SafeArea(
        child: ResponsiveBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ParentPageHeader(title: 'More'),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  itemCount: parentMoreItems.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final item = parentMoreItems[i];
                    return Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        leading: Icon(item.icon, color: AppColors.primaryMid),
                        title: Text(
                          item.label,
                          style: const TextStyle(fontWeight: FontWeight.w600),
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
            ],
          ),
        ),
      ),
    );
  }
}
