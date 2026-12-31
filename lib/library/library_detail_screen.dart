import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/chat/providers/translation_settings_provider.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/resource_attachments.dart';
import 'package:opalmer_education/student_role/widgets/student_page.dart';

import 'library_api.dart';
import 'library_widgets.dart';
import 'youtube_player.dart';

/// One library resource: videos, reading text, files, links, practice
/// questions with self-check, and a worked example.
class LibraryDetailScreen extends ConsumerWidget {
  final String id;
  const LibraryDetailScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(libraryResourceProvider(id));
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: studentAppBar('Resource'),
      body: ResponsiveBody(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => StudentStateMessage.error(
            error,
            fallback: 'Could not open this resource. Please try again.',
            onRetry: () => ref.invalidate(libraryResourceProvider(id)),
          ),
          // Not lazy: a video must keep playing while the page is scrolled.
          data: (resource) => SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: LibraryResourceContent(resource),
          ),
        ),
      ),
    );
  }
}

/// Everything inside one resource, without its own scrolling.
class LibraryResourceContent extends ConsumerWidget {
  final LibraryResource resource;
  const LibraryResourceContent(this.resource, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final videos = resource.links.where((link) => link.isYoutube);
    final others = resource.links.where((link) => !link.isYoutube).toList();
    final languages = ref.watch(chatLanguagesProvider).valueOrNull;
    final credit = [
      if (resource.provider.isNotEmpty) resource.provider,
      if (resource.license.isNotEmpty) resource.license,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          resource.title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          [
            resource.typeLabel,
            ?exemplarLevels[resource.exemplarLevel],
            if (resource.standardLabel.isNotEmpty) resource.standardLabel,
            resource.summary,
            if (resource.language != 'en')
              languages?.nameOf(resource.language) ?? resource.language,
          ].join(' · '),
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: LibrarySaveButton(
            resource,
            key: ValueKey('save-${resource.id}'),
          ),
        ),
        if (resource.objective.isNotEmpty) ...[
          const SizedBox(height: 10),
          LearningObjectiveBox(resource.objective),
        ],
        if (resource.supports.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(
            [
              resource.supportLabel,
              for (final section in supportItems.values)
                for (final item in section.entries)
                  if (resource.supportTypes.contains(item.key)) item.value,
              for (final level in resource.levels)
                languageLevels[level] ?? level,
            ].join(' · '),
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        if (resource.description.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            resource.description,
            style: const TextStyle(fontSize: 15, height: 1.45),
          ),
        ],
        for (final video in videos) ...[
          const SizedBox(height: 16),
          YoutubePlayer(key: ValueKey(video.url), link: video),
        ],
        if (resource.body.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: SelectableText(
              resource.body,
              style: const TextStyle(fontSize: 16, height: 1.6),
            ),
          ),
        ],
        ResourceContentView(links: others, files: resource.files),
        if (resource.questions.isNotEmpty) ...[
          const SizedBox(height: 20),
          PracticeQuestions(questions: resource.questions),
        ],
        if (resource.exemplar.isNotEmpty) ...[
          const SizedBox(height: 20),
          // An exemplar is what the person came for; elsewhere it would give
          // the answer away.
          if (resource.isExemplar)
            _ExemplarText(resource.exemplar)
          else
            _Reveal(
              show: 'Show exemplar',
              hide: 'Hide exemplar',
              label: 'What strong work looks like',
              text: resource.exemplar,
            ),
        ],
        if (resource.related.isNotEmpty) ...[
          const SizedBox(height: 24),
          const Text(
            'For the same learning objective',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          for (final item in resource.related) LibraryResourceTile(item),
        ],
        if (credit.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Source: $credit',
            style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
          ),
        ],
      ],
    );
  }
}

/// Self-check practice. Answers stay on this screen and are never graded.
class PracticeQuestions extends StatefulWidget {
  final List<LibraryQuestion> questions;
  const PracticeQuestions({super.key, required this.questions});

  @override
  State<PracticeQuestions> createState() => _PracticeQuestionsState();
}

class _PracticeQuestionsState extends State<PracticeQuestions> {
  final Map<int, int> _chosen = {};

  @override
  Widget build(BuildContext context) {
    final graded = widget.questions.where((q) => q.options.isNotEmpty).length;
    final correct = _chosen.entries
        .where((entry) => widget.questions[entry.key].answer == entry.value)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Practice questions',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const Text(
          'Check yourself. This does not count toward a grade.',
          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
        ),
        for (final (index, question) in widget.questions.indexed) ...[
          const SizedBox(height: 16),
          Text(
            '${index + 1}. ${question.question}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          for (final (option, text) in question.options.indexed)
            _option(index, option, text, question.answer),
          if (question.sampleAnswer.isNotEmpty &&
              (question.options.isEmpty || _chosen.containsKey(index)))
            _Reveal(
              show: question.options.isEmpty
                  ? 'Show a sample answer'
                  : 'Show why',
              hide: 'Hide answer',
              text: question.sampleAnswer,
            ),
        ],
        if (graded > 0 && _chosen.isNotEmpty) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$correct of $graded correct',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: () => setState(_chosen.clear),
                child: const Text('Start over'),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _option(int question, int option, String text, int? answer) {
    final chosen = _chosen[question];
    final answered = chosen != null;
    final right = answered && option == answer;
    final wrong = chosen == option && option != answer;
    final color = right
        ? const Color(0xFF166534)
        : wrong
        ? const Color(0xFFB91C1C)
        : AppColors.textPrimary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          foregroundColor: color,
          disabledForegroundColor: color,
          backgroundColor: Colors.white,
          side: BorderSide(
            color: right || wrong ? color : Colors.grey.shade300,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),
        onPressed: answered
            ? null
            : () => setState(() => _chosen[question] = option),
        child: Row(
          children: [
            Expanded(child: Text('${String.fromCharCode(65 + option)}. $text')),
            if (right) const Icon(Icons.check, semanticLabel: 'Correct'),
            if (wrong) const Icon(Icons.close, semanticLabel: 'Not correct'),
          ],
        ),
      ),
    );
  }
}

class _ExemplarText extends StatelessWidget {
  final String text;
  final String label;
  const _ExemplarText(this.text, {this.label = ''});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFF0FDF4),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) ...[
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
        ],
        SelectableText(text, style: const TextStyle(fontSize: 15, height: 1.5)),
      ],
    ),
  );
}

class _Reveal extends StatefulWidget {
  final String show;
  final String hide;
  final String label;
  final String text;
  const _Reveal({
    required this.show,
    required this.hide,
    required this.text,
    this.label = '',
  });

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextButton.icon(
        onPressed: () => setState(() => _open = !_open),
        icon: Icon(
          _open ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          size: 18,
        ),
        label: Text(_open ? widget.hide : widget.show),
      ),
      if (_open) _ExemplarText(widget.text, label: widget.label),
    ],
  );
}
