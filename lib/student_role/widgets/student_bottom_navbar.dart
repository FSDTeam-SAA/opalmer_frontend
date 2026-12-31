import 'package:opalmer_education/core/widgets/whole_word_text.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';

class StudentBottomNavigationBar extends StatelessWidget {
  final int currentIndex;
  final Function(int) onTap;

  const StudentBottomNavigationBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: ResponsiveBody(
          maxWidth: 640,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildNavItem(0, Icons.home_outlined, Icons.home, "Home"),
                _buildNavItem(
                  1,
                  Icons.assignment_outlined,
                  Icons.assignment,
                  "Assignments",
                ),
                _buildNavItem(
                  2,
                  Icons.grading_outlined,
                  Icons.grading,
                  "Grades",
                ),
                _buildNavItem(
                  3,
                  Icons.chat_bubble_outline_rounded,
                  Icons.chat_bubble_rounded,
                  "Messages",
                ),
                _buildNavItem(
                  4,
                  Icons.menu_rounded,
                  Icons.menu_open_rounded,
                  "More",
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    int index,
    IconData outlineIcon,
    IconData filledIcon,
    String label,
  ) {
    final bool isSelected = currentIndex == index;
    final Color color = isSelected
        ? AppColors.primaryMid
        : Colors.grey.shade400;

    return Expanded(
      child: GestureDetector(
        onTap: () => onTap(index),
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isSelected ? filledIcon : outlineIcon, color: color, size: 26),
            if (isSelected) ...[
              const SizedBox(height: 4),
              WholeWordText(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
