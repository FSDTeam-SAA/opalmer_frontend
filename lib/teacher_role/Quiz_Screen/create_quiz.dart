import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:opalmer_education/core/widgets/app_dropdown_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/core/services/resource_content_service.dart';
import 'package:opalmer_education/core/widgets/resource_attachments.dart';
import 'package:opalmer_education/core/constants/api_constants.dart';
import 'package:opalmer_education/core/providers/grading_provider.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import '../../core/services/attachment_service.dart';
import 'edit_quiz.dart';
import 'results_mode_selector.dart';

class CreateQuizScreen extends ConsumerStatefulWidget {
  /// Class to pre-select, for example when opened from a class hub. The
  /// teacher can still change it.
  final String? classId;

  const CreateQuizScreen({super.key, this.classId});

  @override
  ConsumerState<CreateQuizScreen> createState() => _CreateQuizScreenState();
}

class _CreateQuizScreenState extends ConsumerState<CreateQuizScreen> {
  final TextEditingController _timeController = TextEditingController();
  final TextEditingController _promptController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  List<dynamic> _generatedQuestions = [];
  bool _isGenerating = false;
  bool _isCreatingManual = false;
  late String? _selectedClassId = _initialClassId(widget.classId);
  String _resultsMode = ResultsMode.teacherReview;
  final ImagePicker _imagePicker = ImagePicker();
  String _coverImageUrl = '';
  bool _isUploadingCover = false;

  static String? _initialClassId(String? id) =>
      id == null || id.trim().isEmpty ? null : id;

  /// PDFs, photos/screenshots and Word files uploaded once the assessment exists.
  final List<PlatformFile> _attachments = [];

  /// Uploads the chosen attachments to a saved assessment. Returns an error
  /// message, or null when everything was uploaded.
  Future<String?> _uploadAttachments(String sessionId) async {
    if (_attachments.isEmpty) return null;
    try {
      await ref
          .read(resourceContentServiceProvider)
          .addQuizAttachments(sessionId, List.of(_attachments));
      return null;
    } catch (error) {
      final reason = error is FormatException
          ? error.message
          : ApiClient.errorMessage(
              error,
              fallback: 'Attachments could not be uploaded.',
            );
      return 'Assessment saved, but the attachments were not uploaded: '
          '$reason Open the assessment and add them again.';
    }
  }

  Future<void> _pickCoverImage(ImageSource source) async {
    final picked = await _imagePicker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null) return;

    setState(() => _isUploadingCover = true);
    try {
      final url = await ref
          .read(gradingActionProvider.notifier)
          .uploadQuestionImage(picked.path);
      if (!mounted) return;
      setState(() => _coverImageUrl = url);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AttachmentService.errorMessage(e))),
      );
    } finally {
      if (mounted) setState(() => _isUploadingCover = false);
    }
  }

  void _showCoverSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickCoverImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(sheetContext);
                _pickCoverImage(ImageSource.camera);
              },
            ),
            if (_coverImageUrl.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text(
                  'Remove cover',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() => _coverImageUrl = '');
                },
              ),
          ],
        ),
      ),
    );
  }

  /// Teacher's own cover first; otherwise the first AI-generated question image.
  String get _effectiveCoverImage {
    if (_coverImageUrl.isNotEmpty) return _coverImageUrl;
    for (final q in _generatedQuestions) {
      final url = q['imageUrl']?.toString() ?? '';
      if (url.isNotEmpty) return url;
    }
    return '';
  }

  @override
  void dispose() {
    _timeController.dispose();
    _promptController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _generateQuestions() async {
    if (_promptController.text.isEmpty) return;

    setState(() => _isGenerating = true);
    try {
      final questions = await ref
          .read(gradingActionProvider.notifier)
          .generateAIQuestions(_promptController.text);
      if (!mounted) return;
      setState(() {
        _generatedQuestions = questions;
        _isGenerating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isGenerating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    }
  }

  Future<void> _handleSave({bool publish = false}) async {
    if (_isCreatingManual || ref.read(gradingActionProvider).isLoading) return;
    if (_selectedClassId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Please select a class")));
      return;
    }
    if (_titleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter an assessment title")),
      );
      return;
    }
    if (_timeController.text.trim().isNotEmpty &&
        (int.tryParse(_timeController.text.trim()) ?? 0) < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a positive whole number of minutes.'),
        ),
      );
      return;
    }
    if (_generatedQuestions.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("No questions generated")));
      return;
    }

    final questionsPayload = _generatedQuestions
        .map(
          (q) => {
            'question': q['question'],
            'options': List<String>.from(q['options']),
            'answer': q['answer'],
            'explanation': q['explanation'] ?? '',
            'difficulty': q['difficulty'] ?? 'medium',
            'type': q['type'] ?? 'normal',
            'imagePrompt': q['imagePrompt'] ?? '',
            'imageUrl': q['imageUrl'] ?? '',
          },
        )
        .toList();

    final success = await ref
        .read(gradingActionProvider.notifier)
        .createAndSaveSession(
          classId: _selectedClassId!,
          title: _titleController.text,
          questions: questionsPayload,
          time: int.tryParse(_timeController.text),
          image: _effectiveCoverImage,
          resultsMode: _resultsMode,
          publish: publish,
        );

    if (success != null && mounted) {
      final messenger = ScaffoldMessenger.of(context);
      final attachmentError = await _uploadAttachments(
        success['_id'].toString(),
      );
      if (!mounted) return;
      ref.invalidate(teacherQuizzesProvider);
      ref.invalidate(teacherSessionsProvider);
      Navigator.pop(context);
      if (attachmentError != null) {
        messenger.showSnackBar(SnackBar(content: Text(attachmentError)));
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to save assessment")),
      );
    }
  }

  Future<void> _writeQuestions() async {
    if (_isCreatingManual) return;
    final title = _titleController.text.trim();
    final time = _timeController.text.trim().isEmpty
        ? 5
        : int.tryParse(_timeController.text.trim());
    if (_selectedClassId == null || title.isEmpty || time == null || time < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Choose a class, enter a title and a positive whole number of minutes.',
          ),
        ),
      );
      return;
    }
    setState(() => _isCreatingManual = true);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    try {
      final session = await ref
          .read(gradingServiceProvider)
          .createSession(
            classId: _selectedClassId!,
            title: title,
            time: time,
            image: _coverImageUrl,
            resultsMode: _resultsMode,
          );
      final attachmentError = await _uploadAttachments(
        session['_id'].toString(),
      );
      ref.invalidate(teacherSessionsProvider);
      if (!mounted) return;
      if (attachmentError != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(attachmentError)));
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => EditQuizScreen(sessionId: session['_id'].toString()),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AttachmentService.errorMessage(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreatingManual = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final classesAsync = ref.watch(teacherClassesProvider);
    final gradingState = ref.watch(gradingActionProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        actions: [const AppHomeButton()],
        backgroundColor: Colors.white,
        elevation: 0,
        leadingWidth: 70,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Center(
            child: GestureDetector(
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
                  size: 20,
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          "Create Assessment",
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
      ),
      body: ResponsiveBody(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                _buildInputLabel("Class"),
                const SizedBox(height: 8),
                classesAsync.when(
                  data: (classes) => AppDropdownField<String>(
                    // Only show a pre-selected class the teacher actually has.
                    value: classes.any((cls) => cls.id == _selectedClassId)
                        ? _selectedClassId
                        : null,
                    hintText: classes.isEmpty
                        ? "No classes available"
                        : "Choose a class",
                    prefixIcon: const Icon(Icons.school_outlined, size: 20),
                    items: classes
                        .map(
                          (cls) => DropdownMenuItem(
                            value: cls.id,
                            child: Text(
                              '${cls.subject} · Grade ${cls.grade}'
                              '${cls.section?.trim().isNotEmpty == true ? ' · ${cls.section}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _selectedClassId = value),
                  ),
                  loading: () => const Center(child: LinearProgressIndicator()),
                  error: (_, _) => const Text("Error loading classes"),
                ),

                const SizedBox(height: 16),
                _buildInputLabel("Assessment Title"),
                const SizedBox(height: 8),
                _buildTextField(
                  hint: "e.g. Fractions practice",
                  controller: _titleController,
                ),

                const SizedBox(height: 16),
                _buildInputLabel("Assessment Time (minutes)"),
                const SizedBox(height: 8),
                _buildTextField(
                  hint: "e.g. 15",
                  controller: _timeController,
                  keyboardType: TextInputType.number,
                ),

                const SizedBox(height: 16),
                _buildInputLabel("Cover Image (optional)"),
                const SizedBox(height: 8),
                _buildCoverPicker(),

                const SizedBox(height: 16),
                _buildInputLabel("AI Prompt"),
                TextButton.icon(
                  onPressed: _isCreatingManual || _isGenerating
                      ? null
                      : _writeQuestions,
                  icon: const Icon(Icons.edit_note),
                  label: Text(
                    _isCreatingManual
                        ? 'Creating draft...'
                        : 'Write questions manually',
                  ),
                ),
                const SizedBox(height: 8),
                _buildTextField(
                  hint: "Describe the topic and questions you need…",
                  controller: _promptController,
                  maxLines: 3,
                  suffixIcon: _isGenerating
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: Padding(
                            padding: EdgeInsets.all(10),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          tooltip: 'Generate questions',
                          icon: const Icon(
                            Icons.auto_awesome,
                            color: Color(0xFF871DAD),
                            size: 20,
                          ),
                          onPressed: _generateQuestions,
                        ),
                ),

                const SizedBox(height: 16),
                _buildInputLabel("Attachments (optional)"),
                const SizedBox(height: 8),
                AttachmentsEditor(
                  key: const Key('create-quiz-attachments'),
                  pending: _attachments,
                  onAdd: (files) => setState(() => _attachments.addAll(files)),
                  onRemovePending: (file) =>
                      setState(() => _attachments.remove(file)),
                ),

                const SizedBox(height: 24),
                const Text(
                  "Questions",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF222222),
                  ),
                ),
                const SizedBox(height: 16),

                if (_generatedQuestions.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 20,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F6FB),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.quiz_outlined,
                          color: Color(0xFF871DAD),
                          size: 28,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Your questions will appear here',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Write questions manually or generate them from an AI prompt.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF787481),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),

                ...List.generate(_generatedQuestions.length, (index) {
                  final q = _generatedQuestions[index];
                  return _buildQuestionTile(
                    number: index + 1,
                    question: q['question'] ?? '',
                    options: List<String>.from(q['options'] ?? []),
                    answer: q['answer'] ?? '',
                    explanation: q['explanation']?.toString() ?? '',
                    type: q['type']?.toString() ?? 'normal',
                    difficulty: q['difficulty']?.toString() ?? 'medium',
                    imageUrl: q['imageUrl']?.toString() ?? '',
                  );
                }),

                const SizedBox(height: 24),
                _buildInputLabel("Results"),
                const SizedBox(height: 8),
                ResultsModeSelector(
                  value: _resultsMode,
                  onChanged: (mode) => setState(() => _resultsMode = mode),
                ),
              ],
            ),

            if (gradingState.isLoading || _isCreatingManual)
              Container(
                color: Colors.black26,
                child: const Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            12 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: gradingState.isLoading || _isCreatingManual
                      ? null
                      : () => _handleSave(publish: false),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(
                      color: Color(0xFF871DAD),
                      width: 1.5,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    "DRAFT",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF871DAD),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: gradingState.isLoading || _isCreatingManual
                      ? null
                      : () => _handleSave(publish: true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF871DAD),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    "PUBLISH",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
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

  Widget _buildInputLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: Color(0xFF494451),
      ),
    );
  }

  Widget _buildCoverPicker() {
    final resolved = ApiConstants.buildImageUrl(_coverImageUrl);
    final placeholder = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.add_photo_alternate_outlined,
          color: Color(0xFF871DAD),
          size: 30,
        ),
        const SizedBox(height: 6),
        const Text(
          'Add cover image',
          style: TextStyle(
            color: Color(0xFF871DAD),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'If empty, the AI question image is used',
          style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
        ),
      ],
    );

    return InkWell(
      onTap: _isUploadingCover ? null : _showCoverSourceSheet,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 140,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFFF8F6FB),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE5DDEE)),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (resolved.isEmpty)
              placeholder
            else
              Image.network(
                resolved,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
              ),
            if (resolved.isNotEmpty && !_isUploadingCover)
              Positioned(
                top: 8,
                right: 8,
                child: Material(
                  color: Colors.black54,
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Change cover',
                    icon: const Icon(Icons.edit, color: Colors.white, size: 18),
                    onPressed: _showCoverSourceSheet,
                  ),
                ),
              ),
            if (_isUploadingCover)
              const ColoredBox(
                color: Colors.black26,
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String hint,
    TextEditingController? controller,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      minLines: maxLines > 1 ? 2 : null,
      textAlignVertical: TextAlignVertical.top,
      decoration: InputDecoration(hintText: hint, suffixIcon: suffixIcon),
    );
  }

  Widget _buildQuestionTile({
    required int number,
    required String question,
    List<String>? options,
    String? answer,
    String explanation = '',
    String type = 'normal',
    String difficulty = 'medium',
    String imageUrl = '',
    bool initiallyExpanded = false,
  }) {
    final resolvedImageUrl = ApiConstants.buildImageUrl(imageUrl);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Theme(
        data: ThemeData().copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          title: Text(
            "$number. $question",
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Color(0xFF222222),
            ),
          ),
          children: [
            if (options != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildQuestionChip(type),
                        _buildQuestionChip(difficulty),
                      ],
                    ),
                    if (resolvedImageUrl.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          resolvedImageUrl,
                          width: double.infinity,
                          height: 180,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            height: 120,
                            alignment: Alignment.center,
                            color: Colors.grey.shade100,
                            child: Text(
                              'Image preview unavailable',
                              style: TextStyle(color: Colors.grey.shade500),
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    ...List.generate(options.length, (i) {
                      final char = String.fromCharCode(65 + i);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          "$char. ${options[i]}",
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      );
                    }),
                    if (answer != null) ...[
                      const Divider(height: 24),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Answer: ",
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              answer,
                              softWrap: true,
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (explanation.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        explanation,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuestionChip(String label) {
    final normalizedLabel = label.trim().isEmpty ? 'normal' : label.trim();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF871DAD).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        normalizedLabel.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          color: Color(0xFF871DAD),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
