import 'package:material_ui/material_ui.dart';
import '../../teacher_role/navigation/teacher_menu.dart';
import '../navigation/role_menu.dart';
import '../navigation/role_navigation.dart';

/// Where the user chose to go from the menu opened on a pushed page.
class _MenuChoice {
  final int? tab;
  final Widget? page;
  const _MenuChoice.tab(this.tab) : page = null;
  const _MenuChoice.page(this.page) : tab = null;
}

/// The same role menu the dashboard drawer shows (parent, student, teacher),
/// reachable from every pushed page so no one has to go Home first.
///
/// Choosing an item closes the open pages and goes straight to that section:
/// a bottom-bar tab is selected, any other section opens over the dashboard.
Future<void> openRoleMenu(BuildContext context) async {
  final role = roleNavigation.role;
  if (!const ['parent', 'student', 'teacher'].contains(role) ||
      !roleNavigation.available ||
      roleNavigation.dialogOpen) {
    return;
  }
  FocusScope.of(context).unfocus();
  final choice = await showGeneralDialog<_MenuChoice>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Close menu',
    barrierColor: const Color(0xFF21172C).withValues(alpha: 0.42),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, _) {
      void close([_MenuChoice? value]) =>
          Navigator.of(dialogContext).pop(value);
      return Align(
        alignment: Alignment.centerLeft,
        child: role == 'teacher'
            ? Drawer(
                width: (MediaQuery.sizeOf(dialogContext).width * 0.88).clamp(
                  280.0,
                  360.0,
                ),
                backgroundColor: Colors.white,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.horizontal(
                    right: Radius.circular(26),
                  ),
                ),
                child: TeacherMenuScreen(
                  inDrawer: true,
                  currentTab: -1,
                  onClose: close,
                  onSelectTab: (tab) => close(_MenuChoice.tab(tab)),
                  onOpenPage: (page) => close(_MenuChoice.page(page)),
                ),
              )
            : RoleMenuDrawer(
                role: role!,
                currentTab: -1,
                onClose: close,
                onSelectTab: (tab) => close(_MenuChoice.tab(tab)),
                onOpenPage: (page) => close(_MenuChoice.page(page)),
              ),
      );
    },
    transitionBuilder: (_, animation, _, child) => SlideTransition(
      position: Tween(
        begin: const Offset(-1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    ),
  );
  if (choice == null) return;
  await roleNavigation.goTo(tab: choice.tab, page: choice.page);
}

/// "Menu" action shown next to Home on every pushed page header.
class AppMenuButton extends StatelessWidget {
  final Color? color;
  const AppMenuButton({super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: roleNavigation.changed,
      builder: (context, _, _) {
        if (!roleNavigation.available ||
            !const [
              'parent',
              'student',
              'teacher',
            ].contains(roleNavigation.role)) {
          return const SizedBox.shrink();
        }
        return IconButton(
          key: const ValueKey('app-menu-button'),
          tooltip: 'Menu',
          onPressed: () => openRoleMenu(context),
          color: color,
          icon: const Icon(Icons.menu_rounded),
        );
      },
    );
  }
}
