import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/services/api_client.dart';

class StudentDetailScreen extends StatefulWidget {
  final String resultId;
  const StudentDetailScreen({super.key, required this.resultId});
  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  final _api = ApiClient();
  final _score = TextEditingController();
  final _feedback = TextEditingController();
  final _reason = TextEditingController();
  Map<String, dynamic>? _result;
  String? _error;
  bool _busy = false;
  bool _notifyStudent = true;
  bool _notifyParent = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _score.dispose();
    _feedback.dispose();
    _reason.dispose();
    super.dispose();
  }

  /// Fetches the result. With [resetForm] false only the stored state
  /// (status, saved score) refreshes and the teacher's typing is kept.
  Future<void> _load({bool resetForm = true}) async {
    try {
      final response = await _api.get('/grading/results/${widget.resultId}');
      final result = Map<String, dynamic>.from(response.data['data']['result']);
      if (!mounted) return;
      setState(() {
        _result = result;
        _error = null;
        if (resetForm) {
          _score.text = '${result['score'] ?? 0}';
          _feedback.text = result['feedback']?.toString() ?? '';
        }
      });
    } catch (error) {
      if (mounted && (resetForm || _result == null)) {
        setState(
          () => _error = ApiClient.errorMessage(
            error,
            fallback: 'Unable to load this submission.',
          ),
        );
      }
    }
  }

  String get _status => _result?['gradeStatus']?.toString() ?? 'pending_review';

  bool get _scoreChanged {
    final saved = (_result?['score'] as num?)?.toDouble();
    return double.tryParse(_score.text.trim()) != saved;
  }

  /// True when the form differs from what the server has stored.
  bool get _edited =>
      _scoreChanged ||
      _feedback.text != (_result?['feedback']?.toString() ?? '');

  /// Checks the form before sending it; returns a message or null.
  String? _validate() {
    final score = double.tryParse(_score.text.trim());
    final total =
        (_result?['progress']?['totalQuestions'] as num?) ??
        ((_result?['answers'] as List?)?.length ?? 0);
    if (score == null) return 'Enter a score.';
    if (score < 0 || score > total) {
      return 'The score must be between 0 and $total.';
    }
    if (_scoreChanged && _reason.text.trim().length < 3) {
      return 'You changed the score: enter a reason for the change.';
    }
    return null;
  }

  Future<void> _review() => _api.patch(
    '/grading/results/${widget.resultId}/review',
    data: {
      'score': double.tryParse(_score.text.trim()),
      'feedback': _feedback.text,
      'reason': _reason.text.trim(),
    },
  );

  /// Saves the review, and with [publish] also releases the grade to the
  /// student and parents. A grade must be reviewed before it can be
  /// released, so publishing saves the review first whenever it is needed.
  Future<void> _submit({required bool publish}) async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final wasReleased = _status == 'released';
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!publish || _status != 'reviewed' || _edited) await _review();
      if (publish) {
        await _api.post(
          '/grading/results/${widget.resultId}/release',
          data: {
            'notifyStudent': _notifyStudent,
            'notifyParent': _notifyParent,
          },
        );
      }
      _reason.clear();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              publish
                  ? 'Grade published. The student and parents can see it now.'
                  : wasReleased
                  ? 'Changes saved. The student and parents see the updated grade.'
                  : 'Review saved. Publish it when the student and parents should see it.',
            ),
          ),
        );
      }
    } catch (error) {
      // A review saved before a failed release is still on the server:
      // reload so the screen shows the real status.
      await _load(resetForm: false);
      if (mounted) {
        setState(
          () => _error = ApiClient.errorMessage(
            error,
            fallback: publish
                ? 'The grade could not be published. Please retry.'
                : 'The review could not be saved. Please retry.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _statusLabel => switch (_status) {
    'released' => 'Published: the student and parents can see this grade.',
    'reviewed' => 'Reviewed, not published yet: only teachers can see it.',
    _ => 'Needs review: auto-graded, not visible to the student or parents.',
  };

  String get _publishHint => switch (_status) {
    'released' when _edited =>
      'This grade is published: saved changes are visible to the student '
          'and parents right away.',
    'released' => 'Already published.',
    'reviewed' when !_edited => 'Ready to publish.',
    _ =>
      'Publishing saves your review first, then shows the grade to the '
          'student and parents.',
  };

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      appBar: AppBar(
        actions: [const AppHomeButton()],
        title: const Text('Review submission'),
      ),
      body: ResponsiveBody(
        child: result == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!),
                          TextButton(
                            onPressed: _load,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
              )
            : ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    '${result['studentId']?['username'] ?? 'Student'} · ${result['studentId']?['Id'] ?? ''}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _statusLabel,
                    style: TextStyle(
                      color: _status == 'released'
                          ? Colors.green.shade700
                          : Colors.orange.shade800,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _score,
                    onChanged: (_) => setState(() {}),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          'Points out of ${result['progress']?['totalQuestions'] ?? 0}',
                    ),
                  ),
                  TextField(
                    controller: _reason,
                    decoration: InputDecoration(
                      labelText: 'Reason for overriding the score',
                      helperText: _scoreChanged
                          ? 'Required because you changed the score'
                          : null,
                    ),
                  ),
                  TextField(
                    controller: _feedback,
                    onChanged: (_) => setState(() {}),
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Feedback for student and parent',
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...((result['answers'] as List?) ?? []).map(
                    (answer) => Card(
                      child: ListTile(
                        title: Text('${answer['question']}'),
                        subtitle: Text('Response: ${answer['selectedAnswer']}'),
                        trailing: Icon(
                          answer['isCorrect'] == true
                              ? Icons.check_circle
                              : Icons.cancel_outlined,
                        ),
                      ),
                    ),
                  ),
                  if (_error != null)
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  const SizedBox(height: 12),
                  CheckboxListTile(
                    value: _notifyStudent,
                    onChanged: (value) =>
                        setState(() => _notifyStudent = value ?? true),
                    title: const Text('Notify student'),
                  ),
                  CheckboxListTile(
                    value: _notifyParent,
                    onChanged: (value) =>
                        setState(() => _notifyParent = value ?? true),
                    title: const Text('Notify parent'),
                  ),
                  Text(
                    _publishHint,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _busy || (_status == 'released' && !_edited)
                        ? null
                        // A published grade stays published when edited.
                        : () => _submit(publish: _status != 'released'),
                    child: _busy
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _status != 'released'
                                ? 'Review & publish'
                                : _edited
                                ? 'Save changes'
                                : 'Published',
                          ),
                  ),
                  const SizedBox(height: 8),
                  if (_status != 'released')
                    OutlinedButton(
                      onPressed:
                          _busy || (_status != 'pending_review' && !_edited)
                          ? null
                          : () => _submit(publish: false),
                      child: const Text(
                        'Save review only (don\'t publish yet)',
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
