import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/constants/api_constants.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/parent_role/providers/selected_child_provider.dart';
import 'package:opalmer_education/parent_role/widgets/parent_page_header.dart';
import 'package:url_launcher/url_launcher.dart';
import 'feed_providers.dart';

/// Kind of a teacher resource, as shown to students and parents.
enum ResourceKind {
  pdf('PDF', Icons.picture_as_pdf_outlined, Color(0xFFD32F2F)),
  video('Video', Icons.play_circle_outline, Color(0xFF1E88E5)),
  link('Link', Icons.link_rounded, Color(0xFF2E9B5B)),
  image('Image', Icons.image_outlined, Color(0xFFE8A317)),
  file('File', Icons.insert_drive_file_outlined, Color(0xFF666666));

  final String label;
  final IconData icon;
  final Color color;
  const ResourceKind(this.label, this.icon, this.color);

  /// From the API `type` (pdf|video|image|link|file); a generic `file` is
  /// refined from its file name or URL extension.
  static ResourceKind of(Map<String, dynamic> item) {
    switch (item['type']?.toString().toLowerCase()) {
      case 'pdf':
        return pdf;
      case 'video':
        return video;
      case 'image':
        return image;
      case 'link':
        return link;
    }
    final name = (item['filename']?.toString() ?? item['url']?.toString() ?? '')
        .toLowerCase()
        .split('?')
        .first;
    final ext = name.contains('.') ? name.split('.').last : '';
    if (ext == 'pdf') return pdf;
    if (['mp4', 'mov', 'm4v', 'webm', 'avi', 'mkv'].contains(ext)) return video;
    if (['png', 'jpg', 'jpeg', 'gif', 'webp', 'heic'].contains(ext)) {
      return image;
    }
    return file;
  }
}

/// Opens a resource URL (relative upload paths are resolved against the API).
Future<void> openResourceUrl(BuildContext context, String? rawUrl) async {
  final resolved = ApiConstants.buildImageUrl(rawUrl?.trim());
  final uri = Uri.tryParse(resolved);
  final ok =
      uri != null &&
      (uri.isScheme('https') || uri.isScheme('http')) &&
      await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('This resource could not be opened.')),
    );
  }
}

/// Homework help resources across the selected child's assignments
/// (GET /feed/homework-help). With [allResources] it lists every teacher
/// resource for the child's classes instead (GET /feed/resources).
class HomeworkHelpScreen extends ConsumerWidget {
  final bool allResources;
  const HomeworkHelpScreen({super.key, this.allResources = false});

  /// Parent "Resources" list (opened from resource notifications).
  const HomeworkHelpScreen.resources({super.key}) : allResources = true;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final childId = ref.watch(selectedChildIdValueProvider);
    final childrenLoading = ref.watch(linkedChildrenProvider).isLoading;

    Widget body;
    if (childId.isEmpty) {
      body = childrenLoading
          ? const Center(child: CircularProgressIndicator())
          : const _Info(
              icon: Icons.family_restroom_outlined,
              text: 'Link a student to see homework help.',
            );
    } else {
      final provider = allResources
          ? studentResourcesProvider(childId)
          : studentHomeworkHelpProvider(childId);
      body = ref
          .watch(provider)
          .when(
            skipLoadingOnRefresh: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => _Info(
              icon: Icons.error_outline,
              text: ApiClient.errorMessage(
                e,
                fallback: allResources
                    ? 'Could not load resources.'
                    : 'Could not load homework help.',
              ),
              onRetry: () => ref.invalidate(provider),
            ),
            data: (items) => RefreshIndicator(
              onRefresh: () => ref.refresh(provider.future),
              child: items.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const SizedBox(height: 80),
                        _Info(
                          icon: Icons.support_outlined,
                          text: allResources
                              ? 'No resources yet.'
                              : 'No homework help yet. Teachers can attach '
                                    'videos, PDFs and links to assignments.',
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      itemCount: items.length,
                      itemBuilder: (_, i) => _ResourceTile(item: items[i]),
                    ),
            ),
          );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: SafeArea(
        child: ResponsiveBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ParentPageHeader(
                title: allResources ? 'Resources' : 'Homework Help',
              ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResourceTile extends StatelessWidget {
  final Map<String, dynamic> item;
  const _ResourceTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final kind = ResourceKind.of(item);
    final homework = item['homework'] is Map
        ? (item['homework']['title']?.toString() ?? '')
        : '';
    final className = item['classId'] is Map
        ? (item['classId']['name'] ?? item['classId']['className'] ?? '')
              .toString()
        : '';
    final title = (item['title']?.toString().trim().isNotEmpty ?? false)
        ? item['title'].toString()
        : (item['filename']?.toString() ?? 'Resource');
    final subtitle = [
      if (homework.isNotEmpty) homework,
      if (className.isNotEmpty) className,
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.primaryMid.withValues(alpha: .08)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: kind.color.withValues(alpha: .12),
          child: Icon(kind.icon, color: kind.color),
        ),
        title: Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: subtitle.isEmpty ? null : Text(subtitle),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: kind.color.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            kind.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: kind.color,
            ),
          ),
        ),
        onTap: () => openResourceUrl(context, item['url']?.toString()),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;
  const _Info({required this.icon, required this.text, this.onRetry});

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
