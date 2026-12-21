import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:material_ui/material_ui.dart';

/// Parent tabs, in bottom-bar order.
abstract final class ParentTab {
  static const home = 0;
  static const grades = 1;
  static const messages = 2;
  static const notifications = 3;
  static const more = 4;
}

class ParentBottomNavigationBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  /// Unread notifications, shown as a badge on the Notifications tab.
  final int unreadNotifications;

  const ParentBottomNavigationBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.unreadNotifications = 0,
  });

  static const Color _activeColor = Color(0xFF871DAD);
  static const Color _inactiveColor = Color(0xFF666666);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            offset: const Offset(0, -2),
            blurRadius: 10,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: ResponsiveBody(
          maxWidth: 640,
          child: SizedBox(
            height: 70,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  label: 'Home',
                  index: ParentTab.home,
                ),
                _buildNavItem(
                  icon: Icons.grading_outlined,
                  activeIcon: Icons.grading,
                  label: 'Grades',
                  index: ParentTab.grades,
                ),
                _buildNavItem(
                  icon: Icons.chat_bubble_outline_rounded,
                  activeIcon: Icons.chat_bubble_rounded,
                  label: 'Messages',
                  index: ParentTab.messages,
                ),
                _buildNavItem(
                  icon: Icons.notifications_none_rounded,
                  activeIcon: Icons.notifications_rounded,
                  label: 'Notifications',
                  index: ParentTab.notifications,
                  badge: unreadNotifications,
                ),
                _buildNavItem(
                  icon: Icons.menu_rounded,
                  activeIcon: Icons.menu_open_rounded,
                  label: 'More',
                  index: ParentTab.more,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required int index,
    int badge = 0,
  }) {
    final bool isSelected = currentIndex == index;
    final color = isSelected ? _activeColor : _inactiveColor;

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: badge > 0 ? '$label, $badge unread' : label,
        child: GestureDetector(
          onTap: () => onTap(index),
          behavior: HitTestBehavior.opaque,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Badge(
                isLabelVisible: badge > 0,
                label: Text(badge > 99 ? '99+' : '$badge'),
                backgroundColor: _activeColor,
                child: Icon(
                  isSelected ? activeIcon : icon,
                  size: 24,
                  color: color,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4.0),
                child: isSelected
                    ? Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: _activeColor,
                        ),
                      )
                    : const SizedBox(height: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
