import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:opalmer_education/core/widgets/app_dropdown_field.dart';
import 'package:opalmer_education/core/widgets/grade_style.dart';
import 'package:opalmer_education/core/models/behavior_code.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/teacher_provider.dart';

/// Teacher behavior log. Client request: behaviors are coded by number
/// (1 skipping, 2 fighting, ...). The teacher picks a code; the note is
/// optional, and the behavior type follows the code unless changed.
class AddBehaviorScreen extends ConsumerStatefulWidget {
  final String studentId;
  final String? classId;
  final Map<String, dynamic>? student;
  final String? behaviorId;
  final String? initialMessage;
  final String? initialState;
  final int? initialCode;

  const AddBehaviorScreen({
    super.key,
    required this.studentId,
    this.classId,
    this.student,
    this.behaviorId,
    this.initialMessage,
    this.initialState,
    this.initialCode,
  }) : super();

  @override
  ConsumerState<AddBehaviorScreen> createState() => _AddBehaviorScreenState();
}

class _AddBehaviorScreenState extends ConsumerState<AddBehaviorScreen> {
  static const _states = {
    'positive': 'Positive',
    'neutral': 'Neutral',
    'corrective': 'Corrective',
    'negative': 'Negative',
  };

  late final TextEditingController _messageController;
  late String _selectedState;
  int? _selectedCode;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _selectedCode = widget.initialCode;
    _selectedState = _states.containsKey(widget.initialState)
        ? widget.initialState!
        : "positive";
    _messageController = TextEditingController(
      text: widget.initialMessage ?? '',
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  void _selectCode(int? code, List<BehaviorCode> codes) {
    setState(() {
      final previous = codes.where((c) => c.code == _selectedCode).firstOrNull;
      _selectedCode = code;
      final entry = codes.where((c) => c.code == code).firstOrNull;
      if (entry != null) {
        _selectedState = _states.containsKey(entry.state)
            ? entry.state
            : _selectedState;
        // Drop a note that was only the previous code's label.
        if (previous != null &&
            _messageController.text.trim() == previous.label) {
          _messageController.clear();
        }
      }
    });
  }

  Future<void> _handleAdd() async {
    if (_isLoading) return;
    final note = _messageController.text.trim();
    if (_selectedCode == null && note.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Choose a behavior code or write a note")),
      );
      return;
    }

    setState(() => _isLoading = true);

    final data = <String, dynamic>{
      "studentId": widget.studentId,
      if (widget.classId != null) "classId": widget.classId,
      "code": _selectedCode,
      "message": note,
      "state": _selectedState,
    };
    if (widget.behaviorId == null && _selectedCode == null) {
      data.remove("code");
    }

    final isEditing = widget.behaviorId != null;

    try {
      final bool success;
      if (isEditing) {
        success = await ref.read(
          updateBehaviorProvider({
            "behaviorId": widget.behaviorId,
            "data": data,
          }).future,
        );
      } else {
        success = await ref.read(createBehaviorProvider(data).future);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? (isEditing
                      ? "Behavior log updated. Parents see it now."
                      : "Behavior log added. Parents see it now.")
                : (isEditing
                      ? "Failed to update behavior log"
                      : "Failed to add behavior log"),
          ),
        ),
      );
      if (success) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final codes = ref.watch(behaviorCodesProvider).valueOrNull ??
        BehaviorCode.fallback;
    final hasSelected =
        _selectedCode == null || codes.any((c) => c.code == _selectedCode);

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
                child: const Icon(Icons.arrow_back, color: Colors.white),
              ),
            ),
          ),
        ),
        title: Text(
          widget.behaviorId == null ? "Add Behavior Log" : "Edit Behavior Log",
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ),
      body: ResponsiveBody(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  children: [
                    const Text(
                      "Behavior code",
                      style: TextStyle(fontSize: 16, color: Color(0xFF444444)),
                    ),
                    const SizedBox(height: 8),
                    // Keyed: the field only reads its value once, and the
                    // chips below change the selection too.
                    AppDropdownField<int?>(
                      key: ValueKey('behavior-code-$_selectedCode'),
                      value: hasSelected ? _selectedCode : null,
                      hintText: "Choose a code",
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text("No code (note only)"),
                        ),
                        for (final code in codes)
                          DropdownMenuItem<int?>(
                            value: code.code,
                            child: Text(code.display),
                          ),
                      ],
                      onChanged: (val) => _selectCode(val, codes),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final code in codes.take(8))
                          ChoiceChip(
                            label: Text('${code.code} ${code.label}'),
                            selected: _selectedCode == code.code,
                            selectedColor: BehaviorStyle.background(code.state),
                            onSelected: (_) => _selectCode(code.code, codes),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      "Note (optional)",
                      style: TextStyle(fontSize: 16, color: Color(0xFF444444)),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _messageController,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: "Add details for the parent",
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      "Behavior type",
                      style: TextStyle(fontSize: 16, color: Color(0xFF444444)),
                    ),
                    const SizedBox(height: 8),
                    AppDropdownField<String>(
                      key: ValueKey('behavior-state-$_selectedState'),
                      value: _selectedState,
                      items: [
                        for (final entry in _states.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedState = val);
                      },
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleAdd,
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
                        : Text(
                            widget.behaviorId == null ? "ADD" : "UPDATE",
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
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
