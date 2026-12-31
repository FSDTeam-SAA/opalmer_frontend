import 'package:opalmer_education/core/widgets/whole_word_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/chat/models/chat_role.dart';
import 'package:opalmer_education/chat/screens/chat_dashboard.dart';
import '../../core/models/teacher_class_model.dart';
import '../../core/providers/teacher_provider.dart';
import '../../core/theme/app_colors.dart';
import '../navigation/teacher_materials.dart';
import '../navigation/teacher_workspace.dart';
import '../Quiz_Screen/create_quiz.dart';
import '../Classes_Screen/scan_grade_screen.dart';

/// Teacher home shortcuts (client: teachers see the same things as parents
/// and can add to them, without going through many screens). Pick a class
/// once, then open the gradebook or add behavior or an assignment in one tap.
class TeacherQuickActions extends ConsumerStatefulWidget {
  const TeacherQuickActions({super.key});

  @override
  ConsumerState<TeacherQuickActions> createState() =>
      _TeacherQuickActionsState();
}

class _TeacherQuickActionsState extends ConsumerState<TeacherQuickActions> {
  String? _classId;

  void _open(TeacherFeature feature, TeacherClassModel cls) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => teacherFeaturePage(feature, cls)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final classes = ref.watch(teacherClassesProvider).valueOrNull ?? const [];
    if (classes.isEmpty) return const SizedBox.shrink();
    final selected = classes.firstWhere(
      (cls) => cls.id == _classId,
      orElse: () => classes.first,
    );
    void push(Widget page) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quick actions',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          if (classes.length > 1)
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final cls in classes)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(cls.shortLabel),
                        selected: cls.id == selected.id,
                        selectedColor: AppColors.primaryVeryLight,
                        onSelected: (_) => setState(() => _classId = cls.id),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: MediaQuery.of(context).size.width > 700 ? 4 : 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.1,
            children: [
              // Client: the four class sections are one tap away.
              _action(
                Icons.today_outlined,
                'Daily Lessons',
                () => _open(TeacherFeature.lessons, selected),
              ),
              _action(
                Icons.assignment_outlined,
                'Assignments',
                () => _open(TeacherFeature.assignments, selected),
              ),
              _action(
                Icons.home_work_outlined,
                'Homework',
                () => _open(TeacherFeature.homework, selected),
              ),
              _action(
                Icons.quiz_outlined,
                'Assessments',
                () => _open(TeacherFeature.assessments, selected),
              ),
              _action(
                Icons.add_task,
                '+ Lesson',
                () => _open(TeacherFeature.newLesson, selected),
              ),
              _action(
                Icons.add_task,
                '+ Assignment',
                () => _open(TeacherFeature.newAssignment, selected),
              ),
              _action(
                Icons.add_home_work_outlined,
                '+ Homework',
                () => _open(TeacherFeature.newHomework, selected),
              ),
              _action(
                Icons.grid_on,
                'Gradebook',
                () => _open(TeacherFeature.grades, selected),
              ),
              _action(
                Icons.quiz_outlined,
                '+ Assessment',
                () => push(CreateQuizScreen(classId: selected.id)),
              ),
              _action(
                Icons.campaign_outlined,
                'Send Announcement',
                () => push(TeacherAnnouncementsScreen(classData: selected)),
              ),
              _action(
                Icons.document_scanner_outlined,
                'Scan & Grade',
                () => push(ScanToGradeScreen(classId: selected.id)),
              ),
              _action(
                Icons.emoji_people,
                '+ Behavior',
                () => _open(TeacherFeature.newBehavior, selected),
              ),
              _action(
                Icons.how_to_reg_outlined,
                'Attendance',
                () => _open(TeacherFeature.attendance, selected),
              ),
              _action(
                Icons.chat_bubble_outline,
                'Message',
                () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ChatDashboard(role: ChatRole.teacher),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: AppColors.primaryVeryLight,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: AppColors.primaryMid, size: 26),
            const SizedBox(height: 6),
            WholeWordText(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
