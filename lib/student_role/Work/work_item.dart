import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/utils/date_format.dart';

/// "Assignments" and "Homework" are one backend collection told apart by
/// `kind`. They are always shown under their own label, never mixed up.
enum WorkKind {
  assignment('Assignments', 'Assignment', Icons.assignment_outlined),
  homework('Homework', 'Homework', Icons.home_work_outlined);

  /// Section / menu label ("Assignments", "Homework").
  final String label;

  /// Label of one item ("Assignment", "Homework").
  final String singular;
  final IconData icon;
  const WorkKind(this.label, this.singular, this.icon);

  /// Rows without a kind were created as assignments.
  static WorkKind parse(dynamic value) =>
      value?.toString().toLowerCase() == 'homework'
      ? WorkKind.homework
      : WorkKind.assignment;

  String get apiValue => name;
}

/// Current / Upcoming / Previous, as the client asked for on the home pages.
enum WorkGroup {
  current('Current'),
  upcoming('Upcoming'),
  previous('Previous');

  final String label;
  const WorkGroup(this.label);
}

class WorkAttachment {
  final String name;
  final String url;
  const WorkAttachment(this.name, this.url);

  bool get isPdf =>
      name.toLowerCase().endsWith('.pdf') ||
      (Uri.tryParse(url)?.path.toLowerCase().endsWith('.pdf') ?? false);

  bool get isImage => RegExp(
    r'\.(png|jpe?g|gif|webp)$',
    caseSensitive: false,
  ).hasMatch(Uri.tryParse(url)?.path ?? name);

  IconData get icon => isPdf
      ? Icons.picture_as_pdf_outlined
      : isImage
      ? Icons.image_outlined
      : RegExp(r'\.docx?$', caseSensitive: false).hasMatch(name)
      ? Icons.description_outlined
      : Icons.attach_file;
}

class WorkLink {
  final String url;
  final String title;
  final bool isYoutube;
  const WorkLink({
    required this.url,
    required this.title,
    this.isYoutube = false,
  });

  static bool youtubeUrl(String url) {
    final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
    return host.endsWith('youtube.com') || host.endsWith('youtu.be');
  }
}

/// One assignment or homework item as students and parents see it.
class WorkItem {
  final String id;
  final WorkKind kind;
  final String title;
  final String description;
  final String classId;
  final String subject;
  final String? lessonId;
  final String? lessonTitle;
  final DateTime? lessonDate;
  final DateTime? assignedDate;
  final DateTime? dueDate;
  final List<WorkAttachment> attachments;
  final List<WorkLink> links;
  final bool archived;
  final int? pointsPossible;

  const WorkItem({
    required this.id,
    required this.kind,
    required this.title,
    this.description = '',
    this.classId = '',
    this.subject = '',
    this.lessonId,
    this.lessonTitle,
    this.lessonDate,
    this.assignedDate,
    this.dueDate,
    this.attachments = const [],
    this.links = const [],
    this.archived = false,
    this.pointsPossible,
  });

  static String _id(dynamic value) =>
      (value is Map ? value['_id'] ?? value['id'] : value)?.toString() ?? '';

  /// Parses a homework row. [subjects] maps class id → subject name for
  /// endpoints that do not populate `classId`.
  factory WorkItem.fromJson(
    Map<String, dynamic> json, {
    Map<String, String> subjects = const {},
  }) {
    final cls = json['classId'];
    final classId = _id(cls);
    final subject = cls is Map
        ? (cls['subject'] ?? cls['className'] ?? cls['name'] ?? '').toString()
        : '';
    final lesson = json['lessonId'];
    final files = json['file'] is List ? json['file'] as List : const [];
    final rawLinks = json['links'] is List ? json['links'] as List : const [];
    final links = <WorkLink>[];
    for (final link in rawLinks) {
      final url = (link is Map ? link['url'] : link)?.toString().trim() ?? '';
      final uri = Uri.tryParse(url);
      if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
        continue;
      }
      final title = link is Map ? link['title']?.toString().trim() ?? '' : '';
      links.add(
        WorkLink(
          url: url,
          title: title.isEmpty ? url : title,
          isYoutube:
              (link is Map && link['kind'] == 'youtube') ||
              WorkLink.youtubeUrl(url),
        ),
      );
    }
    final points = json['pointsPossible'];
    return WorkItem(
      id: _id(json),
      kind: WorkKind.parse(json['kind']),
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      classId: classId,
      subject: subject.isNotEmpty ? subject : (subjects[classId] ?? ''),
      lessonId: _id(lesson).isEmpty ? null : _id(lesson),
      lessonTitle: lesson is Map ? lesson['title']?.toString() : null,
      lessonDate: lesson is Map ? parseDate(lesson['lessonDate']) : null,
      assignedDate:
          parseDate(json['assignedDate']) ??
          parseDate(json['created_at'] ?? json['createdAt']),
      dueDate: parseDate(json['dueDate']),
      attachments: [
        for (final file in files)
          if (file is Map &&
              ((file['downloadUrl'] ?? file['url'])?.toString() ?? '')
                  .isNotEmpty)
            WorkAttachment(
              (file['filename']?.toString().trim().isNotEmpty ?? false)
                  ? file['filename'].toString()
                  : 'Attachment',
              (file['downloadUrl'] ?? file['url']).toString(),
            )
          else if (file is String && file.isNotEmpty)
            WorkAttachment('Attachment', file),
      ],
      links: links,
      archived: json['archived'] == true,
      pointsPossible: points is num ? points.toInt() : int.tryParse('$points'),
    );
  }

  WorkItem withLesson(String? title, DateTime? date) => WorkItem(
    id: id,
    kind: kind,
    title: this.title,
    description: description,
    classId: classId,
    subject: subject,
    lessonId: lessonId,
    lessonTitle: title ?? lessonTitle,
    lessonDate: date ?? lessonDate,
    assignedDate: assignedDate,
    dueDate: dueDate,
    attachments: attachments,
    links: links,
    archived: archived,
    pointsPossible: pointsPossible,
  );

  /// The date the item is filed under ("organized by date").
  DateTime? get date => assignedDate ?? dueDate;

  bool isPastDue(DateTime now) => dueDate != null && dueDate!.isBefore(now);

  /// Current: due within the next 7 days (or recently assigned without a due
  /// date). Upcoming: due later, or assigned for a future day. Previous: past
  /// due or archived.
  WorkGroup group(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (archived) return WorkGroup.previous;
    final due = dueDate;
    if (due != null) {
      final dueDay = DateTime(due.year, due.month, due.day);
      if (dueDay.isBefore(today)) return WorkGroup.previous;
      if (dueDay.difference(today).inDays > 7) return WorkGroup.upcoming;
      return WorkGroup.current;
    }
    final assigned = assignedDate;
    if (assigned == null) return WorkGroup.current;
    final assignedDay = DateTime(assigned.year, assigned.month, assigned.day);
    if (assignedDay.isAfter(today)) return WorkGroup.upcoming;
    if (today.difference(assignedDay).inDays > 14) return WorkGroup.previous;
    return WorkGroup.current;
  }

  /// "Due 12/28/2026" / "No due date".
  String get dueLabel =>
      dueDate == null ? 'No due date' : 'Due ${formatDate(dueDate)}';

  String get assignedLabel => 'Assigned ${formatDate(assignedDate)}';
}

/// Filters of the full Assignments / Homework list.
class WorkFilter {
  /// Null shows both kinds.
  final WorkKind? kind;
  final DateTime? from;
  final DateTime? to;
  final String? classId;
  final String? lessonId;
  final String query;

  const WorkFilter({
    this.kind,
    this.from,
    this.to,
    this.classId,
    this.lessonId,
    this.query = '',
  });

  bool get hasExtraFilters =>
      from != null ||
      to != null ||
      classId != null ||
      lessonId != null ||
      query.trim().isNotEmpty;

  WorkFilter copyWith({
    Object? kind = _keep,
    Object? from = _keep,
    Object? to = _keep,
    Object? classId = _keep,
    Object? lessonId = _keep,
    String? query,
  }) => WorkFilter(
    kind: kind == _keep ? this.kind : kind as WorkKind?,
    from: from == _keep ? this.from : from as DateTime?,
    to: to == _keep ? this.to : to as DateTime?,
    classId: classId == _keep ? this.classId : classId as String?,
    lessonId: lessonId == _keep ? this.lessonId : lessonId as String?,
    query: query ?? this.query,
  );

  static const _keep = Object();

  bool matches(WorkItem item) {
    if (kind != null && item.kind != kind) return false;
    if (classId != null && item.classId != classId) return false;
    if (lessonId != null && item.lessonId != lessonId) return false;
    final date = item.date;
    if (from != null) {
      final start = DateTime(from!.year, from!.month, from!.day);
      if (date == null || date.isBefore(start)) return false;
    }
    if (to != null) {
      final end = DateTime(to!.year, to!.month, to!.day + 1);
      if (date == null || !date.isBefore(end)) return false;
    }
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty) {
      final text = [
        item.title,
        item.description,
        item.subject,
        item.lessonTitle ?? '',
      ].join(' ').toLowerCase();
      if (!text.contains(q)) return false;
    }
    return true;
  }

  List<WorkItem> apply(List<WorkItem> items) => items.where(matches).toList();
}

/// Newest first by [WorkItem.date].
List<WorkItem> newestFirst(Iterable<WorkItem> items) {
  final list = items.toList();
  list.sort((a, b) {
    final x = a.date, y = b.date;
    if (x == null && y == null) return 0;
    if (x == null) return 1;
    if (y == null) return -1;
    return y.compareTo(x);
  });
  return list;
}

/// Soonest due first (items without a due date last).
List<WorkItem> soonestDueFirst(Iterable<WorkItem> items) {
  final list = items.toList();
  list.sort((a, b) {
    final x = a.dueDate, y = b.dueDate;
    if (x == null && y == null) return 0;
    if (x == null) return 1;
    if (y == null) return -1;
    return x.compareTo(y);
  });
  return list;
}

/// Splits [items] into Current / Upcoming / Previous.
Map<WorkGroup, List<WorkItem>> groupWork(List<WorkItem> items, DateTime now) {
  final groups = {for (final g in WorkGroup.values) g: <WorkItem>[]};
  for (final item in items) {
    groups[item.group(now)]!.add(item);
  }
  return groups;
}
