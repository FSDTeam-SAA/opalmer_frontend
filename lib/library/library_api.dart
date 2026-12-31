import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/services/attachment_service.dart';
import 'package:opalmer_education/core/services/resource_content_service.dart';

const libraryGrades = [
  'PK', 'K', '1', '2', '3', '4', '5', //
  '6', '7', '8', '9', '10', '11', '12',
];
const librarySubjects = {
  'math': 'Math',
  'science': 'Science',
  'social_studies': 'Social Studies',
  'ela': 'ELA / Reading',
};
const libraryTypes = {
  'video': 'Video',
  'worksheet': 'Worksheet',
  'passage': 'Reading passage',
  'tutorial': 'Tutorial',
  'activity': 'Interactive activity',
  'game': 'Game',
  'practice': 'Practice',
  'assessment': 'Assessment',
  'guide': 'Parent guide',
  'exemplar': 'Exemplar',
  'link': 'Website',
  'lesson_plan': 'Lesson plan',
  'rubric': 'Rubric',
  'anchor_chart': 'Anchor chart',
  'presentation': 'Presentation',
  'strategy': 'Teaching strategy',
};

/// Academic frameworks, their full names and the subjects each one covers.
const libraryFrameworks = {
  'teks': 'TEKS',
  'ccss': 'CCSS',
  'ngss': 'NGSS',
  'c3': 'C3',
};
const libraryFrameworkNames = {
  'teks': 'Texas Essential Knowledge and Skills (TEKS)',
  'ccss': 'Common Core State Standards (CCSS)',
  'ngss': 'Next Generation Science Standards (NGSS)',
  'c3': 'College, Career, and Civic Life Framework (C3)',
};
Map<String, String> subjectsFor(String framework) => {
  for (final entry in librarySubjects.entries)
    if (switch (framework) {
      'ccss' => entry.key == 'math' || entry.key == 'ela',
      'ngss' => entry.key == 'science',
      'c3' => entry.key == 'social_studies',
      _ => true,
    })
      entry.key: entry.value,
};

/// The six exemplar tabs, in the order they are shown.
const exemplarKinds = {
  'teacher': 'Teacher Exemplar',
  'step_by_step': 'Step-by-Step',
  'annotated': 'Annotated Exemplar',
  'video': 'Video Exemplar',
  'student': 'Student Exemplar',
  'error_analysis': 'Error Analysis',
};
const exemplarKindDetails = {
  'teacher': 'A high-quality model of the expected performance.',
  'step_by_step': 'The work broken into steps, in order.',
  'annotated': 'A model with notes that explain its parts and strategies.',
  'video': 'A recorded demonstration.',
  'student': 'Student work at different levels of proficiency.',
  'error_analysis': 'Common mistakes, why they happen and how to fix them.',
};
const exemplarLevels = {
  'below': 'Below expectations',
  'approaching': 'Approaching expectations',
  'meets': 'Meets expectations',
  'exceeds': 'Exceeds expectations',
};

/// The seventh tab, for teachers: supports for emergent bilingual students and
/// students in special education, kept together.
const supportTabTitle = 'Student Support & Differentiation';
const supportSections = {
  'eb': 'EB Supports',
  'sped': 'SPED Supports',
  'differentiation': 'Differentiation',
  'intervention': 'Progress & Intervention',
};
const supportSectionDetails = {
  'eb': 'Emergent Bilingual: vocabulary, language and bilingual resources.',
  'sped': 'Special Education: accommodations, instruction, goals and tools.',
  'differentiation': 'Differentiation and inclusive instruction for everyone.',
  'intervention': 'Student progress, interventions and next steps.',
};
const supportItems = {
  'eb': {
    'vocabulary': 'Academic vocabulary',
    'sentence_stems': 'Sentence stems',
    'bilingual': 'Bilingual resources',
    'proficiency_scaffolds': 'Language proficiency scaffolds',
    'oral_language': 'Oral language activities',
  },
  'sped': {
    'accommodations': 'Accommodations',
    'modifications': 'Modifications',
    'specially_designed_instruction': 'Specially designed instruction',
    'iep_goals': 'IEP goals',
    'assistive_technology': 'Assistive technology',
  },
  'differentiation': {
    'scaffolding': 'Scaffolding',
    'flexible_grouping': 'Flexible grouping',
    'multiple_approaches': 'Multiple instructional approaches',
    'universal_design': 'Universal Design for Learning',
    'accessible_assignments': 'Accessible assignments',
  },
  'intervention': {
    'progress_monitoring': 'Progress monitoring',
    'intervention_resources': 'Intervention resources',
    'performance_tracking': 'Student performance tracking',
    'instructional_adjustments': 'Instructional adjustments',
  },
};
const languageLevels = {
  'pre_production': 'Pre-production',
  'beginning': 'Beginning',
  'intermediate': 'Intermediate',
  'high_intermediate': 'High intermediate',
  'advanced': 'Advanced',
};
const libraryVisibility = {
  'everyone': 'Everyone',
  'school': 'My school only',
  'private': 'Only me',
};

String gradeLabel(String grade) => switch (grade) {
  'PK' => 'Pre-K',
  'K' => 'Kindergarten',
  _ => 'Grade $grade',
};

/// "Grades 3–5", "Pre-K, Grade 2": neighbouring grades become a range.
String gradesLabel(List<String> grades) {
  final indexes =
      grades.map(libraryGrades.indexOf).where((i) => i >= 0).toList()..sort();
  final parts = <String>[];
  for (var i = 0; i < indexes.length; i++) {
    final start = indexes[i];
    while (i + 1 < indexes.length && indexes[i + 1] == indexes[i] + 1) {
      i++;
    }
    final first = gradeLabel(libraryGrades[start]);
    parts.add(
      start == indexes[i]
          ? first
          : '$first–${gradeLabel(libraryGrades[indexes[i]]).replaceFirst(start >= 2 ? 'Grade ' : '', '')}',
    );
  }
  return parts.join(', ');
}

class LibraryQuestion {
  final String question;
  final List<String> options;
  final int? answer;
  final String sampleAnswer;
  const LibraryQuestion({
    required this.question,
    this.options = const [],
    this.answer,
    this.sampleAnswer = '',
  });

  factory LibraryQuestion.fromJson(Map json) => LibraryQuestion(
    question: '${json['question'] ?? ''}',
    options: (json['options'] as List? ?? const []).map((o) => '$o').toList(),
    answer: (json['answer'] as num?)?.toInt(),
    sampleAnswer: '${json['sampleAnswer'] ?? ''}',
  );
}

/// Writes questions back in the "question | choice | choice | B" form.
String questionsToText(List<LibraryQuestion> questions) => questions
    .map(
      (item) => item.options.isEmpty
          ? [
              item.question,
              if (item.sampleAnswer.isNotEmpty) item.sampleAnswer,
            ].join(' | ')
          : [
              item.question,
              ...item.options,
              String.fromCharCode(65 + (item.answer ?? 0)),
            ].join(' | '),
    )
    .join('\n');

List<String> _strings(dynamic raw) =>
    raw is List ? raw.map((item) => '$item').toList() : const [];

class LibraryResource {
  final String id;
  final String title;
  final String description;
  final List<String> grades;
  final String subject;
  final String topic;
  final String framework;
  final String standard;

  /// What students should know and be able to do.
  final String objective;
  final String type;
  final String exemplarKind;
  final String exemplarLevel;

  final List<String> supports;
  final List<String> supportTypes;
  final List<String> levels;
  final List<String> audience;

  /// The exemplar this material goes with, if any.
  final String relatedTo;

  /// private | school | everyone
  final String visibility;
  final bool saved;
  final List<LibraryResource> related;
  final String language;
  final List<ResourceLink> links;
  final List<ResourceAttachment> files;
  final String body;
  final List<LibraryQuestion> questions;
  final String exemplar;
  final String provider;
  final String license;
  final bool featured;

  /// draft | pending | published | rejected
  final String status;
  final String reviewNote;
  const LibraryResource({
    required this.id,
    required this.title,
    this.description = '',
    this.grades = const [],
    this.subject = '',
    this.topic = '',
    this.framework = '',
    this.standard = '',
    this.objective = '',
    this.type = '',
    this.exemplarKind = '',
    this.exemplarLevel = '',
    this.supports = const [],
    this.supportTypes = const [],
    this.levels = const [],
    this.audience = const [],
    this.relatedTo = '',
    this.visibility = 'everyone',
    this.saved = false,
    this.related = const [],
    this.language = 'en',
    this.links = const [],
    this.files = const [],
    this.body = '',
    this.questions = const [],
    this.exemplar = '',
    this.provider = '',
    this.license = '',
    this.featured = false,
    this.status = 'published',
    this.reviewNote = '',
  });

  factory LibraryResource.fromJson(Map json) => LibraryResource(
    id: '${json['_id'] ?? ''}',
    title: '${json['title'] ?? ''}',
    description: '${json['description'] ?? ''}',
    grades: _strings(json['grades']),
    subject: '${json['subject'] ?? ''}',
    topic: '${json['topic'] ?? ''}',
    framework: '${json['framework'] ?? ''}',
    standard: '${json['standard'] ?? ''}',
    objective: '${json['objective'] ?? ''}',
    type: '${json['type'] ?? ''}',
    exemplarKind: '${json['exemplarKind'] ?? ''}',
    exemplarLevel: '${json['exemplarLevel'] ?? ''}',
    supports: _strings(json['supports']),
    supportTypes: _strings(json['supportItems']),
    levels: _strings(json['languageLevels']),
    audience: _strings(json['audience']),
    relatedTo: '${json['relatedTo'] ?? ''}',
    visibility: '${json['visibility'] ?? 'everyone'}',
    saved: json['saved'] == true,
    related: (json['related'] as List? ?? const [])
        .whereType<Map>()
        .map(LibraryResource.fromJson)
        .toList(),
    language: '${json['language'] ?? 'en'}',
    links: ResourceLink.listFrom(json['links']),
    files: ResourceAttachment.listFrom(json['files']),
    body: '${json['body'] ?? ''}',
    questions: (json['questions'] as List? ?? const [])
        .whereType<Map>()
        .map(LibraryQuestion.fromJson)
        .toList(),
    exemplar: '${json['exemplar'] ?? ''}',
    provider: '${json['provider'] ?? ''}',
    license: '${json['license'] ?? ''}',
    featured: json['featured'] == true,
    status: '${json['status'] ?? 'published'}',
    reviewNote: '${json['reviewNote'] ?? ''}',
  );

  bool get isExemplar => type == 'exemplar';
  String get typeLabel => isExemplar
      ? exemplarKinds[exemplarKind] ?? 'Exemplar'
      : libraryTypes[type] ?? type;

  /// "EB Supports · SPED Supports"
  String get supportLabel =>
      supports.map((key) => supportSections[key] ?? key).join(' · ');

  /// "TEKS 6.4(B)", or whichever part is known.
  String get standardLabel => [
    libraryFrameworks[framework] ?? '',
    standard,
  ].where((text) => text.isNotEmpty).join(' ');

  String get summary => [
    librarySubjects[subject] ?? subject,
    gradesLabel(grades),
    if (topic.isNotEmpty) topic,
  ].where((text) => text.isNotEmpty).join(' · ');
}

/// What the search page is narrowed to. Empty text means "any".
class LibraryQuery {
  final String q;
  final String grade;
  final String subject;
  final String topic;
  final String framework;
  final String standard;
  final String objective;
  final String language;
  final String type;
  final String exemplarKind;

  /// Support sections, separated by commas.
  final String supports;
  final String supportItem;
  final String languageLevel;
  const LibraryQuery({
    this.q = '',
    this.grade = '',
    this.subject = '',
    this.topic = '',
    this.framework = '',
    this.standard = '',
    this.objective = '',
    this.language = '',
    this.type = '',
    this.exemplarKind = '',
    this.supports = '',
    this.supportItem = '',
    this.languageLevel = '',
  });

  LibraryQuery copyWith({
    String? q,
    String? grade,
    String? subject,
    String? topic,
    String? framework,
    String? standard,
    String? objective,
    String? language,
    String? type,
    String? exemplarKind,
  }) => LibraryQuery(
    q: q ?? this.q,
    grade: grade ?? this.grade,
    subject: subject ?? this.subject,
    topic: topic ?? this.topic,
    framework: framework ?? this.framework,
    standard: standard ?? this.standard,
    objective: objective ?? this.objective,
    language: language ?? this.language,
    type: type ?? this.type,
    exemplarKind: exemplarKind ?? this.exemplarKind,
    supports: supports,
    supportItem: supportItem,
    languageLevel: languageLevel,
  );

  Map<String, String> toParameters() => {
    if (q.isNotEmpty) 'q': q,
    if (grade.isNotEmpty) 'grade': grade,
    if (subject.isNotEmpty) 'subject': subject,
    if (topic.isNotEmpty) 'topic': topic,
    if (framework.isNotEmpty) 'framework': framework,
    if (standard.isNotEmpty) 'standard': standard,
    if (objective.isNotEmpty) 'objective': objective,
    if (language.isNotEmpty) 'language': language,
    if (type.isNotEmpty) 'type': type,
    if (exemplarKind.isNotEmpty) 'exemplarKind': exemplarKind,
    if (supports.isNotEmpty) 'supports': supports,
    if (supportItem.isNotEmpty) 'supportItem': supportItem,
    if (languageLevel.isNotEmpty) 'languageLevel': languageLevel,
  };

  bool get isEmpty => toParameters().isEmpty;
}

class LibraryPage {
  final List<LibraryResource> items;
  final int page;
  final int totalPages;
  final int total;
  const LibraryPage({
    required this.items,
    this.page = 1,
    this.totalPages = 1,
    this.total = 0,
  });
}

/// Topics, standards and languages that have content for a grade and subject.
class LibraryFacets {
  final List<String> topics;
  final List<String> standards;
  final List<String> languages;
  const LibraryFacets({
    this.topics = const [],
    this.standards = const [],
    this.languages = const [],
  });
}

/// One choice of standard, topic and learning objective. [verified] ones come
/// from the list the admin imported; the rest from published resources.
class LibraryStandard {
  final String framework;
  final String subject;
  final String code;
  final String topic;
  final String objective;
  final bool verified;
  const LibraryStandard({
    this.framework = '',
    this.subject = '',
    this.code = '',
    this.topic = '',
    this.objective = '',
    this.verified = false,
  });

  factory LibraryStandard.fromJson(Map json) => LibraryStandard(
    framework: '${json['framework'] ?? ''}',
    subject: '${json['subject'] ?? ''}',
    code: '${json['code'] ?? ''}',
    topic: '${json['topic'] ?? ''}',
    objective: '${json['objective'] ?? ''}',
    verified: json['verified'] == true,
  );
}

class LibraryGroup {
  final String reason;
  final List<LibraryResource> resources;
  const LibraryGroup(this.reason, this.resources);
}

class LibraryApi {
  final ApiClient _api;
  const LibraryApi(this._api);

  static dynamic _data(Response response) =>
      response.data is Map ? response.data['data'] : null;
  static List<LibraryResource> _resources(dynamic raw) => raw is List
      ? raw.whereType<Map>().map(LibraryResource.fromJson).toList()
      : const [];

  Future<LibraryPage> _page(String path, Map<String, dynamic> query) async {
    final response = await _api.get(path, queryParameters: query);
    final meta = response.data is Map && response.data['meta'] is Map
        ? response.data['meta'] as Map
        : const {};
    int number(String key, int fallback) =>
        (meta[key] as num?)?.toInt() ?? fallback;
    return LibraryPage(
      items: _resources(_data(response)),
      page: number('page', 1),
      totalPages: number('totalPages', 1),
      total: number('total', 0),
    );
  }

  Future<LibraryPage> search(LibraryQuery query, {int page = 1, int? limit}) =>
      _page('/library', {
        ...query.toParameters(),
        'page': page,
        'limit': ?limit,
      });

  /// The person's bookmarks ("My Library").
  Future<LibraryPage> saved() => _page('/library/saved', {'limit': 100});
  Future<int> savedSupports() async => (await _page('/library/saved', {
    'supports': supportSections.keys.join(','),
    'limit': 1,
  })).total;
  Future<void> setSaved(String id, bool saved) =>
      saved ? _api.put('/library/$id/save') : _api.delete('/library/$id/save');

  Future<List<LibraryStandard>> standards({
    String framework = '',
    String grade = '',
    String subject = '',
    String q = '',
  }) async {
    final data = _data(
      await _api.get(
        '/library/standards',
        queryParameters: {
          if (framework.isNotEmpty) 'framework': framework,
          if (grade.isNotEmpty) 'grade': grade,
          if (subject.isNotEmpty) 'subject': subject,
          if (q.isNotEmpty) 'q': q,
        },
      ),
    );
    return data is List
        ? data.whereType<Map>().map(LibraryStandard.fromJson).toList()
        : const [];
  }

  /// How many resources each tab holds for [query]. The support tab counts
  /// under 'support' and its sections under their own keys.
  Future<Map<String, int>> exemplarCounts(LibraryQuery query) async {
    final data = _data(
      await _api.get('/library/facets', queryParameters: query.toParameters()),
    );
    if (data is! Map) return const {};
    return {
      for (final counts in [data['exemplarKinds'], data['supports']])
        if (counts is Map)
          for (final entry in counts.entries)
            '${entry.key}': (entry.value as num?)?.toInt() ?? 0,
      'support': (data['supportTotal'] as num?)?.toInt() ?? 0,
    };
  }

  /// Resources the signed-in teacher submitted, in any state.
  Future<LibraryPage> mine() => _page('/library/manage', {'limit': 100});

  Future<LibraryFacets> facets({String grade = '', String subject = ''}) async {
    final data = _data(
      await _api.get(
        '/library/facets',
        queryParameters: {
          if (grade.isNotEmpty) 'grade': grade,
          if (subject.isNotEmpty) 'subject': subject,
        },
      ),
    );
    if (data is! Map) return const LibraryFacets();
    return LibraryFacets(
      topics: _strings(data['topics']),
      standards: _strings(data['standards']),
      languages: _strings(data['languages']),
    );
  }

  Future<List<LibraryGroup>> recommended({String studentId = ''}) async {
    final data = _data(
      await _api.get(
        '/library/recommended',
        queryParameters: {if (studentId.isNotEmpty) 'studentId': studentId},
      ),
    );
    return [
      if (data is List)
        for (final group in data.whereType<Map>())
          LibraryGroup('${group['reason']}', _resources(group['resources'])),
    ];
  }

  Future<LibraryResource> open(String id) async =>
      LibraryResource.fromJson(_data(await _api.get('/library/$id')) as Map);

  Future<List<LibraryResource>> suggest({
    required String text,
    String subject = '',
    String grade = '',
    List<String> standards = const [],
  }) async => _resources(
    _data(
      await _api.post(
        '/library/suggest',
        data: {
          'text': text,
          'subject': subject,
          'grade': grade,
          'standards': standards,
        },
      ),
    ),
  );

  /// Saves a new resource, or changes [id]. Returns what happened to it, such
  /// as "Sent to the admin for approval".
  Future<String> submit(
    Map<String, String> fields, {
    String id = '',
    required List<String> grades,
    List<ResourceLink> links = const [],
    List<PlatformFile> files = const [],
  }) async {
    final form = FormData.fromMap({
      ...fields,
      'grades': jsonEncode(grades),
      'links': jsonEncode(links.map((link) => link.toJson()).toList()),
      'rightsConfirmed': 'true',
    });
    for (final file in files) {
      form.files.add(
        MapEntry(
          'files',
          await AttachmentService.multipart(
            file,
            extensions: kLibraryFileExtensions,
          ),
        ),
      );
    }
    final response = id.isEmpty
        ? await _api.post(
            '/library',
            data: form,
            options: AttachmentService.uploadOptions,
          )
        : await _api.patch('/library/$id', data: form);
    final message = response.data is Map ? response.data['message'] : null;
    return message is String ? message : 'Resource saved';
  }

  Future<void> delete(String id) => _api.delete('/library/$id');
}

/// The library also takes PowerPoint presentations.
const kLibraryFileExtensions = [...kResourceFileExtensions, 'ppt', 'pptx'];

final libraryApiProvider = Provider<LibraryApi>(
  (ref) => LibraryApi(ref.watch(apiClientProvider)),
);

final libraryFacetsProvider = FutureProvider.autoDispose
    .family<LibraryFacets, ({String grade, String subject})>(
      (ref, key) => ref
          .watch(libraryApiProvider)
          .facets(grade: key.grade, subject: key.subject),
    );

/// Matched on the server from released grades and classes, without AI.
final libraryRecommendedProvider = FutureProvider.autoDispose
    .family<List<LibraryGroup>, String>(
      (ref, studentId) =>
          ref.watch(libraryApiProvider).recommended(studentId: studentId),
    );

final libraryResourceProvider = FutureProvider.autoDispose
    .family<LibraryResource, String>(
      (ref, id) => ref.watch(libraryApiProvider).open(id),
    );

final savedSupportsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(libraryApiProvider).savedSupports(),
);

final librarySavedProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(libraryApiProvider).saved(),
);

/// Everything the signed-in teacher uploaded, in any state.
final myLibraryResourcesProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(libraryApiProvider).mine(),
);

final libraryStandardsProvider = FutureProvider.autoDispose
    .family<
      List<LibraryStandard>,
      ({String framework, String grade, String subject})
    >(
      (ref, key) => ref
          .watch(libraryApiProvider)
          .standards(
            framework: key.framework,
            grade: key.grade,
            subject: key.subject,
          ),
    );

/// Exemplars a new worksheet, rubric or lesson plan can be linked to.
final exemplarChoicesProvider = FutureProvider.autoDispose
    .family<List<LibraryResource>, ({String framework, String subject})>(
      (ref, key) async =>
          (await ref
                  .watch(libraryApiProvider)
                  .search(
                    LibraryQuery(
                      type: 'exemplar',
                      framework: key.framework,
                      subject: key.subject,
                    ),
                    limit: 100,
                  ))
              .items,
    );
