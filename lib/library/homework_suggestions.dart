import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/providers/teacher_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';

import 'library_api.dart';
import 'library_widgets.dart';

/// Published resources that fit the homework being written. The teacher
/// decides which links to attach; nothing is added on its own.
class HomeworkSuggestions extends ConsumerStatefulWidget {
  final String classId;

  /// Title, AI prompt and instructions as they are when the button is used.
  final String Function() text;
  final List<String> Function() standards;
  final ValueChanged<LibraryResource> onAdd;
  final bool Function(LibraryResource resource) isAdded;
  const HomeworkSuggestions({
    super.key,
    required this.classId,
    required this.text,
    required this.standards,
    required this.onAdd,
    required this.isAdded,
  });

  @override
  ConsumerState<HomeworkSuggestions> createState() =>
      HomeworkSuggestionsState();
}

class HomeworkSuggestionsState extends ConsumerState<HomeworkSuggestions> {
  List<LibraryResource>? _found;
  bool _busy = false;
  String? _message;

  Future<void> find() async {
    final text = widget.text().trim();
    if (text.isEmpty) {
      setState(() => _message = 'Write a title or instructions first.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final classes = await ref.read(teacherClassesProvider.future);
      final cls = classes
          .where((item) => item.id == widget.classId)
          .firstOrNull;
      final found = await ref
          .read(libraryApiProvider)
          .suggest(
            text: text,
            subject: cls?.subject ?? '',
            grade: '${cls?.grade ?? ''}',
            standards: widget.standards(),
          );
      if (!mounted) return;
      setState(() {
        _found = found;
        _message = found.isEmpty
            ? 'No matching resources in the library yet.'
            : null;
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = ApiClient.errorMessage(
            error,
            fallback: 'Could not look for resources. Try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(
        key: const ValueKey('find-resources'),
        onPressed: _busy ? null : find,
        icon: const Icon(Icons.local_library_outlined),
        label: Text(_busy ? 'Looking…' : 'Find matching resources'),
      ),
      if (_message != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_message!, style: const TextStyle(fontSize: 13)),
        ),
      const SizedBox(height: 8),
      for (final resource in _found ?? const <LibraryResource>[])
        LibraryResourceTile(
          resource,
          footer: resource.links.isEmpty
              ? const Text(
                  'No link to attach. Students find it under Resources.',
                  style: TextStyle(fontSize: 12),
                )
              : null,
          trailing: resource.links.isEmpty
              ? null
              : TextButton(
                  onPressed: widget.isAdded(resource)
                      ? null
                      : () => widget.onAdd(resource),
                  child: Text(widget.isAdded(resource) ? 'Added' : 'Add'),
                ),
        ),
    ],
  );
}
