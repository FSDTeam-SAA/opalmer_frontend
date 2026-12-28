import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/services/resource_content_service.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/utils/date_format.dart';
import 'package:opalmer_education/core/widgets/resource_attachments.dart';

/// A class the post can be shared with (Homework Help).
class ResourceClassOption {
  final String id;
  final String label;
  const ResourceClassOption(this.id, this.label);
}

/// The (+) form behind Learning Tips and Homework Help: date (filled in with
/// today), title, written instructions, videos/YouTube and other links, and
/// PDF, photo/screenshot and Word files.
class ResourcePostFormScreen extends StatefulWidget {
  final String heading;
  final Future<void> Function(ResourcePostDraft draft) onSubmit;

  /// Homework Help: the classes to choose from. Null hides the picker.
  final List<ResourceClassOption>? classOptions;
  final String? initialClassId;

  /// Whether the post needs text, a link or a file besides the title.
  final bool requireContent;

  /// Only for tests: the date shown before the person changes it.
  final DateTime? initialDate;

  /// Only for tests: files already chosen.
  final List<PlatformFile> initialFiles;

  const ResourcePostFormScreen({
    super.key,
    required this.heading,
    required this.onSubmit,
    this.classOptions,
    this.initialClassId,
    this.requireContent = false,
    this.initialDate,
    this.initialFiles = const [],
  });

  @override
  State<ResourcePostFormScreen> createState() => _ResourcePostFormScreenState();
}

class _ResourcePostFormScreenState extends State<ResourcePostFormScreen> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  final _linkUrl = TextEditingController();
  final _linkTitle = TextEditingController();
  final List<ResourceLink> _links = [];
  final List<PlatformFile> _files = [];
  late DateTime _date;
  String? _classId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _date = widget.initialDate ?? DateTime.now();
    _files.addAll(widget.initialFiles);
    final options = widget.classOptions ?? const [];
    _classId = options.any((option) => option.id == widget.initialClassId)
        ? widget.initialClassId
        : (options.length == 1 ? options.first.id : null);
  }

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    _linkUrl.dispose();
    _linkTitle.dispose();
    super.dispose();
  }

  void _snack(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  /// Adds the typed link; returns false when it is not a valid web link.
  bool _addLink({bool quiet = false}) {
    final raw = _linkUrl.text.trim();
    if (raw.isEmpty) return true;
    final link = ResourceLink.fromInput(raw, title: _linkTitle.text);
    if (link == null) {
      if (!quiet) _snack('Enter a web link such as https://www.youtube.com/…');
      return false;
    }
    if (_links.length >= 20) {
      _snack('Add at most 20 links.');
      return false;
    }
    setState(() {
      _links.add(link);
      _linkUrl.clear();
      _linkTitle.clear();
    });
    return true;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    // A link typed but not added yet is still saved.
    if (!_addLink()) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      _snack('Enter a title.');
      return;
    }
    if (widget.classOptions != null && _classId == null) {
      _snack('Choose a class.');
      return;
    }
    if (widget.requireContent &&
        _text.text.trim().isEmpty &&
        _links.isEmpty &&
        _files.isEmpty) {
      _snack('Add written instructions, a video/link or a file.');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSubmit(
        ResourcePostDraft(
          date: _date,
          title: title,
          text: _text.text,
          links: List.of(_links),
          files: List.of(_files),
          classId: _classId,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      _snack(
        error is FormatException
            ? error.message
            : ApiClient.errorMessage(
                error,
                fallback: 'Could not save. Please try again.',
              ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _decoration(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: Color(0xFF494451),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final options = widget.classOptions;
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(title: Text(widget.heading)),
      body: ResponsiveBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            _label('Date'),
            InkWell(
              key: const Key('post-date'),
              onTap: _saving ? null : _pickDate,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: _decoration('').copyWith(
                  prefixIcon: const Icon(Icons.event_outlined),
                  suffixIcon: const Icon(Icons.edit_calendar_outlined),
                ),
                child: Text(formatDate(_date)),
              ),
            ),
            if (options != null) ...[
              _label('Class'),
              DropdownButtonFormField<String>(
                key: const Key('post-class'),
                initialValue: _classId,
                isExpanded: true,
                decoration: _decoration(
                  options.isEmpty ? 'No classes available' : 'Choose a class',
                ),
                items: [
                  for (final option in options)
                    DropdownMenuItem(
                      value: option.id,
                      child: Text(
                        option.label,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _classId = value),
              ),
            ],
            _label('Title'),
            TextField(
              key: const Key('post-title'),
              controller: _title,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: _decoration('e.g. Reading together at home'),
            ),
            _label('Text or written instructions'),
            TextField(
              key: const Key('post-text'),
              controller: _text,
              minLines: 4,
              maxLines: 12,
              textCapitalization: TextCapitalization.sentences,
              decoration: _decoration(
                'Explain the tip or the steps families can follow…',
              ),
            ),
            _label('Videos (YouTube) and links'),
            TextField(
              key: const Key('post-link-url'),
              controller: _linkUrl,
              keyboardType: TextInputType.url,
              decoration: _decoration(
                'Paste a YouTube or website link',
              ).copyWith(prefixIcon: const Icon(Icons.link_rounded)),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('post-link-title'),
                    controller: _linkTitle,
                    decoration: _decoration('Link name (optional)'),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  key: const Key('post-link-add'),
                  onPressed: _saving ? null : () => _addLink(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryMid,
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Add link'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _links.length; i++)
              ResourceLinkTile(
                link: _links[i],
                onRemove: _saving
                    ? null
                    : () => setState(() => _links.removeAt(i)),
              ),
            _label('Files'),
            AttachmentsEditor(
              label: 'PDF, photos and Word files',
              pending: _files,
              busy: _saving,
              onAdd: (files) => setState(() => _files.addAll(files)),
              onRemovePending: (file) => setState(() => _files.remove(file)),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('post-save'),
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryMid,
                ),
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save and share'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
