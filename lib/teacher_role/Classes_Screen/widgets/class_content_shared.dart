import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/models/student_models.dart';
import '../../../core/utils/date_format.dart';

/// The four sections of a class (client: "Daily Lessons, Assignments,
/// Homework, Assessments"). Labels are used verbatim everywhere.
enum ClassSection {
  lessons('Daily Lessons', 'Add lesson', Icons.today_outlined),
  assignments('Assignments', 'Add assignment', Icons.assignment_outlined),
  homework('Homework', 'Add homework', Icons.home_work_outlined),
  assessments('Assessments', 'Add assessment', Icons.quiz_outlined);

  final String label;
  final String addLabel;
  final IconData icon;
  const ClassSection(this.label, this.addLabel, this.icon);
}

/// `assignment` or `homework`; rows saved before kinds existed are assignments.
String workKind(Map row) =>
    row['kind']?.toString() == HomeworkModel.kindHomework
    ? HomeworkModel.kindHomework
    : HomeworkModel.kindAssignment;

String workKindLabel(String kind) =>
    kind == HomeworkModel.kindHomework ? 'Homework' : 'Assignment';

/// The automatically populated date of an assignment/homework row.
DateTime? workDate(Map row) =>
    parseDate(row['assignedDate']) ??
    parseDate(row['created_at'] ?? row['createdAt']);

/// The lesson day (falls back to the created date for older lessons).
DateTime? lessonDay(Map lesson) =>
    parseDate(lesson['lessonDate']) ??
    parseDate(lesson['created_at'] ?? lesson['createdAt']);

/// Lesson summary, or the legacy note when there is no summary.
String lessonSummaryText(Map lesson) {
  final summary = lesson['summary']?.toString().trim() ?? '';
  return summary.isNotEmpty ? summary : (lesson['note']?.toString() ?? '');
}

String idOf(dynamic value) =>
    (value is Map ? value['_id'] : value)?.toString() ?? '';

/// Newest first by [date], stable for equal dates.
List<Map<String, dynamic>> sortNewestFirst(
  Iterable<dynamic> rows,
  DateTime? Function(Map row) date,
) {
  final list = rows
      .whereType<Map>()
      .map((row) => Map<String, dynamic>.from(row))
      .toList();
  final epoch = DateTime.fromMillisecondsSinceEpoch(0);
  list.sort((a, b) => (date(b) ?? epoch).compareTo(date(a) ?? epoch));
  return list;
}

/// Opens a web link (YouTube, worksheet, resource) outside the app.
Future<void> openExternalLink(BuildContext context, String url) async {
  final uri = Uri.tryParse(url.trim());
  final messenger = ScaffoldMessenger.maybeOf(context);
  var opened = false;
  if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
  }
  if (!opened) {
    messenger?.showSnackBar(
      const SnackBar(content: Text('This link could not be opened.')),
    );
  }
}

String linkLabel(HomeworkLink link) {
  if (link.title.trim().isNotEmpty) return link.title.trim();
  final uri = Uri.tryParse(link.url);
  if (link.isYoutube) return 'YouTube video';
  return uri?.host.isNotEmpty == true ? uri!.host : link.url;
}

/// Tappable chips for links; YouTube links get a red play icon.
class ContentLinkChips extends StatelessWidget {
  final List<HomeworkLink> links;
  final void Function(HomeworkLink link)? onRemove;
  const ContentLinkChips({super.key, required this.links, this.onRemove});

  @override
  Widget build(BuildContext context) {
    if (links.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: links.map((link) {
        final avatar = Icon(
          link.isYoutube ? Icons.play_circle_fill : Icons.link,
          color: link.isYoutube ? Colors.red : const Color(0xFF871DAD),
          size: 20,
        );
        final label = Text(
          linkLabel(link),
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12.5),
        );
        if (onRemove != null) {
          return InputChip(
            avatar: avatar,
            label: label,
            tooltip: link.url,
            onPressed: () => openExternalLink(context, link.url),
            onDeleted: () => onRemove!(link),
          );
        }
        return ActionChip(
          avatar: avatar,
          label: label,
          tooltip: link.url,
          onPressed: () => openExternalLink(context, link.url),
        );
      }).toList(),
    );
  }
}

/// Small coloured label ("Assignment", "Homework", "Archived", "Late").
class ContentBadge extends StatelessWidget {
  final String text;
  final Color color;
  const ContentBadge(this.text, {super.key, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

const kAssignmentColor = Color(0xFF3F7FBF);
const kHomeworkColor = Color(0xFFB8641E);

Color workKindColor(String kind) =>
    kind == HomeworkModel.kindHomework ? kHomeworkColor : kAssignmentColor;

/// Header line between days in date-organized lists.
class DateHeader extends StatelessWidget {
  final DateTime? date;
  const DateHeader(this.date, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 6),
    child: Row(
      children: [
        const Icon(Icons.event_outlined, size: 16, color: Colors.black54),
        const SizedBox(width: 6),
        Text(
          date == null ? 'No date' : formatDate(date),
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: Colors.black54,
          ),
        ),
        const SizedBox(width: 8),
        const Expanded(child: Divider()),
      ],
    ),
  );
}

bool sameDay(DateTime? a, DateTime? b) =>
    a != null &&
    b != null &&
    a.year == b.year &&
    a.month == b.month &&
    a.day == b.day;
