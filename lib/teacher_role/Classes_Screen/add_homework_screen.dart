import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/teacher_provider.dart';
import '../../core/services/attachment_service.dart';
import 'package:opalmer_education/core/utils/date_format.dart';

class AddHomeworkScreen extends ConsumerStatefulWidget {
  final String classId;
  final Map<String, dynamic>? homework;

  /// Values copied from another assignment ("Duplicate"); saved as new.
  final Map<String, dynamic>? copyFrom;
  const AddHomeworkScreen({
    super.key,
    required this.classId,
    this.homework,
    this.copyFrom,
  });
  @override
  ConsumerState<AddHomeworkScreen> createState() => _AddHomeworkScreenState();
}

class _AddHomeworkScreenState extends ConsumerState<AddHomeworkScreen> {
  final _title = TextEditingController();
  final _instructions = TextEditingController();
  final _points = TextEditingController(text: '100');
  // Client: teachers copy and paste standards and add them daily.
  final _standards = TextEditingController();
  DateTime? _due;
  List<PlatformFile> _files = [];
  bool _notifyStudent = true,
      _notifyParent = true,
      _draft = false,
      _busy = false;
  String? _error;
  bool get _editing => widget.homework != null;
  @override
  void initState() {
    super.initState();
    final copy = widget.copyFrom;
    if (copy != null) {
      _title.text = copy['title']?.toString() ?? '';
      _instructions.text = copy['description']?.toString() ?? '';
      _points.text = '${copy['pointsPossible'] ?? 100}';
      _standards.text = _standardsText(copy['standards']);
      final now = DateTime.now();
      _due = DateTime(now.year, now.month, now.day, 23, 59);
    }
    final homework = widget.homework;
    if (homework == null) return;
    _standards.text = _standardsText(homework['standards']);
    _title.text = homework['title']?.toString() ?? '';
    _instructions.text = homework['description']?.toString() ?? '';
    _points.text = '${homework['pointsPossible'] ?? 100}';
    _due = DateTime.tryParse(homework['dueDate']?.toString() ?? '')?.toLocal();
    _draft = homework['status'] == 'draft';
  }

  @override
  void dispose() {
    _title.dispose();
    _instructions.dispose();
    _points.dispose();
    _standards.dispose();
    super.dispose();
  }

  static String _standardsText(dynamic value) => value is List
      ? value.map((item) => item.toString()).join('\n')
      : (value?.toString() ?? '');

  List<String> get _standardLines => _standards.text
      .split(RegExp(r'\r?\n|;'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  Future<void> _pasteStandards() async {
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    final text = clip?.text?.trim() ?? '';
    if (text.isEmpty || !mounted) return;
    setState(() {
      final current = _standards.text.trim();
      _standards.text = current.isEmpty ? text : '$current\n$text';
    });
  }

  /// Fills standards from the newest assignment in this class that has any.
  Future<void> _useLastStandards() async {
    try {
      final rows = await ref.read(classHomeworkProvider(widget.classId).future);
      final withStandards =
          rows
              .whereType<Map>()
              .where((row) => row['_id'] != widget.homework?['_id'])
              .where(
                (row) =>
                    row['standards'] is List &&
                    (row['standards'] as List).isNotEmpty,
              )
              .toList()
            ..sort(
              (a, b) => (b['created_at'] ?? b['createdAt'] ?? '')
                  .toString()
                  .compareTo(
                    (a['created_at'] ?? a['createdAt'] ?? '').toString(),
                  ),
            );
      if (!mounted) return;
      if (withStandards.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No earlier assignment has standards yet.'),
          ),
        );
        return;
      }
      setState(
        () =>
            _standards.text = _standardsText(withStandards.first['standards']),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load earlier assignments.')),
        );
      }
    }
  }

  Future<void> _save() async {
    final points = double.tryParse(_points.text);
    if (_title.text.trim().isEmpty ||
        points == null ||
        points <= 0 ||
        points > 10000) {
      setState(() => _error = 'Enter a title and valid points possible.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = ref.read(authStateProvider);
      if (user == null) throw StateError('Sign in required');
      final data = FormData.fromMap({
        'classId': widget.classId,
        'userId': user.id,
        'title': _title.text.trim(),
        'description': _instructions.text.trim(),
        'pointsPossible': points,
        // One standard per line; the server splits and cleans them.
        'standards': _standardLines.join('\n'),
        'status': _draft ? 'draft' : 'published',
        'notifyStudent': _notifyStudent,
        'notifyParent': _notifyParent,
        if (_due != null) 'dueDate': _due!.toUtc().toIso8601String(),
      });
      for (final file in _files) {
        data.files.add(
          MapEntry('file', await AttachmentService.multipart(file)),
        );
      }
      final api = ref.read(apiClientProvider);
      if (_editing) {
        await api.put(
          '/homework/update/${widget.homework!['_id']}',
          data: data,
        );
      } else {
        await api.post(
          '/homework/create',
          data: data,
          options: AttachmentService.uploadOptions,
        );
      }
      ref.invalidate(classHomeworkProvider(widget.classId));
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() => _error = AttachmentService.errorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: [const AppHomeButton()],
      title: Text(_editing ? 'Edit assignment' : 'Create assignment'),
    ),
    body: ResponsiveBody(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Assignment title'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _instructions,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Instructions'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _points,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Points possible'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _standards,
            minLines: 2,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Standards',
              hintText: 'Paste standards, one per line',
              alignLabelWithHint: true,
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: _busy ? null : _pasteStandards,
                icon: const Icon(Icons.content_paste, size: 18),
                label: const Text('Paste'),
              ),
              TextButton.icon(
                onPressed: _busy ? null : _useLastStandards,
                icon: const Icon(Icons.history, size: 18),
                label: const Text('Use last standards'),
              ),
            ],
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              _due == null ? 'Choose due date' : 'Due: ${formatDate(_due)}',
            ),
            trailing: const Icon(Icons.calendar_month),
            onTap: () async {
              final date = await showDatePicker(
                context: context,
                firstDate: _due != null && _due!.isBefore(DateTime.now())
                    ? _due!
                    : DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 730)),
                initialDate: _due ?? DateTime.now(),
              );
              if (mounted && date != null) {
                setState(
                  () =>
                      _due = DateTime(date.year, date.month, date.day, 23, 59),
                );
              }
            },
          ),
          TextButton.icon(
            icon: const Icon(Icons.attach_file),
            label: Text(
              _files.isEmpty
                  ? 'Add PDF, image, Word, video or other resources'
                  : '${_files.length} attachment(s)',
            ),
            onPressed: _busy
                ? null
                : () async {
                    final selected = await FilePicker.platform.pickFiles(
                      allowMultiple: true,
                      withData: true,
                      type: FileType.custom,
                      allowedExtensions: [
                        'pdf',
                        'mp4',
                        'webm',
                        'mov',
                        'png',
                        'jpg',
                        'jpeg',
                        'doc',
                        'docx',
                        'ppt',
                        'pptx',
                      ],
                    );
                    if (mounted && selected != null) {
                      for (final file in selected.files) {
                        final error = AttachmentService.validate(file);
                        if (error != null) {
                          setState(() => _error = error);
                          return;
                        }
                      }
                      setState(() {
                        _files = selected.files;
                        _error = null;
                      });
                    }
                  },
          ),
          if (_editing &&
              (widget.homework!['file'] as List?)?.isNotEmpty == true)
            const Text(
              'Existing attachments will be kept. Adding new files replaces them.',
            ),
          ..._files.map(
            (file) => ListTile(
              title: Text(file.name),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _files.remove(file)),
              ),
            ),
          ),
          SwitchListTile(
            title: const Text('Save as draft'),
            value: _draft,
            onChanged: (value) => setState(() => _draft = value),
          ),
          CheckboxListTile(
            title: const Text('Notify student'),
            value: _notifyStudent,
            onChanged: (value) =>
                setState(() => _notifyStudent = value ?? true),
          ),
          CheckboxListTile(
            title: const Text('Notify parent'),
            value: _notifyParent,
            onChanged: (value) => setState(() => _notifyParent = value ?? true),
          ),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(
              _busy
                  ? 'Saving...'
                  : _editing
                  ? 'Save changes'
                  : _draft
                  ? 'Save draft'
                  : 'Publish assignment',
            ),
          ),
        ],
      ),
    ),
  );
}
