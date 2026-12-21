import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/data_avatar.dart';
import 'package:opalmer_education/core/widgets/pressable_card.dart';
import 'package:opalmer_education/parent_role/providers/selected_child_provider.dart';
import 'package:opalmer_education/parent_role/widgets/parent_child_selector.dart';

/// Shown after a parent with several children signs in and no student was
/// chosen before. Picking one selects it for every parent screen.
class SelectStudentScreen extends ConsumerWidget {
  /// Called after a student is picked (e.g. to pop a pushed route). The
  /// parent shell does not need it: it rebuilds once a child is selected.
  final VoidCallback? onSelected;
  const SelectStudentScreen({super.key, this.onSelected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final children = ref.watch(linkedChildrenProvider).valueOrNull ?? const [];
    final selectedId = ref.watch(selectedChildIdValueProvider);
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: SafeArea(
        child: ResponsiveBody(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
            children: [
              const Icon(
                Icons.family_restroom_outlined,
                size: 48,
                color: AppColors.primaryMid,
              ),
              const SizedBox(height: 16),
              const Text(
                'Select student',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Choose whose grades, assignments and messages to see. '
                'You can switch anytime from the top of the app.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 28),
              for (final child in children)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: PressableCard(
                    onTap: () {
                      ref
                          .read(selectedChildIdProvider.notifier)
                          .select(child.mongoId!);
                      onSelected?.call();
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: child.mongoId == selectedId
                              ? AppColors.primaryMid
                              : AppColors.primaryMid.withValues(alpha: .12),
                        ),
                      ),
                      child: Row(
                        children: [
                          DataAvatar(url: child.imageUrl, radius: 24),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ChildNameWithId(child: child),
                                const SizedBox(height: 2),
                                Text(
                                  child.gradeAge,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.primaryMid,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
