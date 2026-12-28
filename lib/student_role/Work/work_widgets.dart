import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'work_item.dart';

const Color kAssignmentColor = AppColors.primaryMid;
const Color kHomeworkColor = Color(0xFF258679);
const Color kLateColor = Color(0xFFD9534F);

Color workKindColor(WorkKind kind) =>
    kind == WorkKind.homework ? kHomeworkColor : kAssignmentColor;

/// Small "Assignment" / "Homework" label so the two are never confused.
class WorkKindBadge extends StatelessWidget {
  final WorkKind kind;
  const WorkKindBadge(this.kind, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = workKindColor(kind);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(kind.icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            kind.singular,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// One assignment / homework row: title, class, lesson and dates.
class WorkItemTile extends StatelessWidget {
  final WorkItem item;
  final VoidCallback? onTap;
  final DateTime? now;
  const WorkItemTile({super.key, required this.item, this.onTap, this.now});

  @override
  Widget build(BuildContext context) {
    final pastDue = item.isPastDue(now ?? DateTime.now()) && !item.archived;
    final details = [
      if (item.subject.isNotEmpty) item.subject,
      if ((item.lessonTitle ?? '').isNotEmpty) 'Lesson: ${item.lessonTitle}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: ValueKey('work-item-${item.id}'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title.isEmpty ? item.kind.singular : item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    WorkKindBadge(item.kind),
                  ],
                ),
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    details,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _DateText(
                      icon: Icons.event_note_outlined,
                      text: item.assignedLabel,
                    ),
                    _DateText(
                      icon: Icons.event_available_outlined,
                      text: item.dueLabel,
                      color: pastDue ? kLateColor : null,
                    ),
                    if (pastDue)
                      const _DateText(
                        icon: Icons.schedule,
                        text: 'Past due',
                        color: kLateColor,
                      ),
                    if (item.attachments.isNotEmpty || item.links.isNotEmpty)
                      _DateText(
                        icon: Icons.attach_file,
                        text:
                            '${item.attachments.length + item.links.length} resource${item.attachments.length + item.links.length == 1 ? '' : 's'}',
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DateText extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;
  const _DateText({required this.icon, required this.text, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colors.grey.shade600;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: c,
              fontWeight: color == null ? FontWeight.w500 : FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
