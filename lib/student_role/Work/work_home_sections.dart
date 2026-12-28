import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'work_item.dart';
import 'work_item_detail_screen.dart';
import 'work_list_screen.dart';
import 'work_repository.dart';
import 'work_widgets.dart';

/// Dedicated "Assignments" and "Homework" sections for the parent and
/// student home pages: current and upcoming items with due dates, counts for
/// Current / Upcoming / Previous and a "View all" link to the full list.
class WorkHomeSections extends ConsumerWidget {
  final EdgeInsetsGeometry padding;

  /// Items shown per section before "View all".
  final int maxItems;
  const WorkHomeSections({
    super.key,
    this.padding = const EdgeInsets.symmetric(horizontal: 24),
    this.maxItems = 3,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final studentId = ref.watch(workStudentIdProvider);
    final async = studentId.isEmpty
        ? const AsyncValue<WorkData>.data(WorkData())
        : ref.watch(workDataProvider(studentId));
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final kind in WorkKind.values) ...[
            _WorkSection(
              kind: kind,
              async: async,
              studentId: studentId,
              isParent: ref.watch(workIsParentProvider),
              maxItems: maxItems,
            ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

class _WorkSection extends StatelessWidget {
  final WorkKind kind;
  final AsyncValue<WorkData> async;
  final String studentId;
  final bool isParent;
  final int maxItems;
  const _WorkSection({
    required this.kind,
    required this.async,
    required this.studentId,
    required this.isParent,
    required this.maxItems,
  });

  void _openList(BuildContext context, [WorkGroup? group]) =>
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => WorkListScreen(kind: kind, initialGroup: group),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final color = workKindColor(kind);
    final now = DateTime.now();
    final data = async.valueOrNull;
    final groups = data == null ? null : groupWork(data.ofKind(kind), now);
    final open = groups == null
        ? const <WorkItem>[]
        : soonestDueFirst([
            ...groups[WorkGroup.current]!,
            ...groups[WorkGroup.upcoming]!,
          ]);
    final lower = kind.label.toLowerCase();

    Widget body;
    if (data == null && async.isLoading) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (data == null && async.hasError) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          ApiClient.errorMessage(
            async.error!,
            fallback: 'Could not load $lower.',
          ),
          style: TextStyle(color: Colors.grey.shade600),
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final group in WorkGroup.values)
                ActionChip(
                  key: ValueKey('home-${kind.name}-${group.name}'),
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    '${group.label} ${groups?[group]?.length ?? 0}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: () => _openList(context, group),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (open.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                kind == WorkKind.homework
                    ? 'No homework assigned right now.'
                    : 'No current assignments.',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            )
          else
            for (final item in open.take(maxItems))
              WorkItemTile(
                item: item,
                now: now,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => WorkItemDetailScreen(
                      homeworkId: item.id,
                      initial: item,
                      childId: isParent ? studentId : null,
                    ),
                  ),
                ),
              ),
        ],
      );
    }

    return Container(
      key: ValueKey('home-section-${kind.name}'),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(kind.icon, color: color, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  kind.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              TextButton(
                key: ValueKey('home-view-all-${kind.name}'),
                onPressed: () => _openList(context),
                child: Text(
                  'View all',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
          body,
        ],
      ),
    );
  }
}
