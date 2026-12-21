import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_colors.dart';

/// Values the backend accepts for a quiz's `resultsMode`.
class ResultsMode {
  static const teacherReview = 'teacher_review';
  static const immediate = 'immediate';

  /// Normalises a stored value; anything unknown means teacher review.
  static String parse(Object? value) =>
      value?.toString() == immediate ? immediate : teacherReview;
}

/// "Results" setting on quiz create/edit: does the teacher review the score
/// before students see it, or is it shown right after submitting?
class ResultsModeSelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const ResultsModeSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _option(
        ResultsMode.teacherReview,
        Icons.rate_review_outlined,
        'Teacher reviews before students see the score',
        'Results wait in "Needs review" until you publish them.',
      ),
      const SizedBox(height: 8),
      _option(
        ResultsMode.immediate,
        Icons.bolt_outlined,
        'Show score to student immediately (auto-graded)',
        'Students and parents see the score as soon as it is submitted.',
      ),
    ],
  );

  Widget _option(String mode, IconData icon, String title, String subtitle) {
    final selected = value == mode;
    return Material(
      color: selected ? AppColors.primaryVeryLight : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? AppColors.primaryMid : const Color(0xFFE7E2EC),
        ),
      ),
      child: ListTile(
        key: ValueKey('results-mode-$mode'),
        selected: selected,
        onTap: () => onChanged(mode),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_off,
          color: selected ? AppColors.primaryMid : Colors.grey,
        ),
        title: Text(
          title,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: Icon(icon, color: AppColors.primaryMid),
      ),
    );
  }
}
