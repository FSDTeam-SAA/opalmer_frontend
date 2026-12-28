import 'package:material_ui/material_ui.dart';
import '../core/widgets/app_back_button.dart';
import '../core/navigation/role_menu.dart';
import 'package:opalmer_education/student_role/StudentHomeDashboard/student_home_dashboard.dart';
import 'package:opalmer_education/student_role/widgets/student_bottom_navbar.dart';
import 'package:opalmer_education/student_role/Subjects/student_homework_screen.dart';
import 'package:opalmer_education/student_role/Grades/student_grades_screen.dart';
import 'package:opalmer_education/student_role/More/student_more_screen.dart';
import 'package:opalmer_education/chat/models/chat_role.dart';
import 'package:opalmer_education/chat/screens/chat_dashboard.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/providers/navigation_provider.dart';

class StudentMainShell extends ConsumerStatefulWidget {
  const StudentMainShell({super.key});

  @override
  ConsumerState<StudentMainShell> createState() => _StudentMainShellState();
}

class _StudentMainShellState extends ConsumerState<StudentMainShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(studentTabIndexProvider);

    // Tabs: 0 Home, 1 Assignments, 2 Grades, 3 Messages, 4 More.
    final List<Widget> pages = [
      StudentHomeDashboard(
        onOpenMenu: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      const StudentHomeworkScreen(),
      const StudentGradesScreen(),
      const ChatDashboard(role: ChatRole.student),
      const StudentMoreScreen(),
    ];

    return Scaffold(
      key: _scaffoldKey,
      drawer: RoleMenuDrawer(
        role: 'student',
        currentTab: currentIndex,
        onClose: () => _scaffoldKey.currentState?.closeDrawer(),
        onSelectTab: (index) {
          _scaffoldKey.currentState?.closeDrawer();
          ref.read(studentTabIndexProvider.notifier).state = index;
        },
        onOpenPage: (page) {
          _scaffoldKey.currentState?.closeDrawer();
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
        },
      ),
      body: AppShellRoot(
        role: 'student',
        onHome: () => ref.read(studentTabIndexProvider.notifier).state = 0,
        onSelectTab: (index) =>
            ref.read(studentTabIndexProvider.notifier).state = index,
        child: IndexedStack(index: currentIndex, children: pages),
      ),
      bottomNavigationBar: StudentBottomNavigationBar(
        currentIndex: currentIndex,
        onTap: (index) {
          ref.read(studentTabIndexProvider.notifier).state = index;
        },
      ),
    );
  }
}
