import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/services/api_client.dart';

/// Grade one student on one assignment, straight from the gradebook.
///
/// Client feedback: it was not clear how grades are added and linked to
/// assignments, and work done on paper or in class could not be graded at
/// all. This sheet always names the student and the assignment it grades,
/// works with or without an online hand-in, and says plainly whether the
/// grade is visible to the student and parents yet.
///
/// Returns true when a grade was saved.
Future<bool> showGradeEntrySheet(
  BuildContext context, {
  required String homeworkId,
  required String assignmentTitle,
  required String studentId,
  required String studentName,
  required num pointsPossible,
  required VoidCallback onOpenSubmission,
  ApiClient? api,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => GradeEntrySheet(
      homeworkId: homeworkId,
      assignmentTitle: assignmentTitle,
      studentId: studentId,
      studentName: studentName,
      pointsPossible: pointsPossible,
      onOpenSubmission: onOpenSubmission,
      api: api,
    ),
  );
  return saved ?? false;
}

class GradeEntrySheet extends StatefulWidget {
  final String homeworkId;
  final String assignmentTitle;
  final String studentId;
  final String studentName;
  final num pointsPossible;
  final VoidCallback onOpenSubmission;
  final ApiClient? api;

  const GradeEntrySheet({
    super.key,
    required this.homeworkId,
    required this.assignmentTitle,
    required this.studentId,
    required this.studentName,
    required this.pointsPossible,
    required this.onOpenSubmission,
    this.api,
  });

  @override
  State<GradeEntrySheet> createState() => _GradeEntrySheetState();
}

class _GradeEntrySheetState extends State<GradeEntrySheet> {
  late final ApiClient _api = widget.api ?? ApiClient();
  final _score = TextEditingController();
  final _feedback = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _error;

  /// Current record for this student, if any (draft, submitted, graded).
  Map<String, dynamic>? _record;

  String get _status => _record?['status']?.toString() ?? '';
  bool get _handedIn =>
      _record != null &&
      _status != 'draft' &&
      _record?['source']?.toString() != 'teacher';
  bool get _released => _status == 'released';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _score.dispose();
    _feedback.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final response = await _api.get(
        '/homework/${widget.homeworkId}/submission',
        queryParameters: {'studentId': widget.studentId},
      );
      final data = response.data is Map ? response.data['data'] : null;
      if (!mounted) return;
      setState(() {
        _record = data is Map ? Map<String, dynamic>.from(data) : null;
        final score = _record?['score'];
        if (score is num) _score.text = _formatNumber(score);
        _feedback.text = _record?['feedback']?.toString() ?? '';
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      // Grading still works without the prefill.
      setState(() => _loading = false);
    }
  }

  String _formatNumber(num value) =>
      value == value.roundToDouble() ? value.toInt().toString() : '$value';

  String? _validate() {
    final text = _score.text.trim();
    final score = double.tryParse(text);
    if (text.isEmpty || score == null) return 'Enter a score';
    if (score < 0 || score > widget.pointsPossible) {
      return 'Score must be between 0 and ${_formatNumber(widget.pointsPossible)}';
    }
    return null;
  }

  Future<void> _save({required bool publish}) async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _api.put(
        '/homework/${widget.homeworkId}/grades/${widget.studentId}',
        data: {
          'score': double.parse(_score.text.trim()),
          'feedback': _feedback.text.trim(),
          'release': publish,
        },
      );
      if (mounted) Navigator.pop(context, true);
    } on DioException catch (e) {
      final data = e.response?.data;
      setState(() {
        _saving = false;
        _error = data is Map && data['message'] != null
            ? data['message'].toString()
            : 'The grade could not be saved. Check your connection and retry.';
      });
    } catch (_) {
      setState(() {
        _saving = false;
        _error = 'The grade could not be saved. Retry.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = _formatNumber(widget.pointsPossible);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: _loading
          ? const SizedBox(
              height: 160,
              child: Center(child: CircularProgressIndicator()),
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.studentName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Assignment: ${widget.assignmentTitle}',
                    style: const TextStyle(color: Color(0xFF666666)),
                  ),
                  const SizedBox(height: 12),
                  _statusBanner(),
                  if (_handedIn) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: widget.onOpenSubmission,
                      icon: const Icon(Icons.description_outlined),
                      label: const Text('View handed-in work'),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextField(
                    key: const Key('grade-score'),
                    controller: _score,
                    autofocus: !_handedIn,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Score',
                      suffixText: '/ $points',
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('grade-feedback'),
                    controller: _feedback,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Feedback (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: const TextStyle(color: Color(0xFFC62828)),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (_released)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _saving ? null : () => _save(publish: true),
                        child: Text(_saving ? 'Saving…' : 'Update grade'),
                      ),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _saving
                                ? null
                                : () => _save(publish: false),
                            child: const Text('Save draft grade'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: _saving
                                ? null
                                : () => _save(publish: true),
                            child: Text(_saving ? 'Saving…' : 'Publish grade'),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  Text(
                    _released
                        ? 'The student and parents see the updated grade right away.'
                        : 'Draft grades count in your gradebook only. Publish to show the student and parents.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF888888),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _statusBanner() {
    final (IconData icon, String text, Color color) = switch (_status) {
      'released' => (
        Icons.visibility_outlined,
        'Published: the student and parents can see this grade.',
        const Color(0xFF2E7D32),
      ),
      'reviewed' => (
        Icons.visibility_off_outlined,
        'Draft grade: not visible to the student yet.',
        const Color(0xFF8D6E00),
      ),
      'submitted' => (
        Icons.inbox_outlined,
        'Handed in online, waiting for your grade.',
        const Color(0xFF1565C0),
      ),
      _ => (
        Icons.edit_note,
        'Not handed in online. You can still grade paper or in-class work here.',
        const Color(0xFF666666),
      ),
    };
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 13, color: color)),
          ),
        ],
      ),
    );
  }
}
