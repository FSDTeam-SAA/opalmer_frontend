import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'parent_child_selector.dart';

/// Header for parent pages: back button (when there is a page to go back
/// to), title, and the shared student selector underneath.
class ParentPageHeader extends StatelessWidget {
  final String title;

  /// Defaults to showing the selector only on pushed pages; shell tabs
  /// already have it in the shell's top bar.
  final bool? showSelector;
  const ParentPageHeader({super.key, required this.title, this.showSelector});

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppPageHeader(
            children: [
              if (canPop) ...[
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryMid,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_back,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
              ],
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          if (showSelector ?? canPop) ...[
            const SizedBox(height: 12),
            const ParentChildSelector(),
          ],
        ],
      ),
    );
  }
}
