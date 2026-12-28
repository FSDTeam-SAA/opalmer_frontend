import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/constants/api_constants.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/widgets/resource_attachments.dart';
import 'package:opalmer_education/student_role/Feed/student_feed.dart';
import 'package:opalmer_education/student_role/widgets/student_page.dart';
import 'package:url_launcher/url_launcher.dart';

/// Teacher resources for the student's classes (`GET /feed/resources`).
class StudentResourcesScreen extends StatelessWidget {
  const StudentResourcesScreen({super.key});

  @override
  Widget build(BuildContext context) => _ResourceListScreen(
    title: 'Resources',
    provider: studentResourcesProvider,
    emptyIcon: Icons.folder_open_outlined,
    emptyMessage: 'Your teachers have not shared any resources yet.',
    errorMessage: 'Could not load resources. Please try again.',
  );
}

/// Help material attached to assignments (`GET /feed/homework-help`).
class StudentHomeworkHelpScreen extends StatelessWidget {
  const StudentHomeworkHelpScreen({super.key});

  @override
  Widget build(BuildContext context) => _ResourceListScreen(
    title: 'Homework Help',
    provider: studentHomeworkHelpProvider,
    emptyIcon: Icons.support_outlined,
    emptyMessage: 'No homework help has been shared for your assignments yet.',
    errorMessage: 'Could not load homework help. Please try again.',
  );
}

class _ResourceListScreen extends ConsumerWidget {
  final String title;
  final FutureProvider<List<FeedResource>> provider;
  final IconData emptyIcon;
  final String emptyMessage;
  final String errorMessage;

  const _ResourceListScreen({
    required this.title,
    required this.provider,
    required this.emptyIcon,
    required this.emptyMessage,
    required this.errorMessage,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(provider);
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: studentAppBar(title),
      body: ResponsiveBody(
        child: RefreshIndicator(
          color: AppColors.primaryMid,
          onRefresh: () async {
            ref.invalidate(provider);
            try {
              await ref.read(provider.future);
            } catch (_) {}
          },
          child: async.when(
            data: (items) => items.isEmpty
                ? StudentStateMessage(icon: emptyIcon, message: emptyMessage)
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, i) => StudentResourceTile(items[i]),
                  ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => StudentStateMessage.error(
              error,
              fallback: errorMessage,
              onRetry: () => ref.invalidate(provider),
            ),
          ),
        ),
      ),
    );
  }
}

class StudentResourceTile extends StatelessWidget {
  final FeedResource resource;
  const StudentResourceTile(this.resource, {super.key});

  /// Posts with text or several links/files open a details sheet.
  void _showDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * .85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  resource.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (resource.homeworkTitle != null ||
                    resource.className != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    [
                      if (resource.homeworkTitle != null)
                        resource.homeworkTitle!,
                      if (resource.className != null) resource.className!,
                    ].join(' · '),
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                ],
                const SizedBox(height: 8),
                ResourceContentView(
                  date: resource.date,
                  text: resource.description,
                  links: resource.links,
                  files: resource.files,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    if (resource.hasDetails ||
        (resource.url.isEmpty &&
            (resource.links.isNotEmpty || resource.files.isNotEmpty))) {
      _showDetails(context);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final url = ApiConstants.buildImageUrl(resource.url);
    final uri = Uri.tryParse(url);
    var opened = false;
    if (uri != null && url.isNotEmpty) {
      try {
        opened = await launchUrl(
          uri,
          mode:
              resource.kind == FeedResourceKind.video ||
                  resource.kind == FeedResourceKind.link
              ? LaunchMode.externalApplication
              : LaunchMode.inAppBrowserView,
        );
      } catch (_) {
        opened = false;
      }
    }
    if (!opened) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('This resource could not be opened. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = [
      if (resource.homeworkTitle != null) resource.homeworkTitle!,
      if (resource.className != null) resource.className!,
      if (resource.createdAt != null) studentDate(resource.createdAt),
    ].join(' · ');
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _open(context),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: resource.color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(resource.icon, color: resource.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      resource.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        meta,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: resource.color.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  resource.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: resource.color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
