import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'dart:ui';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import '../../core/services/attachment_service.dart';
import 'package:opalmer_education/core/utils/document_kind.dart';

class CreateLessonScreen extends ConsumerStatefulWidget {
  final String classId;
  final Map<String, dynamic>? lesson;
  const CreateLessonScreen({super.key, required this.classId, this.lesson});

  @override
  ConsumerState<CreateLessonScreen> createState() => _CreateLessonScreenState();
}

class _CreateLessonScreenState extends ConsumerState<CreateLessonScreen> {
  static const int _maxFileSizeBytes = 10 * 1024 * 1024;

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _objectiveController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  PlatformFile? _selectedFile;
  bool _isLoading = false;
  bool get _editing => widget.lesson != null;
  @override
  void initState() {
    super.initState();
    _titleController.text = widget.lesson?['title']?.toString() ?? '';
    _objectiveController.text = widget.lesson?['objective']?.toString() ?? '';
    _noteController.text = widget.lesson?['note']?.toString() ?? '';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _objectiveController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    debugPrint("CreateLesson: _pickFile called");
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: documentUploadExtensions,
        withData: true,
      );
      debugPrint("CreateLesson: FilePicker result: $result");

      if (!mounted) return;

      if (result != null) {
        final pickedFile = result.files.first;
        final error = AttachmentService.validate(
          pickedFile,
          maxMb: 10,
          extensions: documentUploadExtensions,
        );
        if (error != null) {
          if (mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(error)));
          }
          return;
        }

        setState(() {
          _selectedFile = pickedFile;
        });
      }
    } catch (e) {
      debugPrint("Error picking file: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Could not pick file")));
    }
  }

  Future<void> _saveLesson() async {
    if (_titleController.text.trim().isEmpty ||
        _objectiveController.text.trim().isEmpty ||
        _noteController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Enter a lesson title, objective and note"),
        ),
      );
      return;
    }

    if (_selectedFile != null && _selectedFile!.size > _maxFileSizeBytes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("File must be 10 MB or smaller.")),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final apiClient = ref.read(apiClientProvider);

      final formData = FormData.fromMap({
        'title': _titleController.text.trim(),
        'objective': _objectiveController.text.trim(),
        'note': _noteController.text.trim(),
        'classId': widget.classId,
        if (widget.lesson?['studentId'] != null)
          'studentId': widget.lesson!['studentId'] is Map
              ? widget.lesson!['studentId']['_id']
              : widget.lesson!['studentId'],
      });

      if (_selectedFile != null) {
        formData.files.add(
          MapEntry(
            'document',
            await AttachmentService.multipart(
              _selectedFile!,
              maxMb: 10,
              extensions: documentUploadExtensions,
            ),
          ),
        );
      }

      final response = _editing
          ? await apiClient.put(
              '/lessons/update/${widget.lesson!['_id']}',
              data: formData,
            )
          : await apiClient.post(
              '/lessons/create',
              data: formData,
              options: AttachmentService.uploadOptions,
            );

      if (response.statusCode == 201 || response.statusCode == 200) {
        // Refresh lessons list
        ref.invalidate(classLessonsProvider(widget.classId));

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _editing
                    ? "Lesson updated successfully"
                    : "Lesson created successfully",
              ),
            ),
          );
          Navigator.pop(context);
        }
      } else {
        throw Exception("Failed to create lesson");
      }
    } catch (e) {
      debugPrint("Error creating lesson: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AttachmentService.errorMessage(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: ResponsiveBody(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ──
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: AppPageHeader(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: Color(0xFF871DAD),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_back,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      _editing ? "Edit lesson" : "Create lesson",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title Field
                      const Text(
                        "Title",
                        style: TextStyle(
                          fontSize: 16,
                          color: Color(0xFF333333),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _titleController,
                        decoration: InputDecoration(
                          hintText: "Enter title here",
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Objective Field
                      const Text(
                        "Objective",
                        style: TextStyle(
                          fontSize: 16,
                          color: Color(0xFF333333),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _objectiveController,
                        decoration: InputDecoration(
                          hintText: "Enter objective here",
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Note Field
                      const Text(
                        "Note",
                        style: TextStyle(
                          fontSize: 16,
                          color: Color(0xFF333333),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _noteController,
                        maxLines: 4,
                        decoration: InputDecoration(hintText: "Write"),
                      ),
                      const SizedBox(height: 24),

                      // Upload file section
                      const Text(
                        "Upload file",
                        style: TextStyle(
                          fontSize: 18,
                          color: Color(0xFF222222),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),

                      GestureDetector(
                        onTap: () {
                          debugPrint("CreateLesson: Upload zone tapped");
                          _pickFile();
                        },
                        child: CustomPaint(
                          painter: DashedRectPainter(
                            color: const Color(0xFF871DAD),
                            strokeWidth: 1.5,
                            gap: 5.0,
                          ),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 30),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.cloud_upload_outlined,
                                  color: Color(0xFF871DAD),
                                  size: 48,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  documentUploadHint,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                OutlinedButton(
                                  onPressed: _pickFile,
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(
                                      color: Color(0xFF871DAD),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 40,
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: const Text(
                                    "UPLOAD FILE",
                                    style: TextStyle(
                                      color: Color(0xFF871DAD),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Uploaded File Preview
                      if (_selectedFile != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Icon(
                                documentKindIcon(
                                  documentKindOf(_selectedFile!.name),
                                ),
                                color: const Color(0xFF871DAD),
                                size: 24,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _selectedFile!.name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF333333),
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _selectedFile = null;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Icon(
                                    Icons.close,
                                    size: 14,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 40),

                      // Save Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _saveLesson,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF871DAD),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            elevation: 0,
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  "SAVE",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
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

class DashedRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double gap;

  DashedRectPainter({
    required this.color,
    required this.strokeWidth,
    required this.gap,
  });

  @override
  void paint(Canvas canvas, Size size) {
    Paint dashedPaint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    double x = size.width;
    double y = size.height;

    // Modern flutter way for dashed border:
    Path path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, x, y),
          const Radius.circular(8),
        ),
      );

    Path dashPath = Path();
    double dashWidth = 5.0;
    double dashSpace = 5.0;
    double distance = 0.0;

    for (PathMetric pathMetric in path.computeMetrics()) {
      while (distance < pathMetric.length) {
        dashPath.addPath(
          pathMetric.extractPath(distance, distance + dashWidth),
          Offset.zero,
        );
        distance += dashWidth + dashSpace;
      }
      distance = 0.0;
    }

    canvas.drawPath(dashPath, dashedPaint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) {
    return true;
  }
}
