import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../core/providers/auth_provider.dart';
import '../core/providers/teacher_provider.dart';

/// Teacher-only endpoints added for the home feed, scan-to-grade and the
/// class report export (see the shared API contract §1, §4, §5).

/// `GET /teacher-tools/home`: header info, counts and the three home feeds.
final teacherHomeProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  if (ref.watch(authStateProvider) == null) return {};
  final response = await ref.read(apiClientProvider).get('/teacher-tools/home');
  final data = response.data is Map ? response.data['data'] : null;
  return data is Map ? Map<String, dynamic>.from(data) : {};
});

/// `GET /teacher-tools/reports/class/:classId` as JSON: `{ columns, rows }`.
final classReportProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, classId) async {
      final response = await ref
          .read(apiClientProvider)
          .get('/teacher-tools/reports/class/$classId');
      final data = response.data is Map ? response.data['data'] : null;
      return data is Map ? Map<String, dynamic>.from(data) : {};
    });

/// Review state of one result (`GET /grading/results/:id`), used when a
/// result list from an older server leaves out `gradeStatus`.
final resultReviewStateProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, resultId) async {
      final response = await ref
          .read(apiClientProvider)
          .get('/grading/results/$resultId');
      final result = response.data['data']['result'];
      return {
        'gradeStatus': result['gradeStatus'] ?? 'pending_review',
        'autoGraded': result['autoGraded'] == true,
        'progress': result['progress'],
      };
    });

/// Display name and school ID of a populated student reference.
String studentNameWithId(Object? student, {String fallback = 'Student'}) {
  if (student is! Map) return fallback;
  final name = '${student['username'] ?? student['name'] ?? ''}'.trim();
  final id = '${student['Id'] ?? ''}'.trim();
  final shown = name.isEmpty ? fallback : name;
  return id.isEmpty ? shown : '$shown · ID $id';
}

/// Human label for a result's grading state.
String resultStatusLabel(Map result) {
  final status = result['gradeStatus']?.toString();
  final progress = result['progress'];
  final completed =
      (progress is Map ? progress['status'] : result['status']) ?? 'completed';
  if (completed != 'completed') return 'In progress';
  if (result['autoGraded'] == true) return 'Auto-graded';
  switch (status) {
    case 'released':
      return 'Published';
    case 'reviewed':
      return 'Reviewed';
    case 'pending_review':
      return 'Needs review';
    default:
      // Older servers do not send gradeStatus in result lists.
      return status == null ? 'Submitted' : 'Needs review';
  }
}

class TeacherToolsApi {
  final Dio dio;
  TeacherToolsApi(this.dio);

  /// `POST /grading/scan`. Returns the created/updated QuizResult.
  Future<Map<String, dynamic>> scanGrade({
    required String quizId,
    required String studentId,
    required String imagePath,
    bool replace = false,
    void Function(double progress)? onProgress,
  }) async {
    final form = FormData.fromMap({
      'quizId': quizId,
      'studentId': studentId,
      if (replace) 'replace': 'true',
      'image': await MultipartFile.fromFile(
        imagePath,
        filename: imagePath.split(Platform.pathSeparator).last,
      ),
    });
    final response = await dio.post(
      '/grading/scan',
      data: form,
      options: Options(
        contentType: 'multipart/form-data',
        // Reading the sheet with the vision model can take a while.
        receiveTimeout: const Duration(seconds: 120),
        sendTimeout: const Duration(seconds: 120),
      ),
      onSendProgress: (sent, total) {
        if (total > 0) onProgress?.call(sent / total);
      },
    );
    final data = response.data is Map ? response.data['data'] : null;
    final result = data is Map ? data['result'] : null;
    if (result is! Map) {
      throw StateError('The server did not return a result.');
    }
    return Map<String, dynamic>.from(result);
  }

  /// Downloads the class report CSV into the app documents folder and
  /// returns the saved file.
  Future<File> downloadClassReportCsv(String classId, {String? label}) async {
    final response = await dio.get<String>(
      '/teacher-tools/reports/class/$classId',
      queryParameters: {'format': 'csv'},
      options: Options(responseType: ResponseType.plain),
    );
    final directory = await getApplicationDocumentsDirectory();
    final safe = (label ?? classId)
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final file = File('${directory.path}/class_report_${safe}_$stamp.csv');
    await file.writeAsString(response.data ?? '');
    return file;
  }
}

final teacherToolsApiProvider = Provider<TeacherToolsApi>(
  (ref) => TeacherToolsApi(ref.watch(apiClientProvider).dio),
);
