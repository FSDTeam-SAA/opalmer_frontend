import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/whole_word_text.dart';
import 'package:opalmer_education/teacher_role/navigation/teacher_workspace.dart';

import 'library_api.dart';
import 'library_widgets.dart';

typedef _Choice = ({
  String grade,
  String subject,
  String supports,
  String item,
  String level,
});

final _supportsProvider = FutureProvider.autoDispose
    .family<LibraryPage, _Choice>(
      (ref, choice) => ref
          .watch(libraryApiProvider)
          .search(
            LibraryQuery(
              grade: choice.grade,
              subject: choice.subject,
              supports: choice.supports,
              supportItem: choice.item,
              languageLevel: choice.level,
            ),
            limit: 100,
          ),
    );

/// "Student Support & Differentiation": EB and SPED can be chosen on their own
/// or together, for students who need both.
class StudentSupportPanel extends ConsumerStatefulWidget {
  final String grade;
  final String subject;
  final Map<String, int> counts;
  final ValueChanged<LibraryResource> onUpload;
  const StudentSupportPanel({
    super.key,
    required this.grade,
    required this.subject,
    required this.counts,
    required this.onUpload,
  });

  @override
  ConsumerState<StudentSupportPanel> createState() =>
      _StudentSupportPanelState();
}

class _StudentSupportPanelState extends ConsumerState<StudentSupportPanel> {
  final Set<String> _sections = {'eb'};
  String _item = '';
  String _level = '';

  List<String> get _chosen =>
      supportSections.keys.where(_sections.contains).toList();

  void _toggle(String section) => setState(() {
    if (!_sections.remove(section)) _sections.add(section);
    if (!_chosen.any((key) => supportItems[key]!.containsKey(_item))) {
      _item = '';
    }
    if (!_sections.contains('eb')) _level = '';
  });

  Widget _section(String section) {
    final on = _sections.contains(section);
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
          key: ValueKey('support-$section'),
          onTap: () => _toggle(section),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Icon(
                  on ? Icons.check_circle : supportSectionIcon(section),
                  color: color,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: MediaQuery.textScalerOf(context).scale(12.5) * 3,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: WholeWordText(
                        supportSections[section]!,
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: on ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
                Text(
                  '${widget.counts[section] ?? 0}',
                  style: TextStyle(fontSize: 12, color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _results() {
    final choice = (
      grade: widget.grade,
      subject: widget.subject,
      supports: _chosen.join(','),
      item: _item,
      level: _level,
    );
    return ref
        .watch(_supportsProvider(choice))
        .when(
          loading: () => const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(_supportsProvider(choice)),
            child: const Text('Could not load supports. Retry'),
          ),
          data: (page) {
            int matches(LibraryResource item) =>
                item.supports.where(_sections.contains).length;
            // Resources that serve every chosen section come first.
            final groups = <int, List<LibraryResource>>{};
            for (final item in page.items) {
              groups.putIfAbsent(matches(item), () => []).add(item);
            }
            final order = groups.keys.toList()..sort((a, b) => b - a);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (page.items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Nothing here yet for these choices.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (final count in order)
                  for (final item in groups[count]!) LibraryResourceTile(item),
                if (page.total > page.items.length)
                  Text('Showing ${page.items.length} of ${page.total}.'),
              ],
            );
          },
        );
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(savedSupportsProvider).valueOrNull;
    final items = {for (final section in _chosen) ...supportItems[section]!};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          supportTabTitle,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const Text(
          'One place. Multiple pathways to learning. Uses the grade level and '
          'subject chosen above.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        for (final pair in const [
          ['eb', 'sped'],
          ['differentiation', 'intervention'],
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(child: _section(pair.first)),
                const SizedBox(width: 8),
                Expanded(child: _section(pair.last)),
              ],
            ),
          ),
        for (final section in _chosen)
          Text(
            supportSectionDetails[section]!,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            for (final item in items.entries)
              ChoiceChip(
                label: Text(item.value),
                selected: _item == item.key,
                onSelected: (on) => setState(() => _item = on ? item.key : ''),
              ),
          ],
        ),
        if (_sections.contains('eb')) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            key: const ValueKey('support-level'),
            initialValue: _level,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'English language proficiency',
              isDense: true,
            ),
            items: [
              const DropdownMenuItem(value: '', child: Text('Any level')),
              for (final level in languageLevels.entries)
                DropdownMenuItem(value: level.key, child: Text(level.value)),
            ],
            onChanged: (value) => setState(() => _level = value ?? ''),
          ),
        ],
        const SizedBox(height: 12),
        if (_sections.isEmpty)
          const Text(
            'Choose at least one section.',
            textAlign: TextAlign.center,
          )
        else
          _results(),
        if (_sections.contains('intervention'))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: DashboardLinkCard(
              icon: Icons.insights_outlined,
              title: 'My students\' progress',
              detail: 'Class and student performance and attendance',
              page: () =>
                  const TeacherClassPicker(feature: TeacherFeature.reports),
            ),
          ),
        const SizedBox(height: 10),
        if (saved != null)
          Text(
            saved == 0
                ? 'Saved resources: 0. Open a resource and press Save to '
                      'build your collection.'
                : 'Saved resources: $saved. Find them in My Library.',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => widget.onUpload(
              LibraryResource(
                id: '',
                title: '',
                type: 'strategy',
                subject: widget.subject,
                grades: [if (widget.grade.isNotEmpty) widget.grade],
                supports: _chosen,
                supportTypes: [if (_item.isNotEmpty) _item],
                levels: [if (_level.isNotEmpty) _level],
              ),
            ),
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('Upload a support'),
          ),
        ),
      ],
    );
  }
}
