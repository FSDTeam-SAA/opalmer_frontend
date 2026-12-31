import 'package:opalmer_education/core/widgets/translated_announcement.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/announcement_attachments.dart';
import 'package:opalmer_education/student_role/Feed/student_feed.dart';
import 'package:opalmer_education/student_role/widgets/student_page.dart';

class StudentAnnouncementsScreen extends ConsumerWidget {
  const StudentAnnouncementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(studentAnnouncementsProvider);
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: studentAppBar('Announcements'),
      body: ResponsiveBody(
        child: RefreshIndicator(
          color: AppColors.primaryMid,
          onRefresh: () async {
            ref.invalidate(studentAnnouncementsProvider);
            try {
              await ref.read(studentAnnouncementsProvider.future);
            } catch (_) {}
          },
          child: async.when(
            data: (items) => items.isEmpty
                ? const StudentStateMessage(
                    icon: Icons.campaign_outlined,
                    message: 'No announcements from your classes yet.',
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => TranslatedAnnouncement(
                      key: ValueKey(items[i].id),
                      id: items[i].id,
                      title: items[i].title,
                      message: items[i].message,
                      batchIds: announcementBatchIds([
                        for (final item in items) item.id,
                      ], i),
                      builder: (title, message, action) => _AnnouncementCard(
                        items[i],
                        title: title,
                        message: message,
                        action: action,
                      ),
                    ),
                  ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => StudentStateMessage.error(
              error,
              fallback: 'Could not load announcements. Please try again.',
              onRetry: () => ref.invalidate(studentAnnouncementsProvider),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final FeedAnnouncement item;
  final String title;
  final String message;
  final Widget? action;
  const _AnnouncementCard(
    this.item, {
    required this.title,
    required this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final meta = [
      if (item.className != null) item.className!,
      if (item.teacherName != null) item.teacherName!,
      if (item.createdAt != null) studentDate(item.createdAt),
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primaryMid.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.campaign_outlined,
              color: AppColors.primaryMid,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? 'Announcement' : title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    meta,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
                if (message.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    message,
                    style: const TextStyle(fontSize: 14, height: 1.4),
                  ),
                ],
                ?action,
                AnnouncementAttachmentsView(attachments: item.attachments),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
