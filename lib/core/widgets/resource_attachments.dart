import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/constants/api_constants.dart';
import 'package:opalmer_education/core/services/attachment_service.dart';
import 'package:opalmer_education/core/services/resource_content_service.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/utils/date_format.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a file or link outside the app (browser, YouTube app, PDF viewer).
Future<void> openResourceLink(BuildContext context, String? rawUrl) async {
  final resolved = ApiConstants.buildImageUrl(rawUrl?.trim());
  final uri = Uri.tryParse(resolved);
  var ok = false;
  try {
    ok =
        uri != null &&
        (uri.isScheme('https') || uri.isScheme('http')) &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    ok = false;
  }
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('This file or link could not be opened.')),
    );
  }
}

IconData resourceFileIcon(String kind) => switch (kind) {
  'pdf' => Icons.picture_as_pdf_outlined,
  'image' => Icons.image_outlined,
  'word' => Icons.description_outlined,
  _ => Icons.insert_drive_file_outlined,
};

Color resourceFileColor(String kind) => switch (kind) {
  'pdf' => const Color(0xFFD32F2F),
  'image' => const Color(0xFFE8A317),
  'word' => const Color(0xFF1E5BB8),
  _ => const Color(0xFF666666),
};

/// Lets the person choose PDFs/Word/images from files, take a photo or pick
/// photos/screenshots from the gallery. Returns only valid files.
Future<List<PlatformFile>> pickResourceFiles(
  BuildContext context, {
  required int remaining,
  List<String> extensions = kResourceFileExtensions,
}) async {
  if (remaining <= 0) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('You can attach up to $kMaxResourceFiles files.'),
      ),
    );
    return const [];
  }
  final source = await showModalBottomSheet<String>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.upload_file_outlined),
            title: const Text('Choose files'),
            subtitle: Text(
              extensions.contains('pptx')
                  ? 'PDF, Word, PowerPoint, JPG, PNG or HEIC'
                  : 'PDF, Word (DOC, DOCX), JPG, PNG or HEIC',
            ),
            onTap: () => Navigator.pop(sheet, 'files'),
          ),
          if (!kIsWeb)
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(sheet, 'camera'),
            ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Photos and screenshots'),
            onTap: () => Navigator.pop(sheet, 'gallery'),
          ),
        ],
      ),
    ),
  );
  if (source == null) return const [];

  final picked = <PlatformFile>[];
  try {
    if (source == 'files') {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: extensions,
        withData: kIsWeb,
      );
      picked.addAll(result?.files ?? const []);
    } else {
      final picker = ImagePicker();
      final images = source == 'camera'
          ? [
              ?await picker.pickImage(
                source: ImageSource.camera,
                imageQuality: 85,
                maxWidth: 2400,
              ),
            ]
          : await picker.pickMultiImage(imageQuality: 85, maxWidth: 2400);
      for (final image in images) {
        picked.add(await _platformFile(image));
      }
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the file picker.')),
      );
    }
    return const [];
  }

  final valid = <PlatformFile>[];
  for (final file in picked) {
    final error = AttachmentService.validate(file, extensions: extensions);
    if (error != null) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error)));
      }
      continue;
    }
    valid.add(file);
  }
  if (valid.length > remaining && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Only the first files were added (10 files at most).'),
      ),
    );
  }
  return valid.take(remaining).toList();
}

Future<PlatformFile> _platformFile(XFile image) async {
  var name = image.name.isNotEmpty ? image.name : 'photo.jpg';
  if (!name.contains('.')) name = '$name.jpg';
  if (kIsWeb) {
    final bytes = await image.readAsBytes();
    return PlatformFile(name: name, size: bytes.length, bytes: bytes);
  }
  return PlatformFile(name: name, size: await image.length(), path: image.path);
}

/// Chips for saved files (tap to open) and files waiting to be uploaded.
class AttachmentChipList extends StatelessWidget {
  final List<ResourceAttachment> saved;
  final List<PlatformFile> pending;
  final ValueChanged<ResourceAttachment>? onRemoveSaved;
  final ValueChanged<PlatformFile>? onRemovePending;

  const AttachmentChipList({
    super.key,
    this.saved = const [],
    this.pending = const [],
    this.onRemoveSaved,
    this.onRemovePending,
  });

  @override
  Widget build(BuildContext context) {
    if (saved.isEmpty && pending.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final file in saved)
          InputChip(
            key: ValueKey('attachment-${file.publicId}-${file.url}'),
            avatar: Icon(
              resourceFileIcon(file.kind),
              size: 18,
              color: resourceFileColor(file.kind),
            ),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(file.displayName, overflow: TextOverflow.ellipsis),
            ),
            tooltip: 'Open ${file.displayName}',
            onPressed: () => openResourceLink(context, file.openUrl),
            onDeleted: onRemoveSaved == null
                ? null
                : () => onRemoveSaved!(file),
            deleteButtonTooltipMessage: 'Remove',
          ),
        for (final file in pending)
          InputChip(
            key: ValueKey('pending-${file.name}-${file.size}'),
            avatar: Icon(
              resourceFileIcon(resourceFileKind(file.name)),
              size: 18,
              color: resourceFileColor(resourceFileKind(file.name)),
            ),
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(file.name, overflow: TextOverflow.ellipsis),
            ),
            onDeleted: onRemovePending == null
                ? null
                : () => onRemovePending!(file),
            deleteButtonTooltipMessage: 'Remove',
          ),
      ],
    );
  }
}

/// "Attachments" area: an add button (files, camera, gallery) and chips that
/// can be opened and removed.
class AttachmentsEditor extends StatelessWidget {
  final List<ResourceAttachment> saved;
  final List<PlatformFile> pending;
  final ValueChanged<List<PlatformFile>> onAdd;
  final ValueChanged<ResourceAttachment>? onRemoveSaved;
  final ValueChanged<PlatformFile>? onRemovePending;
  final bool busy;
  final String label;

  const AttachmentsEditor({
    super.key,
    this.saved = const [],
    this.pending = const [],
    required this.onAdd,
    this.onRemoveSaved,
    this.onRemovePending,
    this.busy = false,
    this.label = 'Attachments',
  });

  @override
  Widget build(BuildContext context) {
    final count = saved.length + pending.length;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F6FB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5DDEE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.attach_file, color: AppColors.primaryMid),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$label ($count/$kMaxResourceFiles)',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (busy)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                TextButton.icon(
                  key: const Key('attachments-add'),
                  onPressed: count >= kMaxResourceFiles
                      ? null
                      : () async {
                          final files = await pickResourceFiles(
                            context,
                            remaining: kMaxResourceFiles - count,
                          );
                          if (files.isNotEmpty) onAdd(files);
                        },
                  icon: const Icon(Icons.add),
                  label: const Text('Add'),
                ),
            ],
          ),
          Text(
            'PDF, photos or screenshots (JPG, PNG, HEIC) and Word documents.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          if (count > 0) ...[
            const SizedBox(height: 10),
            AttachmentChipList(
              saved: saved,
              pending: pending,
              onRemoveSaved: busy ? null : onRemoveSaved,
              onRemovePending: busy ? null : onRemovePending,
            ),
          ],
        ],
      ),
    );
  }
}

/// A link row; YouTube links get a play icon.
class ResourceLinkTile extends StatelessWidget {
  final ResourceLink link;
  final VoidCallback? onRemove;
  const ResourceLinkTile({super.key, required this.link, this.onRemove});

  @override
  Widget build(BuildContext context) {
    final youtube = link.isYoutube;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        dense: true,
        leading: Icon(
          youtube ? Icons.play_circle_fill : Icons.link_rounded,
          key: Key(youtube ? 'youtube-play-icon' : 'link-icon'),
          color: youtube ? const Color(0xFFE53935) : const Color(0xFF2E9B5B),
          size: 30,
        ),
        title: Text(
          youtube && link.title.trim().isEmpty ? 'YouTube video' : link.label,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          link.url,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12),
        ),
        trailing: onRemove == null
            ? const Icon(Icons.open_in_new, size: 18)
            : IconButton(
                tooltip: 'Remove link',
                icon: const Icon(Icons.close),
                onPressed: onRemove,
              ),
        onTap: () => openResourceLink(context, link.url),
      ),
    );
  }
}

/// Date, written text, videos/links and files of a Learning Tip or a
/// Homework Help post, as parents see them.
class ResourceContentView extends StatelessWidget {
  final dynamic date;
  final String text;
  final List<ResourceLink> links;
  final List<ResourceAttachment> files;
  final EdgeInsetsGeometry padding;

  const ResourceContentView({
    super.key,
    this.date,
    this.text = '',
    this.links = const [],
    this.files = const [],
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final videos = links.where((link) => link.isYoutube).toList();
    final others = links.where((link) => !link.isYoutube).toList();
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (parseDate(date) != null)
            Row(
              children: [
                const Icon(
                  Icons.event_outlined,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  formatDate(date),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          if (text.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            SelectableText(
              text.trim(),
              style: const TextStyle(
                fontSize: 15,
                height: 1.45,
                color: Color(0xFF444444),
              ),
            ),
          ],
          if (videos.isNotEmpty) ...[
            const SizedBox(height: 16),
            const _SectionLabel('Videos'),
            for (final link in videos) ResourceLinkTile(link: link),
          ],
          if (others.isNotEmpty) ...[
            const SizedBox(height: 16),
            const _SectionLabel('Links and resources'),
            for (final link in others) ResourceLinkTile(link: link),
          ],
          if (files.isNotEmpty) ...[
            const SizedBox(height: 16),
            const _SectionLabel('Files'),
            AttachmentChipList(saved: files),
          ],
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: Color(0xFF333333),
      ),
    ),
  );
}

/// Assessment attachments for students: a titled list of chips to open.
class AssessmentAttachmentsSection extends StatelessWidget {
  final List<Map<String, dynamic>> attachments;
  const AssessmentAttachmentsSection({super.key, required this.attachments});

  @override
  Widget build(BuildContext context) {
    final files = ResourceAttachment.listFrom(attachments);
    if (files.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const Key('assessment-attachments'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F6FB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5DDEE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.attach_file, color: AppColors.primaryMid, size: 20),
              SizedBox(width: 6),
              Text(
                'Attachments',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Tap a file to open it.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 10),
          AttachmentChipList(saved: files),
        ],
      ),
    );
  }
}

/// A compact "paperclip N" button that lists an assessment's attachments.
class AssessmentAttachmentsButton extends StatelessWidget {
  final List<Map<String, dynamic>> attachments;
  const AssessmentAttachmentsButton({super.key, required this.attachments});

  @override
  Widget build(BuildContext context) {
    final files = ResourceAttachment.listFrom(attachments);
    if (files.isEmpty) return const SizedBox.shrink();
    return InkWell(
      key: const Key('assessment-attachments-button'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: AssessmentAttachmentsSection(attachments: attachments),
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.attach_file,
              size: 16,
              color: AppColors.primaryMid,
            ),
            Text(
              '${files.length}',
              semanticsLabel:
                  '${files.length} attachment${files.length == 1 ? '' : 's'}',
              style: const TextStyle(
                color: AppColors.primaryMid,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
