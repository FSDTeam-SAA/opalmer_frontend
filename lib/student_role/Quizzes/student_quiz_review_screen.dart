import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/models/student_models.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/student_role/widgets/student_page.dart';

/// "Score 8/10" plus " · Auto-Graded ✓" when the server graded it on submit.
String studentScoreLabel(QuizSubmissionResult result) {
  final score = 'Score ${result.correctCount}/${result.totalQuestions}';
  return result.autoGraded ? '$score · Auto-Graded ✓' : score;
}

/// Question-by-question review of a released result: each question, the
/// student's answer and whether it was correct.
class StudentQuizReviewScreen extends StatelessWidget {
  final QuizSubmissionResult result;
  final String? title;
  const StudentQuizReviewScreen({super.key, required this.result, this.title});

  @override
  Widget build(BuildContext context) {
    final answers = result.answers;
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: studentAppBar(title ?? result.quizTitle ?? 'Answer review'),
      body: ResponsiveBody(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF871DAD), Color(0xFF9D39C3)],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.emoji_events_outlined, color: Colors.white),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      studentScoreLabel(result),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Text(
                    '${result.percentage.round()}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (answers.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Text(
                  'Answer details are not available for this assessment.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ),
            for (var i = 0; i < answers.length; i++)
              _AnswerCard(number: i + 1, answer: answers[i]),
          ],
        ),
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  final int number;
  final QuizAnswerSummary answer;
  const _AnswerCard({required this.number, required this.answer});

  @override
  Widget build(BuildContext context) {
    final color = answer.isCorrect ? const Color(0xFF4AA678) : Colors.red;
    final selected = answer.selectedAnswer.trim().isEmpty
        ? 'No answer'
        : answer.selectedAnswer;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  'Q$number. ${answer.question}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  answer.isCorrect ? 'Correct' : 'Incorrect',
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                answer.isCorrect ? Icons.check : Icons.close,
                color: color,
                size: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your answer: $selected',
                  style: TextStyle(
                    fontSize: 13,
                    color: color,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          if (!answer.isCorrect &&
              (answer.correctAnswer?.trim().isNotEmpty ?? false)) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.check, color: Color(0xFF4AA678), size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Correct answer: ${answer.correctAnswer}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF4AA678),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
