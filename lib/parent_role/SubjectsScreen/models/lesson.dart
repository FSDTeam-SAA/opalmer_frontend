import '../../../core/services/download_client.dart';
import 'package:opalmer_education/core/utils/date_format.dart';

class Lesson {
  final String id;
  final String title;
  final String standard;
  final String objective;
  final String summary;

  /// Legacy free-text note. Shown only when [summary] is empty.
  final String note;
  final String documentUrl;
  final bool isArchived;

  /// US-formatted `lessonDate` (empty when the lesson has none).
  final String lessonDate;

  /// US-formatted `created_at` (empty when missing).
  final String createdAt;

  const Lesson({
    required this.id,
    this.title = '',
    this.standard = '',
    required this.objective,
    this.summary = '',
    required this.note,
    required this.documentUrl,
    required this.isArchived,
    this.lessonDate = '',
    required this.createdAt,
  });

  factory Lesson.fromJson(Map<String, dynamic> json) {
    return Lesson(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      title: _text(json['title']),
      standard: _text(json['standard']),
      objective: _text(json['objective']),
      summary: _text(json['summary']),
      note: _text(json['note']),
      documentUrl: _documentUrl(json['document']),
      isArchived: json['isArchived'] == true,
      lessonDate: _formatDate(json['lessonDate']) ?? '',
      createdAt: _formatDate(json['created_at'] ?? json['createdAt']) ?? '',
    );
  }

  /// Lesson summary, falling back to the legacy note.
  String get displaySummary => summary.isNotEmpty ? summary : note;

  /// Lesson date, falling back to the creation date.
  String get displayDate => lessonDate.isNotEmpty ? lessonDate : createdAt;

  /// Heading for lists: title, then objective (old lessons), then a default.
  String get displayTitle {
    if (title.isNotEmpty) return title;
    if (objective.isNotEmpty) return objective;
    return 'Untitled lesson';
  }

  String get documentTitle {
    if (documentUrl.isEmpty) return 'No document attached';

    final fileName = downloadFileName(documentUrl);
    if (fileName.isNotEmpty) return fileName;

    return 'Lesson document';
  }

  static String _text(dynamic value) =>
      value == null ? '' : value.toString().trim();

  static String _documentUrl(dynamic document) {
    if (document is Map) {
      return (document['downloadUrl'] ?? document['url'] ?? '').toString();
    }
    if (document is String) {
      return document;
    }
    return '';
  }

  static String? _formatDate(dynamic iso) {
    if (iso == null) return null;
    final formatted = formatDate(iso, fallback: '');
    return formatted.isEmpty ? null : formatted;
  }
}
