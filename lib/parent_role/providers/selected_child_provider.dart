import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:opalmer_education/core/constants/api_constants.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/parent_role/ChildsProfilesScreen/models/child_profile.dart';
import 'parent_children_provider.dart';

/// Children linked to the signed-in parent (GET /parent/child/parent/:id).
///
/// Reloads when the parent links/unlinks a child or a realtime event bumps
/// [parentChildrenRevisionProvider]; the previous list stays visible while it
/// refreshes.
final linkedChildrenProvider = FutureProvider<List<ChildProfile>>((ref) async {
  ref.watch(parentChildrenRevisionProvider);
  final user = ref.watch(authStateProvider);
  if (user == null || user.id.isEmpty || user.type != 'parent') {
    return const [];
  }
  final response = await ApiClient().get(
    ApiConstants.childrenByParent(user.id),
  );
  final body = response.data;
  final List relations = (body is Map && body['data'] is Map)
      ? (body['data']['children'] as List? ?? const [])
      : const [];
  return relations
      .map((rel) {
        if (rel is! Map) return null;
        final child = rel['childId'];
        if (child is! Map) return null;
        return ChildProfile.fromJson(
          Map<String, dynamic>.from(child),
          relationId: rel['_id']?.toString(),
        );
      })
      .whereType<ChildProfile>()
      .where((child) => (child.mongoId ?? '').isNotEmpty)
      .toList();
});

/// The persisted id of the child the parent is looking at.
@immutable
class SelectedChildState {
  /// False until the saved id has been read from storage.
  final bool restored;
  final String? childId;
  const SelectedChildState({this.restored = false, this.childId});
}

class SelectedChildController extends StateNotifier<SelectedChildState> {
  SelectedChildController(this._parentId) : super(const SelectedChildState()) {
    _restore();
  }

  static const _storage = FlutterSecureStorage();
  final String? _parentId;

  String get _key => 'parent_selected_child_${_parentId ?? 'anon'}';

  Future<void> _restore() async {
    String? saved;
    if (_parentId != null && _parentId.isNotEmpty) {
      try {
        saved = await _storage.read(key: _key);
      } catch (e) {
        debugPrint('Selected child restore failed: $e');
      }
    }
    if (!mounted) return;
    // A selection made while restoring wins over the stored value.
    state = SelectedChildState(restored: true, childId: state.childId ?? saved);
  }

  /// Selects [childId] for every parent screen and remembers it.
  Future<void> select(String childId) async {
    if (childId.isEmpty) return;
    if (state.childId == childId && state.restored) return;
    state = SelectedChildState(restored: state.restored, childId: childId);
    if (_parentId == null || _parentId.isEmpty) return;
    try {
      await _storage.write(key: _key, value: childId);
    } catch (e) {
      debugPrint('Selected child save failed: $e');
    }
  }
}

/// Raw selection (id + restore flag). Prefer [selectedChildProvider].
final selectedChildIdProvider =
    StateNotifierProvider<SelectedChildController, SelectedChildState>((ref) {
      final parentId = ref.watch(authStateProvider.select((u) => u?.id));
      return SelectedChildController(parentId);
    });

/// The child every parent screen shows. A saved id that is no longer linked
/// is ignored; with exactly one child that child is selected automatically.
final selectedChildProvider = Provider<ChildProfile?>((ref) {
  final children = ref.watch(linkedChildrenProvider).valueOrNull ?? const [];
  final selection = ref.watch(selectedChildIdProvider);
  if (children.isEmpty) return null;
  for (final child in children) {
    if (child.mongoId == selection.childId) return child;
  }
  if (children.length == 1) return children.first;
  return null;
});

/// Id of [selectedChildProvider], or '' when none.
final selectedChildIdValueProvider = Provider<String>(
  (ref) => ref.watch(selectedChildProvider)?.mongoId ?? '',
);

/// True when the parent has several children and none is chosen yet, so the
/// "Select student" screen must be shown before Home.
final parentNeedsChildSelectionProvider = Provider<bool>((ref) {
  final selection = ref.watch(selectedChildIdProvider);
  final children = ref.watch(linkedChildrenProvider).valueOrNull;
  if (!selection.restored || children == null) return false;
  return children.length > 1 && ref.watch(selectedChildProvider) == null;
});

/// Set when a parent with no students taps "I'll do this later" on the first
/// sign-in Link Student screen. Resets on sign-out/sign-in.
final parentLinkPromptDismissedProvider = StateProvider<bool>((ref) {
  ref.watch(authStateProvider.select((u) => u?.id));
  return false;
});

/// True when a signed-in parent has no linked students yet (and did not skip),
/// so the parent shell shows the Link Student form before Home.
final parentNeedsFirstLinkProvider = Provider<bool>((ref) {
  if (ref.watch(authStateProvider.select((u) => u?.type)) != 'parent') {
    return false;
  }
  if (ref.watch(parentLinkPromptDismissedProvider)) return false;
  final children = ref.watch(linkedChildrenProvider);
  return children.hasValue &&
      !children.hasError &&
      (children.valueOrNull?.isEmpty ?? false);
});
