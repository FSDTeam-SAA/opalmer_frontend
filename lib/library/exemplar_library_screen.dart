import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/whole_word_text.dart';
import 'package:opalmer_education/student_role/widgets/student_page.dart';

import 'library_api.dart';
import 'library_detail_screen.dart';
import 'library_submit_screen.dart';
import 'library_widgets.dart';
import 'student_support_panel.dart';

/// "See It. Understand It. Achieve It." Six kinds of exemplar for one learning
/// objective, the person's saved items and, for teachers, uploads.
class ExemplarLibraryScreen extends ConsumerStatefulWidget {
  const ExemplarLibraryScreen({super.key});

  @override
  ConsumerState<ExemplarLibraryScreen> createState() =>
      _ExemplarLibraryScreenState();
}

class _ExemplarLibraryScreenState extends ConsumerState<ExemplarLibraryScreen>
    with SingleTickerProviderStateMixin {
  late final bool _teacher = ref.read(authStateProvider)?.type == 'teacher';
  late final _tabs = TabController(length: _teacher ? 3 : 2, vsync: this);

  /// What the Upload tab starts with after "Upload one".
  LibraryResource? _draft;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _upload(LibraryResource draft) {
    setState(() => _draft = draft);
    _tabs.animateTo(2);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.scaffoldBg,
    appBar: studentAppBar('Exemplar Library'),
    body: ResponsiveBody(
      child: Column(
        children: [
          Material(
            color: Colors.white,
            child: TabBar(
              controller: _tabs,
              labelPadding: const EdgeInsets.symmetric(horizontal: 6),
              tabs: [
                for (final name in [
                  'Exemplar Library',
                  'My Library',
                  if (_teacher) 'Upload',
                ])
                  Tab(child: WholeWordText(name)),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _Finder(onUpload: _teacher ? _upload : null),
                _MyLibrary(teacher: _teacher),
                if (_teacher)
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: LibraryResourceForm(
                      key: ObjectKey(_draft),
                      start:
                          _draft ??
                          const LibraryResource(
                            id: '',
                            title: '',
                            type: 'exemplar',
                          ),
                      onSaved: (_) => _tabs.animateTo(1),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Finder extends ConsumerStatefulWidget {
  final ValueChanged<LibraryResource>? onUpload;
  const _Finder({this.onUpload});

  @override
  ConsumerState<_Finder> createState() => _FinderState();
}

class _FinderState extends ConsumerState<_Finder>
    with AutomaticKeepAliveClientMixin {
  LibraryQuery _query = const LibraryQuery(type: 'exemplar');
  String _kind = 'teacher';
  bool _all = false;
  bool get _support => _kind == 'support' && !_all;
  String _selected = '';
  Map<String, int> _counts = const {};
  List<LibraryResource> _items = const [];
  int _total = 0;
  bool _loading = false;
  Object? _error;

  /// Answers to an older choice are ignored.
  int _request = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(libraryApiProvider);
      final (counts, page) = await (
        api.exemplarCounts(_query),
        // The support tab loads its own resources.
        _support
            ? Future.value(const LibraryPage(items: []))
            : api.search(
                _query.copyWith(exemplarKind: _all ? '' : _kind),
                limit: 100,
              ),
      ).wait;
      if (!mounted || request != _request) return;
      setState(() {
        _counts = counts;
        _items = page.items;
        _total = page.total;
        if (!_items.any((item) => item.id == _selected)) {
          _selected = _items.isEmpty ? '' : _items.first.id;
        }
      });
    } on ParallelWaitError catch (error) {
      if (mounted && request == _request) {
        final (first, second) = error.errors as (AsyncError?, AsyncError?);
        setState(() => _error = (first ?? second)?.error ?? error);
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  void _apply(LibraryQuery query) {
    _query = query;
    _load();
  }

  Widget _dropdown(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> onChanged,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('exemplar-$label-$value-${options.length}'),
    initialValue: options.containsKey(value) ? value : '',
    isExpanded: true,
    decoration: InputDecoration(labelText: label, isDense: true),
    items: [
      const DropdownMenuItem(value: '', child: Text('Any')),
      for (final option in options.entries)
        DropdownMenuItem(
          value: option.key,
          child: Text(option.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (value) => onChanged(value ?? ''),
  );

  static String _key(LibraryStandard item) =>
      '${item.framework}|${item.subject}|${item.code}';

  Future<void> _chooseObjective(List<String> objectives) async {
    final chosen = await showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Learning Objective'),
        children: [
          for (final text in ['', ...objectives])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, text),
              child: Text(text.isEmpty ? 'All objectives' : text),
            ),
        ],
      ),
    );
    if (chosen != null && mounted) {
      _apply(_query.copyWith(objective: chosen));
    }
  }

  List<Widget> _form() {
    final standards =
        ref
            .watch(
              libraryStandardsProvider((
                framework: _query.framework,
                grade: _query.grade,
                subject: _query.subject,
              )),
            )
            .valueOrNull ??
        const <LibraryStandard>[];
    final codes = {
      for (final item in standards)
        if (item.code.isNotEmpty)
          _key(item): [
            if (_query.framework.isEmpty)
              libraryFrameworks[item.framework] ?? '',
            item.code,
            if (_query.subject.isEmpty)
              '(${librarySubjects[item.subject] ?? item.subject})',
          ].where((text) => text.isNotEmpty).join(' '),
    };
    final inStandard = standards.where(
      (item) => _query.standard.isEmpty || item.code == _query.standard,
    );
    final topics = {
      for (final item in inStandard)
        if (item.topic.isNotEmpty) item.topic: item.topic,
    };
    final objectives = {
      for (final item in inStandard)
        if (item.objective.isNotEmpty &&
            (_query.topic.isEmpty || item.topic == _query.topic))
          item.objective,
    }.toList();
    final narrowed = _query.standard.isNotEmpty || _query.topic.isNotEmpty;
    // The verified wording comes first, so it is the one filled in.
    final objective = _query.objective.isNotEmpty
        ? _query.objective
        : narrowed && objectives.isNotEmpty
        ? objectives.first
        : '';
    return [
      const Text(
        'See It. Understand It. Achieve It.',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 14),
      const Text('Academic framework'),
      Wrap(
        spacing: 8,
        children: [
          for (final item in libraryFrameworks.entries)
            ChoiceChip(
              label: Text(item.value),
              tooltip: libraryFrameworkNames[item.key],
              selected: _query.framework == item.key,
              onSelected: (on) {
                final framework = on ? item.key : '';
                final subjects = subjectsFor(framework);
                _apply(
                  _query.copyWith(
                    framework: framework,
                    subject: subjects.length == 1
                        ? subjects.keys.single
                        : subjects.containsKey(_query.subject)
                        ? _query.subject
                        : '',
                    standard: '',
                    topic: '',
                    objective: '',
                  ),
                );
              },
            ),
        ],
      ),
      if (libraryFrameworkNames[_query.framework] case final name?)
        Text(
          name,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary,
          ),
        ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: _dropdown(
              'Grade level',
              _query.grade,
              {for (final grade in libraryGrades) grade: gradeLabel(grade)},
              (value) => _apply(
                _query.copyWith(
                  grade: value,
                  standard: '',
                  topic: '',
                  objective: '',
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _dropdown(
              'Subject',
              _query.subject,
              subjectsFor(_query.framework),
              (value) => _apply(
                _query.copyWith(
                  subject: value,
                  standard: '',
                  topic: '',
                  objective: '',
                ),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      _dropdown(
        'Academic standard',
        _query.standard.isEmpty
            ? ''
            : '${_query.framework}|${_query.subject}|${_query.standard}',
        codes,
        (value) {
          final parts = value.split('|');
          _apply(
            value.isEmpty
                ? _query.copyWith(standard: '', topic: '', objective: '')
                : _query.copyWith(
                    framework: parts[0],
                    subject: parts[1],
                    standard: parts.sublist(2).join('|'),
                    topic: '',
                    objective: '',
                  ),
          );
        },
      ),
      const SizedBox(height: 14),
      LearningObjectiveBox(
        objective,
        action: objectives.length > 1 || _query.objective.isNotEmpty
            ? TextButton(
                onPressed: () => _chooseObjective(objectives),
                child: const Text('Choose an objective'),
              )
            : null,
      ),
      const SizedBox(height: 14),
      _dropdown(
        'Topic / learning concept',
        _query.topic,
        topics,
        (value) => _apply(_query.copyWith(topic: value, objective: '')),
      ),
      if (!_query.copyWith(type: '').isEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => _apply(const LibraryQuery(type: 'exemplar')),
            child: const Text('Clear choices'),
          ),
        ),
    ];
  }

  Widget _tile(String kind) {
    final on = !_all && _kind == kind;
    final color = on ? Colors.white : AppColors.primaryMid;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? AppColors.primaryMid : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: on ? AppColors.primaryMid : Colors.grey.shade300,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('exemplar-tab-$kind'),
          onTap: () {
            _kind = kind;
            _all = false;
            _load();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  kind == 'support'
                      ? Icons.diversity_3_outlined
                      : exemplarKindIcon(kind),
                  color: color,
                ),
                const SizedBox(height: 6),
                // Room for two lines in every tile keeps them the same height.
                SizedBox(
                  height: MediaQuery.textScalerOf(context).scale(12.5) * 3,
                  child: Center(
                    child: WholeWordText(
                      exemplarKinds[kind] ?? supportTabTitle,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: on ? Colors.white : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                Text(
                  '${_counts[kind] ?? 0}',
                  style: TextStyle(fontSize: 11.5, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _results() {
    if (_error != null) {
      return [
        Text(
          ApiClient.errorMessage(
            _error!,
            fallback: 'Could not load exemplars. Please try again.',
          ),
          textAlign: TextAlign.center,
        ),
        TextButton(onPressed: _load, child: const Text('Retry')),
      ];
    }
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_items.isEmpty) {
      return [
        Text(
          _all
              ? 'No exemplars match yet.'
              : '${exemplarKinds[_kind]}: nothing here yet.',
          textAlign: TextAlign.center,
        ),
        if (widget.onUpload != null)
          TextButton(
            onPressed: () => widget.onUpload!(
              LibraryResource(
                id: '',
                title: '',
                type: 'exemplar',
                exemplarKind: _kind,
                framework: _query.framework,
                standard: _query.standard,
                objective: _query.objective,
                topic: _query.topic,
                subject: _query.subject,
                grades: [if (_query.grade.isNotEmpty) _query.grade],
              ),
            ),
            child: const Text('Upload one'),
          ),
      ];
    }
    final more = _total > _items.length
        ? [Text('Showing ${_items.length} of $_total. Narrow your choices.')]
        : const <Widget>[];
    if (_all) {
      return [
        for (final kind in exemplarKinds.entries)
          if (_items.any((item) => item.exemplarKind == kind.key)) ...[
            _heading(kind.value),
            for (final item in _items)
              if (item.exemplarKind == kind.key) LibraryResourceTile(item),
          ],
        ...more,
      ];
    }
    final others = _items.where((item) => item.id != _selected).toList();
    return [
      _Selected(id: _selected, key: ValueKey('selected-$_selected')),
      if (others.isNotEmpty) ...[
        _heading('More: ${exemplarKinds[_kind]}'),
        for (final item in others)
          LibraryResourceTile(
            item,
            onTap: () => setState(() => _selected = item.id),
          ),
      ],
      ...more,
    ];
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    ),
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final kinds = exemplarKinds.keys.toList();
    return RefreshIndicator(
      onRefresh: () {
        ref.invalidate(libraryStandardsProvider);
        return _load();
      },
      // Not lazy: a video must keep playing while the page is scrolled.
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._form(),
            const SizedBox(height: 18),
            for (var start = 0; start < kinds.length; start += 3)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    for (var i = start; i < start + 3; i++) ...[
                      if (i > start) const SizedBox(width: 8),
                      Expanded(child: _tile(kinds[i])),
                    ],
                  ],
                ),
              ),
            if (widget.onUpload != null) _tile('support'),
            if (_support) ...[
              const SizedBox(height: 14),
              StudentSupportPanel(
                grade: _query.grade,
                subject: _query.subject,
                counts: _counts,
                onUpload: widget.onUpload!,
              ),
            ] else ...[
              SwitchListTile(
                key: const ValueKey('exemplar-show-all'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Show all exemplars'),
                subtitle: _all ? null : Text(exemplarKindDetails[_kind] ?? ''),
                value: _all,
                onChanged: (value) {
                  _all = value;
                  if (!value && _kind == 'support') _kind = 'teacher';
                  _load();
                },
              ),
              const SizedBox(height: 8),
              ..._results(),
            ],
          ],
        ),
      ),
    );
  }
}

/// The chosen exemplar, opened in place.
class _Selected extends ConsumerWidget {
  final String id;
  const _Selected({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.grey.shade200),
    ),
    child: ref
        .watch(libraryResourceProvider(id))
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => TextButton(
            onPressed: () => ref.invalidate(libraryResourceProvider(id)),
            child: const Text('Could not open this exemplar. Retry'),
          ),
          data: LibraryResourceContent.new,
        ),
  );
}

class _MyLibrary extends ConsumerWidget {
  final bool teacher;
  const _MyLibrary({required this.teacher});

  @override
  Widget build(BuildContext context, WidgetRef ref) => RefreshIndicator(
    onRefresh: () {
      ref.invalidate(myLibraryResourcesProvider);
      return ref.refresh(librarySavedProvider.future);
    },
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Saved',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        ref
            .watch(librarySavedProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => TextButton(
                onPressed: () => ref.invalidate(librarySavedProvider),
                child: const Text('Could not load your library. Retry'),
              ),
              data: (page) => page.items.isEmpty
                  ? const Text(
                      'Nothing saved yet. Open an exemplar and press Save.',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final item in page.items)
                          LibraryResourceTile(item),
                        if (page.total > page.items.length)
                          Text(
                            'Showing ${page.items.length} of ${page.total}.',
                          ),
                      ],
                    ),
            ),
        if (teacher) ...[const SizedBox(height: 24), const MyLibraryUploads()],
      ],
    ),
  );
}
