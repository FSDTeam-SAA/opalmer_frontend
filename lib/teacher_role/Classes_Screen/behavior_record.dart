import 'package:opalmer_education/core/responsive/responsive.dart';
import 'package:opalmer_education/core/widgets/app_home_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/teacher_provider.dart';
import 'add_behavior.dart';
import '../navigation/teacher_workspace.dart';
import 'package:opalmer_education/core/utils/date_format.dart';

class BehaviorRecordScreen extends ConsumerStatefulWidget {
  final String studentId;
  final String? classId;
  final Map<String, dynamic>? student;

  const BehaviorRecordScreen({
    super.key,
    required this.studentId,
    this.classId,
    this.student,
  });

  @override
  ConsumerState<BehaviorRecordScreen> createState() =>
      _BehaviorRecordScreenState();
}

class _BehaviorRecordScreenState extends ConsumerState<BehaviorRecordScreen> {
  @override
  Widget build(BuildContext context) {
    final behaviorsAsync = ref.watch(
      studentBehaviorsProvider(widget.studentId),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      appBar: AppBar(
        actions: [const AppHomeButton()],
        backgroundColor: const Color(0xFFFAFAFA),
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
        title: const Text(
          "Behavior Record",
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ),
      body: ResponsiveBody(
        child: SafeArea(
          child: behaviorsAsync.when(
            data: (allBehaviors) {
              final behaviors = allBehaviors
                  .where(
                    (row) =>
                        widget.classId == null ||
                        (row['classId'] is Map
                                    ? row['classId']['_id']
                                    : row['classId'])
                                ?.toString() ==
                            widget.classId,
                  )
                  .toList();
              if (behaviors.isEmpty) {
                return const Center(child: Text("No behavior records found"));
              }
              return ListView.builder(
                padding: const EdgeInsets.all(20),
                itemCount: behaviors.length,
                itemBuilder: (context, index) {
                  final behavior = behaviors[index];
                  return _buildRecordCard(behavior);
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => Center(child: Text("Error: $err")),
          ),
        ),
      ),
      floatingActionButton: Tooltip(
        message: 'Add behavior log',
        child: GestureDetector(
          onTap: () async {
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TeacherContextFrame.carry(
                  context,
                  AddBehaviorScreen(
                    studentId: widget.studentId,
                    student: widget.student,
                    classId: widget.classId,
                  ),
                ),
              ),
            );
            if (result == true) {
              ref.invalidate(studentBehaviorsProvider(widget.studentId));
            }
          },
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFF871DAD),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(Icons.add, color: Colors.white, size: 32),
          ),
        ),
      ),
    );
  }

  Widget _buildRecordCard(Map<String, dynamic> behavior) {
    final isPositive = behavior['state'] == 'positive';
    final message = behavior['message'] ?? '';
    final dateStr = formatDate(behavior['createdAt'] ?? behavior['created_at']);

    final studentName = widget.student?['username'] ?? 'Student';
    final avatarData = widget.student?['avatar'];
    final String? avatarUrl = (avatarData is Map)
        ? avatarData['url']
        : (avatarData is String ? avatarData : null);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF666666),
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isPositive
                      ? const Color(0xFFCBEAD7)
                      : const Color(0xFFF7CFD1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  behavior['code'] != null
                      ? '#${behavior['code']} ${behavior['codeLabel'] ?? ''}'
                            .trim()
                      : (isPositive ? "Positive" : "Negative"),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isPositive
                        ? const Color(0xFF388D5E)
                        : const Color(0xFFC04345),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: Colors.grey.shade200, height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(shape: BoxShape.circle),
                clipBehavior: Clip.hardEdge,
                child: avatarUrl != null && avatarUrl.isNotEmpty
                    ? Image.network(
                        avatarUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.person_outline,
                          color: Color(0xFF871DAD),
                        ),
                      )
                    : const Icon(
                        Icons.person_outline,
                        color: Color(0xFF871DAD),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      studentName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF222222),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dateStr,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: 'Edit behavior log',
                child: GestureDetector(
                  onTap: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TeacherContextFrame.carry(
                          context,
                          AddBehaviorScreen(
                            studentId: widget.studentId,
                            student: widget.student,
                            classId: widget.classId,
                            behaviorId: behavior['_id'],
                            initialMessage: behavior['message'],
                            initialState: behavior['state'],
                            initialCode: int.tryParse(
                              behavior['code']?.toString() ?? '',
                            ),
                          ),
                        ),
                      ),
                    );
                    if (result == true) {
                      ref.invalidate(
                        studentBehaviorsProvider(widget.studentId),
                      );
                    }
                  },
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: Color(0xFF871DAD),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.edit_outlined,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Tooltip(
                message: 'Delete behavior log',
                child: GestureDetector(
                  onTap: () => _handleDelete(behavior['_id']),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEF4444), // Red for delete
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.delete_outline,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _handleDelete(String behaviorId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Record"),
        content: const Text("Are you sure you want to delete this record?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("CANCEL"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text("DELETE"),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final success = await ref.read(
          deleteBehaviorProvider(behaviorId).future,
        );
        if (success) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Record deleted successfully")),
            );
            ref.invalidate(studentBehaviorsProvider(widget.studentId));
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Failed to delete record")),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text("Error: $e")));
        }
      }
    }
  }
}
