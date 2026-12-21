import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers/grading_provider.dart';
import '../../core/providers/teacher_provider.dart';
import '../../core/responsive/responsive.dart';
import '../../core/services/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_dropdown_field.dart';
import '../../core/widgets/app_home_button.dart';
import '../Quiz_Screen/student_detail.dart';
import '../teacher_tools_api.dart';
import 'scan_document.dart';

/// Scan-to-grade: pick an assessment, pick the student, photograph the
/// paper answer sheet and send it to `POST /grading/scan`. The server reads
/// the answers, grades them against the key and the teacher then reviews
/// and publishes the result in [StudentDetailScreen].
class ScanToGradeScreen extends ConsumerStatefulWidget {
  /// Limits the assessments to one class (null: all the teacher's classes).
  final String? classId;

  /// Preselects a student (for example from a student's grading page).
  final String? studentId;

  /// Preselects an assessment.
  final String? quizId;

  const ScanToGradeScreen({
    super.key,
    this.classId,
    this.studentId,
    this.quizId,
  });

  @override
  ConsumerState<ScanToGradeScreen> createState() => _ScanToGradeScreenState();
}

class _ScanToGradeScreenState extends ConsumerState<ScanToGradeScreen> {
  final _picker = ImagePicker();
  String? _quizId;
  String? _studentId;
  String? _imagePath;
  bool _uploading = false;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _quizId = widget.quizId;
    _studentId = widget.studentId;
  }

  static String? _idOf(Object? ref) =>
      ref is Map ? ref['_id']?.toString() : ref?.toString();

  String _classLabel(Object? cls) {
    if (cls is! Map) return '';
    final subject = '${cls['subject'] ?? cls['name'] ?? ''}'.trim();
    final grade = cls['grade'] ?? cls['gradeLevel'];
    return [
      if (subject.isNotEmpty) subject,
      if (grade != null) 'Grade $grade',
    ].join(' · ');
  }

  Future<void> _takePhoto() async {
    final path = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const ScanDocumentScreen(
          returnImagePath: true,
          title: 'Photograph answer sheet',
        ),
      ),
    );
    if (path != null && mounted) setState(() => _imagePath = path);
  }

  Future<void> _pickFromGallery() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
        maxWidth: 2400,
      );
      if (picked != null && mounted) setState(() => _imagePath = picked.path);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open the photo library.')),
      );
    }
  }

  Future<void> _submit({bool replace = false}) async {
    final quizId = _quizId, studentId = _studentId, path = _imagePath;
    if (quizId == null || studentId == null || path == null || _uploading) {
      return;
    }
    setState(() {
      _uploading = true;
      _progress = 0;
    });
    try {
      final result = await ref
          .read(teacherToolsApiProvider)
          .scanGrade(
            quizId: quizId,
            studentId: studentId,
            imagePath: path,
            replace: replace,
            onProgress: (value) {
              if (mounted) setState(() => _progress = value);
            },
          );
      ref.invalidate(attendedSubmittedStudentsProvider(quizId));
      ref.invalidate(teacherHomeProvider);
      final resultId = result['_id']?.toString();
      if (!mounted) return;
      if (resultId == null || resultId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Graded, but the result was not returned.'),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Answer sheet graded. Review and publish the score.'),
        ),
      );
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => StudentDetailScreen(resultId: resultId),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _uploading = false);
      if (error is DioException && error.response?.statusCode == 409) {
        final replaceIt = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Result already submitted'),
            content: Text(
              ApiClient.errorMessage(
                error,
                fallback:
                    'This student already has a submitted result for this assessment.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Replace existing result'),
              ),
            ],
          ),
        );
        if (replaceIt == true && mounted) await _submit(replace: true);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiClient.errorMessage(
              error,
              fallback: 'Unable to grade this answer sheet. Please retry.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted && _uploading) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionsAsync = ref.watch(teacherSessionsProvider(widget.classId));
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        actions: const [AppHomeButton()],
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Scan to grade',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
      ),
      body: ResponsiveBody(
        child: sessionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: TextButton(
              onPressed: () =>
                  ref.invalidate(teacherSessionsProvider(widget.classId)),
              child: Text(
                '${ApiClient.errorMessage(error, fallback: 'Unable to load assessments.')} Retry',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          data: (sessions) => _form(
            sessions
                .whereType<Map>()
                .where((s) => (s['questionCount'] as num? ?? 1) > 0)
                .toList(),
          ),
        ),
      ),
    );
  }

  Widget _form(List<Map> quizzes) {
    if (quizzes.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No assessments with questions yet. Create an assessment with an '
            'answer key first, then scan students\' paper answer sheets.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final quiz = quizzes.where((q) => _idOf(q['_id']) == _quizId).firstOrNull;
    final classId = _idOf(quiz?['classId']) ?? widget.classId;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        _step(1, 'Assessment'),
        AppDropdownField<String>(
          value: quiz == null ? null : _quizId,
          hintText: 'Choose an assessment',
          prefixIcon: const Icon(Icons.quiz_outlined, size: 20),
          items: [
            for (final q in quizzes)
              DropdownMenuItem(
                value: _idOf(q['_id']),
                child: Text(
                  [
                    '${q['title'] ?? 'Untitled'}',
                    if (widget.classId == null &&
                        _classLabel(q['classId']).isNotEmpty)
                      _classLabel(q['classId']),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: _uploading
              ? null
              : (value) => setState(() {
                  if (value == _quizId) return;
                  final next = quizzes
                      .where((q) => _idOf(q['_id']) == value)
                      .firstOrNull;
                  // Keep the student only when the class stays the same.
                  if (_idOf(next?['classId']) != classId) _studentId = null;
                  _quizId = value;
                }),
        ),
        if (quiz != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              '${quiz['questionCount'] ?? 0} questions'
              '${_classLabel(quiz['classId']).isEmpty ? '' : ' · ${_classLabel(quiz['classId'])}'}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        const SizedBox(height: 20),
        _step(2, 'Student'),
        if (classId == null)
          const Text(
            'Choose an assessment to see its students.',
            style: TextStyle(color: AppColors.textSecondary),
          )
        else
          _studentPicker(classId),
        const SizedBox(height: 20),
        _step(3, 'Answer sheet photo'),
        _photo(),
        const SizedBox(height: 24),
        if (_uploading) ...[
          LinearProgressIndicator(value: _progress < 1 ? _progress : null),
          const SizedBox(height: 8),
          Text(
            _progress < 1
                ? 'Uploading photo… ${(_progress * 100).round()}%'
                : 'Reading answers and grading…',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
        ],
        FilledButton.icon(
          key: const ValueKey('scan-grade-submit'),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryMid,
            minimumSize: const Size.fromHeight(50),
          ),
          onPressed:
              _quizId != null &&
                  _studentId != null &&
                  _imagePath != null &&
                  !_uploading
              ? () => _submit()
              : null,
          icon: const Icon(Icons.auto_fix_high),
          label: const Text('Grade answer sheet'),
        ),
        const SizedBox(height: 8),
        const Text(
          'The score is saved as "Needs review". You can correct it before '
          'publishing it to the student.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
        ),
      ],
    );
  }

  Widget _studentPicker(String classId) {
    final studentsAsync = ref.watch(classStudentsProvider(classId));
    return studentsAsync.when(
      loading: () => const LinearProgressIndicator(),
      error: (error, _) => TextButton(
        onPressed: () => ref.invalidate(classStudentsProvider(classId)),
        child: const Text('Unable to load students. Retry'),
      ),
      data: (rows) {
        final students = rows
            .map((row) => row is Map ? row['studentId'] : null)
            .whereType<Map>()
            .toList();
        if (students.isEmpty) {
          return const Text(
            'No students are enrolled in this class.',
            style: TextStyle(color: AppColors.textSecondary),
          );
        }
        final known = students.any((s) => _idOf(s['_id']) == _studentId);
        return AppDropdownField<String>(
          key: ValueKey('scan-student-$classId'),
          value: known ? _studentId : null,
          hintText: 'Choose a student',
          prefixIcon: const Icon(Icons.person_outline, size: 20),
          items: [
            for (final s in students)
              DropdownMenuItem(
                value: _idOf(s['_id']),
                child: Text(
                  studentNameWithId(s),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: _uploading
              ? null
              : (value) => setState(() => _studentId = value),
        );
      },
    );
  }

  Widget _photo() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (_imagePath != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.file(
              File(_imagePath!),
              height: 260,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => Container(
                height: 120,
                color: AppColors.primaryVeryLight,
                alignment: Alignment.center,
                child: const Text('Photo selected'),
              ),
            ),
          ),
        ),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _uploading ? null : _takePhoto,
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(_imagePath == null ? 'Take photo' : 'Retake'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _uploading ? null : _pickFromGallery,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Gallery'),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _step(int number, String title) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: AppColors.primaryMid,
          child: Text(
            '$number',
            style: const TextStyle(fontSize: 12, color: Colors.white),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    ),
  );
}
