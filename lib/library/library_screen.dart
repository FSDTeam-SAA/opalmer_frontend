import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/chat/providers/translation_settings_provider.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/parent_role/providers/selected_child_provider.dart';
import 'package:opalmer_education/student_role/widgets/student_page.dart';

import 'exemplar_library_screen.dart';
import 'library_api.dart';
import 'library_submit_screen.dart';
import 'library_widgets.dart';

/// Pre-K to 12 resources for every role: search, filters and, for students
/// and parents, resources matched to released grades.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  LibraryQuery _query = const LibraryQuery();
  List<LibraryResource> _items = const [];
  int _page = 0;
  int _totalPages = 1;
  int _total = 0;
  bool _loading = false;
  Object? _error;

  /// Answers to an older search are ignored.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading && !reset) return;
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) {
        _items = const [];
        _page = 0;
      }
    });
    try {
      final result = await ref
          .read(libraryApiProvider)
          .search(_query, page: _page + 1);
      if (!mounted || request != _request) return;
      final seen = _items.map((item) => item.id).toSet();
      setState(() {
        _items = [
          ..._items,
          ...result.items.where((item) => seen.add(item.id)),
        ];
        _page = result.page;
        _totalPages = result.totalPages;
        _total = result.total;
      });
    } catch (error) {
      if (mounted && request == _request) setState(() => _error = error);
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  void _apply(LibraryQuery query) {
    _query = query;
    _load(reset: true);
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => _apply(_query.copyWith(q: text.trim())),
    );
  }

  Widget _filter(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> onChanged,
  ) => SizedBox(
    width: 165,
    child: DropdownButtonFormField<String>(
      // A value that is no longer offered falls back to "Any".
      key: ValueKey('$label-$value-${options.length}'),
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
    ),
  );

  Map<String, String> _choices(
    List<String> values,
    String current, [
    String Function(String)? name,
  ]) => {
    for (final value in {...values, if (current.isNotEmpty) current})
      value: name?.call(value) ?? value,
  };

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authStateProvider)?.type ?? '';
    final teacher = role == 'teacher';
    final facets =
        ref
            .watch(
              libraryFacetsProvider((
                grade: _query.grade,
                subject: _query.subject,
              )),
            )
            .valueOrNull ??
        const LibraryFacets();
    final languages = ref.watch(chatLanguagesProvider).valueOrNull;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: studentAppBar('Resources'),
      floatingActionButton: teacher
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LibrarySubmitScreen()),
              ),
              icon: const Icon(Icons.add),
              label: const Text('Suggest a resource'),
            )
          : null,
      body: ResponsiveBody(
        child: RefreshIndicator(
          onRefresh: () {
            ref.invalidate(libraryRecommendedProvider);
            return _load(reset: true);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              DashboardLinkCard(
                icon: Icons.star_outline,
                title: 'Exemplar Library',
                detail: 'See it. Understand it. Achieve it.',
                page: () => const ExemplarLibraryScreen(),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const ValueKey('library-search'),
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  labelText: 'Search resources',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: _onSearch,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final subject in librarySubjects.entries)
                    ChoiceChip(
                      label: Text(subject.value),
                      selected: _query.subject == subject.key,
                      onSelected: (on) => _apply(
                        _query.copyWith(
                          subject: on ? subject.key : '',
                          topic: '',
                          standard: '',
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _filter(
                    'Grade',
                    _query.grade,
                    {for (final g in libraryGrades) g: gradeLabel(g)},
                    (value) => _apply(
                      _query.copyWith(grade: value, topic: '', standard: ''),
                    ),
                  ),
                  _filter(
                    'Type',
                    _query.type,
                    libraryTypes,
                    (value) => _apply(_query.copyWith(type: value)),
                  ),
                  _filter(
                    'Topic',
                    _query.topic,
                    _choices(facets.topics, _query.topic),
                    (value) => _apply(_query.copyWith(topic: value)),
                  ),
                  _filter(
                    'Framework',
                    _query.framework,
                    libraryFrameworks,
                    (value) => _apply(_query.copyWith(framework: value)),
                  ),
                  _filter(
                    'Standard / TEKS',
                    _query.standard,
                    _choices(facets.standards, _query.standard),
                    (value) => _apply(_query.copyWith(standard: value)),
                  ),
                  _filter(
                    'Language',
                    _query.language,
                    _choices(
                      facets.languages,
                      _query.language,
                      (code) => languages?.nameOf(code) ?? code,
                    ),
                    (value) => _apply(_query.copyWith(language: value)),
                  ),
                ],
              ),
              if (!_query.isEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () {
                      _debounce?.cancel();
                      _search.clear();
                      _apply(const LibraryQuery());
                    },
                    child: const Text('Clear search and filters'),
                  ),
                ),
              const SizedBox(height: 12),
              if (_query.isEmpty && !teacher) _Recommended(role: role),
              if (_items.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _total == 1 ? '1 resource' : '$_total resources',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              for (final item in _items) LibraryResourceTile(item),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                _Notice(
                  ApiClient.errorMessage(
                    _error!,
                    fallback: 'Could not load resources. Please try again.',
                  ),
                  action: 'Retry',
                  onAction: _load,
                )
              else if (_items.isEmpty)
                _Notice(
                  _query.isEmpty
                      ? 'No resources have been published yet.'
                      : 'No resources match. Try fewer filters.',
                )
              else if (_page < _totalPages)
                Center(
                  child: OutlinedButton(
                    onPressed: _load,
                    child: const Text('Show more'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final String text;
  final String action;
  final VoidCallback? onAction;
  const _Notice(this.text, {this.action = '', this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        Text(text, textAlign: TextAlign.center),
        if (onAction != null)
          TextButton(onPressed: onAction, child: Text(action)),
      ],
    ),
  );
}

/// Resources for the student (or the parent's selected child).
class _Recommended extends ConsumerWidget {
  final String role;
  const _Recommended({required this.role});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = role == 'parent'
        ? ref.watch(selectedChildIdValueProvider)
        : '';
    if (role == 'parent' && child.isEmpty) return const SizedBox.shrink();
    final groups =
        ref.watch(libraryRecommendedProvider(child)).valueOrNull ?? const [];
    if (groups.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in groups) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              group.reason,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          for (final item in group.resources) LibraryResourceTile(item),
          const SizedBox(height: 8),
        ],
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'All resources',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
