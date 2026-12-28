import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/constants/api_constants.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/services/resource_content_service.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/utils/date_format.dart';
import 'package:opalmer_education/core/widgets/resource_attachments.dart';
import 'package:opalmer_education/parent_role/LearningTipsScreen/learning_tips_screen.dart'
    show canAddParentResources;
import 'package:opalmer_education/parent_role/LearningTipsScreen/resource_post_form.dart';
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

/// Staff view of Homework Help (GET /feed/homework-help/manage); '' = all classes.
final homeworkHelpPostsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>(
      (ref, classId) => ref
          .watch(resourceContentServiceProvider)
          .fetchHomeworkHelpPosts(classId: classId),
    );

/// Homework help resources across the selected child's assignments
/// (GET /feed/homework-help). With [allResources] it lists every teacher
/// resource for the child's classes instead (GET /feed/resources).
///
/// Teachers (and school staff) opening this page see their classes' posts and
/// a (+) button to add Homework Help; parents and students only read.
class HomeworkHelpScreen extends ConsumerWidget {
  final bool allResources;

  /// Teacher entry: start with this class (and preselect it in the form).
  final String? classId;
  const HomeworkHelpScreen({
    super.key,
    this.allResources = false,
    this.classId,
  });

  /// Parent "Resources" list (opened from resource notifications).
  const HomeworkHelpScreen.resources({super.key})
    : allResources = true,
      classId = null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff =
        !allResources && canAddParentResources(ref.watch(authStateProvider));
    if (staff) return _StaffHomeworkHelp(classId: classId ?? '');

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
                              : 'No homework help yet. Teachers share '
                                    'instructions, videos, PDFs and links here.',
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

/// The teacher/staff side of the parent Homework Help page.
class _StaffHomeworkHelp extends ConsumerWidget {
  final String classId;
  const _StaffHomeworkHelp({required this.classId});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final service = ref.read(resourceContentServiceProvider);
    List<ResourceClassOption> options = const [];
    try {
      final classes = await ref.read(teacherClassesProvider.future);
      options = [
        for (final cls in classes)
          ResourceClassOption(
            cls.id,
            'Grade ${cls.grade} · ${cls.subject}'
            '${cls.section?.trim().isNotEmpty == true ? ' · ${cls.section}' : ''}',
          ),
      ];
    } catch (_) {
      // The form explains when no classes are available.
    }
    if (!context.mounted) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ResourcePostFormScreen(
          heading: 'Add Homework Help',
          classOptions: options,
          initialClassId: classId.isEmpty ? null : classId,
          requireContent: true,
          onSubmit: (draft) => service.createHomeworkHelp(draft),
        ),
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Homework Help shared with families.')),
      );
      ref.invalidate(homeworkHelpPostsProvider(classId));
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> item,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete Homework Help?'),
        content: const Text('Families will no longer see this post.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(resourceContentServiceProvider)
          .deleteHomeworkHelp(item['_id'].toString());
      ref.invalidate(homeworkHelpPostsProvider(classId));
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiClient.errorMessage(error, fallback: 'Could not delete.'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = homeworkHelpPostsProvider(classId);
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('homework-help-add'),
        heroTag: 'homework-help-add',
        backgroundColor: AppColors.primaryMid,
        foregroundColor: Colors.white,
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add Homework Help'),
      ),
      body: SafeArea(
        child: ResponsiveBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ParentPageHeader(
                title: 'Homework Help',
                showSelector: false,
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'What families see on the Parent page. Tap + to share '
                  'instructions, YouTube videos, links, PDFs, photos or Word files.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              Expanded(
                child: ref
                    .watch(provider)
                    .when(
                      skipLoadingOnRefresh: true,
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => _Info(
                        icon: Icons.error_outline,
                        text: ApiClient.errorMessage(
                          e,
                          fallback: 'Could not load homework help.',
                        ),
                        onRetry: () => ref.invalidate(provider),
                      ),
                      data: (items) => RefreshIndicator(
                        onRefresh: () => ref.refresh(provider.future),
                        child: items.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: const [
                                  SizedBox(height: 80),
                                  _Info(
                                    icon: Icons.support_outlined,
                                    text:
                                        'No homework help yet. Tap + to add one.',
                                  ),
                                ],
                              )
                            : ListView.builder(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  8,
                                  20,
                                  96,
                                ),
                                itemCount: items.length,
                                itemBuilder: (_, i) => _ResourceTile(
                                  item: items[i],
                                  onDelete: items[i]['canEdit'] == true
                                      ? () => _delete(context, ref, items[i])
                                      : null,
                                ),
                              ),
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

class _ResourceTile extends StatelessWidget {
  final Map<String, dynamic> item;
  final VoidCallback? onDelete;
  const _ResourceTile({required this.item, this.onDelete});

  String get _description => item['description']?.toString().trim() ?? '';
  List<ResourceLink> get _links => ResourceLink.listFrom(item['links']);
  List<ResourceAttachment> get _files =>
      ResourceAttachment.listFrom(item['files']);

  /// New posts carry text and several links/files; old rows one file or link.
  bool get _hasDetails =>
      _description.isNotEmpty || _links.length + _files.length > 1;

  void _showDetails(BuildContext context, String title) {
    final links = _links;
    final files = _files;
    final legacyUrl = item['url']?.toString() ?? '';
    final hasLegacyOnly =
        links.isEmpty && files.isEmpty && legacyUrl.isNotEmpty;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheet).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                ResourceContentView(
                  date: item['date'] ?? item['createdAt'],
                  text: _description,
                  links: links,
                  files: files,
                ),
                if (hasLegacyOnly) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => openResourceUrl(sheet, legacyUrl),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Open'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kind = _links.any((link) => link.isYoutube)
        ? ResourceKind.video
        : ResourceKind.of(item);
    final homework = item['homework'] is Map
        ? (item['homework']['title']?.toString() ?? '')
        : '';
    final className = item['classId'] is Map
        ? (item['classId']['name'] ?? item['classId']['className'] ?? '')
              .toString()
        : (item['schoolWide'] == true ? 'All classes' : '');
    final title = (item['title']?.toString().trim().isNotEmpty ?? false)
        ? item['title'].toString()
        : (item['filename']?.toString() ?? 'Resource');
    final date = formatDate(item['date'] ?? item['createdAt'], fallback: '');
    final subtitle = [
      if (date.isNotEmpty) date,
      if (homework.isNotEmpty) homework,
      if (className.isNotEmpty) className,
    ].join(' · ');
    final extras = [
      if (_links.any((link) => link.isYoutube)) Icons.play_circle_fill,
      if (_files.isNotEmpty) Icons.attach_file,
    ];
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
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (subtitle.isNotEmpty) Text(subtitle),
            if (_description.isNotEmpty)
              Text(
                _description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xFF555555)),
              ),
            if (extras.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    for (final icon in extras)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Icon(
                          icon,
                          size: 16,
                          color: icon == Icons.play_circle_fill
                              ? const Color(0xFFE53935)
                              : AppColors.textSecondary,
                        ),
                      ),
                    if (_files.isNotEmpty)
                      Text(
                        '${_files.length} file${_files.length == 1 ? '' : 's'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                  ],
                ),
              ),
          ],
        ),
        trailing: onDelete != null
            ? IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: onDelete,
              )
            : Container(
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
        onTap: () => _hasDetails
            ? _showDetails(context, title)
            : openResourceUrl(
                context,
                _files.firstOrNull?.openUrl ?? item['url']?.toString(),
              ),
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
