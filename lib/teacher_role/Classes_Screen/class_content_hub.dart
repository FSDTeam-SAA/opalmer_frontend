import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/student_models.dart';
import '../../core/providers/grading_provider.dart';
import '../../core/providers/teacher_provider.dart';
import '../../core/utils/date_format.dart';
import '../../core/widgets/app_home_button.dart';
import '../Quiz_Screen/create_quiz.dart';
import '../Quiz_Screen/grading_tool.dart';
import '../Quiz_Screen/quiz_details.dart';
import '../navigation/teacher_workspace.dart';
import 'add_homework_screen.dart';
import 'create_lesson_screen.dart';
import 'widgets/class_content_shared.dart';
import 'widgets/teacher_assignment_list.dart';
import 'widgets/teacher_lesson_list.dart';

/// Opens the create form for [section] and refreshes that section afterwards.
Future<void> openClassSectionCreate(
  BuildContext context,
  WidgetRef ref,
  String classId,
  ClassSection section,
) async {
  final Widget page = switch (section) {
    ClassSection.lessons => CreateLessonScreen(classId: classId),
    ClassSection.assignments => AddHomeworkScreen(
      classId: classId,
      kind: HomeworkModel.kindAssignment,
    ),
    ClassSection.homework => AddHomeworkScreen(
      classId: classId,
      kind: HomeworkModel.kindHomework,
    ),
    ClassSection.assessments => CreateQuizScreen(classId: classId),
  };
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => TeacherContextFrame.carry(context, page)),
  );
  switch (section) {
    case ClassSection.lessons:
      ref.invalidate(classLessonsProvider(classId));
    case ClassSection.assignments:
    case ClassSection.homework:
      ref.invalidate(classHomeworkProvider(classId));
    case ClassSection.assessments:
      ref.invalidate(teacherSessionsProvider);
  }
}

/// Client: the middle icon on Class Detail opens an Assignments page with
/// four sections: Daily Lessons, Assignments, Homework and Assessments.
/// Each section has a visible (+) to add a new entry.
class ClassContentHubScreen extends ConsumerStatefulWidget {
  final String classId;
  final ClassSection initialSection;

  /// e.g. "Grade 4 · Math", shown under the page title.
  final String? classLabel;
  const ClassContentHubScreen({
    super.key,
    required this.classId,
    this.initialSection = ClassSection.assignments,
    this.classLabel,
  });

  @override
  ConsumerState<ClassContentHubScreen> createState() =>
      _ClassContentHubScreenState();
}

class _ClassContentHubScreenState extends ConsumerState<ClassContentHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: ClassSection.values.length,
    vsync: this,
    initialIndex: widget.initialSection.index,
  )..addListener(_onTab);

  void _onTab() {
    if (!_tabs.indexIsChanging && mounted) setState(() {});
  }

  ClassSection get _section => ClassSection.values[_tabs.index];

  @override
  void dispose() {
    _tabs.removeListener(_onTab);
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final section = _section;
    return Scaffold(
      appBar: AppBar(
        actions: const [AppHomeButton()],
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Assignments'),
            Text(
              widget.classLabel ??
                  'Daily Lessons · Assignments · Homework · Assessments',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        bottom: TabBar(
          key: const ValueKey('class-hub-tabs'),
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            for (final item in ClassSection.values)
              Tab(
                key: ValueKey('class-hub-tab-${item.name}'),
                icon: Icon(item.icon),
                text: item.label,
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('class-hub-add'),
        tooltip: section.addLabel,
        onPressed: () =>
            openClassSectionCreate(context, ref, widget.classId, section),
        icon: const Icon(Icons.add),
        label: Text(section.addLabel),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          TeacherLessonList(classId: widget.classId, showAddButton: false),
          TeacherAssignmentList(
            key: const ValueKey('class-hub-assignments'),
            classId: widget.classId,
            kind: HomeworkModel.kindAssignment,
            showAddButton: false,
          ),
          TeacherAssignmentList(
            key: const ValueKey('class-hub-homework'),
            classId: widget.classId,
            kind: HomeworkModel.kindHomework,
            showAddButton: false,
          ),
          TeacherAssessmentList(classId: widget.classId),
        ],
      ),
    );
  }
}

/// Assessments of one class, from the existing assessment (quiz) sessions.
class TeacherAssessmentList extends ConsumerWidget {
  final String classId;
  const TeacherAssessmentList({super.key, required this.classId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(teacherSessionsProvider(classId));
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
      children: [
        OutlinedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const GradingToolScreen()),
          ),
          icon: const Icon(Icons.open_in_new),
          label: const Text('Open all assessments and grading'),
        ),
        const SizedBox(height: 12),
        sessions.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(teacherSessionsProvider(classId)),
            child: const Text('Unable to load assessments. Retry'),
          ),
          data: (rows) {
            final list = sortNewestFirst(
              rows,
              (row) => parseDate(row['created_at'] ?? row['createdAt']),
            );
            if (list.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No assessments yet.'),
              );
            }
            return Column(
              children: list.map((session) {
                final id = session['_id']?.toString() ?? '';
                final published = session['status'] == 'published';
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: const Icon(Icons.quiz_outlined),
                    title: Text(session['title']?.toString() ?? 'Assessment'),
                    subtitle: Text(
                      '${formatDate(session['created_at'] ?? session['createdAt'], fallback: 'No date')} · ${session['questionCount'] ?? 0} questions · ${published ? 'Published' : 'Draft'}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: id.isEmpty
                        ? null
                        : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => QuizDetailScreen(sessionId: id),
                            ),
                          ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

/// The four sections as large buttons (Class Detail "Quick Actions").
/// Tapping a tile opens the hub on that section; the (+) on a tile opens
/// its create form directly.
class ClassSectionQuickActions extends ConsumerWidget {
  final String classId;
  final String? classLabel;
  const ClassSectionQuickActions({
    super.key,
    required this.classId,
    this.classLabel,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick Actions',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF222222),
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width > 700 ? 4 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.2,
          children: [
            for (final section in ClassSection.values)
              _tile(context, ref, section),
          ],
        ),
      ],
    );
  }

  Widget _tile(BuildContext context, WidgetRef ref, ClassSection section) {
    return Material(
      color: const Color(0xFFF6EEFA),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('class-quick-${section.name}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TeacherContextFrame.carry(
              context,
              ClassContentHubScreen(
                classId: classId,
                initialSection: section,
                classLabel: classLabel,
              ),
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Row(
            children: [
              Icon(section.icon, color: const Color(0xFF871DAD)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  section.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              IconButton(
                key: ValueKey('class-quick-add-${section.name}'),
                tooltip: section.addLabel,
                icon: const Icon(Icons.add_circle, color: Color(0xFF871DAD)),
                onPressed: () =>
                    openClassSectionCreate(context, ref, classId, section),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
