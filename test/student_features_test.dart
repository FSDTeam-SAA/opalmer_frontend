import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/models/student_models.dart';
import 'package:opalmer_education/student_role/Feed/student_feed.dart';
import 'package:opalmer_education/student_role/Grades/student_grades_screen.dart';
import 'package:opalmer_education/student_role/StudentHomeDashboard/student_home_cards.dart';
import 'package:opalmer_education/student_role/Quizzes/student_quiz_result_screen.dart';
import 'package:opalmer_education/student_role/Quizzes/student_quiz_review_screen.dart';

void main() {
  final autoGraded = {
    '_id': 'r1',
    'gradeStatus': 'released',
    'autoGraded': true,
    'score': 8,
    'percentage': 80,
    'progress': {'totalQuestions': 10},
    'answers': [
      {'question': '2+2?', 'selectedAnswer': '4', 'isCorrect': true},
      {'question': '3+3?', 'selectedAnswer': '5', 'isCorrect': false},
    ],
  };

  testWidgets('auto-graded submit shows score and opens the review', (
    tester,
  ) async {
    final result = QuizSubmissionResult.fromJson(autoGraded);
    expect(result.correctCount, 8);
    expect(result.totalQuestions, 10);
    await tester.pumpWidget(
      MaterialApp(home: StudentQuizResultScreen(result: result)),
    );
    expect(find.text('Score 8/10 · Auto-Graded ✓'), findsOneWidget);
    await tester.tap(find.text('Review answers'));
    await tester.pumpAndSettle();
    expect(find.byType(StudentQuizReviewScreen), findsOneWidget);
    expect(find.text('Q1. 2+2?'), findsOneWidget);
    expect(find.text('Correct'), findsOneWidget);
    expect(find.text('Incorrect'), findsOneWidget);
    expect(find.text('Your answer: 5'), findsOneWidget);
  });

  testWidgets('teacher-review submit explains the wait', (tester) async {
    final result = QuizSubmissionResult.fromJson({
      'gradeStatus': 'pending_review',
      'progress': {'totalQuestions': 10},
      'answers': [],
    });
    await tester.pumpWidget(
      MaterialApp(home: StudentQuizResultScreen(result: result)),
    );
    expect(find.text('Submitted — waiting for your teacher'), findsOneWidget);
    expect(find.textContaining('Auto-Graded'), findsNothing);
  });

  test('resource labels come from type, then file extension', () {
    FeedResource r(Map<String, dynamic> json) => FeedResource.fromJson(json);
    expect(r({'type': 'pdf', 'url': 'a'}).label, 'PDF');
    expect(r({'type': 'video', 'url': 'a'}).label, 'Video');
    expect(r({'type': 'link', 'url': 'https://x.org'}).label, 'Link');
    expect(r({'type': 'image', 'url': 'a'}).label, 'Image');
    expect(r({'type': 'file', 'url': '/u/notes.pdf'}).label, 'File');
    expect(r({'url': '/u/notes.pdf'}).label, 'PDF');
    expect(r({'url': 'https://youtu.be/abc'}).label, 'Video');
    expect(
      r({
        'type': 'pdf',
        'url': 'a',
        'homework': {'_id': 'h', 'title': 'Fractions'},
      }).homeworkTitle,
      'Fractions',
    );
  });

  test('due today and released grade helpers', () {
    final now = DateTime(2026, 12, 21, 9);
    HomeworkModel hw(String id, DateTime? due) => HomeworkModel(
      id: id,
      classId: 'c',
      userId: 't',
      title: id,
      dueDate: due,
      fileUrls: const [],
      archived: false,
    );
    final due = dueToday([
      hw('today', DateTime(2026, 12, 21, 23)),
      hw('tomorrow', DateTime(2026, 12, 22, 8)),
      hw('none', null),
    ], now);
    expect(due.map((h) => h.id), ['today']);

    final grades = releasedGrades([
      QuizResultModel.fromJson({
        '_id': 'old',
        'gradeStatus': 'released',
        'createdAt': '2026-12-01T00:00:00Z',
      }),
      QuizResultModel.fromJson({
        '_id': 'new',
        'gradeStatus': 'released',
        'createdAt': '2026-12-20T00:00:00Z',
      }),
      QuizResultModel.fromJson({'_id': 'hidden', 'gradeStatus': 'reviewed'}),
    ]);
    expect(grades.map((g) => g.id), ['new', 'old']);
  });
}
