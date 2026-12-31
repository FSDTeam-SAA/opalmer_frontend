import 'package:opalmer_education/library/exemplar_library_screen.dart';
import 'package:opalmer_education/library/library_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/access_guide_screen.dart';
import '../widgets/drawer_logout_button.dart';
import '../../notification/notification.dart';
import '../../parent_role/LearningTipsScreen/learning_tips_screen.dart';
import '../../parent_role/ChildsProfilesScreen/childs_profiles_screen.dart';
import '../../parent_role/Feed/homework_help_screen.dart';
import '../../parent_role/Feed/parent_announcements_screen.dart';
import '../../parent_role/ProfileScreen/parent_profile_screen.dart';
import '../../parent_role/SubjectsScreen/subjects_screen.dart' as parent;
import '../../student_role/Subjects/student_attendance_screen.dart';
import '../../student_role/Subjects/student_lessons_screen.dart';
import '../../student_role/Subjects/student_academic_notes_screen.dart';
import '../../student_role/Subjects/student_grading_progress_screen.dart';
import '../../student_role/Subjects/subjects_screen.dart';
import '../../student_role/Quizzes/student_quiz_main_screen.dart';
import '../../student_role/Profile/student_profile_screen.dart';
import '../../student_role/Feed/student_announcements_screen.dart';
import '../../student_role/Feed/student_resources_screen.dart';
import '../../student_role/Achievements/student_achievements_screen.dart';
import '../../student_role/Grades/all_grades_screen.dart';
import '../../student_role/Work/work_item.dart';
import '../../student_role/Work/work_list_screen.dart';

class RoleMenuItem {
  final String label;
  final IconData icon;
  final String group;
  final int? tab;
  final Widget Function()? page;

  /// Extra words the menu search matches besides [label].
  final String keywords;
  const RoleMenuItem(
    this.label,
    this.icon,
    this.group, {
    this.tab,
    this.page,
    this.keywords = '',
  });

  bool matches(String query) =>
      '$label $keywords'.toLowerCase().contains(query.toLowerCase());
}

List<RoleMenuItem> roleMenuItems(String role) {
  if (!['parent', 'student'].contains(role)) throw ArgumentError.value(role);
  // Assignments and Homework are separate entries for every role (client
  // request); Daily Lessons and All Grades are one tap away too.
  final work = [
    RoleMenuItem(
      'Homework',
      WorkKind.homework.icon,
      'LEARNING',
      page: () => const WorkListScreen(kind: WorkKind.homework),
      keywords: 'take-home due',
    ),
    RoleMenuItem(
      'Daily Lessons',
      Icons.menu_book_outlined,
      'LEARNING',
      page: role == 'parent'
          ? () => const parent.SubjectsScreen(
              feature: parent.ParentStudyFeature.lessons,
            )
          : () => const StudentLessonsScreen(),
      keywords: 'lesson topic objective summary',
    ),
    RoleMenuItem(
      'All Grades',
      Icons.table_chart_outlined,
      'LEARNING',
      page: () => const AllGradesScreen(),
      keywords: 'scores report card percent',
    ),
  ];
  final library = RoleMenuItem(
    'Resources',
    Icons.local_library_outlined,
    'LEARNING',
    page: () => const LibraryScreen(),
    keywords: 'library videos worksheets practice games reading',
  );
  final exemplars = RoleMenuItem(
    'Exemplar Library',
    Icons.star_outline,
    'LEARNING',
    page: () => const ExemplarLibraryScreen(),
    keywords: 'model answers standards teks objective saved my library',
  );
  return [
    const RoleMenuItem('Home', Icons.home_outlined, 'LEARNING', tab: 0),
    if (role == 'parent') ...[
      // Parent tabs: 0 Home, 1 Grades, 2 Messages, 3 Notifications, 4 More.
      RoleMenuItem(
        'My Students',
        Icons.people_outline,
        'LEARNING',
        page: () => const ChildsProfilesScreen(),
      ),
      RoleMenuItem(
        'Assignments',
        WorkKind.assignment.icon,
        'LEARNING',
        page: () => const WorkListScreen(kind: WorkKind.assignment),
        keywords: 'classwork due',
      ),
      ...work,
      library,
      exemplars,
      for (final feature in parent.ParentStudyFeature.values)
        if (feature != parent.ParentStudyFeature.lessons)
          RoleMenuItem(
            feature.title,
            feature.icon,
            'LEARNING',
            page: () => parent.SubjectsScreen(feature: feature),
          ),
      RoleMenuItem(
        'Learning Tips',
        Icons.lightbulb_outline,
        'LEARNING',
        page: () => const LearningTipsScreen(),
      ),
      RoleMenuItem(
        'Homework Help',
        Icons.support_outlined,
        'LEARNING',
        page: () => const HomeworkHelpScreen(),
      ),
    ] else ...[
      // Student tabs: 0 Home, 1 Assignments, 2 Grades, 3 Messages, 4 More.
      RoleMenuItem(
        'Subjects',
        Icons.school_outlined,
        'LEARNING',
        page: () => const SubjectsScreen(),
      ),
      RoleMenuItem(
        'Assignments',
        WorkKind.assignment.icon,
        'LEARNING',
        tab: 1,
        keywords: 'classwork due group work',
      ),
      ...work,
      library,
      exemplars,
      RoleMenuItem(
        'Assessments',
        Icons.quiz_outlined,
        'LEARNING',
        page: () => const StudentQuizMainScreen(),
      ),
      const RoleMenuItem('Grades', Icons.grading_outlined, 'LEARNING', tab: 2),
      RoleMenuItem(
        'Grades & Progress',
        Icons.insights_outlined,
        'LEARNING',
        page: () => const StudentGradingProgressScreen(),
      ),
      RoleMenuItem(
        'Class Resources',
        Icons.folder_shared_outlined,
        'LEARNING',
        page: () => const StudentResourcesScreen(),
        keywords: 'files from my teacher',
      ),
      RoleMenuItem(
        'Learning Tips',
        Icons.lightbulb_outline,
        'LEARNING',
        page: () => const LearningTipsScreen(),
        keywords: 'study advice',
      ),
      RoleMenuItem(
        'Homework Help',
        Icons.support_outlined,
        'LEARNING',
        page: () => const StudentHomeworkHelpScreen(),
      ),
      RoleMenuItem(
        'Achievements',
        Icons.workspace_premium_outlined,
        'LEARNING',
        page: () => const StudentAchievementsScreen(),
      ),
      RoleMenuItem(
        'Attendance',
        Icons.how_to_reg_outlined,
        'LEARNING',
        page: () => const StudentAttendanceScreen(),
      ),
      RoleMenuItem(
        'Academic Documents',
        Icons.folder_open_outlined,
        'LEARNING',
        page: () => const StudentAcademicNotesScreen(),
      ),
    ],
    RoleMenuItem(
      'Messages',
      Icons.chat_bubble_outline,
      'COMMUNICATION',
      tab: role == 'student' ? 3 : 2,
    ),
    if (role == 'student')
      RoleMenuItem(
        'Announcements',
        Icons.campaign_outlined,
        'COMMUNICATION',
        page: () => const StudentAnnouncementsScreen(),
      ),
    if (role == 'parent')
      RoleMenuItem(
        'Announcements',
        Icons.campaign_outlined,
        'COMMUNICATION',
        page: () => const ParentAnnouncementsScreen(),
      ),
    RoleMenuItem(
      'Notifications',
      Icons.notifications_none_outlined,
      'COMMUNICATION',
      page: () => const NotificationScreen(),
    ),
    RoleMenuItem(
      'How to use',
      Icons.help_outline,
      'ACCOUNT',
      page: () => AccessGuideScreen(role: role),
    ),
    RoleMenuItem(
      'Profile & settings',
      Icons.settings_outlined,
      'ACCOUNT',
      page: role == 'parent'
          ? () => const ParentProfileScreen()
          : () => const StudentProfileScreen(),
    ),
  ];
}

class RoleMenuDrawer extends ConsumerStatefulWidget {
  final String role;
  final int currentTab;
  final VoidCallback onClose;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<Widget> onOpenPage;
  const RoleMenuDrawer({
    super.key,
    required this.role,
    required this.currentTab,
    required this.onClose,
    required this.onSelectTab,
    required this.onOpenPage,
  });
  @override
  ConsumerState<RoleMenuDrawer> createState() => _RoleMenuDrawerState();
}

class _RoleMenuDrawerState extends ConsumerState<RoleMenuDrawer> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final name = ref.watch(authStateProvider)?.username.trim();
    final title = '${widget.role[0].toUpperCase()}${widget.role.substring(1)}';
    final username = name == null || name.isEmpty ? title : name;
    final items = roleMenuItems(
      widget.role,
    ).where((item) => item.matches(_query)).toList();
    return Drawer(
      width: (MediaQuery.sizeOf(context).width * .88).clamp(280.0, 360.0),
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(26)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 16, 12, 18),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.primaryMid,
                    child: Text(
                      username.characters.first.toUpperCase(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close menu',
                    onPressed: widget.onClose,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 21,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                key: ValueKey('${widget.role}-menu-search'),
                onChanged: (text) =>
                    setState(() => _query = text.trim().toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Find a tool',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final group in ['LEARNING', 'COMMUNICATION', 'ACCOUNT'])
                    if (items.any((item) => item.group == group)) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 20, 10, 8),
                        child: Text(
                          group,
                          style: const TextStyle(
                            fontSize: 10,
                            letterSpacing: 1.5,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ),
                      for (final item in items.where(
                        (item) => item.group == group,
                      ))
                        ListTile(
                          selected: item.tab == widget.currentTab,
                          selectedTileColor: AppColors.primaryMid.withValues(
                            alpha: .08,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          leading: Icon(
                            item.icon,
                            size: 21,
                            color: item.group == 'ACCOUNT'
                                ? AppColors.textSecondary
                                : AppColors.primaryMid,
                          ),
                          title: Text(
                            item.label,
                            style: const TextStyle(fontSize: 13),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            size: 17,
                          ),
                          onTap: () {
                            FocusScope.of(context).unfocus();
                            if (item.tab != null) {
                              widget.onSelectTab(item.tab!);
                            } else {
                              widget.onOpenPage(item.page!());
                            }
                          },
                        ),
                    ],
                  if (items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('No matching tools'),
                    ),
                ],
              ),
            ),
            const DrawerLogoutButton(),
          ],
        ),
      ),
    );
  }
}
