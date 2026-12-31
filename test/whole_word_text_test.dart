import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:opalmer_education/core/widgets/whole_word_text.dart';

/// The lines a text is really drawn on.
List<String> drawnLines(WidgetTester tester, Finder finder) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: finder, matching: find.byType(RichText)),
  );
  final text = paragraph.text.toPlainText();
  final boxes = <double, List<int>>{};
  for (var i = 0; i < text.length; i++) {
    final box = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: i, extentOffset: i + 1),
    );
    if (box.isNotEmpty) boxes.putIfAbsent(box.first.top, () => []).add(i);
  }
  return [
    for (final line in boxes.values)
      text.substring(line.first, line.last + 1).trim(),
  ];
}

void main() {
  for (final width in [90.0, 166.0, 320.0, 800.0]) {
    for (final scale in [1.0, 1.6]) {
      testWidgets('"Assignments" and "Assessments" stay whole at '
          '$width px, text x$scale', (tester) async {
        for (final word in ['Assignments', 'Assessments']) {
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: Align(
                  child: SizedBox(
                    width: width,
                    child: WholeWordText(
                      word,
                      maxLines: 2,
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ),
              ),
            ),
          );
          final finder = find.byType(WholeWordText);
          expect(drawnLines(tester, finder), [word]);
          final paragraph = tester.renderObject<RenderParagraph>(
            find.byType(RichText),
          );
          expect(paragraph.didExceedMaxLines, isFalse);
        }
      });
    }
  }

  testWidgets('a page header keeps its title whole beside the icons', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 220,
            child: AppPageHeader(
              children: [
                SizedBox(width: 90),
                Expanded(
                  child: Text('Assessments', style: TextStyle(fontSize: 28)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(drawnLines(tester, find.byType(WholeWordText)), ['Assessments']);
  });
}
