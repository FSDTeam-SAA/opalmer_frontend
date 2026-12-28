import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/teacher_class_model.dart';
import '../../core/providers/teacher_provider.dart';
import '../../core/constants/api_constants.dart';

import 'student_profile.dart';
import '../navigation/teacher_workspace.dart';
import 'class_content_hub.dart';
import 'lesson_overview_screen.dart';
import 'widgets/class_content_shared.dart';
import 'assign_students_screen.dart';
import 'add_class.dart';
import 'package:opalmer_education/core/utils/date_format.dart';

class ClassDetailsScreen extends ConsumerStatefulWidget {
  final TeacherClassModel classData;
  const ClassDetailsScreen({super.key, required this.classData});

  @override
  ConsumerState<ClassDetailsScreen> createState() => _ClassDetailsScreenState();
}

class _ClassDetailsScreenState extends ConsumerState<ClassDetailsScreen> {
  late TeacherClassModel _classData;

  @override
  void initState() {
    super.initState();
    _classData = widget.classData;
  }

  @override
  Widget build(BuildContext context) {
    final classData = _classData;
    final studentsAsync = ref.watch(classStudentsProvider(classData.id));
    final lessonsAsync = ref.watch(classLessonsProvider(classData.id));
    final attendanceStatsAsync = ref.watch(
      classDetailsAttendanceProvider('class|${classData.id}'),
    );
    final performanceAsync = ref.watch(classPerformanceProvider(classData.id));
    final String todayDate = formatDate(DateTime.now());
    final String hubLabel = 'Grade ${classData.grade} · ${classData.subject}';
    void openHub(ClassSection section) => Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TeacherContextFrame(
          classData: classData,
          child: ClassContentHubScreen(
            classId: classData.id,
            initialSection: section,
            classLabel: hubLabel,
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: ResponsiveBody(
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Header ──
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  child: AppPageHeader(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            color: Color(0xFF871DAD),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      const Expanded(
                        child: Text(
                          "Class Detail",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AssignStudentsScreen(classData: classData),
                            ),
                          );
                          ref.invalidate(classStudentsProvider(classData.id));
                          ref.invalidate(teacherClassesProvider);
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            color: Color(0xFF904BBB),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.group_add,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Client: the middle icon opens the Assignments page
                      // (Daily Lessons, Assignments, Homework, Assessments).
                      Tooltip(
                        message: 'Assignments',
                        child: GestureDetector(
                          key: const ValueKey('class-detail-assignments-hub'),
                          onTap: () => openHub(ClassSection.assignments),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: Color(0xFF904BBB),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.assignment_outlined,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: () async {
                          final updatedClass =
                              await Navigator.push<TeacherClassModel>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      AddClassScreen(classToEdit: classData),
                                ),
                              );

                          if (updatedClass == null || !mounted) return;

                          setState(() {
                            _classData = updatedClass.copyWith(
                              studentCount: classData.studentCount,
                              attendance: classData.attendance,
                              performance: classData.performance,
                            );
                          });
                          ref.invalidate(teacherClassesProvider);
                          ref.invalidate(classStudentsProvider(classData.id));
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            color: Color(0xFF904BBB),
                            shape: BoxShape.circle,
                          ),
                          padding: const EdgeInsets.all(8),
                          child: Image.asset(
                            'assets/images/classes/calender.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Subtitle ──
                      Text(
                        "Grade ${classData.grade} - ${classData.subject}",
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF333333),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // ── Stats Grid ──
                      Row(
                        children: [
                          Expanded(
                            child: _buildStatBox(
                              "Students",
                              studentsAsync.when(
                                data: (students) => '${students.length}',
                                loading: () => '...',
                                error: (_, _) => 'N/A',
                              ),
                              const Color(0xFF3F99B4),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildStatBox(
                              "Date",
                              todayDate,
                              const Color(0xFFB87841),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: attendanceStatsAsync.when(
                              data: (percentage) => _buildStatBox(
                                "Attendance",
                                percentage == null ? "N/A" : "$percentage%",
                                const Color(0xFF4AA678),
                              ),
                              loading: () => _buildStatBox(
                                "Attendance",
                                "...",
                                const Color(0xFF4AA678),
                              ),
                              error: (_, _) => _buildStatBox(
                                "Attendance",
                                "Error",
                                const Color(0xFF4AA678),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildStatBox(
                              "Performance",
                              performanceAsync.when(
                                data: (value) =>
                                    value == null ? 'N/A' : '$value%',
                                loading: () => '...',
                                error: (_, _) => 'N/A',
                              ),
                              const Color(0xFFFEBD43),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 28),

                      // ── Quick Actions: the four class sections ──
                      ClassSectionQuickActions(
                        classId: classData.id,
                        classLabel: hubLabel,
                      ),

                      const SizedBox(height: 28),

                      // ── Daily Lessons Section ──
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              "Daily Lessons",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF222222),
                              ),
                            ),
                          ),
                          IconButton(
                            key: const ValueKey('class-detail-add-lesson'),
                            tooltip: 'Add lesson',
                            icon: const Icon(
                              Icons.add_circle,
                              color: Color(0xFF871DAD),
                            ),
                            onPressed: () => openClassSectionCreate(
                              context,
                              ref,
                              classData.id,
                              ClassSection.lessons,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => openHub(ClassSection.lessons),
                            child: const Text(
                              "View All",
                              style: TextStyle(
                                fontSize: 14,
                                color: Color(0xFF871DAD),
                                decoration: TextDecoration.underline,
                                decorationColor: Color(0xFF871DAD),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      SizedBox(
                        height: 136,
                        child: lessonsAsync.when(
                          data: (rows) {
                            final lessons = sortNewestFirst(
                              rows.where(
                                (row) =>
                                    row is Map && row['isArchived'] != true,
                              ),
                              lessonDay,
                            );
                            if (lessons.isEmpty) {
                              return const Center(
                                child: Text(
                                  "No lessons yet. Tap + to add today's lesson.",
                                ),
                              );
                            }
                            return ListView.builder(
                              scrollDirection: Axis.horizontal,
                              clipBehavior: Clip.none,
                              itemCount: lessons.length,
                              itemBuilder: (context, index) {
                                final lesson = lessons[index];
                                return GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => LessonOverviewScreen(
                                          lesson: lesson,
                                        ),
                                      ),
                                    );
                                  },
                                  child: _buildLessonCard(
                                    title:
                                        lesson['title'] ??
                                        lesson['objective'] ??
                                        'No Title',
                                    description:
                                        lessonSummaryText(lesson).trim().isEmpty
                                        ? (lesson['objective']?.toString() ??
                                              'No summary')
                                        : lessonSummaryText(lesson),
                                    dueDate:
                                        "Date: ${formatDate(lessonDay(lesson), fallback: 'TBD')}",
                                  ),
                                );
                              },
                            );
                          },
                          loading: () =>
                              const Center(child: CircularProgressIndicator()),
                          error: (err, stack) =>
                              Center(child: Text("Error: $err")),
                        ),
                      ),

                      const SizedBox(height: 28),

                      // ── Students Section ──
                      const Text(
                        "Students",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF222222),
                        ),
                      ),
                      const SizedBox(height: 16),

                      studentsAsync.when(
                        data: (students) {
                          if (students.isEmpty) {
                            return const Center(
                              child: Text("No students enrolled."),
                            );
                          }
                          return ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: students.length,
                            itemBuilder: (context, index) {
                              final assignment = students[index];
                              final student = assignment['studentId'];
                              if (student == null) return const SizedBox();

                              return StudentCard(
                                studentData: student,
                                classData: classData,
                              );
                            },
                          );
                        },
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (err, stack) =>
                            Center(child: Text("Error: $err")),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatBox(String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLessonCard({
    required String title,
    required String description,
    required String dueDate,
  }) {
    return Container(
      width: 250,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: Color(0xFF222222),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: TextStyle(
              color: Colors.grey.shade500,
              fontSize: 14,
              height: 1.3,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const Spacer(),
          Divider(color: Colors.grey.shade200, height: 1),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  dueDate,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                ),
              ),
              const Text(
                "View",
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF4AA678),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class StudentCard extends ConsumerWidget {
  final Map<String, dynamic> studentData;
  final TeacherClassModel classData;

  const StudentCard({
    super.key,
    required this.studentData,
    required this.classData,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final studentId = studentData['_id'] ?? '';
    final attendanceStatsAsync = ref.watch(
      classDetailsAttendanceProvider('student|$studentId|${classData.id}'),
    );
    final metric = studentData['performance'];
    final percentage = metric is Map ? metric['percentage'] : null;
    final progress =
        percentage is num &&
            percentage.isFinite &&
            percentage >= 0 &&
            percentage <= 100
        ? '${percentage.round()}%'
        : 'N/A';
    final state = studentData['state'];
    final status = studentData['isActive'] == false
        ? 'Inactive'
        : state == 'active'
        ? 'Active'
        : state == 'inactive'
        ? 'Inactive'
        : state == 'suspended'
        ? 'Suspended'
        : 'N/A';

    final name = studentData['username'] ?? studentData['name'] ?? 'Unknown';
    final avatar = studentData['avatar'];
    String? avatarUrl;
    if (avatar is Map) {
      avatarUrl = avatar['url'];
    } else if (avatar is String) {
      avatarUrl = avatar;
    }

    avatarUrl = ApiConstants.buildImageUrl(avatarUrl);

    // Handle PDF or invalid image formats in Cloudinary
    final bool isInvalidImage = avatarUrl.toLowerCase().endsWith('.pdf');
    final String effectiveAvatarUrl = isInvalidImage ? '' : avatarUrl;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => TeacherContextFrame(
              classData: classData,
              student: studentData,
              child: StudentProfileScreen(
                studentData: studentData,
                classId: classData.id,
              ),
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFF4AA678),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(12),
                    bottomLeft: Radius.circular(12),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Color(0xFFF3F4F6),
                            ),
                            clipBehavior: Clip.hardEdge,
                            child: effectiveAvatarUrl.isNotEmpty
                                ? Image.network(
                                    effectiveAvatarUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.person_outline,
                                      color: Color(0xFF871DAD),
                                    ),
                                  )
                                : const Icon(
                                    Icons.person_outline,
                                    color: Color(0xFF871DAD),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: Color(0xFF222222),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "Grade ${studentData['gradeLevel'] ?? 'N/A'}",
                                  style: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFF4AA678,
                              ).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                color: Color(0xFF4AA678),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Attendance",
                                    style: TextStyle(
                                      color: Colors.grey.shade500,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    attendanceStatsAsync.when(
                                      data: (stats) =>
                                          stats == null ? "N/A" : "$stats%",
                                      loading: () => "...",
                                      error: (_, _) => "N/A",
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Color(0xFF222222),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            VerticalDivider(
                              color: Colors.grey.shade300,
                              width: 1,
                              thickness: 1,
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(left: 16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Assessment average",
                                      style: TextStyle(
                                        color: Colors.grey.shade500,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      progress,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: Color(0xFF222222),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
