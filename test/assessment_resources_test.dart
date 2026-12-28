import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/models/student_models.dart';
import 'package:opalmer_education/core/models/teacher_class_model.dart';
import 'package:opalmer_education/core/models/user_model.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import 'package:opalmer_education/core/services/resource_content_service.dart';
import 'package:opalmer_education/parent_role/Feed/feed_providers.dart';
import 'package:opalmer_education/parent_role/Feed/homework_help_screen.dart';
import 'package:opalmer_education/parent_role/LearningTipsScreen/learning_tips_screen.dart';
import 'package:opalmer_education/teacher_role/navigation/teacher_menu.dart';
import 'package:opalmer_education/parent_role/LearningTipsScreen/resource_post_form.dart';
import 'package:opalmer_education/parent_role/providers/selected_child_provider.dart';
import 'package:opalmer_education/student_role/Quizzes/quiz_summary_card.dart';
import 'package:opalmer_education/teacher_role/Quiz_Screen/create_quiz.dart';

UserModel _user(String type, {String role = 'user'}) => UserModel(
  id: '$type-1',
  username: 'Test $type',
  role: role,
  type: type,
  schoolId: 'school-1',
);

final _tipJson = {
  '_id': 'tip-1',
  'title': 'Reading together at home',
  'description': 'Read for 20 minutes every night.',
  'tipDate': '2026-12-20T12:00:00.000Z',
  'administratorId': 'teacher-1',
  'links': [
    {
      'url': 'https://www.youtube.com/watch?v=abc',
      'title': 'How to read',
      'kind': 'youtube',
    },
  ],
  'files': [
    {
      'url': 'https://res.cloudinary.com/demo/raw/upload/v1/guide.pdf',
      'public_id': 'guide.pdf',
      'filename': 'guide.pdf',
      'mimeType': 'application/pdf',
    },
  ],
};

class _FakeResources extends ResourceContentService {
  int staffTipLoads = 0;
  int parentTipLoads = 0;
  final List<ResourcePostDraft> createdTips = [];

  @override
  Future<List<Map<String, dynamic>>> fetchSchoolLearningTips(
    String schoolId,
  ) async {
    staffTipLoads++;
    return [Map<String, dynamic>.from(_tipJson)];
  }

  @override
  Future<List<Map<String, dynamic>>> fetchParentLearningTips() async {
    parentTipLoads++;
    return [Map<String, dynamic>.from(_tipJson)];
  }

  @override
  Future<Map<String, dynamic>> createLearningTip(
    ResourcePostDraft draft,
  ) async {
    createdTips.add(draft);
    return {'_id': 'new'};
  }

  @override
  Future<List<Map<String, dynamic>>> fetchHomeworkHelpPosts({
    String? classId,
  }) async => [
    {
      '_id': 'help-1',
      'title': 'Long division help',
      'description': 'Watch the video first.',
      'date': '2026-12-21T12:00:00.000Z',
      'links': [
        {'url': 'https://youtu.be/xyz', 'title': '', 'kind': 'youtube'},
      ],
      'files': <Map<String, dynamic>>[],
      'canEdit': true,
    },
  ];
}

Widget _app(
  Widget home, {
  required UserModel user,
  required _FakeResources service,
  List<Override> extra = const [],
}) => ProviderScope(
  overrides: [
    authStateProvider.overrideWith((ref) => user),
    resourceContentServiceProvider.overrideWithValue(service),
    ...extra,
  ],
  child: MaterialApp(home: home),
);

void main() {
  testWidgets(
    'Learning Tips: a teacher sees the (+) button and the school tips',
    (tester) async {
      final service = _FakeResources();
      await tester.pumpWidget(
        _app(
          const LearningTipsScreen(),
          user: _user('teacher'),
          service: service,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('learning-tips-add')), findsOneWidget);
      expect(find.byIcon(Icons.add), findsWidgets);
      expect(service.staffTipLoads, 1);
      expect(find.text('Reading together at home'), findsOneWidget);
      expect(
        find.text('12/20/2026'),
        findsOneWidget,
        reason: 'tip date in MM/dd/yyyy',
      );
    },
  );

  testWidgets(
    'Learning Tips: the teacher menu opens it directly with the (+) button',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final service = _FakeResources();
      await tester.pumpWidget(
        _app(
          const TeacherMenuScreen(),
          user: _user('teacher'),
          service: service,
        ),
      );
      await tester.pumpAndSettle();
      final entry = find.byKey(const ValueKey('teacher-menu-Learning Tips'));
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();

      expect(find.byType(LearningTipsScreen), findsOneWidget);
      expect(find.byKey(const Key('learning-tips-add')), findsOneWidget);
      expect(service.staffTipLoads, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Learning Tips: parents never see the (+) button', (
    tester,
  ) async {
    final service = _FakeResources();
    await tester.pumpWidget(
      _app(const LearningTipsScreen(), user: _user('parent'), service: service),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('learning-tips-add')), findsNothing);
    expect(find.text('Add Learning Tip'), findsNothing);
    expect(service.parentTipLoads, 1);
    expect(find.text('Reading together at home'), findsOneWidget);

    // The parent detail shows the date, the text, a YouTube play icon and the file.
    await tester.tap(find.text('Reading together at home'));
    await tester.pumpAndSettle();
    expect(find.text('Read for 20 minutes every night.'), findsOneWidget);
    expect(find.byKey(const Key('youtube-play-icon')), findsOneWidget);
    expect(find.text('guide.pdf'), findsOneWidget);
    expect(find.byKey(const Key('learning-tip-delete')), findsNothing);
    expect(find.text('12/20/2026'), findsOneWidget);
  });

  testWidgets('Learning Tips: students and administrators', (tester) async {
    expect(canAddParentResources(_user('student')), isFalse);
    expect(canAddParentResources(_user('parent')), isFalse);
    expect(canAddParentResources(_user('teacher')), isTrue);
    expect(
      canAddParentResources(_user('administrator', role: 'administrator')),
      isTrue,
    );
    expect(canAddParentResources(_user('admin', role: 'admin')), isTrue);
  });

  testWidgets(
    'the (+) form sends date, title, text, YouTube/other links and files',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      ResourcePostDraft? sent;
      final pdf = PlatformFile(
        name: 'worksheet.pdf',
        size: 4,
        bytes: Uint8List.fromList([1, 2, 3, 4]),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ResourcePostFormScreen(
            heading: 'Add Learning Tip',
            initialDate: DateTime(2026, 12, 27),
            initialFiles: [pdf],
            onSubmit: (draft) async => sent = draft,
          ),
        ),
      );

      // The date is filled in automatically.
      expect(find.text('12/27/2026'), findsOneWidget);
      expect(find.text('worksheet.pdf'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('post-title')),
        'Practice fractions',
      );
      await tester.enterText(
        find.byKey(const Key('post-text')),
        'Use the steps below.',
      );
      await tester.enterText(
        find.byKey(const Key('post-link-url')),
        'https://www.youtube.com/watch?v=abc',
      );
      await tester.enterText(
        find.byKey(const Key('post-link-title')),
        'Fractions video',
      );
      await tester.tap(find.byKey(const Key('post-link-add')));
      await tester.pump();
      expect(find.byKey(const Key('youtube-play-icon')), findsOneWidget);
      // A second link typed but not added is still sent on save.
      await tester.enterText(
        find.byKey(const Key('post-link-url')),
        'khanacademy.org/math',
      );
      await tester.tap(find.byKey(const Key('post-save')));
      await tester.pumpAndSettle();

      expect(sent, isNotNull);
      expect(sent!.title, 'Practice fractions');
      expect(sent!.text, 'Use the steps below.');
      expect(sent!.date, DateTime(2026, 12, 27));
      expect(sent!.links.map((l) => l.kind), ['youtube', 'link']);
      expect(sent!.links.first.title, 'Fractions video');
      expect(sent!.links.last.url, 'https://khanacademy.org/math');
      expect(sent!.files.single.name, 'worksheet.pdf');

      final fields = ResourceContentService.draftFields(
        sent!,
        dateField: 'tipDate',
      );
      expect(fields['title'], 'Practice fractions');
      expect(fields['description'], 'Use the steps below.');
      expect(fields['links'], contains('youtube.com'));
      expect(DateTime.parse(fields['tipDate'] as String).toLocal().day, 27);
    },
  );

  testWidgets(
    'Homework Help: a teacher sees posts and the (+); a parent does not',
    (tester) async {
      final service = _FakeResources();
      await tester.pumpWidget(
        _app(
          const HomeworkHelpScreen(classId: 'class-1'),
          user: _user('teacher'),
          service: service,
          extra: [
            teacherClassesProvider.overrideWith(
              (ref) async => <TeacherClassModel>[],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('homework-help-add')), findsOneWidget);
      expect(find.text('Long division help'), findsOneWidget);
      expect(find.textContaining('12/21/2026'), findsOneWidget);
      expect(find.byTooltip('Delete'), findsOneWidget);

      // A fresh ProviderScope for the parent.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          const HomeworkHelpScreen(),
          user: _user('parent'),
          service: service,
          extra: [
            selectedChildIdValueProvider.overrideWithValue('child-1'),
            linkedChildrenProvider.overrideWith((ref) async => []),
            studentHomeworkHelpProvider.overrideWith(
              (ref, childId) async => [
                {
                  '_id': 'help-1',
                  'title': 'Long division help',
                  'description': 'Watch the video first.',
                  'date': '2026-12-21T12:00:00.000Z',
                  'links': [
                    {'url': 'https://youtu.be/xyz', 'kind': 'youtube'},
                  ],
                  'files': [],
                  'homework': null,
                },
              ],
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('homework-help-add')), findsNothing);
      expect(find.text('Long division help'), findsOneWidget);
      await tester.tap(find.text('Long division help'));
      await tester.pumpAndSettle();
      // Tile snippet plus the full text in the details sheet.
      expect(find.text('Watch the video first.'), findsNWidgets(2));
      expect(find.byType(SelectableText), findsOneWidget);
      expect(find.byKey(const Key('youtube-play-icon')), findsOneWidget);
    },
  );

  testWidgets('Create Assessment has an Attachments area with an add button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateProvider.overrideWith((ref) => _user('teacher')),
          teacherClassesProvider.overrideWith(
            (ref) async => <TeacherClassModel>[],
          ),
        ],
        child: const MaterialApp(home: CreateQuizScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('create-quiz-attachments')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('create-quiz-attachments')),
        matching: find.byKey(const Key('attachments-add')),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Word documents'), findsOneWidget);
  });

  testWidgets('students see assessment attachments and can open them', (
    tester,
  ) async {
    final quiz = QuizModel.fromJson({
      '_id': 'quiz-1',
      'title': 'Fractions quiz',
      'time': 10,
      'attachments': [
        {
          'url': 'https://res.cloudinary.com/demo/raw/upload/v1/sheet.pdf',
          'downloadUrl': 'https://signed/sheet.pdf',
          'public_id': 'sheet.pdf',
          'filename': 'sheet.pdf',
          'mimeType': 'application/pdf',
        },
        {
          'url': 'https://res.cloudinary.com/demo/image/upload/v1/diagram.png',
          'public_id': 'diagram',
          'filename': 'diagram.png',
          'mimeType': 'image/png',
        },
      ],
    });
    expect(quiz.attachments, hasLength(2));
    expect(
      ResourceAttachment.listFrom(quiz.attachments).first.openUrl,
      'https://signed/sheet.pdf',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 280,
            height: 210,
            child: QuizSummaryCard(quiz: quiz),
          ),
        ),
      ),
    );
    expect(
      find.byKey(const Key('assessment-attachments-button')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('assessment-attachments-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('assessment-attachments')), findsOneWidget);
    expect(find.text('sheet.pdf'), findsOneWidget);
    expect(find.text('diagram.png'), findsOneWidget);
  });
}
