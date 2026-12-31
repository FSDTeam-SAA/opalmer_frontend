import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/chat/providers/translation_settings_provider.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/services/resource_content_service.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/resource_attachments.dart';
import 'package:opalmer_education/student_role/widgets/student_page.dart';

import 'library_api.dart';
import 'library_widgets.dart';

/// Teachers add a resource, or change one of their own.
class LibrarySubmitScreen extends StatelessWidget {
  final LibraryResource? resource;
  const LibrarySubmitScreen({super.key, this.resource});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.scaffoldBg,
    appBar: studentAppBar(
      resource == null ? 'Suggest a resource' : 'Edit resource',
    ),
    body: ResponsiveBody(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LibraryResourceForm(
              start: resource ?? const LibraryResource(id: '', title: ''),
              onSaved: (_) {
                if (resource != null) Navigator.pop(context);
              },
            ),
            if (resource == null) ...[
              const SizedBox(height: 28),
              const MyLibraryUploads(),
            ],
          ],
        ),
      ),
    ),
  );
}

/// The upload form. [start] is the resource being edited, or a new one (empty
/// id) that may already carry a standard and objective.
class LibraryResourceForm extends ConsumerStatefulWidget {
  final LibraryResource start;
  final ValueChanged<String> onSaved;
  const LibraryResourceForm({
    super.key,
    required this.start,
    required this.onSaved,
  });

  @override
  ConsumerState<LibraryResourceForm> createState() =>
      _LibraryResourceFormState();
}

class _LibraryResourceFormState extends ConsumerState<LibraryResourceForm> {
  late final LibraryResource _start = widget.start;
  late final _fields = {
    for (final MapEntry(:key, :value) in {
      'title': _start.title,
      'description': _start.description,
      'topic': _start.topic,
      'standard': _start.standard,
      'objective': _start.objective,
      'provider': _start.provider,
      'body': _start.body,
      'questions': questionsToText(_start.questions),
      'exemplar': _start.exemplar,
      'link': _start.links.map((link) => link.url).join('\n'),
    }.entries)
      key: TextEditingController(text: value),
  };
  late final Set<String> _grades = {..._start.grades};
  late String _framework = _start.framework;
  late String? _subject = _start.subject.isEmpty ? null : _start.subject;
  late String? _type = _start.type.isEmpty ? null : _start.type;
  late String _kind = _start.exemplarKind.isEmpty
      ? 'teacher'
      : _start.exemplarKind;
  late String _level = _start.exemplarLevel;
  late final Set<String> _supports = {..._start.supports};
  late final Set<String> _supportTypes = {..._start.supportTypes};
  late final Set<String> _levels = {..._start.levels};

  /// Supports are written for staff; the teacher can open them to families.
  late bool _staffOnly = _start.audience.isEmpty
      ? _start.supports.isNotEmpty
      : _start.audience.length == 1 && _start.audience.single == 'teacher';
  late String _visibility = _start.visibility;
  late String _relatedTo = _start.relatedTo;
  late String _language = _start.language;
  bool _studentWork = false;

  /// Standards that match what is typed, and the objective one of them filled.
  List<LibraryStandard> _matches = const [];
  String _filled = '';
  Timer? _lookup;
  List<PlatformFile> _files = [];
  bool _rights = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _lookup?.cancel();
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _text(String key) => _fields[key]!.text.trim();

  bool get _exemplar => _type == 'exemplar';
  bool get _private => _visibility == 'private';

  void _use(LibraryStandard item) => setState(() {
    _fields['standard']!.text = item.code;
    // Never overwrite an objective the teacher wrote.
    if (item.objective.isNotEmpty &&
        (_text('objective').isEmpty || _text('objective') == _filled)) {
      _fields['objective']!.text = _filled = item.objective;
    }
    if (_text('topic').isEmpty) _fields['topic']!.text = item.topic;
    _matches = const [];
  });

  void _findStandard() {
    _lookup?.cancel();
    final text = _text('standard');
    if (text.isEmpty) {
      setState(() => _matches = const []);
      return;
    }
    _lookup = Timer(const Duration(milliseconds: 400), () async {
      try {
        final found = await ref
            .read(libraryApiProvider)
            .standards(framework: _framework, subject: _subject ?? '', q: text);
        if (!mounted || text != _text('standard')) return;
        final exact = found.where(
          (item) => item.code.toLowerCase() == text.toLowerCase(),
        );
        if (exact.length == 1) {
          _use(exact.single);
        } else {
          setState(
            () => _matches = found
                .where((item) => item.code.isNotEmpty)
                .take(5)
                .toList(),
          );
        }
      } catch (_) {
        // Only a convenience: the teacher can still type everything.
      }
    });
  }

  Future<void> _submit() async {
    final links = <ResourceLink>[];
    for (final line in _text('link').split(RegExp(r'\s+'))) {
      if (line.isEmpty) continue;
      final link = ResourceLink.fromInput(line);
      if (link == null) {
        setState(() => _error = 'This link does not look right: $line');
        return;
      }
      // An unchanged link keeps its title.
      links.add(
        _start.links.where((old) => old.url == link.url).firstOrNull ?? link,
      );
    }
    final problem = _text('title').isEmpty
        ? 'Enter a title.'
        : _subject == null || _type == null
        ? 'Choose a subject and a type.'
        : _grades.isEmpty
        ? 'Choose at least one grade.'
        : links.isEmpty &&
              _files.isEmpty &&
              _start.files.isEmpty &&
              _text('body').isEmpty &&
              _text('questions').isEmpty &&
              _text('exemplar').isEmpty
        ? 'Add a link, a file, text or questions.'
        : (_type == 'video' || (_exemplar && _kind == 'video')) && links.isEmpty
        ? 'Paste the video link.'
        : _exemplar && _kind == 'student' && !_studentWork
        ? 'Confirm the permission for the student work.'
        : !_rights
        ? 'Confirm that this resource may be shared.'
        : null;
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await ref
          .read(libraryApiProvider)
          .submit(
            {
              for (final entry in _fields.entries)
                // Unchanged questions are not sent: the text form has no room
                // for the explanation of a choice question.
                if (entry.key != 'link' &&
                    (entry.key != 'questions' ||
                        _start.id.isEmpty ||
                        _text('questions') !=
                            questionsToText(_start.questions).trim()) &&
                    (_start.id.isNotEmpty || _text(entry.key).isNotEmpty))
                  entry.key: _text(entry.key),
              'subject': _subject!,
              'type': _type!,
              'language': _language,
              'framework': _framework,
              'visibility': _visibility,
              'supports': supportSections.keys
                  .where(_supports.contains)
                  .join(','),
              'supportItems': _supportTypes.join(','),
              'languageLevels': _levels.join(','),
              if (_supports.isNotEmpty || _start.audience.isNotEmpty)
                'audience': _supports.isEmpty
                    ? _start.audience.join(',')
                    : _staffOnly
                    ? 'teacher'
                    : 'student,parent,teacher',
              if (_exemplar) 'exemplarKind': _kind,
              if (_exemplar && _kind == 'student') ...{
                'exemplarLevel': _level,
                'studentWorkConfirmed': 'true',
              },
              if (!_exemplar) 'relatedTo': _relatedTo,
            },
            id: _start.id,
            grades: libraryGrades.where(_grades.contains).toList(),
            links: links,
            files: _files,
          );
      if (!mounted) return;
      for (final controller in _fields.values) {
        controller.clear();
      }
      setState(() {
        _grades.clear();
        _files = [];
        _rights = _studentWork = false;
        _relatedTo = _filled = '';
      });
      ref.invalidate(myLibraryResourcesProvider);
      if (_start.id.isNotEmpty) {
        ref.invalidate(libraryResourceProvider(_start.id));
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      widget.onSaved(message);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is FormatException
              ? error.message
              : ApiClient.errorMessage(
                  error,
                  fallback: 'Could not send this resource. Please try again.',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _input(
    String key,
    String label, {
    String? hint,
    int lines = 1,
    VoidCallback? onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      key: ValueKey('submit-$key'),
      controller: _fields[key],
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 6,
      onChanged: onChanged == null ? null : (_) => onChanged(),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: lines > 1,
      ),
    ),
  );

  Widget _choice(
    String label,
    String? value,
    Map<String, String> options,
    ValueChanged<String?> onChanged,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: DropdownButtonFormField<String>(
      key: ValueKey('submit-$label'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final option in options.entries)
          DropdownMenuItem(
            value: option.key,
            child: Text(option.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: _busy ? null : onChanged,
    ),
  );

  List<Widget> _exemplarFields() => [
    _choice(
      'Exemplar type',
      _kind,
      exemplarKinds,
      (value) => setState(() => _kind = value ?? 'teacher'),
    ),
    Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text(
        exemplarKindDetails[_kind]!,
        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
      ),
    ),
    if (_kind == 'student') ...[
      _choice('Level of this work', _level, {
        '': 'Not given',
        ...exemplarLevels,
      }, (value) => setState(() => _level = value ?? '')),
      CheckboxListTile(
        key: const ValueKey('submit-student-work'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _studentWork,
        onChanged: _busy
            ? null
            : (value) => setState(() => _studentWork = value ?? false),
        title: const Text(
          'The student and family gave permission, and names, faces and '
          'other details are removed.',
        ),
      ),
      const SizedBox(height: 8),
    ],
  ];

  Widget _chips(
    String label,
    Map<String, String> options,
    Set<String> chosen, {
    VoidCallback? onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        Wrap(
          spacing: 6,
          children: [
            for (final option in options.entries)
              FilterChip(
                key: ValueKey('submit-chip-${option.key}'),
                label: Text(option.value),
                selected: chosen.contains(option.key),
                onSelected: _busy
                    ? null
                    : (on) => setState(() {
                        on ? chosen.add(option.key) : chosen.remove(option.key);
                        onChanged?.call();
                      }),
              ),
          ],
        ),
      ],
    ),
  );

  List<Widget> _supportFields() => [
    _chips(
      'Student Support & Differentiation (optional)',
      supportSections,
      _supports,
      onChanged: () {
        // Choices of a section that was switched off go with it.
        for (final section in supportItems.entries) {
          if (!_supports.contains(section.key)) {
            _supportTypes.removeAll(section.value.keys);
          }
        }
        if (!_supports.contains('eb')) _levels.clear();
        if (_supports.length == 1 && _start.id.isEmpty) _staffOnly = true;
      },
    ),
    for (final section in supportSections.entries)
      if (_supports.contains(section.key))
        _chips(section.value, supportItems[section.key]!, _supportTypes),
    if (_supports.contains('eb'))
      _chips(
        'English language proficiency (none means every level)',
        languageLevels,
        _levels,
      ),
    if (_supports.isNotEmpty) ...[
      SwitchListTile(
        key: const ValueKey('submit-staff-only'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Only for teachers and school staff'),
        value: _staffOnly,
        onChanged: _busy ? null : (value) => setState(() => _staffOnly = value),
      ),
      const Text(
        'Never include a student\'s name, plan (IEP) or records.',
        style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
      ),
      const SizedBox(height: 14),
    ],
  ];

  Widget _relatedField() {
    final exemplars =
        ref
            .watch(
              exemplarChoicesProvider((
                framework: _framework,
                subject: _subject!,
              )),
            )
            .valueOrNull ??
        const <LibraryResource>[];
    final options = {
      '': 'None',
      for (final item in exemplars) item.id: item.title,
      // Keeps the link when the exemplar is outside this list.
      if (_relatedTo.isNotEmpty &&
          !exemplars.any((item) => item.id == _relatedTo))
        _relatedTo: 'Current exemplar',
    };
    return KeyedSubtree(
      key: ValueKey('related-${options.length}-$_relatedTo'),
      child: _choice(
        'Goes with this exemplar (optional)',
        _relatedTo,
        options,
        (value) => setState(() => _relatedTo = value ?? ''),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final languages = ref.watch(chatLanguagesProvider).valueOrNull?.items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _choice(
          'Who can see it',
          _visibility,
          libraryVisibility,
          (value) => setState(() => _visibility = value ?? 'everyone'),
        ),
        Text(
          _private
              ? 'Only you can open it. You can share it later.'
              : 'The admin checks every resource before students and '
                    'families can see it.',
        ),
        const SizedBox(height: 16),
        _input('title', 'Title'),
        _choice(
          'Type',
          _type,
          libraryTypes,
          (value) => setState(() => _type = value),
        ),
        if (_exemplar) ..._exemplarFields(),
        ..._supportFields(),
        _choice(
          'Academic framework',
          _framework,
          {'': 'None', ...libraryFrameworkNames},
          (value) {
            setState(() {
              _framework = value ?? '';
              if (!subjectsFor(_framework).containsKey(_subject)) {
                _subject = null;
              }
            });
            _findStandard();
          },
        ),
        KeyedSubtree(
          key: ValueKey('subjects-$_framework'),
          child: _choice('Subject', _subject, subjectsFor(_framework), (value) {
            setState(() => _subject = value);
            _findStandard();
          }),
        ),
        const Text('Grades'),
        Wrap(
          spacing: 6,
          children: [
            for (final grade in libraryGrades)
              FilterChip(
                label: Text(gradeLabel(grade)),
                selected: _grades.contains(grade),
                onSelected: _busy
                    ? null
                    : (on) => setState(
                        () => on ? _grades.add(grade) : _grades.remove(grade),
                      ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (languages != null && languages.isNotEmpty)
          _choice('Language', _language, {
            for (final item in languages) item.code: item.name,
          }, (value) => setState(() => _language = value ?? 'en')),
        _input(
          'standard',
          'Academic standard (optional)',
          hint: 'e.g. 6.4(B)',
          onChanged: _findStandard,
        ),
        for (final item in _matches)
          ListTile(
            dense: true,
            leading: const Icon(Icons.subdirectory_arrow_right),
            title: Text(
              '${libraryFrameworks[item.framework] ?? ''} ${item.code}'.trim(),
            ),
            subtitle: item.objective.isEmpty
                ? null
                : Text(item.objective, maxLines: 2),
            onTap: () => _use(item),
          ),
        _input(
          'objective',
          'Learning Objective',
          hint: 'Students will be able to...',
          lines: 2,
        ),
        _input('topic', 'Topic / learning concept', hint: 'e.g. Fractions'),
        if (!_exemplar && _subject != null) _relatedField(),
        _input('description', 'Short description', lines: 2),
        _input(
          'link',
          'YouTube or website links',
          hint: 'One link per line',
          lines: 2,
        ),
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () async {
                  final picked = await pickResourceFiles(
                    context,
                    remaining:
                        kMaxResourceFiles - _start.files.length - _files.length,
                    extensions: kLibraryFileExtensions,
                  );
                  if (mounted) {
                    setState(() => _files = [..._files, ...picked]);
                  }
                },
          icon: const Icon(Icons.attach_file),
          label: const Text('Add files'),
        ),
        const SizedBox(height: 8),
        if (_start.files.isNotEmpty)
          Text('Already attached: ${_start.files.length}'),
        AttachmentChipList(
          pending: _files,
          onRemovePending: _busy
              ? null
              : (file) => setState(
                  () => _files = _files.where((f) => f != file).toList(),
                ),
        ),
        const SizedBox(height: 14),
        _input('body', 'Reading passage or text (optional)', lines: 3),
        _input(
          'questions',
          'Practice questions (optional)',
          hint: 'What is 2 + 2? | 3 | 4 | 5 | B',
          lines: 3,
        ),
        const Text(
          'One question per line: the question, the choices and the '
          'letter of the correct choice, separated by |. For an open '
          'question write the question | a sample answer.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 14),
        _input(
          'exemplar',
          _exemplar ? 'The exemplar' : 'Model answer (optional)',
          lines: 3,
        ),
        _input('provider', 'Who made it?'),
        CheckboxListTile(
          key: const ValueKey('submit-rights'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _rights,
          onChanged: _busy
              ? null
              : (value) => setState(() => _rights = value ?? false),
          title: const Text(
            'We may share this, and it contains no student information.',
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
        FilledButton(
          key: const ValueKey('submit-send'),
          onPressed: _busy ? null : _submit,
          child: Text(
            _busy
                ? 'Sending…'
                : _private
                ? 'Save'
                : 'Send for approval',
          ),
        ),
      ],
    );
  }
}

/// The teacher's own uploads and what happened to each of them.
class MyLibraryUploads extends ConsumerStatefulWidget {
  const MyLibraryUploads({super.key});

  @override
  ConsumerState<MyLibraryUploads> createState() => _MyLibraryUploadsState();
}

class _MyLibraryUploadsState extends ConsumerState<MyLibraryUploads> {
  Future<void> _delete(LibraryResource resource) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete this resource?'),
        content: Text(resource.title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(libraryApiProvider).delete(resource.id);
      if (mounted) ref.invalidate(myLibraryResourcesProvider);
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ApiClient.errorMessage(error, fallback: 'Could not delete it.'),
          ),
        ),
      );
    }
  }

  Future<void> _edit(LibraryResource item) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      // The list leaves out the text, questions and exemplar.
      final full = await ref.read(libraryApiProvider).open(item.id);
      if (!mounted) return;
      await navigator.push(
        MaterialPageRoute(builder: (_) => LibrarySubmitScreen(resource: full)),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ApiClient.errorMessage(error, fallback: 'Could not open it.'),
          ),
        ),
      );
    }
  }

  static String _status(LibraryResource item) => switch (item.status) {
    _ when item.visibility == 'private' => 'Only you',
    'published' when item.visibility == 'school' => 'Published for your school',
    'published' => 'Published',
    'rejected' => 'Not approved: ${item.reviewNote}',
    'draft' => 'Not published',
    _ => 'Waiting for approval',
  };

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'My uploads',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 10),
      ref
          .watch(myLibraryResourcesProvider)
          .when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => TextButton(
              onPressed: () => ref.invalidate(myLibraryResourcesProvider),
              child: const Text('Could not load your resources. Retry'),
            ),
            data: (page) => page.items.isEmpty
                ? const Text('Nothing yet.')
                : Column(
                    children: [
                      for (final item in page.items)
                        LibraryResourceTile(
                          item,
                          footer: Text(
                            _status(item),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          trailing: PopupMenuButton<String>(
                            tooltip: 'Edit or delete',
                            onSelected: (choice) =>
                                choice == 'edit' ? _edit(item) : _delete(item),
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              if (item.status != 'published')
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete'),
                                ),
                            ],
                          ),
                        ),
                      if (page.total > page.items.length)
                        Text('Showing ${page.items.length} of ${page.total}.'),
                    ],
                  ),
          ),
    ],
  );
}
