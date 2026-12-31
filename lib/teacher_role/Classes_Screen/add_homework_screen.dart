import 'package:opalmer_education/library/homework_suggestions.dart';
import 'package:opalmer_education/library/library_api.dart';
import 'dart:convert';

import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/student_models.dart';
import '../../core/providers/auth_provider.dart';
import '../../core/providers/teacher_provider.dart';
import '../../core/services/api_client.dart';
import '../../core/services/attachment_service.dart';
import 'package:opalmer_education/core/utils/date_format.dart';
import 'package:opalmer_education/core/utils/document_kind.dart';
import 'create_lesson_screen.dart';
import 'widgets/class_content_shared.dart';

export 'package:opalmer_education/core/utils/document_kind.dart'
    show workAttachmentExtensions;

/// Create or edit an Assignment or a Homework item. Both use the same
/// backend record, told apart by `kind`, and are never labelled as each other.
class AddHomeworkScreen extends ConsumerStatefulWidget {
  final String classId;
  final Map<String, dynamic>? homework;

  /// Values copied from another assignment ("Duplicate"); saved as new.
  final Map<String, dynamic>? copyFrom;

  /// `assignment` or `homework`. Ignored when editing (the saved kind wins).
  final String kind;

  /// Pre-selected lesson (for example "Add assignment" from a lesson card).
  final String? lessonId;
  const AddHomeworkScreen({
    super.key,
    required this.classId,
    this.homework,
    this.copyFrom,
    this.kind = HomeworkModel.kindAssignment,
    this.lessonId,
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
  final _aiPrompt = TextEditingController();
  final _youtube = TextEditingController();
  final _link = TextEditingController();
  DateTime? _due;
  DateTime _assigned = DateTime.now();
  String? _lessonId;
  bool _lessonTouched = false;
  List<PlatformFile> _files = [];
  List<Map<String, dynamic>> _existingFiles = [];
  final List<HomeworkLink> _links = [];
  bool _notifyStudent = true,
      _notifyParent = true,
      _draft = false,
      _busy = false,
      _generating = false;
  final _suggestions = GlobalKey<HomeworkSuggestionsState>();
  String? _error;
  bool get _editing => widget.homework != null;
  late final String _kind;
  bool get _isHomework => _kind == HomeworkModel.kindHomework;
  String get _noun => _isHomework ? 'homework' : 'assignment';

  @override
  void initState() {
    super.initState();
    final source = widget.homework ?? widget.copyFrom;
    _kind = source != null ? workKind(source) : widget.kind;
    _lessonId = widget.lessonId;
    final copy = widget.copyFrom;
    if (copy != null) {
      _title.text = copy['title']?.toString() ?? '';
      _instructions.text = copy['description']?.toString() ?? '';
      _points.text = '${copy['pointsPossible'] ?? 100}';
      _standards.text = _standardsText(copy['standards']);
      _links.addAll(HomeworkLink.listFrom(copy['links']));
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
    _assigned = workDate(homework) ?? DateTime.now();
    final lessonId = idOf(homework['lessonId']);
    _lessonId = lessonId.isEmpty ? null : lessonId;
    _lessonTouched = true;
    _links.addAll(HomeworkLink.listFrom(homework['links']));
    _existingFiles = (homework['file'] as List? ?? const [])
        .whereType<Map>()
        .map((file) => Map<String, dynamic>.from(file))
        .toList();
  }

  @override
  void dispose() {
    _title.dispose();
    _instructions.dispose();
    _points.dispose();
    _standards.dispose();
    _aiPrompt.dispose();
    _youtube.dispose();
    _link.dispose();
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

  /// Lessons of this class for the "lesson of the day" picker: active ones,
  /// newest lesson day first, plus the saved lesson even if archived.
  List<Map<String, dynamic>> _lessonOptions(List<dynamic> rows) {
    final sorted = sortNewestFirst(rows, lessonDay);
    final options = sorted
        .where(
          (lesson) => lesson['isArchived'] != true || idOf(lesson) == _lessonId,
        )
        .where((lesson) => idOf(lesson).isNotEmpty)
        .toList();
    final seen = <String>{};
    options.retainWhere((lesson) => seen.add(idOf(lesson)));
    final saved = widget.homework?['lessonId'];
    if (_lessonId != null && !seen.contains(_lessonId)) {
      options.insert(0, {
        '_id': _lessonId,
        'title': saved is Map
            ? (saved['title']?.toString() ?? 'Linked lesson')
            : 'Linked lesson',
        'lessonDate': saved is Map ? saved['lessonDate'] : null,
      });
    }
    return options;
  }

  void _defaultLesson(List<Map<String, dynamic>> options) {
    if (_lessonTouched || _lessonId != null || _isHomework) return;
    final today = options.where(
      (lesson) => sameDay(lessonDay(lesson), DateTime.now()),
    );
    if (today.isNotEmpty) _lessonId = idOf(today.first);
  }

  Future<void> _addLesson() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateLessonScreen(classId: widget.classId),
      ),
    );
    if (mounted) ref.invalidate(classLessonsProvider(widget.classId));
  }

  void _addLink(TextEditingController controller, {required bool youtube}) {
    var url = controller.text.trim();
    if (url.isEmpty) return;
    if (!url.contains('://')) url = 'https://$url';
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      setState(() => _error = 'Enter a full link, for example https://...');
      return;
    }
    if (youtube && !HomeworkLink.isYoutubeUrl(url)) {
      setState(
        () => _error = 'That is not a YouTube link. Add it as another link.',
      );
      return;
    }
    if (_links.length >= 20) {
      setState(() => _error = 'Add at most 20 links.');
      return;
    }
    setState(() {
      if (!_links.any((link) => link.url == url)) {
        _links.add(
          HomeworkLink(
            url: url,
            kind: HomeworkLink.isYoutubeUrl(url) ? 'youtube' : 'link',
          ),
        );
      }
      controller.clear();
      _error = null;
    });
  }

  void _addResource(LibraryResource resource) {
    final fresh = resource.links
        .where((link) => !_links.any((added) => added.url == link.url))
        .map(
          (link) => HomeworkLink(
            url: link.url,
            title: link.title.isEmpty ? resource.title : link.title,
            kind: link.isYoutube ? 'youtube' : 'link',
          ),
        )
        .toList();
    setState(() {
      if (_links.length + fresh.length > 20) {
        _error = 'Add at most 20 links.';
      } else {
        _links.addAll(fresh);
      }
    });
  }

  Future<void> _generate() async {
    final prompt = _aiPrompt.text.trim();
    if (prompt.isEmpty) {
      setState(() => _error = 'Type what the $_noun should cover first.');
      return;
    }
    setState(() {
      _generating = true;
      _error = null;
    });
    try {
      final response = await ref
          .read(apiClientProvider)
          .post(
            '/homework/ai-draft',
            data: {
              'classId': widget.classId,
              'prompt': prompt,
              'kind': _kind,
              if (_lessonId != null) 'lessonId': _lessonId,
            },
          );
      final data = response.data is Map ? response.data['data'] : null;
      if (data is! Map) throw StateError('No draft');
      if (!mounted) return;
      setState(() {
        final title = data['title']?.toString().trim() ?? '';
        final text = data['instructions']?.toString().trim() ?? '';
        if (title.isNotEmpty) _title.text = title;
        if (text.isNotEmpty) _instructions.text = text;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Draft added. Review and edit it before saving.'),
        ),
      );
      _suggestions.currentState?.find();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = ApiClient.errorMessage(
            error,
            fallback: 'Could not create a draft. Try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  String _saveError(Object error) {
    if (error is FormatException) return error.message;
    if (error is DioException && error.response?.statusCode == 413) {
      return 'This file is too large. Choose a smaller attachment.';
    }
    return ApiClient.errorMessage(
      error,
      fallback: 'Unable to save the $_noun. Please try again.',
    );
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
    // Linking a Daily Lesson is optional for both kinds: teachers must be
    // able to post an assignment on a day without a lesson.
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
        'kind': _kind,
        'title': _title.text.trim(),
        'description': _instructions.text.trim(),
        'pointsPossible': points,
        // One standard per line; the server splits and cleans them.
        'standards': _standardLines.join('\n'),
        'status': _draft ? 'draft' : 'published',
        'notifyStudent': _notifyStudent,
        'notifyParent': _notifyParent,
        'assignedDate': _assigned.toUtc().toIso8601String(),
        'links': jsonEncode(_links.map((link) => link.toJson()).toList()),
        if (_lessonId != null) 'lessonId': _lessonId,
        if (_lessonId == null && _editing) 'lessonId': '',
        if (_due != null) 'dueDate': _due!.toUtc().toIso8601String(),
        if (_editing)
          'keepFiles': jsonEncode(
            _existingFiles.map((file) => file['url']?.toString()).toList(),
          ),
      });
      for (final file in _files) {
        data.files.add(
          MapEntry(
            'file',
            await AttachmentService.multipart(
              file,
              extensions: workAttachmentExtensions,
            ),
          ),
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
      if (mounted) setState(() => _error = _saveError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickFiles() async {
    final selected = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: true,
      type: FileType.custom,
      allowedExtensions: workAttachmentExtensions,
    );
    if (!mounted || selected == null) return;
    for (final file in selected.files) {
      final error = AttachmentService.validate(
        file,
        extensions: workAttachmentExtensions,
      );
      if (error != null) {
        setState(() => _error = error);
        return;
      }
    }
    setState(() {
      final names = _files.map((file) => file.name).toSet();
      _files = [
        ..._files,
        ...selected.files.where((file) => names.add(file.name)),
      ];
      _error = null;
    });
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    ),
  );

  Widget _aiCard() => Card(
    key: const ValueKey('homework-ai-card'),
    color: const Color(0xFFF6EEFA),
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome, color: Color(0xFF871DAD)),
              SizedBox(width: 8),
              Text(
                'AI prompt',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Describe the homework. AI fills in the title and instructions for you to review and edit.',
            style: TextStyle(fontSize: 12.5, color: Colors.black54),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey('homework-ai-prompt'),
            controller: _aiPrompt,
            minLines: 2,
            maxLines: 4,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'AI prompt',
              hintText:
                  'e.g. 10 practice problems on adding fractions with unlike denominators',
              alignLabelWithHint: true,
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              key: const ValueKey('homework-ai-generate'),
              onPressed: _busy || _generating ? null : _generate,
              icon: _generating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome),
              label: Text(_generating ? 'Generating...' : 'Generate'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _lessonPicker(AsyncValue<List<dynamic>> lessonsAsync) {
    return lessonsAsync.when(
      loading: () => const ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.today_outlined),
        title: Text('Loading lessons...'),
      ),
      error: (_, _) => TextButton(
        onPressed: () => ref.invalidate(classLessonsProvider(widget.classId)),
        child: const Text('Unable to load lessons. Retry'),
      ),
      data: (rows) {
        final options = _lessonOptions(rows);
        _defaultLesson(options);
        if (options.isEmpty) {
          return Card(
            elevation: 0,
            color: const Color(0xFFFFF7E6),
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(
                _isHomework
                    ? 'No daily lessons yet. Linking one is optional.'
                    : 'No daily lessons yet. You can still save this assignment, '
                          'or add today\'s lesson to link it.',
              ),
              trailing: TextButton.icon(
                onPressed: _busy ? null : _addLesson,
                icon: const Icon(Icons.add),
                label: const Text('Add a new daily lesson'),
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String?>(
              key: const ValueKey('work-lesson-picker'),
              initialValue: _lessonId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: _isHomework
                    ? 'Related lesson (optional)'
                    : 'Lesson of the day (optional)',
                prefixIcon: const Icon(Icons.today_outlined),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('No lesson'),
                ),
                ...options.map(
                  (lesson) => DropdownMenuItem<String?>(
                    value: idOf(lesson),
                    child: Text(
                      '${formatDate(lessonDay(lesson), fallback: 'No date')} · ${lesson['title'] ?? 'Lesson'}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() {
                      _lessonId = value;
                      _lessonTouched = true;
                    }),
            ),
            TextButton.icon(
              onPressed: _busy ? null : _addLesson,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add a new daily lesson'),
            ),
          ],
        );
      },
    );
  }

  Widget _linkField(
    TextEditingController controller, {
    required bool youtube,
    required Key key,
  }) => Row(
    children: [
      Expanded(
        child: TextField(
          key: key,
          controller: controller,
          keyboardType: TextInputType.url,
          onSubmitted: (_) => _addLink(controller, youtube: youtube),
          decoration: InputDecoration(
            labelText: youtube ? 'YouTube link' : 'Other link or resource',
            hintText: youtube
                ? 'https://www.youtube.com/watch?v=...'
                : 'https://...',
            prefixIcon: Icon(
              youtube ? Icons.play_circle_fill : Icons.link,
              color: youtube ? Colors.red : null,
            ),
          ),
        ),
      ),
      IconButton.filledTonal(
        tooltip: youtube ? 'Add YouTube link' : 'Add link',
        onPressed: _busy ? null : () => _addLink(controller, youtube: youtube),
        icon: const Icon(Icons.add),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final lessonsAsync = ref.watch(classLessonsProvider(widget.classId));
    final kindLabel = _isHomework ? 'homework' : 'assignment';
    return Scaffold(
      appBar: AppBar(
        actions: [const AppHomeButton()],
        title: Text(_editing ? 'Edit $kindLabel' : 'Create $kindLabel'),
      ),
      body: ResponsiveBody(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Row(
              children: [
                ContentBadge(workKindLabel(_kind), color: workKindColor(_kind)),
                const Spacer(),
                // Client: "Automatically populated date".
                ActionChip(
                  key: const ValueKey('work-assigned-date'),
                  avatar: const Icon(Icons.event, size: 18),
                  label: Text('Assigned ${formatDate(_assigned)}'),
                  tooltip: 'Change the assigned date',
                  onPressed: _busy
                      ? null
                      : () async {
                          final date = await showDatePicker(
                            context: context,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(
                              const Duration(days: 730),
                            ),
                            initialDate: _assigned,
                          );
                          if (mounted && date != null) {
                            setState(() => _assigned = date);
                          }
                        },
                ),
              ],
            ),
            if (_isHomework) ...[const SizedBox(height: 12), _aiCard()],
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              decoration: InputDecoration(
                labelText: _isHomework ? 'Homework title' : 'Assignment title',
              ),
            ),
            const SizedBox(height: 16),
            _lessonPicker(lessonsAsync),
            const SizedBox(height: 8),
            TextField(
              controller: _instructions,
              minLines: 4,
              maxLines: 10,
              decoration: InputDecoration(
                labelText: _isHomework
                    ? 'Homework instructions'
                    : 'Instructions',
                alignLabelWithHint: true,
              ),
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
              subtitle: const Text(
                'Late work is still accepted and marked late.',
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
                    () => _due = DateTime(
                      date.year,
                      date.month,
                      date.day,
                      23,
                      59,
                    ),
                  );
                }
              },
            ),
            _sectionTitle('Files'),
            OutlinedButton.icon(
              key: const ValueKey('work-add-files'),
              icon: const Icon(Icons.attach_file),
              label: const Text('Add PDF, screenshot/image or Word files'),
              onPressed: _busy ? null : _pickFiles,
            ),
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'PDF, JPG, PNG, DOC or DOCX. You can add several files.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
            ..._existingFiles.map(
              (file) => ListTile(
                dense: true,
                leading: Icon(
                  documentKindIcon(
                    documentKindOf(
                      file['filename']?.toString() ?? file['url']?.toString(),
                    ),
                  ),
                ),
                title: Text(
                  file['filename']?.toString().isNotEmpty == true
                      ? file['filename'].toString()
                      : 'Saved attachment',
                ),
                subtitle: const Text('Saved'),
                trailing: IconButton(
                  tooltip: 'Remove file',
                  icon: const Icon(Icons.close),
                  onPressed: _busy
                      ? null
                      : () => setState(() => _existingFiles.remove(file)),
                ),
              ),
            ),
            ..._files.map(
              (file) => ListTile(
                dense: true,
                leading: Icon(documentKindIcon(documentKindOf(file.name))),
                title: Text(file.name),
                subtitle: const Text('New'),
                trailing: IconButton(
                  tooltip: 'Remove file',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _files.remove(file)),
                ),
              ),
            ),
            _sectionTitle('Videos and links'),
            _linkField(
              _youtube,
              youtube: true,
              key: const ValueKey('work-youtube-link'),
            ),
            const SizedBox(height: 8),
            _linkField(
              _link,
              youtube: false,
              key: const ValueKey('work-other-link'),
            ),
            const SizedBox(height: 8),
            ContentLinkChips(
              links: _links,
              onRemove: (link) => setState(() => _links.remove(link)),
            ),
            const SizedBox(height: 8),
            HomeworkSuggestions(
              key: _suggestions,
              classId: widget.classId,
              text: () =>
                  '${_title.text}\n${_aiPrompt.text}\n${_instructions.text}',
              standards: () => _standardLines,
              isAdded: (resource) => resource.links.every(
                (link) => _links.any((added) => added.url == link.url),
              ),
              onAdd: _addResource,
            ),
            const SizedBox(height: 8),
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
              onChanged: (value) =>
                  setState(() => _notifyParent = value ?? true),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('work-save'),
              onPressed: _busy ? null : _save,
              child: Text(
                _busy
                    ? 'Saving...'
                    : _editing
                    ? 'Save changes'
                    : _draft
                    ? 'Save draft'
                    : 'Publish $kindLabel',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
