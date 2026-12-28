import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/parent_children_provider.dart';
import 'providers/selected_child_provider.dart';
import '../core/widgets/app_back_button.dart';
import '../core/navigation/role_menu.dart';
import '../core/providers/notification_provider.dart';
import 'package:opalmer_education/chat/models/chat_role.dart';
import 'package:opalmer_education/chat/screens/chat_dashboard.dart';
import 'package:opalmer_education/notification/notification.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/add_child.dart';
import 'package:opalmer_education/parent_role/parent_bottom_navigation_bar.dart';
import 'package:opalmer_education/parent_role/ParentHomeDashboard/parent_home_dashboard.dart';
import 'package:opalmer_education/parent_role/More/parent_more_screen.dart';
import 'package:opalmer_education/parent_role/SelectStudent/select_student_screen.dart';
import 'package:opalmer_education/parent_role/SubjectsScreen/subjects_screen.dart';
import 'package:opalmer_education/parent_role/widgets/parent_child_selector.dart';

/// Parent app: Home, Grades, Messages, Notifications, More.
///
/// The selected student ([selectedChildProvider]) is shown in the top bar and
/// read by every parent screen. A parent with several children who has not
/// picked one yet sees "Select student" first; one child is auto-selected.
/// A parent with no linked students sees the Link Student form first.
class ParentMainShell extends ConsumerStatefulWidget {
  const ParentMainShell({super.key});

  @override
  ConsumerState<ParentMainShell> createState() => _ParentMainShellState();
}

class _ParentMainShellState extends ConsumerState<ParentMainShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _currentIndex = ParentTab.home;

  void _selectTab(int index) {
    if (index == ParentTab.home || index == ParentTab.grades) {
      ref.read(parentChildrenRevisionProvider.notifier).state++;
    }
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    // Wait for the saved choice and the first children list so a parent with
    // several children does not see Home flash before "Select student".
    final restored = ref.watch(selectedChildIdProvider).restored;
    final childrenAsync = ref.watch(linkedChildrenProvider);
    final waitingForChildren =
        childrenAsync.isLoading && (childrenAsync.valueOrNull?.isEmpty ?? true);
    if (!restored || waitingForChildren) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (ref.watch(parentNeedsFirstLinkProvider)) {
      return ParentLinkStudentScreen(
        onLater: () =>
            ref.read(parentLinkPromptDismissedProvider.notifier).state = true,
      );
    }
    if (ref.watch(parentNeedsChildSelectionProvider)) {
      return const SelectStudentScreen();
    }
    final selectedChild = ref.watch(selectedChildProvider);
    final hasChild = selectedChild != null;
    final selectedId = selectedChild?.mongoId;
    if (selectedId != null &&
        ref.watch(selectedChildIdProvider).childId != selectedId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(selectedChildIdProvider.notifier).select(selectedId);
        }
      });
    }

    final List<Widget> pages = [
      ParentHomeDashboard(
        onOpenMenu: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      const SubjectsScreen(feature: ParentStudyFeature.grades),
      const ChatDashboard(role: ChatRole.parent),
      const NotificationScreen(),
      const ParentMoreScreen(),
    ];

    return Scaffold(
      key: _scaffoldKey,
      drawer: RoleMenuDrawer(
        role: 'parent',
        currentTab: _currentIndex,
        onClose: () => _scaffoldKey.currentState?.closeDrawer(),
        onSelectTab: (index) {
          _scaffoldKey.currentState?.closeDrawer();
          _selectTab(index);
        },
        onOpenPage: (page) {
          _scaffoldKey.currentState?.closeDrawer();
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
        },
      ),
      body: AppShellRoot(
        role: 'parent',
        onHome: () => _selectTab(ParentTab.home),
        onSelectTab: _selectTab,
        child: Column(
          children: [
            const ParentChildAppBar(),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: hasChild,
                child: IndexedStack(index: _currentIndex, children: pages),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: ParentBottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _selectTab,
        unreadNotifications: ref.watch(unreadNotificationCountProvider),
      ),
    );
  }
}
