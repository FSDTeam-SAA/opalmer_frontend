import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Text that never splits a word across lines. When the space is narrower
/// than the longest word ("Assessments" beside header icons, or with large
/// system text) the text is drawn slightly smaller instead of dropping its
/// last letter to the next line.
class WholeWordText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final int maxLines;
  final TextAlign? textAlign;
  const WholeWordText(
    this.text, {
    super.key,
    this.style,
    this.maxLines = 1,
    this.textAlign,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final resolved = DefaultTextStyle.of(context).style.merge(style);
      final scaler = MediaQuery.textScalerOf(context);
      var factor = 1.0;
      if (constraints.maxWidth.isFinite && constraints.maxWidth > 0) {
        // One line has to hold all the words; several lines only the longest.
        final pieces = maxLines == 1 ? [text] : text.split(RegExp(r'\s+'));
        var widest = 0.0;
        for (final piece in pieces) {
          final painter = TextPainter(
            text: TextSpan(text: piece, style: resolved),
            textDirection: Directionality.of(context),
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          widest = math.max(widest, painter.width);
          painter.dispose();
        }
        if (widest > constraints.maxWidth) {
          // A hair less than exact, so rounding cannot wrap the last letter.
          factor = math.max(.3, constraints.maxWidth / widest * .98);
        }
      }
      return Text(
        text,
        maxLines: maxLines,
        softWrap: maxLines > 1,
        overflow: TextOverflow.ellipsis,
        textAlign: textAlign,
        textScaler: TextScaler.linear(1),
        style: resolved.copyWith(
          fontSize: scaler.scale(resolved.fontSize ?? 14) * factor,
        ),
      );
    },
  );
}
