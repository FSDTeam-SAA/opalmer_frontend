import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/models/teacher_class_model.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/widgets/announcement_attachments.dart';
import 'package:opalmer_education/core/widgets/audio_attachment_player.dart';
import 'package:opalmer_education/student_role/Feed/student_feed.dart';
import 'package:opalmer_education/teacher_role/navigation/teacher_materials.dart';

const _mb = 1024 * 1024;

PlatformFile _file(String name, int size) =>
    PlatformFile(name: name, size: size, bytes: Uint8List(4));

class _FakePlayback implements AudioPlayback {
  final calls = <String>[];
  final position = StreamController<Duration>.broadcast();
  final duration = StreamController<Duration>.broadcast();
  final playing = StreamController<bool>.broadcast();
  final done = StreamController<void>.broadcast();

  @override
  Stream<Duration> get positionChanges => position.stream;
  @override
  Stream<Duration> get durationChanges => duration.stream;
  @override
  Stream<bool> get playingChanges => playing.stream;
  @override
  Stream<void> get completions => done.stream;
  @override
  Future<void> play(String source, {bool isFile = false}) async =>
      calls.add('play:$source:$isFile');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> resume() async => calls.add('resume');
  @override
  Future<void> seek(Duration position) async => calls.add('seek');
  @override
  Future<void> dispose() async => calls.add('dispose');
}

class _FakeRecorder implements VoiceRecorder {
  bool allowed;
  final String? stopPath;
  final calls = <String>[];
  _FakeRecorder({this.allowed = true, this.stopPath});

  @override
  Future<bool> hasPermission() async => allowed;
  @override
  Future<void> start(String path) async => calls.add('start:$path');
  @override
  Future<String?> stop() async {
    calls.add('stop');
    return stopPath;
  }

  @override
  Future<void> cancel() async => calls.add('cancel');
  @override
  Future<void> dispose() async => calls.add('dispose');
}

class _EditorHost extends StatefulWidget {
  final AnnouncementFilePicker pick;
  final VoiceNoteRecorderLauncher? record;
  const _EditorHost({required this.pick, this.record});
  @override
  State<_EditorHost> createState() => _EditorHostState();
}

class _EditorHostState extends State<_EditorHost> {
  final files = <PendingAnnouncementFile>[];
  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: AnnouncementAttachmentsEditor(
          files: files,
          pickFiles: widget.pick,
          recordVoiceNote: widget.record,
          onAdd: (added) => setState(() => files.addAll(added)),
          onRemove: (file) => setState(() => files.remove(file)),
        ),
      ),
    ),
  );
}

class _CaptureApi implements ApiClient {
  String? path;
  dynamic data;
  Options? options;

  @override
  Future<Response> post(String path, {dynamic data, Options? options}) async {
    this.path = path;
    this.data = data;
    this.options = options;
    return Response(
      requestOptions: RequestOptions(path: path),
      statusCode: 201,
      data: {
        'success': true,
        'data': {'_id': 'a1'},
      },
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('validation', () {
    test('kinds and per-kind size limits', () {
      expect(announcementFileKind('a.pdf'), 'pdf');
      expect(announcementFileKind('shot.PNG'), 'image');
      expect(announcementFileKind('deck.pptx'), 'document');
      expect(announcementFileKind('song.mp3'), 'audio');
      expect(announcementFileKind('voice.m4a'), 'audio');
      expect(validateAnnouncementFile(_file('a.pdf', 20 * _mb)), isNull);
      expect(
        validateAnnouncementFile(_file('a.pdf', 20 * _mb + 1)),
        contains('up to 20 MB'),
      );
      expect(validateAnnouncementFile(_file('s.mp3', 25 * _mb)), isNull);
      expect(
        validateAnnouncementFile(_file('s.mp3', 26 * _mb)),
        contains('Audio files can be up to 25 MB'),
      );
      expect(
        validateAnnouncementFile(_file('run.exe', 10)),
        contains('not supported'),
      );
      expect(validateAnnouncementFile(_file('e.pdf', 0)), contains('empty'));
    });

    test(
      'playback URL asks Cloudinary for MP3 when iOS cannot play the file',
      () {
        expect(
          playableAudioUrl(
            'https://res.cloudinary.com/x/video/upload/v1/a.ogg',
          ),
          'https://res.cloudinary.com/x/video/upload/v1/a.mp3',
        );
        const m4a = 'https://res.cloudinary.com/x/video/upload/v1/a.m4a';
        expect(playableAudioUrl(m4a), m4a);
        expect(
          announcementImageUrl(
            'https://res.cloudinary.com/x/image/upload/v1/p.heic',
            width: 300,
          ),
          'https://res.cloudinary.com/x/image/upload/c_limit,w_300/v1/p.jpg',
        );
      },
    );
  });

  testWidgets('editor adds chips, removes them and shows size errors', (
    tester,
  ) async {
    await tester.pumpWidget(
      _EditorHost(
        pick: (_) async => [
          _file('form.pdf', _mb),
          _file('huge.mp3', 30 * _mb),
          _file('photo.jpg', 2 * _mb),
        ],
      ),
    );
    expect(find.text('Attachments (optional) · 0/10'), findsOneWidget);
    await tester.tap(find.byKey(const Key('announcement-add-files')));
    await tester.pump();
    expect(find.text('Attachments (optional) · 2/10'), findsOneWidget);
    expect(find.textContaining('form.pdf'), findsOneWidget);
    expect(find.textContaining('photo.jpg'), findsOneWidget);
    expect(find.textContaining('huge.mp3'), findsOneWidget); // only the error
    expect(
      find.byKey(const Key('announcement-attachment-error')),
      findsOneWidget,
    );
    expect(
      find.textContaining('Audio files can be up to 25 MB'),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byKey(ValueKey('announcement-file-form.pdf-$_mb')),
        matching: find.byTooltip('Remove'),
      ),
    );
    await tester.pump();
    expect(find.textContaining('form.pdf'), findsNothing);
    expect(find.text('Attachments (optional) · 1/10'), findsOneWidget);
  });

  testWidgets('a recorded voice note becomes a chip with its length', (
    tester,
  ) async {
    await tester.pumpWidget(
      _EditorHost(
        pick: (_) async => const [],
        record: (_) async => PendingAnnouncementFile(
          _file('voice-note-1.m4a', 300000),
          durationSec: 42,
          voiceNote: true,
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('announcement-record-voice')));
    await tester.pump();
    expect(find.textContaining('Voice note · 0:42'), findsOneWidget);
  });

  testWidgets('audio player toggles play/pause through the playback fake', (
    tester,
  ) async {
    final fake = _FakePlayback();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AudioAttachmentPlayer(
            source: 'https://res.cloudinary.com/x/video/upload/v1/v.m4a',
            title: 'Voice note',
            durationSec: 65,
            createPlayback: () => fake,
          ),
        ),
      ),
    );
    expect(find.text('0:00 / 1:05'), findsOneWidget);
    expect(fake.calls, isEmpty, reason: 'no player until play is pressed');
    await tester.tap(find.byKey(const Key('audio-play-toggle')));
    await tester.pump();
    expect(fake.calls, [
      'play:https://res.cloudinary.com/x/video/upload/v1/v.m4a:false',
    ]);
    expect(find.byIcon(Icons.pause_circle_filled), findsOneWidget);
    fake.position.add(const Duration(seconds: 12));
    await tester.pump();
    expect(find.text('0:12 / 1:05'), findsOneWidget);
    await tester.tap(find.byKey(const Key('audio-play-toggle')));
    await tester.pump();
    expect(fake.calls.last, 'pause');
    expect(find.byIcon(Icons.play_circle_fill_rounded), findsOneWidget);
    await tester.tap(find.byKey(const Key('audio-play-toggle')));
    await tester.pump();
    expect(fake.calls.last, 'resume');
    fake.done.add(null);
    await tester.pump();
    expect(find.text('0:00 / 1:05'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(fake.calls.last, 'dispose');
  });

  testWidgets('viewer renders image, PDF, document and audio attachments', (
    tester,
  ) async {
    final fake = _FakePlayback();
    final items = AnnouncementAttachment.listFrom([
      {
        'url': 'https://res.cloudinary.com/x/image/upload/v1/map.png',
        'filename': 'map.png',
        'kind': 'image',
      },
      {
        'url': 'https://res.cloudinary.com/x/raw/upload/v1/form.pdf',
        'downloadUrl': 'https://signed/form.pdf',
        'filename': 'form.pdf',
        'kind': 'pdf',
        'size': 2 * _mb,
      },
      {
        'url': 'https://res.cloudinary.com/x/raw/upload/v1/plan.xlsx',
        'filename': 'plan.xlsx',
        'kind': 'document',
      },
      {
        'url': 'https://res.cloudinary.com/x/video/upload/v1/voice-note-1.m4a',
        'filename': 'voice-note-1.m4a',
        'kind': 'audio',
        'durationSec': 30,
      },
    ]);
    expect(items[1].openUrl, 'https://signed/form.pdf');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnnouncementAttachmentsView(
            attachments: items,
            createPlayback: () => fake,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(
        const ValueKey(
          'announcement-image-https://res.cloudinary.com/x/image/upload/v1/map.png',
        ),
      ),
      findsOneWidget,
    );
    expect(find.text('form.pdf'), findsOneWidget);
    expect(find.text('PDF · 2.0 MB'), findsOneWidget);
    expect(find.text('plan.xlsx'), findsOneWidget);
    expect(find.byIcon(Icons.table_chart_outlined), findsOneWidget);
    expect(find.byType(AudioAttachmentPlayer), findsOneWidget);
    expect(find.text('Voice note'), findsOneWidget);
    expect(find.text('0:00 / 0:30'), findsOneWidget);
    // Tapping the thumbnail opens a full view.
    await tester.tap(find.bySemanticsLabel('Image map.png'));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('student feed announcements parse attachments', () {
    final item = FeedAnnouncement.fromJson({
      '_id': 'a1',
      'title': 'Trip',
      'message': 'Form attached',
      'attachments': [
        {'url': 'https://x/form.pdf', 'filename': 'form.pdf', 'kind': 'pdf'},
        {'url': 'https://x/v.mp3', 'filename': 'v.mp3'},
      ],
    });
    expect(item.attachments.map((a) => a.kind), ['pdf', 'audio']);
  });

  testWidgets('announcement form sends files and fields as multipart', (
    tester,
  ) async {
    final api = _CaptureApi();
    final cls = TeacherClassModel(
      id: 'class-a',
      teacherId: 't',
      grade: 6,
      subject: 'Mathematics',
    );
    tester.view.physicalSize = const Size(500, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          teacherAnnouncementsProvider(
            'class-a',
          ).overrideWith((ref) async => []),
        ],
        child: MaterialApp(home: TeacherAnnouncementsScreen(classData: cls)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Trip');
    await tester.enterText(
      find.widgetWithText(TextField, 'Message'),
      'Form and voice note attached',
    );
    tester
        .widget<AnnouncementAttachmentsEditor>(
          find.byType(AnnouncementAttachmentsEditor),
        )
        .onAdd([
          PendingAnnouncementFile(_file('form.pdf', 1000)),
          PendingAnnouncementFile(
            _file('voice-note-1.m4a', 2000),
            durationSec: 42,
            voiceNote: true,
          ),
        ]);
    await tester.pump();
    expect(find.textContaining('form.pdf'), findsOneWidget);
    await tester.ensureVisible(find.text('Send announcement'));
    await tester.tap(find.text('Send announcement'));
    await tester.pumpAndSettle();

    expect(api.path, '/teacher-tools/announcements');
    expect(api.data, isA<FormData>());
    final form = api.data as FormData;
    final fields = Map.fromEntries(form.fields);
    expect(fields['classId'], 'class-a');
    expect(fields['title'], 'Trip');
    expect(fields['message'], 'Form and voice note attached');
    expect(fields['notifyStudent'], 'true');
    expect(fields['notifyParent'], 'true');
    expect(fields['attachmentMeta'], contains('"durationSec":42'));
    expect(form.files.map((f) => f.key), ['files', 'files']);
    expect(form.files.map((f) => f.value.filename), [
      'form.pdf',
      'voice-note-1.m4a',
    ]);
    expect(api.options?.sendTimeout, const Duration(minutes: 3));
    // Sent: the form is cleared, chips included.
    expect(find.textContaining('form.pdf'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('voice note recorder', () {
    Future<void> openSheet(
      WidgetTester tester,
      _FakeRecorder recorder,
      String path,
      List<PendingAnnouncementFile?> result,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result.add(
                    await showModalBottomSheet<PendingAnnouncementFile>(
                      context: context,
                      builder: (_) => VoiceNoteRecorderSheet(
                        createRecorder: () => recorder,
                        recordingPath: () async => path,
                        createPlayback: _FakePlayback.new,
                        maxLength: const Duration(seconds: 3),
                      ),
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('denied microphone shows a friendly message', (tester) async {
      final recorder = _FakeRecorder(allowed: false);
      await openSheet(tester, recorder, '/tmp/x.m4a', []);
      await tester.tap(find.byKey(const Key('voice-start')));
      await tester.pump();
      expect(find.byKey(const Key('voice-permission-denied')), findsOneWidget);
      expect(
        find.textContaining('Microphone access is turned off'),
        findsOneWidget,
      );
      expect(recorder.calls, isEmpty);
    });

    testWidgets('records, auto-stops at the limit and attaches an .m4a', (
      tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('voice');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}/note.m4a';
      File(path).writeAsBytesSync(List.filled(1200, 1));
      final recorder = _FakeRecorder(stopPath: path);
      final result = <PendingAnnouncementFile?>[];
      await openSheet(tester, recorder, path, result);
      await tester.tap(find.byKey(const Key('voice-start')));
      await tester.pump();
      expect(recorder.calls, ['start:$path']);
      expect(find.text('0:00'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('0:01'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2)); // limit reached
      await tester.pump();
      expect(recorder.calls, contains('stop'));
      expect(find.text('Voice note preview'), findsOneWidget);
      await tester.tap(find.byKey(const Key('voice-attach')));
      await tester.pumpAndSettle();
      final note = result.single!;
      expect(note.voiceNote, isTrue);
      expect(note.file.name, endsWith('.m4a'));
      expect(note.file.size, 1200);
      expect(note.durationSec, 3);
      expect(validateAnnouncementFile(note.file), isNull);
    });
  });
}
