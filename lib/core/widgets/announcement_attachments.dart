import 'dart:async';
import 'dart:convert';
import 'dart:io' show File;

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/constants/api_constants.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/audio_attachment_player.dart';
import 'package:opalmer_education/core/widgets/resource_attachments.dart'
    show openResourceLink;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;
import 'package:record/record.dart';

/// Teacher announcement attachments: PDFs, photos/screenshots, Word,
/// PowerPoint and Excel documents, audio files and in-app voice notes.
/// Limits match the API (`POST /teacher-tools/announcements`).
const int kMaxAnnouncementFiles = 10;
const int kAnnouncementFileMb = 20;
const int kAnnouncementAudioMb = 25;
const Duration kMaxVoiceNote = Duration(minutes: 5);

const List<String> kAnnouncementImageExtensions = [
  'jpg',
  'jpeg',
  'png',
  'heic',
  'heif',
  'webp',
];
const List<String> kAnnouncementDocumentExtensions = [
  'doc',
  'docx',
  'ppt',
  'pptx',
  'xls',
  'xlsx',
];
const List<String> kAnnouncementAudioExtensions = [
  'mp3',
  'm4a',
  'aac',
  'wav',
  'ogg',
  'opus',
];
const List<String> kAnnouncementFileExtensions = [
  'pdf',
  ...kAnnouncementImageExtensions,
  ...kAnnouncementDocumentExtensions,
  ...kAnnouncementAudioExtensions,
];

String _extension(String name) {
  final clean = name.toLowerCase().split('?').first;
  final dot = clean.lastIndexOf('.');
  return dot < 0 ? '' : clean.substring(dot + 1);
}

/// image | pdf | document | audio, or '' when the type is not allowed.
String announcementFileKind(String name, {String mimeType = ''}) {
  final ext = _extension(name);
  final mime = mimeType.toLowerCase();
  if (ext == 'pdf' || mime == 'application/pdf') return 'pdf';
  if (kAnnouncementImageExtensions.contains(ext) || mime.startsWith('image/')) {
    return 'image';
  }
  if (kAnnouncementAudioExtensions.contains(ext) ||
      ['webm', 'weba', 'oga'].contains(ext) ||
      mime.startsWith('audio/')) {
    return 'audio';
  }
  if (kAnnouncementDocumentExtensions.contains(ext)) return 'document';
  return '';
}

String formatFileSize(int bytes) {
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  if (bytes >= 1024) return '${(bytes / 1024).round()} KB';
  return '$bytes B';
}

/// A clear message when [file] cannot be attached, otherwise null.
String? validateAnnouncementFile(PlatformFile file) {
  final kind = kAnnouncementFileExtensions.contains(_extension(file.name))
      ? announcementFileKind(file.name)
      : '';
  if (kind.isEmpty) {
    return '${file.name} is not supported. Attach a PDF, photo, Word, '
        'PowerPoint or Excel document, or an MP3, M4A or WAV audio file.';
  }
  if (file.size <= 0) return '${file.name} is empty. Choose another file.';
  final audio = kind == 'audio';
  final maxMb = audio ? kAnnouncementAudioMb : kAnnouncementFileMb;
  if (file.size > maxMb * 1024 * 1024) {
    return '${file.name} is ${formatFileSize(file.size)}. '
        '${audio ? 'Audio files' : 'Images and documents'} can be up to $maxMb MB.';
  }
  return null;
}

/// A file chosen on the form, not yet uploaded.
class PendingAnnouncementFile {
  final PlatformFile file;
  final int? durationSec;
  final bool voiceNote;
  const PendingAnnouncementFile(
    this.file, {
    this.durationSec,
    this.voiceNote = false,
  });

  String get kind => announcementFileKind(file.name);
}

/// Request body for a new announcement. Without files the API gets the same
/// JSON as before; with files it gets multipart `files` plus the fields.
Future<dynamic> announcementRequestBody(
  Map<String, dynamic> fields,
  List<PendingAnnouncementFile> files,
) async {
  if (files.isEmpty) return fields;
  final form = FormData();
  fields.forEach((key, value) => form.fields.add(MapEntry(key, '$value')));
  final meta = [
    for (final item in files)
      if (item.durationSec != null)
        {'filename': item.file.name, 'durationSec': item.durationSec},
  ];
  if (meta.isNotEmpty) {
    form.fields.add(MapEntry('attachmentMeta', jsonEncode(meta)));
  }
  for (final item in files) {
    final file = item.file;
    final MultipartFile part;
    if (file.bytes != null) {
      part = MultipartFile.fromBytes(file.bytes!, filename: file.name);
    } else if (file.path != null && file.path!.isNotEmpty) {
      part = await MultipartFile.fromFile(file.path!, filename: file.name);
    } else {
      throw FormatException(
        '${file.name} cannot be read. Please remove it and attach it again.',
      );
    }
    form.files.add(MapEntry('files', part));
  }
  return form;
}

/// A saved attachment as returned by the API.
class AnnouncementAttachment {
  final String url;
  final String? downloadUrl;
  final String filename;
  final String kind;
  final String mimeType;
  final int size;
  final int? durationSec;

  const AnnouncementAttachment({
    required this.url,
    this.downloadUrl,
    this.filename = '',
    this.kind = 'document',
    this.mimeType = '',
    this.size = 0,
    this.durationSec,
  });

  factory AnnouncementAttachment.fromJson(Map json) {
    final url = json['url']?.toString() ?? '';
    final filename = json['filename']?.toString() ?? '';
    final mime = json['mimeType']?.toString() ?? '';
    final raw = json['kind']?.toString() ?? '';
    final inferred = announcementFileKind(
      filename.isNotEmpty ? filename : url,
      mimeType: mime,
    );
    return AnnouncementAttachment(
      url: url,
      downloadUrl: json['downloadUrl']?.toString(),
      filename: filename,
      kind: ['image', 'pdf', 'document', 'audio'].contains(raw)
          ? raw
          : (inferred.isEmpty ? 'document' : inferred),
      mimeType: mime,
      size: (json['size'] as num?)?.toInt() ?? 0,
      durationSec: (json['durationSec'] as num?)?.round(),
    );
  }

  static List<AnnouncementAttachment> listFrom(dynamic raw) => raw is List
      ? raw
            .whereType<Map>()
            .map(AnnouncementAttachment.fromJson)
            .where((file) => file.url.isNotEmpty)
            .toList()
      : const [];

  String get resolvedUrl => ApiConstants.buildImageUrl(url);

  /// Signed link for PDF/Office files when present.
  String get openUrl =>
      (downloadUrl?.isNotEmpty ?? false) ? downloadUrl! : resolvedUrl;

  String get displayName {
    if (filename.trim().isNotEmpty) return filename.trim();
    final last = Uri.tryParse(url)?.pathSegments.lastOrNull ?? '';
    return last.isEmpty ? 'Attachment' : Uri.decodeComponent(last);
  }
}

IconData announcementFileIcon(String kind, [String name = '']) {
  final ext = _extension(name);
  return switch (kind) {
    'pdf' => Icons.picture_as_pdf_outlined,
    'image' => Icons.image_outlined,
    'audio' => Icons.audiotrack_outlined,
    _ when ['xls', 'xlsx'].contains(ext) => Icons.table_chart_outlined,
    _ when ['ppt', 'pptx'].contains(ext) => Icons.slideshow_outlined,
    _ => Icons.description_outlined,
  };
}

Color announcementFileColor(String kind) => switch (kind) {
  'pdf' => const Color(0xFFD32F2F),
  'image' => const Color(0xFFE8A317),
  'audio' => AppColors.primaryMid,
  _ => const Color(0xFF1E5BB8),
};

/// Cloudinary image URL resized for a thumbnail, and HEIC delivered as JPG
/// so every device can draw it.
String announcementImageUrl(String url, {int? width}) {
  final uri = Uri.tryParse(url);
  if (uri == null ||
      uri.host != 'res.cloudinary.com' ||
      !uri.path.contains('/image/upload/')) {
    return url;
  }
  var path = uri.path.replaceFirst(
    RegExp(r'\.(heic|heif)$', caseSensitive: false),
    '.jpg',
  );
  if (width != null) {
    path = path.replaceFirst(
      '/image/upload/',
      '/image/upload/c_limit,w_$width/',
    );
  }
  return uri.replace(path: path).toString();
}

// ---------------------------------------------------------------- picking --

/// Files, camera or gallery. Validation happens in the editor.
Future<List<PlatformFile>> pickAnnouncementFiles(BuildContext context) async {
  final source = await showModalBottomSheet<String>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.upload_file_outlined),
            title: const Text('Choose files'),
            subtitle: const Text(
              'PDF, Word, PowerPoint, Excel, images, MP3, M4A or WAV',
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
        allowedExtensions: kAnnouncementFileExtensions,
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
        var name = image.name.isNotEmpty ? image.name : 'photo.jpg';
        if (!name.contains('.')) name = '$name.jpg';
        if (kIsWeb) {
          final bytes = await image.readAsBytes();
          picked.add(
            PlatformFile(name: name, size: bytes.length, bytes: bytes),
          );
        } else {
          picked.add(
            PlatformFile(
              name: name,
              size: await image.length(),
              path: image.path,
            ),
          );
        }
      }
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the file picker.')),
      );
    }
  }
  return picked;
}

typedef AnnouncementFilePicker =
    Future<List<PlatformFile>> Function(BuildContext context);
typedef VoiceNoteRecorderLauncher =
    Future<PendingAnnouncementFile?> Function(BuildContext context);

// ----------------------------------------------------------------- editor --

/// "Attachments (optional)": add files/photos, record a voice note, and
/// remove chips before sending.
class AnnouncementAttachmentsEditor extends StatefulWidget {
  final List<PendingAnnouncementFile> files;
  final ValueChanged<List<PendingAnnouncementFile>> onAdd;
  final ValueChanged<PendingAnnouncementFile> onRemove;
  final bool busy;
  final AnnouncementFilePicker? pickFiles;
  final VoiceNoteRecorderLauncher? recordVoiceNote;

  const AnnouncementAttachmentsEditor({
    super.key,
    required this.files,
    required this.onAdd,
    required this.onRemove,
    this.busy = false,
    this.pickFiles,
    this.recordVoiceNote,
  });

  @override
  State<AnnouncementAttachmentsEditor> createState() =>
      _AnnouncementAttachmentsEditorState();
}

class _AnnouncementAttachmentsEditorState
    extends State<AnnouncementAttachmentsEditor> {
  String? _error;

  int get _remaining => kMaxAnnouncementFiles - widget.files.length;

  void _accept(List<PendingAnnouncementFile> candidates) {
    final errors = <String>[];
    final valid = <PendingAnnouncementFile>[];
    for (final item in candidates) {
      final error = validateAnnouncementFile(item.file);
      if (error != null) {
        errors.add(error);
      } else {
        valid.add(item);
      }
    }
    if (valid.length > _remaining) {
      errors.add(
        'You can attach up to $kMaxAnnouncementFiles files. '
        'Only the first ${_remaining <= 0 ? 0 : _remaining} were added.',
      );
    }
    final added = valid.take(_remaining < 0 ? 0 : _remaining).toList();
    setState(() => _error = errors.isEmpty ? null : errors.join('\n'));
    if (added.isNotEmpty) widget.onAdd(added);
  }

  Future<void> _addFiles() async {
    final picked = await (widget.pickFiles ?? pickAnnouncementFiles)(context);
    if (!mounted || picked.isEmpty) return;
    _accept([for (final file in picked) PendingAnnouncementFile(file)]);
  }

  Future<void> _record() async {
    final note = await (widget.recordVoiceNote ?? showVoiceNoteRecorder)(
      context,
    );
    if (!mounted || note == null) return;
    _accept([note]);
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.files.length;
    final full = count >= kMaxAnnouncementFiles;
    return Container(
      key: const Key('announcement-attachments'),
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 8),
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
                  'Attachments (optional) · $count/$kMaxAnnouncementFiles',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'PDF, photos or screenshots, Word, PowerPoint or Excel '
            '(up to $kAnnouncementFileMb MB each), MP3, M4A or WAV audio and '
            'voice notes (up to $kAnnouncementAudioMb MB).',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('announcement-add-files'),
                onPressed: widget.busy || full ? null : _addFiles,
                icon: const Icon(Icons.add),
                label: const Text('Add files'),
              ),
              if (!kIsWeb)
                OutlinedButton.icon(
                  key: const Key('announcement-record-voice'),
                  onPressed: widget.busy || full ? null : _record,
                  icon: const Icon(Icons.mic_none_rounded),
                  label: const Text('Record voice note'),
                ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                key: const Key('announcement-attachment-error'),
                style: const TextStyle(color: Colors.red, fontSize: 13),
              ),
            ),
          if (count > 0) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in widget.files)
                  InputChip(
                    key: ValueKey(
                      'announcement-file-${item.file.name}-${item.file.size}',
                    ),
                    avatar: Icon(
                      item.voiceNote
                          ? Icons.mic_rounded
                          : announcementFileIcon(item.kind, item.file.name),
                      size: 18,
                      color: announcementFileColor(item.kind),
                    ),
                    label: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 240),
                      child: Text(
                        '${item.voiceNote ? 'Voice note' : item.file.name}'
                        '${item.durationSec != null ? ' · ${formatAudioDuration(Duration(seconds: item.durationSec!))}' : ''}'
                        ' · ${formatFileSize(item.file.size)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    onDeleted: widget.busy
                        ? null
                        : () {
                            setState(() => _error = null);
                            widget.onRemove(item);
                          },
                    deleteButtonTooltipMessage: 'Remove',
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ voice notes --

/// What the voice-note sheet needs from a recorder; tests pass a fake.
abstract class VoiceRecorder {
  Future<bool> hasPermission();

  /// Starts an AAC-LC .m4a recording at [path].
  Future<void> start(String path);
  Future<String?> stop();
  Future<void> cancel();
  Future<void> dispose();
}

class RecordVoiceRecorder implements VoiceRecorder {
  final AudioRecorder _recorder = AudioRecorder();

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();
  @override
  Future<void> start(String path) => _recorder.start(
    const RecordConfig(
      encoder: AudioEncoder.aacLc,
      sampleRate: 44100,
      numChannels: 1,
      bitRate: 96000,
    ),
    path: path,
  );
  @override
  Future<String?> stop() => _recorder.stop();
  @override
  Future<void> cancel() => _recorder.cancel();
  @override
  Future<void> dispose() => _recorder.dispose();
}

VoiceRecorder Function() defaultVoiceRecorderFactory = RecordVoiceRecorder.new;

Future<String> _voiceNotePath() async {
  final dir = await getTemporaryDirectory();
  return '${dir.path}/voice-note-${DateTime.now().millisecondsSinceEpoch}.m4a';
}

/// Opens the recorder; returns the recorded note or null when discarded.
Future<PendingAnnouncementFile?> showVoiceNoteRecorder(BuildContext context) =>
    showModalBottomSheet<PendingAnnouncementFile>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => const VoiceNoteRecorderSheet(),
    );

class VoiceNoteRecorderSheet extends StatefulWidget {
  final VoiceRecorder Function()? createRecorder;
  final Future<String> Function()? recordingPath;
  final AudioPlaybackFactory? createPlayback;
  final Duration maxLength;

  const VoiceNoteRecorderSheet({
    super.key,
    this.createRecorder,
    this.recordingPath,
    this.createPlayback,
    this.maxLength = kMaxVoiceNote,
  });

  @override
  State<VoiceNoteRecorderSheet> createState() => _VoiceNoteRecorderSheetState();
}

enum _RecorderStep { idle, recording, recorded }

class _VoiceNoteRecorderSheetState extends State<VoiceNoteRecorderSheet> {
  late final VoiceRecorder _recorder =
      (widget.createRecorder ?? defaultVoiceRecorderFactory)();
  _RecorderStep _step = _RecorderStep.idle;
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  String? _path, _error;
  bool _denied = false, _working = false;

  @override
  void dispose() {
    _timer?.cancel();
    if (_step == _RecorderStep.recording) _recorder.cancel();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _working = true;
      _error = null;
      _denied = false;
    });
    try {
      if (!await _recorder.hasPermission()) {
        if (mounted) {
          setState(() {
            _denied = true;
            _working = false;
          });
        }
        return;
      }
      final path = await (widget.recordingPath ?? _voiceNotePath)();
      await _recorder.start(path);
      if (!mounted) return;
      setState(() {
        _path = path;
        _elapsed = Duration.zero;
        _step = _RecorderStep.recording;
        _working = false;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _elapsed += const Duration(seconds: 1));
        if (_elapsed >= widget.maxLength) _stop();
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _working = false;
          _error = 'Recording could not start. Please try again.';
        });
      }
    }
  }

  Future<void> _stop() async {
    if (_step != _RecorderStep.recording) return;
    _timer?.cancel();
    setState(() => _working = true);
    try {
      final path = await _recorder.stop();
      if (!mounted) return;
      setState(() {
        _path = path ?? _path;
        _step = _RecorderStep.recorded;
        _working = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _working = false;
          _step = _RecorderStep.idle;
          _error = 'Recording failed. Please try again.';
        });
      }
    }
  }

  Future<void> _discard() async {
    _timer?.cancel();
    if (_step == _RecorderStep.recording) {
      try {
        await _recorder.cancel();
      } catch (_) {}
    }
    final path = _path;
    if (path != null && !kIsWeb) {
      try {
        await File(path).delete();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _step = _RecorderStep.idle;
      _elapsed = Duration.zero;
      _path = null;
    });
  }

  void _attach() {
    final path = _path;
    if (path == null) return;
    var size = 0;
    try {
      size = File(path).lengthSync();
    } catch (_) {}
    final stamp = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    final name =
        'voice-note-${stamp.year}${two(stamp.month)}${two(stamp.day)}-'
        '${two(stamp.hour)}${two(stamp.minute)}${two(stamp.second)}.m4a';
    Navigator.of(context).pop(
      PendingAnnouncementFile(
        PlatformFile(name: name, size: size, path: path),
        durationSec: _elapsed.inSeconds,
        voiceNote: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final remaining = widget.maxLength - _elapsed;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Record voice note',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'Up to ${widget.maxLength.inMinutes} minutes.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            if (_denied)
              Column(
                key: const Key('voice-permission-denied'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Microphone access is turned off. Allow microphone access '
                    'for this app in Settings to record a voice note.',
                    style: TextStyle(color: Colors.red),
                  ),
                  TextButton(
                    onPressed: () => openAppSettings(),
                    child: const Text('Open Settings'),
                  ),
                ],
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            if (_step == _RecorderStep.recording) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.fiber_manual_record, color: Colors.red),
                  const SizedBox(width: 6),
                  Text(
                    formatAudioDuration(_elapsed),
                    key: const Key('voice-timer'),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ],
              ),
              Center(
                child: Text(
                  '${formatAudioDuration(remaining)} left',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _working ? null : _discard,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Discard'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('voice-stop'),
                      onPressed: _working ? null : _stop,
                      icon: const Icon(Icons.stop_rounded),
                      label: const Text('Stop'),
                    ),
                  ),
                ],
              ),
            ] else if (_step == _RecorderStep.recorded && _path != null) ...[
              AudioAttachmentPlayer(
                source: _path!,
                isFile: true,
                title: 'Voice note preview',
                durationSec: _elapsed.inSeconds,
                createPlayback: widget.createPlayback,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('voice-discard'),
                      onPressed: _discard,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Discard'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('voice-attach'),
                      onPressed: _attach,
                      icon: const Icon(Icons.check),
                      label: const Text('Attach'),
                    ),
                  ),
                ],
              ),
            ] else
              FilledButton.icon(
                key: const Key('voice-start'),
                onPressed: _working ? null : _start,
                icon: const Icon(Icons.mic_rounded),
                label: const Text('Start recording'),
              ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _step == _RecorderStep.recording
                  ? null
                  : () async {
                      if (_step == _RecorderStep.recorded) await _discard();
                      if (context.mounted) Navigator.of(context).pop();
                    },
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- viewer --

/// Images as thumbnails, PDFs/documents as tiles that open, audio with an
/// inline player. Used by student, parent and teacher announcement lists.
class AnnouncementAttachmentsView extends StatelessWidget {
  final List<AnnouncementAttachment> attachments;
  final AudioPlaybackFactory? createPlayback;

  const AnnouncementAttachmentsView({
    super.key,
    required this.attachments,
    this.createPlayback,
  });

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    final images = attachments.where((a) => a.kind == 'image').toList();
    final audio = attachments.where((a) => a.kind == 'audio').toList();
    final files = attachments
        .where((a) => a.kind != 'image' && a.kind != 'audio')
        .toList();
    return Padding(
      key: const Key('announcement-attachments-view'),
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (images.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final image in images)
                  _ImageThumb(
                    key: ValueKey('announcement-image-${image.url}'),
                    image: image,
                  ),
              ],
            ),
          for (final item in audio)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: AudioAttachmentPlayer(
                key: ValueKey('announcement-audio-${item.url}'),
                source: item.resolvedUrl,
                title: item.displayName.startsWith('voice-note')
                    ? 'Voice note'
                    : item.displayName,
                durationSec: item.durationSec,
                createPlayback: createPlayback,
              ),
            ),
          for (final file in files)
            Card(
              key: ValueKey('announcement-doc-${file.url}'),
              margin: const EdgeInsets.only(top: 8),
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: ListTile(
                dense: true,
                leading: Icon(
                  announcementFileIcon(file.kind, file.displayName),
                  color: announcementFileColor(file.kind),
                ),
                title: Text(
                  file.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  [
                    file.kind == 'pdf' ? 'PDF' : 'Document',
                    if (file.size > 0) formatFileSize(file.size),
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => openResourceLink(context, file.openUrl),
              ),
            ),
        ],
      ),
    );
  }
}

class _ImageThumb extends StatelessWidget {
  final AnnouncementAttachment image;
  const _ImageThumb({super.key, required this.image});

  Widget _fallback() => Container(
    color: const Color(0xFFF1ECF6),
    alignment: Alignment.center,
    child: const Icon(Icons.image_outlined, color: AppColors.primaryMid),
  );

  void _open(BuildContext context) => showDialog<void>(
    context: context,
    builder: (dialog) => Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: InteractiveViewer(
              maxScale: 5,
              child: Image.network(
                announcementImageUrl(image.resolvedUrl),
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) =>
                    SizedBox(height: 200, child: _fallback()),
              ),
            ),
          ),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () => openResourceLink(context, image.openUrl),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Close'),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Image ${image.displayName}',
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _open(context),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 96,
          height: 96,
          child: Image.network(
            announcementImageUrl(image.resolvedUrl, width: 300),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _fallback(),
          ),
        ),
      ),
    ),
  );
}
