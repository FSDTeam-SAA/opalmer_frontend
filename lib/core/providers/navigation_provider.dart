import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/providers/auth_provider.dart';

/// Provider to manage the current selected tab index for the student dashboard.
/// 0: Home, 1: Assignments, 2: Grades, 3: Messages, 4: More.
/// Starts again at Home whenever a different user signs in.
final studentTabIndexProvider = StateProvider<int>((ref) {
  ref.watch(authStateProvider.select((user) => user?.id));
  return 0;
});

/// Provider to manage the current selected tab index for the teacher dashboard.
/// 0: Home, 1: Classes, 2: Assignments, 3: Grades, 4: More (tool menu).
/// The header menu still opens the same tools in a drawer.
final teacherTabIndexProvider = StateProvider<int>((ref) {
  ref.watch(authStateProvider.select((user) => user?.id));
  return 0;
});
