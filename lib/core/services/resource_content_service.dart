import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/services/attachment_service.dart';

/// File types teachers can attach to Assessments, Learning Tips and Homework
/// Help: PDF, photos/screenshots and Word documents.
const List<String> kResourceFileExtensions = [
  'pdf',
  'jpg',
  'jpeg',
  'png',
  'heic',
  'doc',
  'docx',
];

/// The server keeps at most this many files on one assessment or post.
const int kMaxResourceFiles = 10;

/// A file saved on the server (`{url, public_id, filename, mimeType}`).
class ResourceAttachment {
  final String url;

  /// Short-lived signed link for PDF/Word files; preferred for opening.
  final String? downloadUrl;
  final String publicId;
  final String filename;
  final String mimeType;

  const ResourceAttachment({
    required this.url,
    this.downloadUrl,
    this.publicId = '',
    this.filename = '',
    this.mimeType = '',
  });

  factory ResourceAttachment.fromJson(Map json) => ResourceAttachment(
    url: json['url']?.toString() ?? '',
    downloadUrl: json['downloadUrl']?.toString(),
    publicId: json['public_id']?.toString() ?? '',
    filename: json['filename']?.toString() ?? '',
    mimeType: (json['mimeType'] ?? json['mimetype'])?.toString() ?? '',
  );

  static List<ResourceAttachment> listFrom(dynamic raw) => raw is List
      ? raw
            .whereType<Map>()
            .map(ResourceAttachment.fromJson)
            .where((file) => file.url.isNotEmpty)
            .toList()
      : const [];

  String get openUrl => (downloadUrl?.isNotEmpty ?? false) ? downloadUrl! : url;

  String get displayName {
    if (filename.trim().isNotEmpty) return filename.trim();
    final last = Uri.tryParse(url)?.pathSegments.lastOrNull ?? '';
    return last.isEmpty ? 'Attachment' : Uri.decodeComponent(last);
  }

  /// pdf | image | word | file
  String get kind => resourceFileKind(displayName, mimeType: mimeType);
}

/// pdf | image | word | file, from a file name (and MIME type when known).
String resourceFileKind(String name, {String mimeType = ''}) {
  final ext = name.toLowerCase().split('?').first.split('.').last;
  if (mimeType == 'application/pdf' || ext == 'pdf') return 'pdf';
  if (mimeType.startsWith('image/') ||
      ['jpg', 'jpeg', 'png', 'heic', 'heif', 'gif', 'webp'].contains(ext)) {
    return 'image';
  }
  if (mimeType.contains('word') || ext == 'doc' || ext == 'docx') {
    return 'word';
  }
  return 'file';
}

/// A video (YouTube) or other link / educational resource.
class ResourceLink {
  final String url;
  final String title;
  final String kind;

  const ResourceLink({required this.url, this.title = '', this.kind = 'link'});

  factory ResourceLink.fromJson(Map json) {
    final url = json['url']?.toString() ?? '';
    return ResourceLink(
      url: url,
      title: json['title']?.toString() ?? '',
      kind:
          json['kind']?.toString() ?? (isYoutubeUrl(url) ? 'youtube' : 'link'),
    );
  }

  /// From what a person typed; adds https:// when the scheme is missing.
  static ResourceLink? fromInput(String rawUrl, {String title = ''}) {
    var text = rawUrl.trim();
    if (text.isEmpty) return null;
    if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').hasMatch(text)) {
      text = 'https://$text';
    }
    final uri = Uri.tryParse(text);
    if (uri == null ||
        !(uri.isScheme('http') || uri.isScheme('https')) ||
        uri.host.isEmpty ||
        !uri.host.contains('.')) {
      return null;
    }
    return ResourceLink(
      url: uri.toString(),
      title: title.trim(),
      kind: isYoutubeUrl(uri.toString()) ? 'youtube' : 'link',
    );
  }

  static List<ResourceLink> listFrom(dynamic raw) => raw is List
      ? raw
            .whereType<Map>()
            .map(ResourceLink.fromJson)
            .where((link) => link.url.isNotEmpty)
            .toList()
      : const [];

  bool get isYoutube => kind == 'youtube' || isYoutubeUrl(url);

  String get label => title.trim().isNotEmpty ? title.trim() : url;

  Map<String, dynamic> toJson() => {'url': url, 'title': title};
}

bool isYoutubeUrl(String url) {
  final host = Uri.tryParse(url.trim())?.host.toLowerCase() ?? '';
  return host == 'youtu.be' ||
      host == 'youtube.com' ||
      host.endsWith('.youtube.com') ||
      host.endsWith('youtube-nocookie.com');
}

/// What the (+) form collects for a Learning Tip or a Homework Help post.
class ResourcePostDraft {
  final DateTime date;
  final String title;
  final String text;
  final List<ResourceLink> links;
  final List<PlatformFile> files;

  /// Homework Help only: the class it is posted to.
  final String? classId;

  const ResourcePostDraft({
    required this.date,
    required this.title,
    required this.text,
    this.links = const [],
    this.files = const [],
    this.classId,
  });
}

/// Talks to the endpoints behind Assessment attachments, Learning Tips and
/// Homework Help. Overridable through [resourceContentServiceProvider].
class ResourceContentService {
  ResourceContentService([ApiClient? api]) : _apiOverride = api;

  final ApiClient? _apiOverride;
  ApiClient? _lazyApi;
  ApiClient get _api => _apiOverride ?? (_lazyApi ??= ApiClient());

  static Future<List<MultipartFile>> _multipartFiles(
    List<PlatformFile> files,
  ) => Future.wait(
    files.map(
      (file) => AttachmentService.multipart(
        file,
        extensions: kResourceFileExtensions,
      ),
    ),
  );

  static List _list(dynamic body) {
    final data = body is Map ? body['data'] : null;
    if (data is List) return data;
    if (data is Map && data['tips'] is List) return data['tips'] as List;
    return const [];
  }

  // ---- Assessment attachments (/grading/sessions/:id/attachments) ----

  Future<List<ResourceAttachment>> addQuizAttachments(
    String sessionId,
    List<PlatformFile> files,
  ) async {
    final form = FormData();
    for (final part in await _multipartFiles(files)) {
      form.files.add(MapEntry('attachments', part));
    }
    final response = await _api.post(
      '/grading/sessions/$sessionId/attachments',
      data: form,
      options: AttachmentService.uploadOptions,
    );
    final data = response.data is Map ? response.data['data'] : null;
    return ResourceAttachment.listFrom(
      data is Map ? data['attachments'] : null,
    );
  }

  Future<List<ResourceAttachment>> removeQuizAttachment(
    String sessionId,
    ResourceAttachment attachment,
  ) async {
    final query = attachment.publicId.isNotEmpty
        ? {'publicId': attachment.publicId}
        : {'url': attachment.url};
    final path = Uri(
      path: '/grading/sessions/$sessionId/attachments',
      queryParameters: query,
    ).toString();
    final response = await _api.delete(path);
    final data = response.data is Map ? response.data['data'] : null;
    return ResourceAttachment.listFrom(
      data is Map ? data['attachments'] : null,
    );
  }

  // ---- Learning Tips (/learning-tips) ----

  /// Tips from the schools of the signed-in parent's children.
  Future<List<Map<String, dynamic>>> fetchParentLearningTips() async {
    final response = await _api.get('/learning-tips/by-parent/me');
    return _list(response.data).whereType<Map<String, dynamic>>().toList();
  }

  /// Tips of the signed-in staff member's school.
  Future<List<Map<String, dynamic>>> fetchSchoolLearningTips(
    String schoolId,
  ) async {
    final response = await _api.get(
      '/learning-tips/by-school',
      queryParameters: {'schoolId': schoolId},
    );
    return _list(response.data).whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> createLearningTip(
    ResourcePostDraft draft,
  ) async {
    final response = await _api.post(
      '/learning-tips',
      data: await buildForm(draft, dateField: 'tipDate'),
      options: AttachmentService.uploadOptions,
    );
    return Map<String, dynamic>.from(response.data['data'] as Map);
  }

  Future<void> deleteLearningTip(String id) =>
      _api.delete('/learning-tips/$id');

  // ---- Homework Help (/feed/homework-help) ----

  /// Staff view: posts in the teacher's classes (or one class) and school-wide posts.
  Future<List<Map<String, dynamic>>> fetchHomeworkHelpPosts({
    String? classId,
  }) async {
    final response = await _api.get(
      '/feed/homework-help/manage',
      queryParameters: {
        if (classId != null && classId.isNotEmpty) 'classId': classId,
      },
    );
    return _list(response.data).whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> createHomeworkHelp(
    ResourcePostDraft draft,
  ) async {
    final response = await _api.post(
      '/feed/homework-help',
      data: await buildForm(draft, dateField: 'resourceDate'),
      options: AttachmentService.uploadOptions,
    );
    return Map<String, dynamic>.from(response.data['data'] as Map);
  }

  Future<void> deleteHomeworkHelp(String id) =>
      _api.delete('/feed/homework-help/$id');

  /// The text fields sent with a post (files are added by [buildForm]).
  static Map<String, dynamic> draftFields(
    ResourcePostDraft draft, {
    required String dateField,
  }) => {
    'title': draft.title.trim(),
    'description': draft.text.trim(),
    dateField: DateTime(
      draft.date.year,
      draft.date.month,
      draft.date.day,
      12,
    ).toUtc().toIso8601String(),
    'links': jsonEncode(draft.links.map((link) => link.toJson()).toList()),
    if (draft.classId != null && draft.classId!.isNotEmpty)
      'classId': draft.classId,
  };

  static Future<FormData> buildForm(
    ResourcePostDraft draft, {
    required String dateField,
  }) async {
    final form = FormData.fromMap(draftFields(draft, dateField: dateField));
    for (final part in await _multipartFiles(draft.files)) {
      form.files.add(MapEntry('files', part));
    }
    return form;
  }
}

final resourceContentServiceProvider = Provider<ResourceContentService>(
  (ref) => ResourceContentService(),
);
