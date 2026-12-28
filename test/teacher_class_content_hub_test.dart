// Client "Class Detail Page" + Dec 25 requests: Daily Lessons, Assignments,
// Homework and Assessments in one hub, a visible (+) for each, the homework
// AI prompt, assignment history filters and lesson archiving.
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opalmer_education/core/models/student_models.dart';
import 'package:opalmer_education/core/models/teacher_class_model.dart';
import 'package:opalmer_education/core/models/user_model.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/providers/grading_provider.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/teacher_role/Classes_Screen/add_homework_screen.dart';
import 'package:opalmer_education/teacher_role/Classes_Screen/class_content_hub.dart';
import 'package:opalmer_education/teacher_role/Classes_Screen/class_details.dart';
import 'package:opalmer_education/teacher_role/Classes_Screen/widgets/class_content_shared.dart';
import 'package:opalmer_education/teacher_role/Classes_Screen/widgets/teacher_assignment_list.dart';
import 'package:opalmer_education/teacher_role/Classes_Screen/widgets/teacher_lesson_list.dart';
import 'package:opalmer_education/teacher_role/Quiz_Screen/create_quiz.dart';

const classId = 'class-1';

class HubApi implements ApiClient {
  final posts = <String, dynamic>{};
  final puts = <String, dynamic>{};
  List<Map<String, dynamic>> lessons = [
    {
      '_id': 'lesson-today',
      'classId': classId,
      'title': 'Fractions today',
      'standard': '4.NF.1',
      'objective': 'Compare fractions',
      'summary': 'Halves and quarters',
      'lessonDate': DateTime.now().toUtc().toIso8601String(),
      'isArchived': false,
    },
    {
      '_id': 'lesson-old',
      'classId': classId,
      'title': 'Place value',
      'objective': 'Read big numbers',
      'note': 'Legacy note text',
      'created_at': '2026-09-01T12:00:00.000Z',
      'isArchived': false,
    },
  ];
  List<Map<String, dynamic>> homework = [
    {
      '_id': 'hw-1',
      'title': 'Fraction worksheet',
      'description': 'Shade the halves',
      'kind': 'assignment',
      'assignedDate': '2026-12-20T15:00:00.000Z',
      'lessonId': {'_id': 'lesson-today', 'title': 'Fractions today'},
      'links': [
        {'url': 'https://youtu.be/abc', 'kind': 'youtube'},
      ],
      'archived': false,
    },
    {
      '_id': 'hw-2',
      'title': 'Reading log',
      'description': 'Read 20 minutes',
      'kind': 'homework',
      'assignedDate': '2026-12-18T15:00:00.000Z',
      'archived': false,
    },
    {
      '_id': 'hw-3',
      'title': 'Old number practice',
      'description': 'Legacy row without kind',
      'created_at': '2026-09-02T15:00:00.000Z',
      'lessonId': 'lesson-old',
      'archived': false,
    },
  ];

  Response _ok(String path, dynamic data) => Response(
    requestOptions: RequestOptions(path: path),
    statusCode: 200,
    data: {'success': true, 'data': data},
  );

  @override
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    if (path.startsWith('/lessons')) return _ok(path, lessons);
    if (path.startsWith('/homework/class')) return _ok(path, homework);
    return _ok(path, []);
  }

  @override
  Future<Response> post(String path, {dynamic data, Options? options}) async {
    posts[path] = data;
    if (path == '/homework/ai-draft') {
      return _ok(path, {
        'title': 'Fraction practice at home',
        'instructions': '1. Shade one half.\n2. Shade one quarter.',
      });
    }
    return _ok(path, {'_id': 'new'});
  }

  @override
  Future<Response> put(String path, {dynamic data}) async {
    puts[path] = data;
    final id = path.split('/').last;
    for (final lesson in lessons) {
      if (lesson['_id'] == id) lesson['isArchived'] = data['archived'];
    }
    return _ok(path, {});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<Override> _overrides(HubApi api) => [
  apiClientProvider.overrideWithValue(api),
  authStateProvider.overrideWith(
    (ref) => UserModel(
      id: 'teacher-1',
      username: 'Teacher',
      role: 'user',
      type: 'teacher',
    ),
  ),
  teacherClassesProvider.overrideWith(
    (ref) async => [
      TeacherClassModel(
        id: classId,
        teacherId: 'teacher-1',
        grade: 4,
        subject: 'Math',
      ),
    ],
  ),
  teacherSessionsProvider(classId).overrideWith(
    (ref) async => [
      {
        '_id': 'quiz-1',
        'title': 'Fractions check',
        'status': 'published',
        'questionCount': 5,
        'created_at': '2026-12-19T10:00:00.000Z',
      },
    ],
  ),
];

Future<void> _pump(WidgetTester tester, HubApi api, Widget home) async {
  tester.view.physicalSize = const Size(1000, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: _overrides(api),
      child: MaterialApp(home: home),
    ),
  );
  await tester.pumpAndSettle();
}

/// Pops the top route (some screens use a custom header without a back button).
Future<void> _back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
}

Map<String, String> _fields(dynamic data) => {
  for (final entry in (data as FormData).fields) entry.key: entry.value,
};

void main() {
  testWidgets('hub has exactly the four sections with a (+) for each', (
    tester,
  ) async {
    final api = HubApi();
    await _pump(
      tester,
      api,
      const ClassContentHubScreen(
        classId: classId,
        initialSection: ClassSection.lessons,
      ),
    );
    final tabs = tester.widget<TabBar>(
      find.byKey(const ValueKey('class-hub-tabs')),
    );
    expect(tabs.tabs.map((tab) => (tab as Tab).text).toList(), [
      'Daily Lessons',
      'Assignments',
      'Homework',
      'Assessments',
    ]);

    // Daily Lessons: newest day first, legacy note shown as summary.
    expect(find.text('Fractions today'), findsOneWidget);
    expect(find.text('Standard: 4.NF.1'), findsOneWidget);
    expect(find.text('Legacy note text'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Fractions today')).dy,
      lessThan(tester.getTopLeft(find.text('Place value')).dy),
    );
    expect(find.text('Add lesson'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('class-hub-add')));
    await tester.pumpAndSettle();
    expect(find.text('Create lesson'), findsOneWidget);
    expect(find.byKey(const ValueKey('lesson-date')), findsOneWidget);
    expect(find.text('Learning standard'), findsOneWidget);
    expect(find.text('Learning objective'), findsOneWidget);
    expect(find.text('Lesson summary'), findsOneWidget);
    await _back(tester);
    await tester.pumpAndSettle();

    // Assignments: only assignments (legacy rows count as assignments).
    await tester.tap(find.byKey(const ValueKey('class-hub-tab-assignments')));
    await tester.pumpAndSettle();
    expect(find.text('Fraction worksheet'), findsOneWidget);
    expect(find.text('Old number practice'), findsOneWidget);
    expect(find.text('Reading log'), findsNothing);
    expect(find.text('Lesson: Fractions today'), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_fill), findsOneWidget);
    expect(find.text('Add assignment'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('class-hub-add')));
    await tester.pumpAndSettle();
    expect(find.text('Create assignment'), findsOneWidget);
    expect(find.text('Lesson of the day (optional)'), findsOneWidget);
    expect(find.byKey(const ValueKey('homework-ai-card')), findsNothing);
    await _back(tester);
    await tester.pumpAndSettle();

    // Homework: its own section.
    await tester.tap(find.byKey(const ValueKey('class-hub-tab-homework')));
    await tester.pumpAndSettle();
    expect(find.text('Reading log'), findsOneWidget);
    expect(find.text('Fraction worksheet'), findsNothing);
    expect(find.text('Add homework'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('class-hub-add')));
    await tester.pumpAndSettle();
    expect(find.text('Create homework'), findsOneWidget);
    expect(find.byKey(const ValueKey('homework-ai-card')), findsOneWidget);
    expect(find.text('Related lesson (optional)'), findsOneWidget);
    await _back(tester);
    await tester.pumpAndSettle();

    // Assessments reuse the existing assessment sessions.
    await tester.tap(find.byKey(const ValueKey('class-hub-tab-assessments')));
    await tester.pumpAndSettle();
    expect(find.text('Fractions check'), findsOneWidget);
    expect(find.text('Add assessment'), findsOneWidget);
    // "Add assessment" keeps the class: it is pre-selected in the form.
    await tester.tap(find.byKey(const ValueKey('class-hub-add')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CreateQuizScreen>(find.byType(CreateQuizScreen)).classId,
      classId,
    );
    expect(find.text('Math · Grade 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'class detail middle icon and Quick Actions open the four sections',
    (tester) async {
      final api = HubApi();
      final cls = TeacherClassModel(
        id: classId,
        teacherId: 'teacher-1',
        grade: 4,
        subject: 'Math',
      );
      await tester.pumpWidget(const SizedBox());
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ..._overrides(api),
            classStudentsProvider(classId).overrideWith((ref) async => []),
            classDetailsAttendanceProvider(
              'class|$classId',
            ).overrideWith((ref) async => null),
            classPerformanceProvider(classId).overrideWith((ref) async => null),
          ],
          child: MaterialApp(home: ClassDetailsScreen(classData: cls)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Quick Actions'), findsOneWidget);
      for (final section in [
        'lessons',
        'assignments',
        'homework',
        'assessments',
      ]) {
        expect(find.byKey(ValueKey('class-quick-$section')), findsOneWidget);
        expect(
          find.byKey(ValueKey('class-quick-add-$section')),
          findsOneWidget,
        );
      }
      expect(find.text('Daily Lessons'), findsWidgets);

      await tester.tap(
        find.byKey(const ValueKey('class-detail-assignments-hub')),
      );
      await tester.pumpAndSettle();
      final hub = tester.widget<ClassContentHubScreen>(
        find.byType(ClassContentHubScreen),
      );
      expect(hub.initialSection, ClassSection.assignments);
      expect(find.text('Fraction worksheet'), findsOneWidget);
      await _back(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('class-quick-homework')));
      await tester.pumpAndSettle();
      expect(find.text('Reading log'), findsOneWidget);
      await _back(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('class-quick-add-homework')));
      await tester.pumpAndSettle();
      expect(find.text('Create homework'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('homework AI prompt fills title and instructions for editing', (
    tester,
  ) async {
    final api = HubApi();
    await _pump(
      tester,
      api,
      const AddHomeworkScreen(
        classId: classId,
        kind: HomeworkModel.kindHomework,
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('homework-ai-prompt')),
      'Fractions practice for home',
    );
    await tester.tap(find.byKey(const ValueKey('homework-ai-generate')));
    await tester.pumpAndSettle();
    expect(api.posts['/homework/ai-draft'], {
      'classId': classId,
      'prompt': 'Fractions practice for home',
      'kind': 'homework',
    });
    expect(
      find.widgetWithText(TextField, 'Fraction practice at home'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(
        TextField,
        '1. Shade one half.\n2. Shade one quarter.',
      ),
      findsOneWidget,
    );

    // The teacher can still edit before saving; the save sends the new fields.
    await tester.enterText(
      find.widgetWithText(TextField, 'Fraction practice at home'),
      'Fraction practice (edited)',
    );
    await tester.enterText(
      find.byKey(const ValueKey('work-youtube-link')),
      'https://www.youtube.com/watch?v=xyz',
    );
    await tester.tap(find.byTooltip('Add YouTube link'));
    await tester.enterText(
      find.byKey(const ValueKey('work-other-link')),
      'https://example.com/sheet',
    );
    await tester.tap(find.byTooltip('Add link'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.play_circle_fill), findsWidgets);
    await tester.ensureVisible(find.byKey(const ValueKey('work-save')));
    await tester.tap(find.byKey(const ValueKey('work-save')));
    await tester.pumpAndSettle();
    final fields = _fields(api.posts['/homework/create']);
    expect(fields['kind'], 'homework');
    expect(fields['title'], 'Fraction practice (edited)');
    expect(fields['assignedDate'], isNotEmpty);
    expect(fields.containsKey('lessonId'), isFalse);
    final links = (jsonDecode(fields['links']!) as List).cast<Map>();
    expect(links.map((link) => link['kind']), ['youtube', 'link']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new assignment can be saved without a lesson of the day', (
    tester,
  ) async {
    final api = HubApi();
    api.lessons.removeAt(0); // no lesson today: none is pre-selected
    await _pump(tester, api, const AddHomeworkScreen(classId: classId));
    await tester.enterText(
      find.widgetWithText(TextField, 'Assignment title'),
      'Exit ticket',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('work-save')));
    await tester.tap(find.byKey(const ValueKey('work-save')));
    await tester.pumpAndSettle();
    final fields = _fields(api.posts['/homework/create']);
    expect(fields['kind'], 'assignment');
    expect(fields.containsKey('lessonId'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new assignment can still be linked to a chosen lesson', (
    tester,
  ) async {
    final api = HubApi();
    api.lessons.removeAt(0); // no lesson today: none is pre-selected
    await _pump(tester, api, const AddHomeworkScreen(classId: classId));
    await tester.enterText(
      find.widgetWithText(TextField, 'Assignment title'),
      'Exit ticket',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('work-lesson-picker')),
    );
    await tester.tap(find.byKey(const ValueKey('work-lesson-picker')));
    await tester.pumpAndSettle();
    expect(find.text('No lesson'), findsWidgets);
    await tester.tap(find.textContaining('Place value').last);
    await tester.pumpAndSettle();
    expect(find.text('Add a new daily lesson'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('work-save')));
    await tester.tap(find.byKey(const ValueKey('work-save')));
    await tester.pumpAndSettle();
    final fields = _fields(api.posts['/homework/create']);
    expect(fields['kind'], 'assignment');
    expect(fields['lessonId'], 'lesson-old');
    expect(tester.takeException(), isNull);
  });

  testWidgets('an assignment saves when the class has no Daily Lessons', (
    tester,
  ) async {
    final api = HubApi();
    api.lessons.clear();
    await _pump(tester, api, const AddHomeworkScreen(classId: classId));
    expect(find.text('Add a new daily lesson'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Assignment title'),
      'Exit ticket',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('work-save')));
    await tester.tap(find.byKey(const ValueKey('work-save')));
    await tester.pumpAndSettle();
    final fields = _fields(api.posts['/homework/create']);
    expect(fields['kind'], 'assignment');
    expect(fields.containsKey('lessonId'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('assignment and homework pickers accept HEIC photos', (
    tester,
  ) async {
    expect(workAttachmentExtensions, containsAll(['heic', 'heif']));
    expect(
      workAttachmentExtensions,
      containsAll(['pdf', 'jpg', 'jpeg', 'png', 'doc', 'docx']),
    );
  });

  testWidgets('assignment of today pre-selects today\'s lesson', (
    tester,
  ) async {
    final api = HubApi();
    await _pump(tester, api, const AddHomeworkScreen(classId: classId));
    await tester.enterText(
      find.widgetWithText(TextField, 'Assignment title'),
      'Exit ticket',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('work-save')));
    await tester.tap(find.byKey(const ValueKey('work-save')));
    await tester.pumpAndSettle();
    expect(_fields(api.posts['/homework/create'])['lessonId'], 'lesson-today');
  });

  testWidgets('history filters: kind, search, lesson and dates', (
    tester,
  ) async {
    final api = HubApi();
    await _pump(
      tester,
      api,
      const Scaffold(body: TeacherAssignmentList(classId: classId)),
    );
    expect(find.text('Fraction worksheet'), findsOneWidget);
    expect(find.text('Old number practice'), findsOneWidget);
    expect(find.text('Reading log'), findsNothing);
    // Dates shown as headers, newest first.
    expect(find.text('12/20/2026'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Fraction worksheet')).dy,
      lessThan(tester.getTopLeft(find.text('Old number practice')).dy),
    );

    await tester.tap(find.byKey(const ValueKey('work-filter-kind-all')));
    await tester.pumpAndSettle();
    expect(find.text('Reading log'), findsOneWidget);
    expect(find.text('Homework'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('work-filter-kind-homework')));
    await tester.pumpAndSettle();
    expect(find.text('Reading log'), findsOneWidget);
    expect(find.text('Fraction worksheet'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('work-filter-kind-all')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('work-filter-search')),
      'HALVES',
    );
    await tester.pumpAndSettle();
    expect(find.text('Fraction worksheet'), findsOneWidget);
    expect(find.text('Reading log'), findsNothing);
    expect(find.text('Old number practice'), findsNothing);

    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('work-filter-lesson')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Place value').last);
    await tester.pumpAndSettle();
    expect(find.text('Old number practice'), findsOneWidget);
    expect(find.text('Fraction worksheet'), findsNothing);
    expect(tester.takeException(), isNull);

    final filter = WorkFilter(
      range: DateTimeRange(
        start: DateTime(2026, 12, 18),
        end: DateTime(2026, 12, 19),
      ),
    );
    expect(filter.matches(api.homework[1]), isTrue);
    expect(filter.matches(api.homework[0]), isFalse);
    expect(
      filter.matches(api.homework[2]),
      isFalse,
      reason: 'old rows use their created date',
    );
    expect(
      WorkFilter(
        range: DateTimeRange(
          start: DateTime(2026, 9, 1),
          end: DateTime(2026, 9, 3),
        ),
      ).matches(api.homework[2]),
      isTrue,
    );
  });

  testWidgets(
    'archiving a lesson moves it to Archived with its date, and Restore brings it back',
    (tester) async {
      final api = HubApi();
      await _pump(
        tester,
        api,
        const Scaffold(body: TeacherLessonList(classId: classId)),
      );
      expect(
        find.text('Linked: 1 assignment(s), 0 homework'),
        findsNWidgets(2),
      );
      await tester.tap(find.byKey(const ValueKey('lesson-archive-lesson-old')));
      await tester.pumpAndSettle();
      expect(api.puts['/lessons/update-status/lesson-old'], {'archived': true});
      expect(find.text('Place value'), findsNothing);
      await tester.tap(find.text('Archived'));
      await tester.pumpAndSettle();
      expect(find.text('Place value'), findsOneWidget);
      expect(find.text('09/01/2026'), findsWidgets);
      expect(find.text('Restore'), findsOneWidget);
      expect(
        find.text('Linked: 1 assignment(s), 0 homework (kept while archived)'),
        findsOneWidget,
      );
      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();
      expect(api.puts['/lessons/update-status/lesson-old'], {
        'archived': false,
      });
      expect(find.text('No archived lessons.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
