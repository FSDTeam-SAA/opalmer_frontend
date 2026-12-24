import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opalmer_education/core/models/teacher_class_model.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/teacher_role/navigation/grade_entry_sheet.dart';
import 'package:opalmer_education/teacher_role/navigation/gradebook_grid.dart';

Response _ok(dynamic data) => Response(
  requestOptions: RequestOptions(path: '/test'),
  statusCode: 200,
  data: {'success': true, 'data': data},
);

class _GradeApi implements ApiClient {
  _GradeApi([this.record]);
  final Map<String, dynamic>? record;
  String? putPath;
  dynamic putData;
  String? postPath;

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async => _ok(record);

  @override
  Future<Response> put(String path, {dynamic data}) async {
    putPath = path;
    putData = data;
    return _ok({'_id': 'sub-1'});
  }

  @override
  Future<Response> post(String path, {dynamic data, Options? options}) async {
    postPath = path;
    return _ok({'released': 1});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

TeacherClassModel _cls(String id, {int? period, String? schedule}) =>
    TeacherClassModel(
      id: id,
      teacherId: 't1',
      grade: 7,
      subject: 'Math',
      section: 'A',
      period: period,
      schedule: schedule,
    );

Widget _sheetHost(_GradeApi api) => MaterialApp(
  home: Scaffold(
    body: GradeEntrySheet(
      homeworkId: 'hw-1',
      assignmentTitle: 'Fractions worksheet',
      studentId: 'stu-1',
      studentName: 'Ava Stone',
      pointsPossible: 50,
      onOpenSubmission: () {},
      api: api,
    ),
  ),
);

void main() {
  group('several classes a day', () {
    test('period comes from the server and labels tell classes apart', () {
      final cls = TeacherClassModel.fromJson({
        '_id': 'c1',
        'teacherId': 't1',
        'grade': 7,
        'subject': 'Math',
        'section': 'A',
        'period': 2,
      });
      expect(cls.period, 2);
      expect(cls.periodLabel, 'Period 2');
      expect(cls.shortLabel, 'Math · Gr 7 A · P2');
      expect(_cls('c2').periodLabel, isNull);
      expect(_cls('c2').shortLabel, 'Math · Gr 7 A');
    });

    test("today's classes come first by start time, then period order", () {
      final monday = DateTime(2026, 12, 14); // a Monday
      final ordered = TeacherClassModel.dayOrder([
        _cls('p1-tue', period: 1, schedule: 'Tue 8:00 AM - 8:50 AM'),
        _cls('p3-mon', period: 3, schedule: 'Mon/Wed 1:00 PM - 1:50 PM'),
        _cls('none'),
        _cls('p2-mon', period: 2, schedule: 'Mon 9:00 AM - 9:50 AM'),
      ], monday);
      expect(ordered.map((c) => c.id), ['p2-mon', 'p3-mon', 'p1-tue', 'none']);
      expect(ordered.first.meetsOn(monday), isTrue);
      expect(ordered[2].meetsOn(monday), isFalse);
    });
  });

  group('grading from the gradebook', () {
    testWidgets('work not handed in online can still be graded and published', (
      tester,
    ) async {
      final api = _GradeApi();
      await tester.pumpWidget(_sheetHost(api));
      await tester.pumpAndSettle();

      expect(find.text('Ava Stone'), findsOneWidget);
      expect(find.text('Assignment: Fractions worksheet'), findsOneWidget);
      expect(find.textContaining('Not handed in online'), findsOneWidget);
      expect(find.text('View handed-in work'), findsNothing);

      await tester.enterText(find.byKey(const Key('grade-score')), '60');
      await tester.tap(find.text('Publish grade'));
      await tester.pump();
      expect(find.text('Score must be between 0 and 50'), findsOneWidget);
      expect(api.putPath, isNull);

      await tester.enterText(find.byKey(const Key('grade-score')), '45');
      await tester.enterText(find.byKey(const Key('grade-feedback')), 'Nice');
      await tester.tap(find.text('Publish grade'));
      await tester.pump();
      expect(api.putPath, '/homework/hw-1/grades/stu-1');
      expect(api.putData, {'score': 45.0, 'feedback': 'Nice', 'release': true});
    });

    testWidgets('a draft grade is prefilled and saved without publishing', (
      tester,
    ) async {
      final api = _GradeApi({
        'status': 'reviewed',
        'score': 40,
        'feedback': 'Show work',
        'source': 'student',
      });
      await tester.pumpWidget(_sheetHost(api));
      await tester.pumpAndSettle();

      expect(find.textContaining('Draft grade: not visible'), findsOneWidget);
      expect(find.text('View handed-in work'), findsOneWidget);
      expect(find.text('40'), findsOneWidget);
      await tester.tap(find.text('Save draft grade'));
      await tester.pump();
      expect(api.putData['release'], isFalse);
    });

    testWidgets('a published grade stays published when edited', (
      tester,
    ) async {
      final api = _GradeApi({'status': 'released', 'score': 30});
      await tester.pumpWidget(_sheetHost(api));
      await tester.pumpAndSettle();
      expect(find.text('Save draft grade'), findsNothing);
      await tester.tap(find.text('Update grade'));
      await tester.pump();
      expect(api.putData['release'], isTrue);
    });

    testWidgets('gradebook shows draft grades and publishes a column', (
      tester,
    ) async {
      final api = _GradeApi();
      final cls = _cls('class-1');
      final gradebook = {
        'classAverage': 85,
        'columns': [
          {
            'itemId': 'hw-1',
            'kind': 'assignment',
            'title': 'Worksheet',
            'pointsPossible': 50,
          },
          {'itemId': 'quiz-1', 'kind': 'assessment', 'title': 'Quiz 1'},
        ],
        'students': [
          {
            '_id': 'stu-1',
            'username': 'Ava Stone',
            'average': 85,
            'cells': {
              'hw-1': {
                'status': 'graded',
                'percentage': 90,
                'released': false,
                'resultId': 'sub-1',
              },
              'quiz-1': {'status': 'missing', 'resultId': null},
            },
          },
        ],
      };
      await tester.binding.setSurfaceSize(const Size(900, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            classGradebookProvider(
              'class-1',
            ).overrideWith((ref) async => gradebook),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(child: GradebookGrid(classData: cls)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Draft grade, not published yet'), findsOneWidget);
      expect(find.textContaining('Draft grade: counted here'), findsOneWidget);

      // A quiz nobody took cannot be opened, and says why.
      // The legend also says "Missing"; the cell's pill comes first.
      await tester.tap(find.text('Missing').first);
      await tester.pump();
      expect(
        find.text('This student has not taken this assessment yet.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Publish 1'));
      await tester.pumpAndSettle();
      expect(find.text('Publish grades?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Publish'));
      await tester.pumpAndSettle();
      expect(api.postPath, '/homework/hw-1/release');
    });
  });
}
