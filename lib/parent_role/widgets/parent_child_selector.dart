import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/data_avatar.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/childs_profiles_screen.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/models/child_profile.dart';
import 'package:opalmer_education/parent_role/providers/selected_child_provider.dart';

/// "ID 1234" label for a child's school ID, or null when it has none.
String? childSchoolIdLabel(ChildProfile child) {
  final id = child.schoolId?.trim() ?? '';
  return id.isEmpty ? null : 'ID $id';
}

/// Name and school ID of a linked child, e.g. "Maya · ID 1234".
class ChildNameWithId extends StatelessWidget {
  final ChildProfile child;
  final TextStyle? nameStyle;
  final Color? idColor;
  const ChildNameWithId({
    super.key,
    required this.child,
    this.nameStyle,
    this.idColor,
  });

  @override
  Widget build(BuildContext context) {
    final idLabel = childSchoolIdLabel(child);
    final style =
        nameStyle ??
        const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        );
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: child.name, style: style),
          if (idLabel != null)
            TextSpan(
              text: '  $idLabel',
              style: style.copyWith(
                fontSize: (style.fontSize ?? 15) - 3,
                fontWeight: FontWeight.w500,
                color: idColor ?? AppColors.textSecondary,
              ),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// The parent's single "which student" switcher. Every parent screen reads
/// [selectedChildProvider], so changing it here updates all of them.
class ParentChildSelector extends ConsumerWidget {
  /// White text for use on the purple app bar; dark text on light surfaces.
  final bool onDark;
  const ParentChildSelector({super.key, this.onDark = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final children = ref.watch(linkedChildrenProvider).valueOrNull ?? const [];
    final selected = ref.watch(selectedChildProvider);
    final fg = onDark ? Colors.white : AppColors.textPrimary;
    if (children.isEmpty || selected == null) {
      return const SizedBox.shrink();
    }
    return Semantics(
      button: true,
      label: 'Selected student ${selected.name}. Change student',
      child: InkWell(
        key: const ValueKey('parent-child-selector'),
        borderRadius: BorderRadius.circular(30),
        onTap: () => showParentChildPicker(context),
        child: Container(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
          decoration: BoxDecoration(
            color: onDark
                ? Colors.white.withValues(alpha: .14)
                : AppColors.primaryVeryLight,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: onDark
                  ? Colors.white.withValues(alpha: .28)
                  : AppColors.primaryMid.withValues(alpha: .18),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DataAvatar(url: selected.imageUrl, radius: 15),
              const SizedBox(width: 8),
              Flexible(
                child: ChildNameWithId(
                  child: selected,
                  nameStyle: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                  idColor: fg.withValues(alpha: .75),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.expand_more_rounded, size: 20, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet listing linked children; picking one changes the global
/// selection. Also offers "Manage students".
Future<void> showParentChildPicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => Consumer(
      builder: (context, ref, _) {
        final children =
            ref.watch(linkedChildrenProvider).valueOrNull ?? const [];
        final selectedId = ref.watch(selectedChildIdValueProvider);
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .7,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    'Select student',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                for (final child in children)
                  ListTile(
                    leading: DataAvatar(url: child.imageUrl, radius: 20),
                    title: ChildNameWithId(child: child),
                    subtitle: Text(child.gradeAge),
                    trailing: child.mongoId == selectedId
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.primaryMid,
                          )
                        : null,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      ref
                          .read(selectedChildIdProvider.notifier)
                          .select(child.mongoId!);
                      Navigator.pop(sheetContext);
                    },
                  ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.manage_accounts_outlined,
                    color: AppColors.primaryMid,
                  ),
                  title: const Text('Manage students'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ChildsProfilesScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Purple top bar of the parent shell holding the [ParentChildSelector].
class ParentChildAppBar extends ConsumerWidget {
  const ParentChildAppBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasChild = ref.watch(selectedChildProvider) != null;
    if (!hasChild) return const SizedBox.shrink();
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF741694), Color(0xFF9823BA)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Text(
                'Student',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: .8),
                ),
              ),
              const SizedBox(width: 10),
              const Flexible(child: ParentChildSelector(onDark: true)),
            ],
          ),
        ),
      ),
    );
  }
}
