import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/constants/api_constants.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/utils/date_format.dart';
import 'package:opalmer_education/parent_role/providers/parent_children_provider.dart';
import 'package:opalmer_education/parent_role/providers/selected_child_provider.dart';
import 'work_item.dart';

/// A class the student is enrolled in (for the Subject filter).
class WorkClass {
  final String id;
  final String subject;
  const WorkClass(this.id, this.subject);
}

/// Everything the Assignments / Homework screens need for one student.
class WorkData {
  final List<WorkItem> items;
  final List<WorkClass> classes;
  const WorkData({this.items = const [], this.classes = const []});

  List<WorkItem> ofKind(WorkKind kind) =>
      items.where((item) => item.kind == kind).toList();
}

/// One row of the All Grades table (GET /all-grades).
class GradeRow {
  final String itemId;

  /// assignment | homework | assessment
  final String kind;
  final String title;
  final String classId;
  final String subject;
  final String? lessonId;
  final String? lessonTitle;
  final DateTime? date;
  final DateTime? dueDate;
  final num? score;
  final num? pointsPossible;
  final int? percentage;

  /// graded | submitted | missing | not_started
  final String status;
  final bool late;

  const GradeRow({
    required this.itemId,
    required this.kind,
    required this.title,
    this.classId = '',
    this.subject = '',
    this.lessonId,
    this.lessonTitle,
    this.date,
    this.dueDate,
    this.score,
    this.pointsPossible,
    this.percentage,
    this.status = 'not_started',
    this.late = false,
  });

  factory GradeRow.fromJson(Map<String, dynamic> json) {
    final lesson = json['lesson'];
    final percent = json['percentage'];
    return GradeRow(
      itemId: json['itemId']?.toString() ?? '',
      kind: json['kind']?.toString() ?? 'assignment',
      title: json['title']?.toString() ?? '',
      classId: json['classId']?.toString() ?? '',
      subject: json['subject']?.toString() ?? '',
      lessonId: lesson is Map ? lesson['_id']?.toString() : null,
      lessonTitle: lesson is Map ? lesson['title']?.toString() : null,
      date: parseDate(json['date']),
      dueDate: parseDate(json['dueDate']),
      score: json['score'] is num ? json['score'] as num : null,
      pointsPossible: json['pointsPossible'] is num
          ? json['pointsPossible'] as num
          : null,
      percentage: percent is num ? percent.round() : null,
      status: json['status']?.toString() ?? 'not_started',
      late: json['late'] == true,
    );
  }

  String get kindLabel => switch (kind) {
    'homework' => 'Homework',
    'assessment' => 'Assessment',
    _ => 'Assignment',
  };

  String get statusLabel => switch (status) {
    'graded' => 'Graded',
    'submitted' => late ? 'Turned in late' : 'Turned in',
    'missing' => 'Missing',
    _ => 'Not started',
  };

  String get scoreLabel {
    if (score == null) return '—';
    final points = pointsPossible;
    String n(num v) => v == v.roundToDouble() ? '${v.round()}' : '$v';
    return points == null ? n(score!) : '${n(score!)}/${n(points)}';
  }
}

class AllGradesData {
  final List<GradeRow> rows;
  final List<WorkClass> classes;

  /// Lessons that have graded work (id → title).
  final Map<String, String> lessons;
  final int? average;
  const AllGradesData({
    this.rows = const [],
    this.classes = const [],
    this.lessons = const {},
    this.average,
  });
}

abstract class WorkRepository {
  /// Assignments and homework of [studentId] (the student, or a parent's child).
  Future<WorkData> load(String studentId, {required bool asParent});

  Future<AllGradesData> allGrades(String studentId, {required bool asParent});

  /// One item (GET /homework/:id).
  Future<WorkItem> item(String id, {String? childId});

  /// The student's submission, or null (GET /homework/:id/submission).
  Future<Map<String, dynamic>?> submission(String id, {String? childId});

  /// Saves a draft or turns the work in. Never blocked after the due date:
  /// the server marks it late.
  Future<void> saveSubmission(
    String id, {
    required String response,
    required bool submit,
    List<PlatformFile> files = const [],
  });
}

class ApiWorkRepository implements WorkRepository {
  final ApiClient _api;
  ApiWorkRepository([ApiClient? api]) : _api = api ?? ApiClient();

  static List<Map<String, dynamic>> _maps(dynamic value) => value is List
      ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : const [];

  static String _subject(Map<String, dynamic> cls) {
    final subject = (cls['subject'] ?? cls['className'] ?? cls['name'] ?? '')
        .toString();
    final section = cls['section']?.toString() ?? '';
    return section.isEmpty ? subject : '$subject · $section';
  }

  @override
  Future<WorkData> load(String studentId, {required bool asParent}) async {
    final query = asParent ? {'childId': studentId} : null;
    final results = await Future.wait([
      _api.get(
        '${ApiConstants.homework}/user/$studentId',
        queryParameters: query,
      ),
      _api.get(ApiConstants.classesByStudent(studentId)),
    ]);
    final classBody = results[1].data is Map ? results[1].data['data'] : null;
    final classes = [
      for (final cls in _maps(
        classBody is Map ? classBody['classes'] : classBody,
      ))
        if ((cls['_id'] ?? '').toString().isNotEmpty)
          WorkClass(cls['_id'].toString(), _subject(cls)),
    ];
    final subjects = {for (final c in classes) c.id: c.subject};
    final body = results[0].data is Map ? results[0].data['data'] : null;
    var items = [
      for (final json in _maps(body is Map ? body['homework'] : body))
        WorkItem.fromJson(json, subjects: subjects),
    ].where((item) => item.id.isNotEmpty).toList();

    // Lesson titles: use populated lessons, else look them up per class.
    final missing = items
        .where((i) => i.lessonId != null && i.lessonTitle == null)
        .map((i) => i.classId)
        .where((id) => id.isNotEmpty)
        .toSet();
    if (missing.isNotEmpty) {
      final lessons = <String, Map<String, dynamic>>{};
      await Future.wait(
        missing.map((classId) async {
          try {
            final response = await _api.get(
              ApiConstants.lessonsByClass(classId),
              queryParameters: query,
            );
            final data = response.data is Map ? response.data['data'] : null;
            for (final lesson in _maps(data)) {
              lessons[(lesson['_id'] ?? '').toString()] = lesson;
            }
          } catch (_) {
            // Titles are optional; the item still shows without them.
          }
        }),
      );
      items = [
        for (final item in items)
          lessons[item.lessonId] == null
              ? item
              : item.withLesson(
                  lessons[item.lessonId]!['title']?.toString(),
                  parseDate(
                    lessons[item.lessonId]!['lessonDate'] ??
                        lessons[item.lessonId]!['created_at'],
                  ),
                ),
      ];
    }
    return WorkData(items: newestFirst(items), classes: classes);
  }

  @override
  Future<AllGradesData> allGrades(
    String studentId, {
    required bool asParent,
  }) async {
    final response = await _api.get(
      '/all-grades',
      queryParameters: {'studentId': studentId},
    );
    final data = response.data is Map && response.data['data'] is Map
        ? Map<String, dynamic>.from(response.data['data'])
        : <String, dynamic>{};
    final summary = data['summary'];
    return AllGradesData(
      rows: _maps(data['rows']).map(GradeRow.fromJson).toList(),
      classes: [
        for (final cls in _maps(data['classes']))
          WorkClass((cls['_id'] ?? '').toString(), _subject(cls)),
      ],
      lessons: {
        for (final lesson in _maps(data['lessons']))
          (lesson['_id'] ?? '').toString(): lesson['title']?.toString() ?? '',
      },
      average: summary is Map && summary['average'] is num
          ? (summary['average'] as num).round()
          : null,
    );
  }

  @override
  Future<WorkItem> item(String id, {String? childId}) async {
    final response = await _api.get(
      '${ApiConstants.homework}/$id',
      queryParameters: childId == null ? null : {'childId': childId},
    );
    final data = response.data is Map ? response.data['data'] : null;
    if (data is! Map) throw StateError('Not found');
    return WorkItem.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  Future<Map<String, dynamic>?> submission(String id, {String? childId}) async {
    final response = await _api.get(
      '${ApiConstants.homework}/$id/submission',
      queryParameters: childId == null ? null : {'studentId': childId},
    );
    final data = response.data is Map ? response.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : null;
  }

  @override
  Future<void> saveSubmission(
    String id, {
    required String response,
    required bool submit,
    List<PlatformFile> files = const [],
  }) async {
    final form = FormData.fromMap({'response': response, 'submit': submit});
    for (final file in files) {
      if (file.bytes != null) {
        form.files.add(
          MapEntry(
            'files',
            MultipartFile.fromBytes(file.bytes!, filename: file.name),
          ),
        );
      }
    }
    await _api.post('${ApiConstants.homework}/$id/submission', data: form);
  }
}

final workRepositoryProvider = Provider<WorkRepository>(
  (ref) => ApiWorkRepository(),
);

/// The student whose work is shown: the signed-in student, or the parent's
/// selected child. Empty when there is none.
final workStudentIdProvider = Provider<String>((ref) {
  final user = ref.watch(authStateProvider);
  if (user == null) return '';
  if (user.type == 'parent') return ref.watch(selectedChildIdValueProvider);
  if (user.type == 'student') return user.id;
  return '';
});

final workIsParentProvider = Provider<bool>(
  (ref) => ref.watch(authStateProvider)?.type == 'parent',
);

/// Assignments + homework for [studentId].
final workDataProvider = FutureProvider.family<WorkData, String>((
  ref,
  studentId,
) async {
  if (studentId.isEmpty) return const WorkData();
  // Realtime teacher changes bump this revision for parents.
  ref.watch(parentChildrenRevisionProvider);
  return ref
      .watch(workRepositoryProvider)
      .load(studentId, asParent: ref.watch(workIsParentProvider));
});

final allGradesProvider = FutureProvider.family<AllGradesData, String>((
  ref,
  studentId,
) async {
  if (studentId.isEmpty) return const AllGradesData();
  ref.watch(parentChildrenRevisionProvider);
  return ref
      .watch(workRepositoryProvider)
      .allGrades(studentId, asParent: ref.watch(workIsParentProvider));
});
