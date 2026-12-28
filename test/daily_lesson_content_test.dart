import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opalmer_education/core/models/student_models.dart';
import 'package:opalmer_education/core/providers/student_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/parent_role/SubjectsScreen/lesson_overview_screen.dart';
import 'package:opalmer_education/parent_role/SubjectsScreen/lessons_screen.dart';
import 'package:opalmer_education/parent_role/SubjectsScreen/models/lesson.dart';
import 'package:opalmer_education/student_role/Subjects/student_lesson_overview_screen.dart';
import 'package:opalmer_education/student_role/Subjects/student_lessons_screen.dart';

/// A Daily Lesson created with the new fields.
final Map<String, dynamic> newLessonJson = {
  '_id': 'new',
  'title': 'Adding fractions',
  'standard': 'CCSS.MATH.4.NF.B.3',
  'objective': 'Add fractions with like denominators',
  'summary': 'We used fraction strips to add halves and quarters.',
  'note': 'legacy note that should not show',
  'lessonDate': '2026-12-03T12:00:00Z',
  'created_at': '2026-11-01T12:00:00Z',
  'isArchived': false,
};

/// A lesson saved before the Daily Lesson fields existed.
final Map<String, dynamic> oldLessonJson = {
  '_id': 'old',
  'objective': 'Read chapter 4',
  'note': 'Discuss the main character.',
  'created_at': '2026-11-02T12:00:00Z',
  'isArchived': false,
};

class LessonApi implements ApiClient {
  final List<Map<String, dynamic>> lessons;
  LessonApi(this.lessons);

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return Response(
      requestOptions: RequestOptions(path: path),
      data: {'success': true, 'data': lessons},
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(Widget home, {List overrides = const []}) {
  return ProviderScope(
    overrides: [...overrides],
    child: MaterialApp(home: home),
  );
}

void main() {
  group('parent Daily Lessons', () {
    test('model reads the new fields and falls back for old lessons', () {
      final fresh = Lesson.fromJson(newLessonJson);
      expect(fresh.title, 'Adding fractions');
      expect(fresh.standard, 'CCSS.MATH.4.NF.B.3');
      expect(fresh.displaySummary, startsWith('We used fraction strips'));
      expect(fresh.displayDate, '12/03/2026');

      final old = Lesson.fromJson(oldLessonJson);
      expect(old.displayTitle, 'Read chapter 4');
      expect(old.displaySummary, 'Discuss the main character.');
      expect(old.displayDate, '11/02/2026');
    });

    testWidgets('list shows title, objective, summary and lesson date', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          LessonsScreen(
            childId: 'maya',
            classId: 'class',
            subjectName: 'Math',
            apiClient: LessonApi([newLessonJson, oldLessonJson]),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Math Daily Lessons'), findsOneWidget);
      // New-style lesson.
      expect(find.text('Adding fractions'), findsOneWidget);
      expect(
        find.text('Objective: Add fractions with like denominators'),
        findsOneWidget,
      );
      expect(
        find.text('We used fraction strips to add halves and quarters.'),
        findsOneWidget,
      );
      expect(find.text('Date: 12/03/2026'), findsOneWidget);
      expect(find.text('legacy note that should not show'), findsNothing);
      // Old-style lesson: objective is the heading, note is the summary.
      expect(find.text('Read chapter 4'), findsOneWidget);
      expect(find.text('Discuss the main character.'), findsOneWidget);
      expect(find.text('Date: 11/02/2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('overview shows labelled sections for a new lesson', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(LessonOverviewScreen(lesson: Lesson.fromJson(newLessonJson))),
      );
      await tester.pumpAndSettle();

      expect(find.text('Daily Lesson'), findsOneWidget);
      expect(find.text('Date'), findsOneWidget);
      expect(find.text('12/03/2026'), findsOneWidget);
      expect(find.text('Learning standard'), findsOneWidget);
      expect(find.text('CCSS.MATH.4.NF.B.3'), findsOneWidget);
      expect(find.text('Learning objective'), findsOneWidget);
      expect(find.text('Lesson summary'), findsOneWidget);
      expect(
        find.text('We used fraction strips to add halves and quarters.'),
        findsOneWidget,
      );
      // No document attached: the section is hidden.
      expect(find.text('Document'), findsNothing);
      expect(find.text('No note provided.'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('overview of an old lesson uses note and created date', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(LessonOverviewScreen(lesson: Lesson.fromJson(oldLessonJson))),
      );
      await tester.pumpAndSettle();

      expect(find.text('11/02/2026'), findsOneWidget);
      expect(find.text('Learning standard'), findsNothing);
      expect(find.text('Read chapter 4'), findsOneWidget);
      expect(find.text('Discuss the main character.'), findsOneWidget);
      expect(
        find.text('Your teacher has not added details to this lesson yet.'),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('overview of an empty lesson shows one friendly line', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const LessonOverviewScreen(
            lesson: Lesson(
              id: 'x',
              objective: '',
              note: '',
              documentUrl: '',
              isArchived: false,
              createdAt: '',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Your teacher has not added details to this lesson yet.'),
        findsOneWidget,
      );
      expect(find.text('Date'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('student Daily Lessons', () {
    final fresh = LessonModel.fromJson({...newLessonJson, 'studentId': 's1'});
    final old = LessonModel.fromJson({...oldLessonJson, 'studentId': 's1'});

    testWidgets('list shows title, objective, summary and lesson date', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const StudentLessonsScreen(),
          overrides: [
            studentLessonsProvider.overrideWith((ref) async => [fresh, old]),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Daily Lessons'), findsOneWidget);
      expect(find.text('Adding fractions'), findsOneWidget);
      expect(
        find.text('Objective: Add fractions with like denominators'),
        findsOneWidget,
      );
      expect(
        find.text('We used fraction strips to add halves and quarters.'),
        findsOneWidget,
      );
      expect(find.text('Date: 12/03/2026'), findsOneWidget);
      expect(find.text('legacy note that should not show'), findsNothing);
      expect(find.text('Read chapter 4'), findsOneWidget);
      expect(find.text('Discuss the main character.'), findsOneWidget);
      expect(find.text('Date: 11/02/2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('overview shows labelled sections for a new lesson', (
      tester,
    ) async {
      await tester.pumpWidget(_app(StudentLessonOverviewScreen(lesson: fresh)));
      await tester.pumpAndSettle();

      expect(find.text('Daily Lesson'), findsOneWidget);
      expect(find.text('12/03/2026'), findsOneWidget);
      expect(find.text('Learning standard'), findsOneWidget);
      expect(find.text('CCSS.MATH.4.NF.B.3'), findsOneWidget);
      expect(find.text('Learning objective'), findsOneWidget);
      expect(find.text('Lesson summary'), findsOneWidget);
      expect(find.text('Document'), findsNothing);
      expect(find.text('legacy note that should not show'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('overview of an old lesson uses note and created date', (
      tester,
    ) async {
      await tester.pumpWidget(_app(StudentLessonOverviewScreen(lesson: old)));
      await tester.pumpAndSettle();

      expect(find.text('11/02/2026'), findsOneWidget);
      expect(find.text('Learning standard'), findsNothing);
      expect(find.text('Read chapter 4'), findsOneWidget);
      expect(find.text('Discuss the main character.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
