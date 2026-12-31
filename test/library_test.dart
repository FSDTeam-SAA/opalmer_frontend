import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/models/teacher_class_model.dart';
import 'package:opalmer_education/core/navigation/role_menu.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import 'package:opalmer_education/core/services/resource_content_service.dart';
import 'package:opalmer_education/library/exemplar_library_screen.dart';
import 'package:opalmer_education/library/homework_suggestions.dart';
import 'package:opalmer_education/library/library_api.dart';
import 'package:opalmer_education/library/library_detail_screen.dart';
import 'package:opalmer_education/library/library_screen.dart';
import 'package:opalmer_education/library/library_submit_screen.dart';
import 'package:opalmer_education/library/youtube_player.dart';
import 'package:opalmer_education/parent_role/LearningTipsScreen/learning_tips_screen.dart';

import 'support_fake_api.dart';

Map<String, dynamic> row(String id, String title, {List links = const []}) => {
  '_id': id,
  'title': title,
  'grades': ['3', '4', '5'],
  'subject': 'math',
  'topic': 'Fractions',
  'type': 'practice',
  'links': links,
};

dynamic library(String path, dynamic data) => switch (path) {
  '/message/languages' => testLanguages,
  '/library/facets' => {
    'data': {
      'topics': ['Fractions'],
      'standards': ['TEKS 4.3'],
      'languages': ['en', 'es'],
    },
  },
  '/library/recommended' => {
    'data': [
      {
        'reason': 'More practice for "Quiz 1"',
        'resources': [row('rec', 'Fraction review')],
      },
    ],
  },
  '/library' => {
    'data': (data['q'] ?? '') == 'nothing'
        ? []
        : [row('p${data['page']}', 'Resource ${data['page']}')],
    'meta': {'page': data['page'], 'totalPages': 2, 'total': 2},
  },
  _ => throw 404,
};

Map<String, dynamic> exemplar(String kind, {String id = ''}) => {
  ...row(id.isEmpty ? kind : id, 'The $kind one'),
  'type': 'exemplar',
  'exemplarKind': kind,
  'framework': 'teks',
  'standard': '6.4(B)',
  'objective': 'Compare ratios',
};

/// Two teacher exemplars, one step-by-step and nothing else.
dynamic exemplars(String path, dynamic data) {
  final all = [
    exemplar('teacher'),
    exemplar('teacher', id: 'second'),
    exemplar('step_by_step'),
  ];
  if (path == '/library/standards') {
    return {
      'data': [
        for (final (code, objective, verified) in [
          ('6.4(B)', 'Compare ratios', true),
          ('6.4(B)', 'My own words', false),
          ('6.10(A)', 'Write equations', true),
        ])
          {
            'framework': 'teks',
            'subject': 'math',
            'code': code,
            'topic': 'Ratios and Rates',
            'objective': objective,
            'verified': verified,
          },
      ],
    };
  }
  if (path == '/library/facets') {
    return {
      'data': {
        'exemplarKinds': {'teacher': 2, 'step_by_step': 1, 'video': 0},
        'supports': {'eb': 2, 'sped': 1},
        'supportTotal': 2,
      },
    };
  }
  if (path == '/library' && data is Map && data['supports'] != null) {
    return {
      'data': [
        {
          ...row('eb-only', 'Word bank'),
          'type': 'strategy',
          'supports': ['eb'],
        },
        {
          ...row('both', 'Three ways in'),
          'type': 'strategy',
          'supports': ['eb', 'sped'],
        },
      ],
      'meta': {'total': 2},
    };
  }
  if (path == '/library' && data is Map && data['type'] == 'exemplar') {
    final items = [
      for (final item in all)
        if ((data['exemplarKind'] ?? item['exemplarKind']) ==
            item['exemplarKind'])
          item,
    ];
    return {
      'data': items,
      'meta': {'total': items.length},
    };
  }
  if (path == '/library/saved') {
    return {
      'data': [],
      'meta': {'total': 0},
    };
  }
  for (final item in all) {
    if (path == '/library/${item['_id']}') {
      return {
        'data': {
          ...item,
          'exemplar': 'Answer ${item['_id']}',
          'related': [
            {...row('rubric', 'Ratio rubric'), 'type': 'rubric'},
          ],
        },
      };
    }
    if (path == '/library/${item['_id']}/save') return {'success': true};
  }
  return library(path, data);
}

void main() {
  test('video IDs are read from every kind of YouTube link', () {
    for (final url in [
      'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=5',
      'https://youtu.be/dQw4w9WgXcQ?si=x',
      'https://m.youtube.com/shorts/dQw4w9WgXcQ',
      'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ',
    ]) {
      expect(youtubeVideoId(url), 'dQw4w9WgXcQ', reason: url);
    }
    for (final url in [
      'https://www.youtube.com/playlist?list=PL1',
      'https://example.com/watch?v=dQw4w9WgXcQ',
      'https://www.youtube.com/watch?v="><script>',
    ]) {
      expect(youtubeVideoId(url), isNull, reason: url);
    }
  });

  test('grades read as ranges', () {
    expect(gradesLabel(['3', '4', '5']), 'Grade 3–5');
    expect(gradesLabel(['PK', 'K']), 'Pre-K–Kindergarten');
    expect(gradesLabel(['K', '3']), 'Kindergarten, Grade 3');
    expect(gradesLabel(libraryGrades), 'Pre-K–Grade 12');
  });

  test('students and parents have Resources; students have Learning Tips', () {
    for (final role in ['student', 'parent']) {
      final labels = roleMenuItems(role).map((item) => item.label);
      expect(
        labels,
        containsAll(['Resources', 'Exemplar Library', 'Learning Tips']),
      );
    }
  });

  testWidgets('a student sees matches, filters, searches and loads more', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi(library);
    await tester.pumpWidget(testApp(api, const LibraryScreen()));
    await tester.pumpAndSettle();
    expect(find.text('More practice for "Quiz 1"'), findsOneWidget);
    expect(find.text('Fraction review'), findsOneWidget);
    expect(find.text('Resource 1'), findsOneWidget);
    expect(find.text('Suggest a resource'), findsNothing);

    await tester.tap(find.text('Show more'));
    await tester.pumpAndSettle();
    expect(find.text('Resource 2'), findsOneWidget);
    expect(find.text('Resource 1'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Math'));
    await tester.pumpAndSettle();
    expect(api.sent('GET', '/library').last, {'subject': 'math', 'page': 1});
    expect(find.text('Fraction review'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('library-search')),
      'nothing',
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('No resources match. Try fewer filters.'), findsOneWidget);
    await tester.tap(find.text('Clear search and filters'));
    await tester.pumpAndSettle();
    expect(find.text('Resource 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('questions check themselves and the exemplar is hidden first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi(
      (path, data) => path == '/library/r1'
          ? {
              'data': {
                ...row(
                  'r1',
                  'Fractions',
                  links: [
                    {'url': 'https://youtu.be/dQw4w9WgXcQ', 'kind': 'youtube'},
                  ],
                ),
                'body': 'Read this.',
                'exemplar': 'A strong answer',
                'questions': [
                  {
                    'question': '1/5 + 2/5?',
                    'options': ['2/5', '3/5'],
                    'answer': 1,
                  },
                  {'question': 'Why?', 'sampleAnswer': 'Same size pieces'},
                ],
              },
            }
          : library(path, data),
    );
    await tester.pumpWidget(testApp(api, const LibraryDetailScreen(id: 'r1')));
    await tester.pumpAndSettle();
    // No web view in tests: the video is still reachable as a link.
    expect(find.text('YouTube video'), findsOneWidget);
    expect(find.text('Read this.'), findsOneWidget);
    expect(find.text('A strong answer'), findsNothing);
    await tester.tap(find.text('A. 2/5'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 1 correct'), findsOneWidget);
    await tester.tap(find.text('Start over'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('B. 3/5'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 1 correct'), findsOneWidget);
    await tester.tap(find.text('Show a sample answer'));
    await tester.tap(find.text('Show exemplar'));
    await tester.pumpAndSettle();
    expect(find.text('Same size pieces'), findsOneWidget);
    expect(find.text('A strong answer'), findsOneWidget);
  });

  testWidgets('a teacher submits a resource for approval', (tester) async {
    tester.view.physicalSize = const Size(800, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi(
      (path, data) => path == '/library/manage'
          ? {
              'data': [
                {
                  ...row('mine', 'Old idea'),
                  'status': 'rejected',
                  'reviewNote': 'Broken link',
                },
              ],
            }
          : data is FormData
          ? {'message': 'Sent to the admin for approval'}
          : library(path, data),
    );
    await tester.pumpWidget(
      testApp(api, const LibrarySubmitScreen(), type: 'teacher'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Not approved: Broken link'), findsOneWidget);

    Future<void> send() async {
      await tester.ensureVisible(find.byKey(const ValueKey('submit-send')));
      await tester.tap(find.byKey(const ValueKey('submit-send')));
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byKey(const ValueKey('submit-title')), 'Area');
    for (final (field, choice) in [
      ('Subject', 'Science'),
      ('Type', 'Worksheet'),
    ]) {
      await tester.tap(find.byKey(ValueKey('submit-$field')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(choice).last);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.widgetWithText(FilterChip, 'Grade 4'));
    await tester.enterText(
      find.byKey(const ValueKey('submit-link')),
      'example.org/area',
    );
    await send();
    expect(
      find.text('Confirm that this resource may be shared.'),
      findsOneWidget,
    );
    expect(api.sent('POST', '/library'), isEmpty);
    await tester.tap(find.byKey(const ValueKey('submit-rights')));
    await send();
    final form = api.sent('POST', '/library').single as FormData;
    final fields = {for (final field in form.fields) field.key: field.value};
    expect(fields['grades'], '["4"]');
    expect(fields['subject'], 'science');
    expect(fields['links'], contains('https://example.org/area'));
    expect(fields['rightsConfirmed'], 'true');
    expect(find.text('Sent to the admin for approval'), findsOneWidget);
  });

  testWidgets('exemplars: framework to objective, six tabs, show all, save', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi(exemplars);
    await tester.pumpWidget(testApp(api, const ExemplarLibraryScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Upload'), findsNothing);
    for (final label in exemplarKinds.values) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    // The first one opens in place, with its objective and materials.
    expect(find.text('Answer teacher'), findsOneWidget);
    expect(find.text('Ratio rubric'), findsOneWidget);

    // NGSS covers science only, so the subject is filled in.
    await tester.tap(find.widgetWithText(ChoiceChip, 'NGSS'));
    await tester.pumpAndSettle();
    expect(api.sent('GET', '/library/standards').last, {
      'framework': 'ngss',
      'subject': 'science',
    });
    await tester.tap(find.text('Clear choices'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'TEKS'));
    await tester.pumpAndSettle();
    expect(
      find.text('Texas Essential Knowledge and Skills (TEKS)'),
      findsOneWidget,
    );
    expect(
      find.text('What students should know and be able to demonstrate.'),
      findsOneWidget,
    );

    // The standard fills in the verified objective.
    await tester.tap(find.text('Academic standard').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('6.4(B) (Math)').last);
    await tester.pumpAndSettle();
    expect(find.text('Compare ratios'), findsNWidgets(2));
    expect(api.sent('GET', '/library').last, {
      'framework': 'teks',
      'subject': 'math',
      'standard': '6.4(B)',
      'type': 'exemplar',
      'exemplarKind': 'teacher',
      'page': 1,
      'limit': 100,
    });
    await tester.tap(find.text('Choose an objective'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My own words'));
    await tester.pumpAndSettle();
    expect(
      (api.sent('GET', '/library').last as Map)['objective'],
      'My own words',
    );

    // Another exemplar of the same kind replaces the open one.
    await tester.tap(find.byKey(const ValueKey('resource-second')));
    await tester.pumpAndSettle();
    expect(find.text('Answer second'), findsOneWidget);
    expect(find.text('Answer teacher'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('exemplar-tab-step_by_step')));
    await tester.pumpAndSettle();
    expect(find.text('Answer step_by_step'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(api.sent('PUT', '/library/step_by_step/save'), hasLength(1));
    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(api.sent('DELETE', '/library/step_by_step/save'), hasLength(1));

    await tester.tap(find.byKey(const ValueKey('exemplar-tab-video')));
    await tester.pumpAndSettle();
    expect(find.text('Video Exemplar: nothing here yet.'), findsOneWidget);
    expect(find.text('Upload one'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('exemplar-show-all')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('resource-teacher')), findsOneWidget);
    expect(find.byKey(const ValueKey('resource-step_by_step')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a teacher uploads student work for the chosen standard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi(
      (path, data) => data is FormData
          ? {'message': 'Saved. Only you can see it.'}
          : path == '/library/manage'
          ? {'data': []}
          : exemplars(path, data),
    );
    await tester.pumpWidget(
      testApp(api, const ExemplarLibraryScreen(), type: 'teacher'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'TEKS'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exemplar-tab-student')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upload one'));
    await tester.pumpAndSettle();
    // The framework and exemplar type came along.
    expect(find.text('Student Exemplar'), findsOneWidget);

    Future<void> choose(String field, String choice) async {
      await tester.tap(find.byKey(ValueKey('submit-$field')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(choice).last);
      await tester.pumpAndSettle();
    }

    Future<void> send() async {
      await tester.tap(find.byKey(const ValueKey('submit-send')));
      await tester.pumpAndSettle();
    }

    await choose('Who can see it', 'Only me');
    await choose('Level of this work', 'Meets expectations');
    await choose('Subject', 'Math');
    await tester.enterText(find.byKey(const ValueKey('submit-title')), 'Work');
    await tester.tap(find.widgetWithText(FilterChip, 'Grade 6'));
    // Typing part of a code offers matches; choosing one fills the objective.
    await tester.enterText(
      find.byKey(const ValueKey('submit-standard')),
      '6.10',
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TEKS 6.10(A)'));
    await tester.pumpAndSettle();
    expect(find.text('Write equations'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('submit-exemplar')),
      'x + 1 = 4',
    );
    await tester.tap(find.byKey(const ValueKey('submit-rights')));
    await send();
    expect(
      find.text('Confirm the permission for the student work.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('submit-student-work')));
    await send();
    final form = api.sent('POST', '/library').single as FormData;
    final fields = {for (final field in form.fields) field.key: field.value};
    expect(fields, containsPair('framework', 'teks'));
    expect(fields, containsPair('standard', '6.10(A)'));
    expect(fields, containsPair('objective', 'Write equations'));
    expect(fields, containsPair('exemplarKind', 'student'));
    expect(fields, containsPair('exemplarLevel', 'meets'));
    expect(fields, containsPair('studentWorkConfirmed', 'true'));
    expect(fields, containsPair('visibility', 'private'));
    // Then My Library shows the uploads.
    expect(find.text('My uploads'), findsOneWidget);
    expect(find.text('Saved. Only you can see it.'), findsOneWidget);
  });

  testWidgets('the support tab: EB and SPED together, level, upload', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi(
      (path, data) => data is FormData
          ? {'message': 'Sent to the admin for approval'}
          : path == '/library/manage'
          ? {'data': []}
          : exemplars(path, data),
    );
    await tester.pumpWidget(testApp(api, const ExemplarLibraryScreen()));
    await tester.pumpAndSettle();
    expect(find.text(supportTabTitle), findsNothing, reason: 'staff only');

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      testApp(api, const ExemplarLibraryScreen(), type: 'teacher'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exemplar-tab-support')));
    await tester.pumpAndSettle();
    expect(find.text('Show all exemplars'), findsNothing);
    expect(find.text('Sentence stems'), findsOneWidget);
    expect(find.text('Accommodations'), findsNothing);
    expect(find.textContaining('Saved resources: 0'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('support-sped')));
    await tester.pumpAndSettle();
    expect((api.sent('GET', '/library').last as Map)['supports'], 'eb,sped');
    // The one that serves both needs is first.
    expect(
      tester.getTopLeft(find.text('Three ways in')).dy,
      lessThan(tester.getTopLeft(find.text('Word bank')).dy),
    );
    await tester.tap(find.byKey(const ValueKey('support-level')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beginning').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accommodations'));
    await tester.pumpAndSettle();
    expect(api.sent('GET', '/library').last, {
      'supports': 'eb,sped',
      'supportItem': 'accommodations',
      'languageLevel': 'beginning',
      'page': 1,
      'limit': 100,
    });
    // Leaving EB drops the level with it.
    await tester.tap(find.byKey(const ValueKey('support-eb')));
    await tester.pumpAndSettle();
    expect(api.sent('GET', '/library').last, {
      'supports': 'sped',
      'supportItem': 'accommodations',
      'page': 1,
      'limit': 100,
    });

    await tester.tap(find.text('Upload a support'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('submit-title')), 'Time');
    await tester.tap(find.byKey(const ValueKey('submit-Subject')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Math').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Grade 3'));
    await tester.enterText(find.byKey(const ValueKey('submit-body')), 'Tip');
    await tester.tap(find.byKey(const ValueKey('submit-rights')));
    await tester.tap(find.byKey(const ValueKey('submit-send')));
    await tester.pumpAndSettle();
    final form = api.sent('POST', '/library').single as FormData;
    final fields = {for (final field in form.fields) field.key: field.value};
    expect(fields, containsPair('type', 'strategy'));
    expect(fields, containsPair('supports', 'sped'));
    expect(fields, containsPair('supportItems', 'accommodations'));
    expect(fields, containsPair('audience', 'teacher'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing keeps the explanation of a choice question', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi(exemplars);
    await tester.pumpWidget(
      testApp(
        api,
        const LibrarySubmitScreen(
          resource: LibraryResource(
            id: 'r1',
            title: 'Ratios',
            type: 'practice',
            subject: 'math',
            grades: ['6'],
            questions: [
              LibraryQuestion(
                question: '1 + 1?',
                options: ['1', '2'],
                answer: 1,
                sampleAnswer: 'Because',
              ),
            ],
          ),
        ),
        type: 'teacher',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 + 1? | 1 | 2 | B'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('submit-rights')));
    await tester.tap(find.byKey(const ValueKey('submit-send')));
    await tester.pumpAndSettle();
    final form = api.sent('PATCH', '/library/r1').single as FormData;
    expect(form.fields.map((field) => field.key), isNot(contains('questions')));
  });

  testWidgets('homework suggestions use the class subject and grade, and the '
      'teacher adds them', (tester) async {
    final added = <String>[];
    final api = FakeApi(
      (path, data) => {
        'data': [
          row(
            's1',
            'Fraction video',
            links: [
              {'url': 'https://example.org/v'},
            ],
          ),
        ],
      },
    );
    await tester.pumpWidget(
      testApp(
        api,
        Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => HomeworkSuggestions(
              classId: 'c1',
              text: () => 'Adding fractions',
              standards: () => ['TEKS 4.3'],
              isAdded: (resource) => added.contains(resource.id),
              onAdd: (resource) => setState(() => added.add(resource.id)),
            ),
          ),
        ),
        type: 'teacher',
        overrides: [
          teacherClassesProvider.overrideWith(
            (ref) async => [
              TeacherClassModel(
                id: 'c1',
                teacherId: 'teacher-1',
                grade: 4,
                subject: 'Math',
              ),
            ],
          ),
        ],
      ),
    );
    await tester.tap(find.byKey(const ValueKey('find-resources')));
    await tester.pumpAndSettle();
    expect(api.sent('POST', '/library/suggest').single, {
      'text': 'Adding fractions',
      'subject': 'Math',
      'grade': '4',
      'standards': ['TEKS 4.3'],
    });
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(added, ['s1']);
    expect(find.text('Added'), findsOneWidget);
  });

  testWidgets('a student reads their own school\'s Learning Tips', (
    tester,
  ) async {
    final api = FakeApi((path, data) => {'data': []});
    await tester.pumpWidget(
      testApp(
        api,
        const LearningTipsScreen(),
        overrides: [
          resourceContentServiceProvider.overrideWithValue(
            ResourceContentService(api),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(api.sent('GET', '/learning-tips/by-school').single, {
      'schoolId': 'school-1',
    });
    expect(find.byIcon(Icons.add), findsNothing);
    expect(find.text('No learning tips available yet.'), findsOneWidget);
  });

  for (final width in [320.0, 768.0, 1280.0]) {
    testWidgets('library screens fit at $width px with large text', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final api = FakeApi(
        (path, data) =>
            path == '/library/manage' ? {'data': []} : exemplars(path, data),
      );
      for (final (type, page) in [
        ('student', const LibraryScreen()),
        ('teacher', const LibraryScreen()),
        ('teacher', const LibrarySubmitScreen()),
        ('student', const ExemplarLibraryScreen()),
        ('teacher', const ExemplarLibraryScreen()),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(testApp(api, page, type: type));
        await tester.pumpAndSettle();
        if (type == 'teacher' && page is ExemplarLibraryScreen) {
          final tab = find.byKey(const ValueKey('exemplar-tab-support'));
          await tester.ensureVisible(tab);
          await tester.tap(tab);
          await tester.pumpAndSettle();
          expect(find.text('EB Supports'), findsWidgets);
        }
        expect(tester.takeException(), isNull, reason: '$type $page');
      }
    });
  }
}
