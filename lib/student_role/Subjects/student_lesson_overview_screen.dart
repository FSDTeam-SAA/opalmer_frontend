import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';
import 'package:opalmer_education/core/models/student_models.dart';
import 'package:opalmer_education/core/services/download_client.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:opalmer_education/core/utils/date_format.dart';
import 'package:opalmer_education/core/utils/document_kind.dart';

class StudentLessonOverviewScreen extends StatefulWidget {
  final LessonModel lesson;
  const StudentLessonOverviewScreen({super.key, required this.lesson});

  @override
  State<StudentLessonOverviewScreen> createState() =>
      _StudentLessonOverviewScreenState();
}

class _StudentLessonOverviewScreenState
    extends State<StudentLessonOverviewScreen> {
  bool _isDownloading = false;
  double _downloadProgress = 0;

  Future<void> _downloadAndOpenFile(
    BuildContext context,
    String url,
    String fileName,
  ) async {
    try {
      setState(() {
        _isDownloading = true;
        _downloadProgress = 0;
      });

      // 1. Get Directory
      final directory = Platform.isAndroid
          ? await getExternalStorageDirectory()
          : await getApplicationDocumentsDirectory();

      final extension = documentExtension(url);
      final filePath =
          "${directory!.path}/Lesson_${widget.lesson.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}.${extension.isEmpty ? 'pdf' : extension}";

      // 2. Download
      final dio = dioForDownloadUrl(url);
      await dio.download(
        url,
        filePath,
        onReceiveProgress: (received, total) {
          if (mounted && total > 0) {
            setState(() {
              _downloadProgress = received / total;
            });
          }
        },
      );

      if (!mounted || !context.mounted) return;
      setState(() => _isDownloading = false);

      // 3. Open File
      final result = await OpenFilex.open(filePath);
      if (mounted && context.mounted && result.type != ResultType.done) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Could not open file: ${result.message}")),
        );
      }
    } catch (e) {
      if (!mounted || !context.mounted) return;
      setState(() => _isDownloading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Download failed: $e")));
    }
  }

  Widget _section(String title, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _textBox(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 15,
          color: Colors.grey.shade800,
          height: 1.6,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _documentCard(String docName) {
    return GestureDetector(
      onTap: _isDownloading
          ? null
          : () => _downloadAndOpenFile(
              context,
              widget.lesson.documentUrl!,
              docName,
            ),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryMid.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
          border: Border.all(
            color: AppColors.primaryMid.withValues(alpha: 0.1),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFF4757).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                documentKindIcon(documentKindOf(widget.lesson.documentUrl)),
                color: const Color(0xFFFF4757),
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    docName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isDownloading
                        ? "Downloading... ${(_downloadProgress * 100).toInt()}%"
                        : "Tap to open ${documentKindLabel(documentKindOf(widget.lesson.documentUrl))}",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: _isDownloading
                          ? AppColors.primaryMid
                          : Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
            ),
            if (_isDownloading)
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  value: _downloadProgress,
                  strokeWidth: 3,
                  color: AppColors.primaryMid,
                  backgroundColor: AppColors.primaryMid.withValues(alpha: 0.1),
                ),
              )
            else
              const Icon(
                Icons.download_for_offline_rounded,
                color: AppColors.primaryMid,
                size: 32,
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lesson = widget.lesson;
    final date = lesson.displayDate;
    final title = lesson.title.trim();
    final standard = lesson.standard.trim();
    final objective = lesson.objective.trim();
    final summary = lesson.displaySummary.trim();
    final documentUrl = lesson.documentUrl ?? '';
    final docName = title.isNotEmpty
        ? title
        : (objective.isNotEmpty ? objective : 'Lesson document');

    final sections = <Widget>[
      if (date != null) _section('Date', _textBox(formatDate(date))),
      if (standard.isNotEmpty)
        _section('Learning standard', _textBox(standard)),
      if (objective.isNotEmpty)
        _section('Learning objective', _textBox(objective)),
      if (summary.isNotEmpty) _section('Lesson summary', _textBox(summary)),
      if (documentUrl.isNotEmpty) _section('Document', _documentCard(docName)),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _buildAppBar(context),
      body: ResponsiveBody(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title.isNotEmpty) ...[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 24),
              ],
              if (sections.isEmpty)
                Text(
                  'Your teacher has not added details to this lesson yet.',
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.grey.shade600,
                    height: 1.5,
                  ),
                ),
              ...sections,
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      actions: [const AppHomeButton()],
      backgroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      leading: Padding(
        padding: const EdgeInsets.all(10),
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.primaryMid.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.primaryMid,
              size: 16,
            ),
          ),
        ),
      ),
      title: const Text(
        "Daily Lesson",
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary,
          letterSpacing: -0.5,
        ),
      ),
    );
  }
}
