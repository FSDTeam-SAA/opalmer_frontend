import 'package:material_ui/material_ui.dart';

/// What kind of attachment a lesson / academic document file is, so screens
/// can pick the right icon and the right way to open it.
enum DocumentKind { pdf, image, word, other }

/// File types teachers can attach to lessons and academic documents.
/// Must stay within what the backend `upload` middleware accepts.
const List<String> documentUploadExtensions = [
  'pdf',
  'jpg',
  'jpeg',
  'png',
  'doc',
  'docx',
];

/// File types for assignment and homework attachments (client: PDFs,
/// screenshots/images and Word documents). HEIC/HEIF covers iPhone photos and
/// screenshots; the backend `upload` filter accepts the same list.
const List<String> workAttachmentExtensions = [
  'pdf',
  'jpg',
  'jpeg',
  'png',
  'heic',
  'heif',
  'doc',
  'docx',
];

/// What a student may attach to an assignment or homework submission:
/// everything the backend `upload` filter accepts.
const List<String> submissionAttachmentExtensions = [
  ...workAttachmentExtensions,
  'ppt',
  'pptx',
  'mp4',
  'mov',
  'webm',
  'mp3',
  'm4a',
  'wav',
  'ogg',
];

const String documentUploadHint = 'PDF, image or Word document (up to 10 MB)';

const _imageExtensions = {
  'jpg',
  'jpeg',
  'png',
  'webp',
  'gif',
  'bmp',
  'heic',
  'heif',
};

/// Lower-case extension (without the dot) of a file name or URL, or `''`.
///
/// Handles Cloudinary signed download links, where the real file name is in
/// the `public_id` query parameter instead of the path.
String documentExtension(String? nameOrUrl) {
  final value = nameOrUrl?.trim() ?? '';
  if (value.isEmpty) return '';
  final uri = Uri.tryParse(value);
  final candidates = [
    uri?.queryParameters['public_id'],
    uri?.path,
    if (uri == null) value,
  ];
  for (final candidate in candidates) {
    if (candidate == null || candidate.isEmpty) continue;
    final name = candidate.split('/').last;
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot == name.length - 1) continue;
    final ext = name.substring(dot + 1).toLowerCase();
    if (RegExp(r'^[a-z0-9]{1,5}$').hasMatch(ext)) return ext;
  }
  return '';
}

DocumentKind documentKindOf(String? nameOrUrl) {
  final ext = documentExtension(nameOrUrl);
  if (ext == 'pdf') return DocumentKind.pdf;
  if (_imageExtensions.contains(ext)) return DocumentKind.image;
  if (ext == 'doc' || ext == 'docx') return DocumentKind.word;
  return DocumentKind.other;
}

IconData documentKindIcon(DocumentKind kind) => switch (kind) {
  DocumentKind.pdf => Icons.picture_as_pdf_outlined,
  DocumentKind.image => Icons.image_outlined,
  DocumentKind.word => Icons.description_outlined,
  DocumentKind.other => Icons.insert_drive_file_outlined,
};

String documentKindLabel(DocumentKind kind) => switch (kind) {
  DocumentKind.pdf => 'PDF',
  DocumentKind.image => 'image',
  DocumentKind.word => 'Word document',
  DocumentKind.other => 'file',
};
