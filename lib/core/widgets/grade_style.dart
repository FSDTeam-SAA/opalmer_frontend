import 'package:material_ui/material_ui.dart';

/// Grade colors from the client's gradebook picture:
/// 90–100 green, 80–89 blue, 70–79 yellow, below 70 red, missing grey.
class GradeStyle {
  static const Color excellent = Color(0xFF4AA678);
  static const Color good = Color(0xFF3F99B4);
  static const Color fair = Color(0xFFFEBD43);
  static const Color low = Color(0xFFE25C5C);
  static const Color missing = Color(0xFF9E9E9E);
  static const Color none = Color(0xFFE0E0E0);

  static String band(num? percentage) {
    if (percentage == null) return 'none';
    if (percentage >= 90) return 'excellent';
    if (percentage >= 80) return 'good';
    if (percentage >= 70) return 'fair';
    return 'low';
  }

  static Color colorForBand(String? band) {
    switch (band) {
      case 'excellent':
        return excellent;
      case 'good':
        return good;
      case 'fair':
        return fair;
      case 'low':
        return low;
      case 'missing':
        return missing;
      default:
        return none;
    }
  }

  static Color color(num? percentage) => colorForBand(band(percentage));

  /// Dark text on yellow and light grey, white elsewhere.
  static Color textOn(Color background) =>
      background == fair || background == none
      ? const Color(0xFF333333)
      : Colors.white;

  static num? readPercentage(dynamic value) {
    if (value is num) return value;
    return num.tryParse(value?.toString() ?? '');
  }
}

/// Colored score chip: "92%" in the grade color, "—" when not graded.
class GradePill extends StatelessWidget {
  final num? percentage;
  final String? band;
  final String? emptyLabel;
  final double fontSize;
  final EdgeInsets padding;

  const GradePill({
    super.key,
    required this.percentage,
    this.band,
    this.emptyLabel,
    this.fontSize = 13,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
  });

  @override
  Widget build(BuildContext context) {
    final resolvedBand = band ?? GradeStyle.band(percentage);
    final background = GradeStyle.colorForBand(resolvedBand);
    final label = percentage != null
        ? '${percentage!.round()}%'
        : (resolvedBand == 'missing' ? 'Missing' : (emptyLabel ?? '—'));
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: GradeStyle.textOn(background),
        ),
      ),
    );
  }
}

/// The legend under every grade grid.
class GradeLegend extends StatelessWidget {
  const GradeLegend({super.key});

  static const _items = [
    ('90–100', GradeStyle.excellent),
    ('80–89', GradeStyle.good),
    ('70–79', GradeStyle.fair),
    ('Below 70', GradeStyle.low),
    ('Missing', GradeStyle.missing),
  ];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        for (final (label, color) in _items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: Color(0xFF555555)),
              ),
            ],
          ),
      ],
    );
  }
}

/// Behavior state colors shared by parent and teacher screens.
class BehaviorStyle {
  static bool isPositive(String? state) =>
      (state ?? '').toLowerCase() == 'positive';
  static bool isNegative(String? state) =>
      ['negative', 'corrective'].contains((state ?? '').toLowerCase());

  static Color background(String? state) {
    if (isPositive(state)) return const Color(0xFFD4EAE0);
    if (isNegative(state)) return const Color(0xFFF8D7D7);
    return const Color(0xFFECECEC);
  }

  static Color foreground(String? state) {
    if (isPositive(state)) return const Color(0xFF2E7D57);
    if (isNegative(state)) return const Color(0xFFB23B3B);
    return const Color(0xFF555555);
  }
}

/// "#2 Fighting" badge for a coded behavior.
class BehaviorCodeBadge extends StatelessWidget {
  final int? code;
  final String? label;
  final String? state;

  const BehaviorCodeBadge({
    super.key,
    required this.code,
    this.label,
    this.state,
  });

  @override
  Widget build(BuildContext context) {
    final text = code == null
        ? (label ?? '')
        : (label == null || label!.isEmpty ? '#$code' : '#$code $label');
    if (text.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: BehaviorStyle.background(state),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: BehaviorStyle.foreground(state),
        ),
      ),
    );
  }
}
