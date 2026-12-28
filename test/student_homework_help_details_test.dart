import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/student_role/Feed/student_feed.dart';
import 'package:opalmer_education/student_role/Feed/student_resources_screen.dart';

void main() {
  testWidgets(
    'student homework help post shows text, videos, links and files',
    (tester) async {
      final resource = FeedResource.fromJson({
        '_id': 'r1',
        'title': 'Fractions help',
        'description': 'Watch the video, then try the worksheet.',
        'date': '2026-12-20T10:00:00.000Z',
        'links': [
          {'url': 'https://www.youtube.com/watch?v=abc', 'kind': 'youtube'},
          {'url': 'https://example.com/practice', 'title': 'Practice site'},
        ],
        'files': [
          {
            'url': 'https://cdn.example.com/worksheet.pdf',
            'filename': 'worksheet.pdf',
          },
        ],
      });
      expect(resource.hasDetails, isTrue);

      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: StudentResourceTile(resource))),
      );
      await tester.tap(find.text('Fractions help'));
      await tester.pumpAndSettle();

      expect(
        find.text('Watch the video, then try the worksheet.'),
        findsOneWidget,
      );
      expect(find.text('Videos'), findsOneWidget);
      expect(find.text('Links and resources'), findsOneWidget);
      expect(find.text('Files'), findsOneWidget);
      expect(find.text('12/20/2026'), findsOneWidget);
    },
  );

  test('old single-file posts keep opening directly', () {
    final resource = FeedResource.fromJson({
      '_id': 'r2',
      'title': 'Old sheet',
      'url': 'https://cdn.example.com/a.pdf',
      'filename': 'a.pdf',
    });
    expect(resource.hasDetails, isFalse);
  });
}
