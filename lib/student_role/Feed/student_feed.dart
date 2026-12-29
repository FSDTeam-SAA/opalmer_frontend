import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/constants/api_constants.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/services/resource_content_service.dart';
import 'package:opalmer_education/core/widgets/announcement_attachments.dart';

String? _name(dynamic ref, List<String> keys) {
  if (ref is! Map) return null;
  for (final key in keys) {
    final value = ref[key]?.toString().trim();
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}

DateTime? _date(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString())?.toLocal();

class FeedAnnouncement {
  final String id;
  final String title;
  final String message;
  final DateTime? createdAt;
  final String? className;
  final String? teacherName;

  /// PDFs, images, documents, audio files and voice notes.
  final List<AnnouncementAttachment> attachments;

  const FeedAnnouncement({
    required this.id,
    required this.title,
    required this.message,
    this.createdAt,
    this.className,
    this.teacherName,
    this.attachments = const [],
  });

  factory FeedAnnouncement.fromJson(Map<String, dynamic> json) =>
      FeedAnnouncement(
        id: json['_id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        message: json['message']?.toString() ?? '',
        createdAt: _date(json['createdAt']),
        className: _name(json['classId'], ['className', 'name', 'subject']),
        teacherName: _name(json['teacherId'], ['username', 'name']),
        attachments: AnnouncementAttachment.listFrom(json['attachments']),
      );
}

enum FeedResourceKind { pdf, video, image, link, file }

class FeedResource {
  final String id;
  final String title;
  final FeedResourceKind kind;
  final String url;
  final String? filename;
  final DateTime? createdAt;
  final String? className;
  final String? homeworkTitle;

  /// Newer Homework Help posts: written text, several links and files.
  final String description;
  final List<ResourceLink> links;
  final List<ResourceAttachment> files;
  final dynamic date;

  const FeedResource({
    required this.id,
    required this.title,
    required this.kind,
    required this.url,
    this.filename,
    this.createdAt,
    this.className,
    this.homeworkTitle,
    this.description = '',
    this.links = const [],
    this.files = const [],
    this.date,
  });

  /// True when the post has more than a single file or link to open.
  bool get hasDetails =>
      description.trim().isNotEmpty || links.length + files.length > 1;

  factory FeedResource.fromJson(Map<String, dynamic> json) {
    final type = json['type']?.toString().toLowerCase() ?? '';
    final url = json['url']?.toString() ?? '';
    final filename = json['filename']?.toString();
    return FeedResource(
      id: json['_id']?.toString() ?? '',
      title: (json['title']?.toString().trim().isNotEmpty ?? false)
          ? json['title'].toString()
          : (filename ?? 'Resource'),
      kind: kindOf(type, filename ?? url),
      url: url,
      filename: filename,
      createdAt: _date(json['createdAt']),
      className: _name(json['classId'], ['name', 'className', 'subject']),
      homeworkTitle: _name(json['homework'], ['title']),
      description: json['description']?.toString() ?? '',
      links: ResourceLink.listFrom(json['links']),
      files: ResourceAttachment.listFrom(json['files']),
      date: json['date'] ?? json['createdAt'],
    );
  }

  /// Uses the server's `type`, falling back to the file extension.
  static FeedResourceKind kindOf(String type, String name) {
    for (final kind in FeedResourceKind.values) {
      if (kind.name == type) return kind;
    }
    final lower = name.toLowerCase().split('?').first;
    if (lower.endsWith('.pdf')) return FeedResourceKind.pdf;
    if (RegExp(r'\.(mp4|mov|webm|m4v|avi)$').hasMatch(lower) ||
        lower.contains('youtube.com') ||
        lower.contains('youtu.be') ||
        lower.contains('vimeo.com')) {
      return FeedResourceKind.video;
    }
    if (RegExp(r'\.(png|jpe?g|gif|webp|heic)$').hasMatch(lower)) {
      return FeedResourceKind.image;
    }
    if (lower.startsWith('http')) return FeedResourceKind.link;
    return FeedResourceKind.file;
  }

  String get label => switch (kind) {
    FeedResourceKind.pdf => 'PDF',
    FeedResourceKind.video => 'Video',
    FeedResourceKind.image => 'Image',
    FeedResourceKind.link => 'Link',
    FeedResourceKind.file => 'File',
  };

  IconData get icon => switch (kind) {
    FeedResourceKind.pdf => Icons.picture_as_pdf_outlined,
    FeedResourceKind.video => Icons.play_circle_outline,
    FeedResourceKind.image => Icons.image_outlined,
    FeedResourceKind.link => Icons.link,
    FeedResourceKind.file => Icons.insert_drive_file_outlined,
  };

  Color get color => switch (kind) {
    FeedResourceKind.pdf => const Color(0xFFD9534F),
    FeedResourceKind.video => const Color(0xFF4A90E2),
    FeedResourceKind.image => const Color(0xFF4AA678),
    FeedResourceKind.link => const Color(0xFF871DAD),
    FeedResourceKind.file => const Color(0xFF666666),
  };
}

/// Student feeds (contract §2). A student calls them without `studentId`;
/// the server defaults to the signed-in student.
class StudentFeedService {
  final ApiClient _apiClient;
  StudentFeedService([ApiClient? client]) : _apiClient = client ?? ApiClient();

  Future<List<Map<String, dynamic>>> _list(String path) async {
    final response = await _apiClient.get(path);
    final data = response.data is Map ? response.data['data'] : null;
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<List<FeedAnnouncement>> announcements() async => (await _list(
    ApiConstants.feedAnnouncements,
  )).map(FeedAnnouncement.fromJson).toList();

  Future<List<FeedResource>> resources() async => (await _list(
    ApiConstants.feedResources,
  )).map(FeedResource.fromJson).toList();

  Future<List<FeedResource>> homeworkHelp() async => (await _list(
    ApiConstants.feedHomeworkHelp,
  )).map(FeedResource.fromJson).toList();
}

final studentFeedServiceProvider = Provider<StudentFeedService>(
  (ref) => StudentFeedService(),
);

final studentAnnouncementsProvider = FutureProvider<List<FeedAnnouncement>>((
  ref,
) async {
  if (ref.watch(authStateProvider)?.type != 'student') return [];
  return ref.watch(studentFeedServiceProvider).announcements();
});

final studentResourcesProvider = FutureProvider<List<FeedResource>>((
  ref,
) async {
  if (ref.watch(authStateProvider)?.type != 'student') return [];
  return ref.watch(studentFeedServiceProvider).resources();
});

final studentHomeworkHelpProvider = FutureProvider<List<FeedResource>>((
  ref,
) async {
  if (ref.watch(authStateProvider)?.type != 'student') return [];
  return ref.watch(studentFeedServiceProvider).homeworkHelp();
});
