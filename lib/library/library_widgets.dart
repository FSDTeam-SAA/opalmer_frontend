import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';

import 'library_api.dart';
import 'library_detail_screen.dart';

IconData libraryTypeIcon(String type) => switch (type) {
  'video' || 'tutorial' => Icons.play_circle_outline,
  'worksheet' => Icons.description_outlined,
  'passage' => Icons.menu_book_outlined,
  'activity' => Icons.touch_app_outlined,
  'game' => Icons.extension_outlined,
  'practice' => Icons.edit_note_outlined,
  'assessment' => Icons.quiz_outlined,
  'guide' => Icons.family_restroom_outlined,
  'exemplar' => Icons.star_outline,
  'lesson_plan' => Icons.event_note_outlined,
  'rubric' => Icons.checklist_outlined,
  'anchor_chart' => Icons.dashboard_outlined,
  'presentation' => Icons.slideshow_outlined,
  'strategy' => Icons.psychology_outlined,
  _ => Icons.link,
};

IconData exemplarKindIcon(String kind) => switch (kind) {
  'teacher' => Icons.star_outline,
  'step_by_step' => Icons.format_list_numbered,
  'annotated' => Icons.rate_review_outlined,
  'video' => Icons.play_circle_outline,
  'student' => Icons.school_outlined,
  _ => Icons.troubleshoot_outlined,
};

IconData supportSectionIcon(String section) => switch (section) {
  'eb' => Icons.translate,
  'sped' => Icons.accessibility_new,
  'differentiation' => Icons.call_split,
  _ => Icons.trending_up,
};

/// One resource in a list. Tapping opens it unless [onTap] is given.
class LibraryResourceTile extends StatelessWidget {
  final LibraryResource resource;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? footer;
  const LibraryResourceTile(
    this.resource, {
    super.key,
    this.onTap,
    this.trailing,
    this.footer,
  });

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    elevation: 0,
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: Colors.grey.shade200),
    ),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      key: ValueKey('resource-${resource.id}'),
      leading: Icon(
        resource.isExemplar
            ? exemplarKindIcon(resource.exemplarKind)
            : libraryTypeIcon(resource.type),
        color: AppColors.primaryMid,
        size: 28,
      ),
      title: Text(
        resource.title,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            [
              resource.typeLabel,
              if (resource.standardLabel.isNotEmpty) resource.standardLabel,
              resource.summary,
              if (resource.supports.isNotEmpty) resource.supportLabel,
              if (resource.featured) 'Featured',
            ].join(' · '),
            style: const TextStyle(fontSize: 12.5),
          ),
          ?footer,
        ],
      ),
      trailing: trailing ?? const Icon(Icons.chevron_right_rounded),
      onTap:
          onTap ??
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => LibraryDetailScreen(id: resource.id),
            ),
          ),
    ),
  );
}

/// Adds a resource to My Library, or takes it out again.
class LibrarySaveButton extends ConsumerStatefulWidget {
  final LibraryResource resource;
  const LibrarySaveButton(this.resource, {super.key});

  @override
  ConsumerState<LibrarySaveButton> createState() => _LibrarySaveButtonState();
}

class _LibrarySaveButtonState extends ConsumerState<LibrarySaveButton> {
  late bool _saved = widget.resource.saved;
  bool _busy = false;

  Future<void> _toggle() async {
    final messenger = ScaffoldMessenger.of(context);
    final next = !_saved;
    setState(() => _busy = true);
    try {
      await ref.read(libraryApiProvider).setSaved(widget.resource.id, next);
      if (!mounted) return;
      setState(() => _saved = next);
      ref.invalidate(librarySavedProvider);
      ref.invalidate(savedSupportsProvider);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            next ? 'Saved to My Library.' : 'Removed from My Library.',
          ),
        ),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            ApiClient.errorMessage(error, fallback: 'Could not save it.'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    key: const ValueKey('library-save'),
    onPressed: _busy ? null : _toggle,
    icon: Icon(_saved ? Icons.bookmark : Icons.bookmark_outline, size: 18),
    label: Text(_saved ? 'Saved' : 'Save'),
  );
}

/// The learning objective every exemplar and material below it works toward.
class LearningObjectiveBox extends StatelessWidget {
  final String text;
  final Widget? action;
  const LearningObjectiveBox(this.text, {super.key, this.action});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.primaryVeryLight,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Learning Objective',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          text.isEmpty
              ? 'What students should know and be able to demonstrate.'
              : text,
          style: TextStyle(
            fontSize: 14,
            height: 1.4,
            color: text.isEmpty
                ? AppColors.textSecondary
                : AppColors.textPrimary,
          ),
        ),
        ?action,
      ],
    ),
  );
}

/// A full-width dashboard entry that opens [page].
class DashboardLinkCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final Widget Function() page;
  const DashboardLinkCard({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    required this.page,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.primaryVeryLight,
    borderRadius: BorderRadius.circular(16),
    child: ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: Icon(icon, color: AppColors.primaryMid),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(detail, style: const TextStyle(fontSize: 12.5)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () =>
          Navigator.push(context, MaterialPageRoute(builder: (_) => page())),
    ),
  );
}
