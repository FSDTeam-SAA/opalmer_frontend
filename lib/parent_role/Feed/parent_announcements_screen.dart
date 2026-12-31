import 'package:opalmer_education/core/widgets/translated_announcement.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/announcement_attachments.dart';
import 'package:opalmer_education/parent_role/providers/selected_child_provider.dart';
import 'package:opalmer_education/parent_role/widgets/parent_page_header.dart';
import 'feed_providers.dart';
import 'package:opalmer_education/core/utils/date_format.dart';

/// Class announcements for the selected child (GET /feed/announcements).
/// [highlightId] (from a notification) is scrolled to and outlined.
class ParentAnnouncementsScreen extends ConsumerStatefulWidget {
  final String? highlightId;
  const ParentAnnouncementsScreen({super.key, this.highlightId});

  @override
  ConsumerState<ParentAnnouncementsScreen> createState() =>
      _ParentAnnouncementsScreenState();
}

class _ParentAnnouncementsScreenState
    extends ConsumerState<ParentAnnouncementsScreen> {
  final _highlightKey = GlobalKey();
  bool _scrolled = false;

  bool _isHighlighted(Map<String, dynamic> item) =>
      widget.highlightId != null &&
      item['_id']?.toString() == widget.highlightId;

  void _scrollToHighlight() {
    if (_scrolled || widget.highlightId == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _highlightKey.currentContext;
      if (ctx == null) return;
      _scrolled = true;
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        alignment: .1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final childId = ref.watch(selectedChildIdValueProvider);
    final childrenLoading = ref.watch(linkedChildrenProvider).isLoading;
    final async = childId.isEmpty
        ? null
        : ref.watch(studentAnnouncementsProvider(childId));

    Widget body;
    if (childId.isEmpty) {
      body = childrenLoading
          ? const Center(child: CircularProgressIndicator())
          : const _Message(
              icon: Icons.family_restroom_outlined,
              text: 'Link a student to see class announcements.',
            );
    } else {
      body = async!.when(
        skipLoadingOnRefresh: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _Message(
          icon: Icons.error_outline,
          text: ApiClient.errorMessage(
            e,
            fallback: 'Could not load announcements.',
          ),
          onRetry: () => ref.invalidate(studentAnnouncementsProvider(childId)),
        ),
        data: (items) {
          if (items.isEmpty) {
            return RefreshIndicator(
              onRefresh: () =>
                  ref.refresh(studentAnnouncementsProvider(childId).future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 80),
                  _Message(
                    icon: Icons.campaign_outlined,
                    text: 'No announcements yet.',
                  ),
                ],
              ),
            );
          }
          _scrollToHighlight();
          return RefreshIndicator(
            onRefresh: () =>
                ref.refresh(studentAnnouncementsProvider(childId).future),
            // Not lazy, so a highlighted item far down can be scrolled to.
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, item) in items.indexed)
                    TranslatedAnnouncement(
                      key: ValueKey('$childId-${item['_id']}'),
                      id: item['_id']?.toString() ?? '',
                      title: item['title']?.toString() ?? 'Announcement',
                      message: item['message']?.toString() ?? '',
                      studentId: childId,
                      batchIds: announcementBatchIds([
                        for (final row in items) row['_id']?.toString() ?? '',
                      ], i),
                      builder: (title, message, action) => _AnnouncementCard(
                        key: _isHighlighted(item) ? _highlightKey : null,
                        item: item,
                        title: title,
                        message: message,
                        action: action,
                        highlighted: _isHighlighted(item),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: SafeArea(
        child: ResponsiveBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ParentPageHeader(title: 'Announcements'),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final Map<String, dynamic> item;
  final String title;
  final String message;
  final Widget? action;
  final bool highlighted;
  const _AnnouncementCard({
    super.key,
    required this.item,
    required this.title,
    required this.message,
    this.action,
    required this.highlighted,
  });

  String _name(dynamic value, List<String> keys) {
    if (value is! Map) return '';
    for (final k in keys) {
      final v = value[k]?.toString().trim() ?? '';
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final className = _name(item['classId'], ['className', 'name', 'subject']);
    final teacher = _name(item['teacherId'], ['username', 'name']);
    final created = formatDateTime(item['createdAt'], fallback: '');
    final meta = [
      if (className.isNotEmpty) className,
      if (teacher.isNotEmpty) teacher,
      if (created.isNotEmpty) created,
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.primaryVeryLight : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlighted
              ? AppColors.primaryMid
              : AppColors.primaryMid.withValues(alpha: .08),
          width: highlighted ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.campaign_outlined,
                color: AppColors.primaryMid,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              message,
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          ?action,
          AnnouncementAttachmentsView(
            attachments: AnnouncementAttachment.listFrom(item['attachments']),
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              meta,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;
  const _Message({required this.icon, required this.text, this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: AppColors.primaryMid),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ],
      ),
    ),
  );
}
