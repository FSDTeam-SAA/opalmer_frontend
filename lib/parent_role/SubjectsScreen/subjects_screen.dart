import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/constants/api_constants.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/parent_role/providers/selected_child_provider.dart';
import 'package:opalmer_education/parent_role/widgets/parent_page_header.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/parent_role/SubjectsScreen/models/subject.dart'
    hide ChildProfile;
import 'package:opalmer_education/parent_role/SubjectsScreen/subject_detail_screen.dart';
import 'homework_screen.dart';
import 'package:opalmer_education/student_role/Grades/all_grades_screen.dart';
import 'attendance_screen.dart';
import 'lessons_screen.dart';
import 'behavior_record_screen.dart';
import 'academic_documents_screen.dart';
import 'grading_progress_screen.dart';

enum ParentStudyFeature {
  subjects('Subjects', Icons.school_outlined),
  // Assignments and Homework have their own lists (WorkListScreen); this
  // per-subject entry opens the subject's work on the Groups tab.
  homework('Group Work', Icons.groups_outlined),
  attendance('Attendance', Icons.how_to_reg_outlined),
  lessons('Daily Lessons', Icons.menu_book_outlined),
  behavior('Behavior Records', Icons.star_outline),
  documents('Academic Documents', Icons.folder_open_outlined),
  grades('Grades & Progress', Icons.insights_outlined);

  final String title;
  final IconData icon;
  const ParentStudyFeature(this.title, this.icon);
}

/// Subjects of the selected child (global [selectedChildProvider]); tapping
/// one opens the page for [feature]. Used as the parent "Grades" tab and for
/// the Assignments / Attendance / Behavior / ... menu entries.
class SubjectsScreen extends ConsumerStatefulWidget {
  /// When set, this child becomes the selected child for every parent screen.
  final String initialChildId;
  final String? initialChildName;
  final ParentStudyFeature feature;

  const SubjectsScreen({
    super.key,
    this.initialChildId = '',
    this.initialChildName,
    this.feature = ParentStudyFeature.subjects,
  });

  @override
  ConsumerState<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends ConsumerState<SubjectsScreen> {
  final ApiClient _api = ApiClient();

  /// Child whose subjects are loaded (or loading); null before the first load.
  String? _loadedFor;
  List<Subject> _subjects = [];
  bool _isLoadingSubjects = true;
  String? _loadError;

  String get _selectedChildId => ref.read(selectedChildIdValueProvider);

  @override
  void initState() {
    super.initState();
    if (widget.initialChildId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(selectedChildIdProvider.notifier)
            .select(widget.initialChildId);
      });
    }
  }

  void _syncSelection(String childId) {
    if (childId == _loadedFor) return;
    _loadedFor = childId;
    if (childId.isEmpty) {
      _subjects = [];
      _isLoadingSubjects = false;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && childId == _selectedChildId) _loadSubjects(childId);
    });
  }

  Future<void> _reloadChildren() async {
    ref.invalidate(linkedChildrenProvider);
    try {
      await ref.read(linkedChildrenProvider.future);
    } catch (_) {}
  }

  Future<void> _loadSubjects(String childId) async {
    setState(() {
      _isLoadingSubjects = true;
      _loadError = null;
      _subjects = [];
    });
    try {
      final response = await _api.get(ApiConstants.classesByStudent(childId));
      final classes = (response.data is Map && response.data['data'] is Map)
          ? (response.data['data']['classes'] as List? ?? const [])
          : const [];

      final subjects = classes
          .map((c) => Subject.fromJson(Map<String, dynamic>.from(c as Map)))
          .toList();

      if (!mounted || childId != _selectedChildId) return;
      setState(() {
        _subjects = subjects;
      });
    } catch (e) {
      debugPrint('Failed to load subjects: $e');
      if (mounted && childId == _selectedChildId) {
        setState(() {
          _subjects = [];
          _loadError = ApiClient.errorMessage(
            e,
            fallback: 'Unable to load subjects. Please try again.',
          );
        });
      }
    } finally {
      if (mounted && childId == _selectedChildId) {
        setState(() => _isLoadingSubjects = false);
      }
    }
  }

  String _selectedChildName() {
    return ref.read(selectedChildProvider)?.name ??
        widget.initialChildName ??
        '';
  }

  void _openSubjectDetail(Subject subject) {
    final childId = _selectedChildId;
    final childName = _selectedChildName();
    final page = switch (widget.feature) {
      ParentStudyFeature.subjects => SubjectDetailScreen(
        subject: subject,
        studentId: childId,
        studentName: childName,
      ),
      ParentStudyFeature.homework => HomeworkScreen(
        childId: childId,
        classId: subject.id,
        subjectName: subject.name,
        initialTab: HomeworkTab.groupsTab,
      ),
      ParentStudyFeature.attendance => AttendanceScreen(
        subjectName: subject.name,
        classId: subject.id,
        studentId: childId,
        studentName: childName,
      ),
      ParentStudyFeature.lessons => LessonsScreen(
        childId: childId,
        classId: subject.id,
        subjectName: subject.name,
      ),
      ParentStudyFeature.behavior => BehaviorRecordScreen(
        subjectName: subject.name,
        childId: childId,
        childName: childName,
        teacherName: subject.teacherName,
        teacherAvatar: subject.teacherAvatar,
      ),
      ParentStudyFeature.documents => AcademicDocumentsScreen(
        subjectName: subject.name,
        childId: childId,
        childName: childName,
      ),
      ParentStudyFeature.grades => GradingProgressScreen(
        subjectName: subject.name,
        childId: childId,
        classId: subject.id,
      ),
    };
    Navigator.push(context, MaterialPageRoute(builder: (context) => page));
  }

  ImageProvider? _avatarProvider(String url) {
    if (url.isEmpty) return null;
    return NetworkImage(url);
  }

  Widget _initialFallback(String name) {
    final letter = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
    return Text(
      letter,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: Color(0xFF666666),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final childrenAsync = ref.watch(linkedChildrenProvider);
    final childId = ref.watch(selectedChildIdValueProvider);
    _syncSelection(childId);
    final waitingForChildren = childId.isEmpty && childrenAsync.isLoading;
    final childrenError = childId.isEmpty && childrenAsync.hasError
        ? ApiClient.errorMessage(
            childrenAsync.error!,
            fallback: 'Unable to load students. Please try again.',
          )
        : null;
    final loadError = childrenError ?? _loadError;
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: ResponsiveBody(
        child: SafeArea(
          child: Column(
            children: [
              ParentPageHeader(title: widget.feature.title),

              if (widget.feature == ParentStudyFeature.subjects ||
                  widget.feature == ParentStudyFeature.grades)
                const AllGradesLink(padding: EdgeInsets.fromLTRB(20, 4, 20, 4)),

              const SizedBox(height: 4),

              // ── Subjects List ──
              Expanded(
                child:
                    (_isLoadingSubjects && childId.isNotEmpty) ||
                        waitingForChildren
                    ? const Center(child: CircularProgressIndicator())
                    : loadError != null
                    ? Center(
                        child: TextButton(
                          onPressed: () => childId.isEmpty
                              ? _reloadChildren()
                              : _loadSubjects(childId),
                          child: Text('$loadError Retry'),
                        ),
                      )
                    : _subjects.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                        onRefresh: () => _loadSubjects(_selectedChildId),
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          itemCount: _subjects.length,
                          itemBuilder: (context, index) {
                            return _buildSubjectCard(_subjects[index]);
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Friendly empty state; pull down or tap Refresh to check again.
  Widget _buildEmptyState() {
    final noChildren = _selectedChildId.isEmpty;
    final name = _selectedChildName();
    final title = noChildren ? 'No linked students' : 'No subjects yet';
    final message = noChildren
        ? 'Open My Students and link your child with the invitation code from the school.'
        : '${name.isEmpty ? 'Your child' : name} hasn\'t been added to any class yet. '
              'Subjects will appear here once the school assigns classes.';

    return RefreshIndicator(
      onRefresh: () =>
          noChildren ? _reloadChildren() : _loadSubjects(_selectedChildId),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: AppColors.primaryMid.withValues(alpha: 0.08),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        noChildren
                            ? Icons.family_restroom_outlined
                            : widget.feature.icon,
                        size: 44,
                        color: AppColors.primaryMid,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF222222),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: Color(0xFF666666),
                      ),
                    ),
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      onPressed: () => noChildren
                          ? _reloadChildren()
                          : _loadSubjects(_selectedChildId),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Refresh'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryMid,
                        side: BorderSide(
                          color: AppColors.primaryMid.withValues(alpha: 0.5),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubjectCard(Subject subject) {
    return GestureDetector(
      onTap: () {
        _openSubjectDetail(subject);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              offset: const Offset(0, 4),
              blurRadius: 10,
            ),
          ],
        ),
        child: Column(
          children: [
            // Upper Part: Subject Info & Stats
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // Icon
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryMid,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.monitor_heart,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  // Name
                  Expanded(
                    child: Text(
                      subject.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF333333),
                      ),
                    ),
                  ),
                  // Stats
                  Row(
                    children: [
                      _buildStat(
                        Icons.calendar_today_rounded,
                        subject.attendance,
                      ),
                      const SizedBox(width: 14),
                      _buildStat(
                        Icons.bar_chart_rounded,
                        subject.performance,
                        color: const Color(0xFFF4B84F),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: Colors.grey.shade100),

            // Lower Part: Teacher Info & View Button
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundImage: _avatarProvider(subject.teacherAvatar),
                    backgroundColor: Colors.grey.shade200,
                    child: subject.teacherAvatar.isEmpty
                        ? _initialFallback(subject.teacherName)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject.teacherName,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF333333),
                          ),
                        ),
                        Text(
                          subject.date,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => _openSubjectDetail(subject),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryMid,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(80, 36),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text(
                      "View",
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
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

  Widget _buildStat(
    IconData icon,
    String value, {
    Color color = const Color(0xFF4CB07D),
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color.withValues(alpha: 0.6)),
        const SizedBox(width: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
