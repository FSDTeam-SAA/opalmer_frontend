import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/data_avatar.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/childs_profiles_screen.dart';
import 'package:opalmer_education/parent_role/providers/selected_child_provider.dart';
import 'package:opalmer_education/parent_role/widgets/parent_child_overview_card.dart';
import 'package:opalmer_education/parent_role/widgets/parent_child_selector.dart';
import 'package:opalmer_education/parent_role/widgets/parent_page_header.dart';

/// "My Student": profile of the selected child with their school ID,
/// overview (grades, behavior, assignments) and links to switch or manage.
class ParentStudentProfileScreen extends ConsumerWidget {
  const ParentStudentProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    final children = ref.watch(linkedChildrenProvider);
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: SafeArea(
        child: ResponsiveBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ParentPageHeader(title: 'My Student', showSelector: false),
              Expanded(
                child: child == null
                    ? Center(
                        child: children.isLoading
                            ? const CircularProgressIndicator()
                            : TextButton(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        const ChildsProfilesScreen(),
                                  ),
                                ),
                                child: const Text('Link a student'),
                              ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        children: [
                          const _ProfileHeader(),
                          const SizedBox(height: 16),
                          ParentChildOverviewCard(
                            key: ValueKey('profile-${child.mongoId}'),
                            childId: child.mongoId!,
                            childName: child.name,
                            avatarUrl: child.imageUrl,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ChildsProfilesScreen(),
                              ),
                            ),
                            icon: const Icon(Icons.manage_accounts_outlined),
                            label: const Text('Manage linked students'),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileHeader extends ConsumerWidget {
  const _ProfileHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider)!;
    final many =
        (ref.watch(linkedChildrenProvider).valueOrNull?.length ?? 0) > 1;
    final idLabel = childSchoolIdLabel(child);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primaryMid.withValues(alpha: .12)),
      ),
      child: Row(
        children: [
          DataAvatar(url: child.imageUrl, radius: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  child.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  idLabel == null ? 'Student ID not set' : 'Student $idLabel',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryMid,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  child.gradeAge,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (many)
            IconButton(
              tooltip: 'Switch student',
              onPressed: () => showParentChildPicker(context),
              icon: const Icon(
                Icons.swap_horiz_rounded,
                color: AppColors.primaryMid,
              ),
            ),
        ],
      ),
    );
  }
}
