import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/chat/providers/chat_provider.dart';
import 'package:opalmer_education/core/models/user_model.dart';
import 'package:opalmer_education/core/navigation/role_menu.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/providers/notification_provider.dart';
import 'package:opalmer_education/core/providers/student_provider.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/models/child_profile.dart';
import 'package:opalmer_education/parent_role/More/parent_more_screen.dart';
import 'package:opalmer_education/parent_role/ParentHomeDashboard/parent_home_dashboard.dart';
import 'package:opalmer_education/parent_role/providers/selected_child_provider.dart';
import 'package:opalmer_education/student_role/Feed/student_feed.dart';
import 'package:opalmer_education/student_role/Grades/all_grades_screen.dart';
import 'package:opalmer_education/student_role/More/student_more_screen.dart';
import 'package:opalmer_education/student_role/StudentHomeDashboard/student_home_dashboard.dart';
import 'package:opalmer_education/student_role/Work/work_home_sections.dart';
import 'package:opalmer_education/student_role/Work/work_item.dart';
import 'package:opalmer_education/student_role/Work/work_item_detail_screen.dart';
import 'package:opalmer_education/student_role/Work/work_list_screen.dart';
import 'package:opalmer_education/student_role/Work/work_repository.dart';

final _now = DateTime.now();
DateTime _days(int n) => DateTime(_now.year, _now.month, _now.day + n, 12);

Map<String, dynamic> _row(
  String id,
  String kind,
  String title, {
  required int assigned,
  int? due,
  String classId = 'math',
  String? lesson,
  bool archived = false,
}) => {
  '_id': id,
  'kind': kind,
  'title': title,
  'description': 'Instructions for $title',
  'classId': classId,
  'assignedDate': _days(assigned).toIso8601String(),
  if (due != null) 'dueDate': _days(due).toIso8601String(),
  if (lesson != null) 'lessonId': {'_id': lesson, 'title': 'Lesson $lesson'},
  'archived': archived,
};

final _classes = [
  const WorkClass('math', 'Math'),
  const WorkClass('sci', 'Science'),
];

final _items = [
  for (final json in [
    _row(
      'a-current',
      'assignment',
      'Fractions worksheet',
      assigned: -1,
      due: 2,
      lesson: 'l1',
    ),
    _row(
      'a-upcoming',
      'assignment',
      'Science project',
      assigned: 0,
      due: 20,
      classId: 'sci',
    ),
    _row('a-previous', 'assignment', 'Old essay', assigned: -30, due: -20),
    _row(
      'h-current',
      'homework',
      'Reading log',
      assigned: -2,
      due: 1,
      lesson: 'l2',
    ),
    _row(
      'h-previous',
      'homework',
      'Spelling practice',
      assigned: -10,
      due: -5,
      classId: 'sci',
    ),
    // Legacy rows without a kind are assignments.
    {..._row('legacy', 'x', 'Legacy classwork', assigned: -1, due: 3)}
      ..remove('kind'),
  ])
    WorkItem.fromJson(
      json,
      subjects: {for (final c in _classes) c.id: c.subject},
    ),
];

class FakeWorkRepository implements WorkRepository {
  final List<String> loadedFor = [];
  final List<bool> submitted = [];
  WorkItem? detail;
  Map<String, dynamic>? submissionRow;

  @override
  Future<WorkData> load(String studentId, {required bool asParent}) async {
    loadedFor.add('$studentId|$asParent');
    return WorkData(items: newestFirst(_items), classes: _classes);
  }

  @override
  Future<AllGradesData> allGrades(
    String studentId, {
    required bool asParent,
  }) async {
    loadedFor.add('grades:$studentId|$asParent');
    return AllGradesData(
      classes: _classes,
      lessons: const {'l1': 'Fractions'},
      rows: [
        GradeRow(
          itemId: 'a1',
          kind: 'assignment',
          title: 'Fractions worksheet',
          classId: 'math',
          subject: 'Math',
          lessonId: 'l1',
          lessonTitle: 'Fractions',
          date: _days(-3),
          score: 45,
          pointsPossible: 50,
          percentage: 90,
          status: 'graded',
        ),
        GradeRow(
          itemId: 'h1',
          kind: 'homework',
          title: 'Reading log',
          classId: 'math',
          subject: 'Math',
          date: _days(-2),
          status: 'missing',
          late: true,
        ),
        GradeRow(
          itemId: 'q1',
          kind: 'assessment',
          title: 'Unit quiz',
          classId: 'sci',
          subject: 'Science',
          date: _days(-1),
          score: 7,
          pointsPossible: 10,
          percentage: 70,
          status: 'graded',
        ),
      ],
    );
  }

  @override
  Future<WorkItem> item(String id, {String? childId}) async =>
      detail ?? _items.firstWhere((i) => i.id == id);

  @override
  Future<Map<String, dynamic>?> submission(
    String id, {
    String? childId,
  }) async => submissionRow;

  @override
  Future<void> saveSubmission(
    String id, {
    required String response,
    required bool submit,
    List<PlatformFile> files = const [],
  }) async {
    submitted.add(submit);
    if (submit) {
      submissionRow = {
        'status': 'submitted',
        'late': true,
        'response': response,
      };
    }
  }
}

UserModel _user(String type) =>
    UserModel(id: '$type-1', username: 'Test $type', role: 'user', type: type);

List<Override> _overrides(String type, FakeWorkRepository repo) => [
  authStateProvider.overrideWith((ref) => _user(type)),
  workRepositoryProvider.overrideWithValue(repo),
  if (type == 'parent') ...[
    selectedChildIdValueProvider.overrideWithValue('child-1'),
    linkedChildrenProvider.overrideWith((ref) async => const []),
  ],
];

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 780);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pump(
  WidgetTester tester,
  List<Override> overrides,
  Widget home,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(home: home),
    ),
  );
  await tester.pumpAndSettle();
}

/// Scrolls the work list until [text] is built (lists are lazy on phones).
Future<void> _see(WidgetTester tester, String text) =>
    tester.scrollUntilVisible(
      find.text(text),
      150,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('work-list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );

void main() {
  test('kind, grouping and filters keep assignments and homework apart', () {
    expect(WorkKind.parse(null), WorkKind.assignment);
    expect(WorkKind.parse('homework'), WorkKind.homework);
    final groups = groupWork(_items, _now);
    expect(groups[WorkGroup.current]!.map((i) => i.id).toSet(), {
      'a-current',
      'h-current',
      'legacy',
    });
    expect(groups[WorkGroup.upcoming]!.map((i) => i.id), ['a-upcoming']);
    expect(groups[WorkGroup.previous]!.map((i) => i.id).toSet(), {
      'a-previous',
      'h-previous',
    });
    expect(
      const WorkFilter(
        kind: WorkKind.homework,
      ).apply(_items).map((i) => i.id).toSet(),
      {'h-current', 'h-previous'},
    );
    expect(const WorkFilter(lessonId: 'l1').apply(_items).map((i) => i.id), [
      'a-current',
    ]);
    expect(
      const WorkFilter(classId: 'sci').apply(_items).map((i) => i.id).toSet(),
      {'a-upcoming', 'h-previous'},
    );
    expect(const WorkFilter(query: 'READING').apply(_items).map((i) => i.id), [
      'h-current',
    ]);
    expect(
      WorkFilter(
        from: _days(-11),
        to: _days(-9),
      ).apply(_items).map((i) => i.id),
      ['h-previous'],
    );
    final linked = WorkItem.fromJson({
      '_id': 'x',
      'title': 'Video',
      'links': [
        {'url': 'https://youtu.be/abc', 'kind': 'youtube'},
        {'url': 'https://example.com/a', 'title': 'Article', 'kind': 'link'},
        {'url': 'javascript:alert(1)'},
      ],
      'file': [
        {'filename': 'a.pdf', 'url': 'https://cdn/a.pdf'},
        {'filename': 'b.docx', 'url': 'https://cdn/b.docx'},
      ],
    });
    expect(linked.links.length, 2);
    expect(linked.links.first.isYoutube, isTrue);
    expect(linked.links.last.isYoutube, isFalse);
    expect(linked.attachments.length, 2);
  });

  testWidgets('student home shows separate Assignments and Homework sections', (
    tester,
  ) async {
    await _phone(tester);
    final repo = FakeWorkRepository();
    await _pump(tester, [
      ..._overrides('student', repo),
      studentClassesProvider.overrideWith((ref) async => []),
      studentQuizzesProvider.overrideWith((ref) async => []),
      studentQuizResultsProvider.overrideWith((ref) async => []),
      studentHomeworkProvider.overrideWith((ref) async => []),
      studentHomeworkHelpProvider.overrideWith((ref) async => []),
      chatRoomsProvider.overrideWith((ref) => []),
      unreadNotificationCountProvider.overrideWith((ref) => 0),
    ], const StudentHomeDashboard());

    expect(tester.takeException(), isNull);
    final assignments = find.byKey(const ValueKey('home-section-assignment'));
    final homework = find.byKey(const ValueKey('home-section-homework'));
    await tester.scrollUntilVisible(
      homework,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(assignments, findsOneWidget);
    expect(homework, findsOneWidget);
    expect(repo.loadedFor, contains('student-1|false'));

    // Assignments section: current + upcoming only, with due dates.
    expect(
      find.descendant(
        of: assignments,
        matching: find.text('Fractions worksheet'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: assignments, matching: find.text('Science project')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: assignments, matching: find.text('Reading log')),
      findsNothing,
    );
    expect(
      find.descendant(of: assignments, matching: find.text('Old essay')),
      findsNothing,
    );
    expect(
      find.descendant(of: assignments, matching: find.textContaining('Due ')),
      findsWidgets,
    );
    // Homework section holds homework only.
    expect(
      find.descendant(of: homework, matching: find.text('Reading log')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: homework, matching: find.text('Fractions worksheet')),
      findsNothing,
    );
    expect(
      find.descendant(of: homework, matching: find.text('Previous 1')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: assignments, matching: find.text('Upcoming 1')),
      findsOneWidget,
    );

    // View all opens the Homework list.
    await tester.tap(find.byKey(const ValueKey('home-view-all-homework')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Homework'), findsOneWidget);
    expect(find.text('Reading log'), findsOneWidget);
    await _see(tester, 'Spelling practice');
    expect(find.text('Spelling practice'), findsOneWidget);
    expect(find.text('Fractions worksheet'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('parent home sections follow the selected child', (tester) async {
    await _phone(tester);
    final repo = FakeWorkRepository();
    await _pump(
      tester,
      _overrides('parent', repo),
      const Scaffold(body: SingleChildScrollView(child: WorkHomeSections())),
    );
    expect(tester.takeException(), isNull);
    expect(repo.loadedFor, contains('child-1|true'));
    expect(
      find.byKey(const ValueKey('home-section-assignment')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('home-section-homework')), findsOneWidget);
    expect(find.text('Assignments'), findsOneWidget);
    expect(find.text('Reading log'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('home-assignment-previous')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Assignments'), findsOneWidget);
    expect(find.text('Old essay'), findsOneWidget);
    expect(find.text('Fractions worksheet'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('parent home dashboard has Assignments and Homework sections', (
    tester,
  ) async {
    await _phone(tester);
    final repo = FakeWorkRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => _user('parent')),
          workRepositoryProvider.overrideWithValue(repo),
          unreadNotificationCountProvider.overrideWith((ref) => 0),
          linkedChildrenProvider.overrideWith(
            (ref) async => [
              ChildProfile.fromJson({'_id': 'child-1', 'username': 'Maya'}),
            ],
          ),
        ],
        child: const MaterialApp(home: ParentHomeDashboard()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final homework = find.byKey(const ValueKey('home-section-homework'));
    await tester.scrollUntilVisible(
      homework,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.byKey(const ValueKey('home-section-assignment')),
      findsOneWidget,
    );
    expect(homework, findsOneWidget);
    expect(repo.loadedFor, contains('child-1|true'));
    expect(
      find.descendant(of: homework, matching: find.text('Reading log')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'full list: grouped by date, search, subject, lesson, type and dates',
    (tester) async {
      await _phone(tester);
      final repo = FakeWorkRepository();
      await _pump(
        tester,
        _overrides('student', repo),
        const WorkListScreen(kind: WorkKind.assignment),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const ValueKey('work-section-current')),
        findsOneWidget,
      );
      await _see(tester, 'Legacy classwork');
      expect(find.text('Legacy classwork'), findsOneWidget);
      // Date headers (US format) for each item date.
      expect(find.text(formatTestDate(_days(-1))), findsWidgets);
      await _see(tester, 'Old essay');
      expect(
        find.text('Reading log'),
        findsNothing,
        reason: 'homework is not an assignment',
      );
      expect(find.text('Spelling practice'), findsNothing);
      await tester.drag(
        find.byKey(const ValueKey('work-list')),
        const Offset(0, 2000),
      );
      await tester.pumpAndSettle();
      expect(find.text('Fractions worksheet'), findsOneWidget);

      // Search.
      await tester.enterText(
        find.byKey(const ValueKey('work-search')),
        'fraction',
      );
      await tester.pumpAndSettle();
      expect(find.text('Fractions worksheet'), findsOneWidget);
      expect(find.text('Legacy classwork'), findsNothing);
      await tester.enterText(find.byKey(const ValueKey('work-search')), '');
      await tester.pumpAndSettle();

      // Type: switch to Homework.
      await tester.tap(find.byKey(const ValueKey('work-type-homework')));
      await tester.pumpAndSettle();
      expect(find.text('Reading log'), findsOneWidget);
      expect(find.text('Fractions worksheet'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('work-type-all')));
      await tester.pumpAndSettle();

      // Subject.
      await tester.tap(find.byKey(const ValueKey('work-subject')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Science').last);
      await tester.pumpAndSettle();
      expect(find.text('Science project'), findsOneWidget);
      expect(find.text('Fractions worksheet'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('work-clear')));
      await tester.pumpAndSettle();
      // Clearing keeps the type, resets the rest.
      expect(find.text('Fractions worksheet'), findsOneWidget);

      // Lesson topic.
      await tester.tap(find.byKey(const ValueKey('work-lesson-null')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lesson l2').last);
      await tester.pumpAndSettle();
      expect(find.text('Reading log'), findsOneWidget);
      expect(find.text('Fractions worksheet'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('work-clear')));
      await tester.pumpAndSettle();

      // Previous group only.
      await tester.tap(find.byKey(const ValueKey('work-group-previous')));
      await tester.pumpAndSettle();
      await _see(tester, 'Spelling practice');
      expect(find.text('Spelling practice'), findsOneWidget);
      await _see(tester, 'Old essay');
      expect(find.text('Old essay'), findsOneWidget);
      expect(find.text('Fractions worksheet'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'detail shows links and attachments; late work can still be turned in',
    (tester) async {
      await _phone(tester);
      final repo = FakeWorkRepository()
        ..detail = WorkItem.fromJson({
          '_id': 'late',
          'kind': 'homework',
          'title': 'Late reading',
          'description': 'Read chapter 3',
          'assignedDate': _days(-5).toIso8601String(),
          'dueDate': _days(-1).toIso8601String(),
          'lessonId': {'_id': 'l9', 'title': 'Main idea'},
          'links': [
            {
              'url': 'https://www.youtube.com/watch?v=x',
              'title': 'Watch this',
              'kind': 'youtube',
            },
          ],
          'file': [
            {
              'filename': 'worksheet.pdf',
              'url': 'https://cdn.example.com/worksheet.pdf',
            },
            {
              'filename': 'notes.docx',
              'url': 'https://cdn.example.com/notes.docx',
            },
          ],
        });
      await _pump(
        tester,
        _overrides('student', repo),
        const WorkItemDetailScreen(homeworkId: 'late', showHomeworkHelp: false),
      );
      expect(tester.takeException(), isNull);
      expect(find.widgetWithText(AppBar, 'Homework'), findsOneWidget);
      expect(find.text('Read chapter 3'), findsOneWidget);
      expect(find.text('Main idea'), findsOneWidget);
      expect(find.text('worksheet.pdf'), findsOneWidget);
      expect(find.text('notes.docx'), findsOneWidget);
      expect(find.byIcon(Icons.play_circle_fill), findsOneWidget);
      expect(find.byKey(const ValueKey('work-late-banner')), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('work-submit')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Turn in (Late)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('work-submit')));
      await tester.pumpAndSettle();
      expect(repo.submitted, [true]);
      expect(find.text('Turned in · Late'), findsOneWidget);
    },
  );

  testWidgets(
    'All Grades table lists every kind and filters by class, lesson and type',
    (tester) async {
      await _phone(tester);
      final repo = FakeWorkRepository();
      await _pump(tester, _overrides('parent', repo), const AllGradesScreen());
      expect(tester.takeException(), isNull);
      expect(repo.loadedFor, contains('grades:child-1|true'));
      final table = find.byKey(const ValueKey('grades-table'));
      expect(table, findsOneWidget);
      for (final text in [
        'Assignment',
        'Homework',
        'Assessment',
        '45/50',
        '90%',
        'Missing',
        '70%',
      ]) {
        expect(
          find.descendant(of: table, matching: find.text(text)),
          findsWidgets,
          reason: text,
        );
      }
      expect(
        find.text('80%'),
        findsOneWidget,
        reason: 'average of graded rows',
      );

      await tester.tap(find.byKey(const ValueKey('grades-type-homework')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: table, matching: find.text('Reading log')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: table, matching: find.text('Unit quiz')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('grades-type-all')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('grades-lesson-null')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fractions').last);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: table, matching: find.text('Fractions worksheet')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: table, matching: find.text('Reading log')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('grades-class')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Science').last);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: table, matching: find.text('Unit quiz')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: table, matching: find.text('Fractions worksheet')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'menus give Assignments, Homework, All Grades and Daily Lessons their own entries',
    () {
      for (final role in ['parent', 'student']) {
        final items = roleMenuItems(role);
        final labels = items.map((i) => i.label).toList();
        for (final label in [
          'Assignments',
          'Homework',
          'All Grades',
          'Daily Lessons',
        ]) {
          expect(
            labels.where((l) => l == label).length,
            1,
            reason: '$role $label',
          );
        }
        expect(labels, isNot(contains('Assignments & Groups')));
        expect(
          items.where((i) => i.matches('homework')).map((i) => i.label),
          containsAll(['Homework', 'Homework Help']),
        );
        expect(
          items.where((i) => i.matches('homework')).map((i) => i.label),
          isNot(contains('Assignments')),
        );
        expect(
          items.where((i) => i.matches('assignment')).map((i) => i.label),
          contains('Assignments'),
        );
        expect(
          items.where((i) => i.matches('assignment')).map((i) => i.label),
          isNot(contains('Homework')),
        );
        expect(
          items.where((i) => i.matches('grades')).map((i) => i.label),
          contains('All Grades'),
        );
        expect(
          items.where((i) => i.matches('lesson')).map((i) => i.label),
          contains('Daily Lessons'),
        );
      }
      final parentMore = parentMoreItems.map((i) => i.label).toList();
      final studentMore = studentMoreItems.map((i) => i.label).toList();
      for (final label in [
        'Assignments',
        'Homework',
        'All Grades',
        'Daily Lessons',
      ]) {
        expect(parentMore, contains(label));
        expect(studentMore, contains(label));
      }
      final parentPages = {for (final i in parentMoreItems) i.label: i.page()};
      expect(
        (parentPages['Assignments'] as WorkListScreen).kind,
        WorkKind.assignment,
      );
      expect(
        (parentPages['Homework'] as WorkListScreen).kind,
        WorkKind.homework,
      );
      final studentPages = {
        for (final i in studentMoreItems) i.label: i.page(),
      };
      expect(
        (studentPages['Assignments'] as WorkListScreen).kind,
        WorkKind.assignment,
      );
      expect(
        (studentPages['Homework'] as WorkListScreen).kind,
        WorkKind.homework,
      );
      expect(studentPages['All Grades'], isA<AllGradesScreen>());
    },
  );

  testWidgets('menu search finds Homework and Assignments entries', (
    tester,
  ) async {
    await _phone(tester);
    await _pump(
      tester,
      _overrides('parent', FakeWorkRepository()),
      Scaffold(
        body: RoleMenuDrawer(
          role: 'parent',
          currentTab: 0,
          onClose: () {},
          onSelectTab: (_) {},
          onOpenPage: (_) {},
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('parent-menu-search')),
      'homework',
    );
    await tester.pumpAndSettle();
    expect(find.text('Homework'), findsOneWidget);
    expect(find.text('Homework Help'), findsOneWidget);
    expect(find.text('Assignments'), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('parent-menu-search')),
      'assignment',
    );
    await tester.pumpAndSettle();
    expect(find.text('Assignments'), findsOneWidget);
    expect(find.text('Homework'), findsNothing);
  });
}

String formatTestDate(DateTime d) =>
    '${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}/${d.year}';
