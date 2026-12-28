import 'package:material_ui/material_ui.dart';

final roleNavigation = RoleNavigation();

/// Keeps the existing dashboard route and returns through normal pop guards.
class RoleNavigation extends NavigatorObserver {
  final changed = ValueNotifier<int>(0);
  final List<Route<dynamic>> _routes = [];
  Object? _owner;
  Route<dynamic>? _shell;
  String? role;
  VoidCallback? _selectHome;
  ValueChanged<int>? _selectTab;
  bool _returning = false;

  bool get available => _shell != null && _routes.contains(_shell);

  /// The role dashboard route (bottom bar visible) while a shell is attached.
  Route<dynamic>? get shellRoute => _shell;

  /// Whether the shell can switch tabs from a pushed page (the "Menu" action).
  bool get canSelectTabs => available && _selectTab != null;
  bool get dialogOpen => _routes.isNotEmpty && _routes.last is PopupRoute;

  void _notify() => WidgetsBinding.instance.addPostFrameCallback((_) {
    changed.value++;
  });

  void attach(
    Object owner,
    Route<dynamic> route,
    String value,
    VoidCallback select, {
    ValueChanged<int>? selectTab,
  }) {
    _owner = owner;
    _shell = route;
    role = value;
    _selectHome = select;
    _selectTab = selectTab;
    _notify();
  }

  void detach(Object owner) {
    if (_owner != owner) return;
    _owner = null;
    _shell = null;
    _selectHome = null;
    _selectTab = null;
    role = null;
    _notify();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute == null) _routes.clear();
    _routes.add(route);
    _notify();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _notify();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _notify();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = _routes.indexOf(oldRoute!);
    if (index >= 0 && newRoute != null) _routes[index] = newRoute;
    _notify();
  }

  Future<void> goHome() async {
    if (_returning || !available || dialogOpen) return;
    _returning = true;
    final shell = _shell;
    final nav = navigator!;
    try {
      if (_routes.last != shell) {
        final leave = await showDialog<bool>(
          context: nav.context,
          builder: (context) => AlertDialog(
            title: const Text('Return to Home?'),
            content: const Text(
              'Unsaved changes on open pages may be lost. Save your work before returning home.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Stay here'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Go Home'),
              ),
            ],
          ),
        );
        if (leave != true) return;
      }
      while (available && _shell == shell && _routes.last != shell) {
        final top = _routes.last;
        if (!await nav.maybePop()) return;
        // A PopScope may consume the pop without removing its route.
        if (_routes.last == top) return;
      }
      if (available && _shell == shell) _selectHome?.call();
    } finally {
      _returning = false;
    }
  }

  /// Jumps straight to a section from any pushed page: closes the open pages
  /// (each still honours its own PopScope, e.g. an assessment in progress),
  /// then selects the dashboard [tab] or opens [page] on top of the dashboard.
  /// Returns false when a page refused to close.
  Future<bool> goTo({int? tab, Widget? page}) async {
    assert((tab == null) != (page == null));
    if (_returning || !available || dialogOpen) return false;
    _returning = true;
    final shell = _shell;
    final nav = navigator!;
    try {
      while (available && _shell == shell && _routes.last != shell) {
        final top = _routes.last;
        if (!await nav.maybePop()) return false;
        if (_routes.last == top) return false;
      }
      if (!available || _shell != shell) return false;
      if (tab != null) {
        final selectTab = _selectTab;
        if (selectTab != null) {
          selectTab(tab);
        } else if (tab == 0) {
          _selectHome?.call();
        }
      } else {
        nav.push(MaterialPageRoute<void>(builder: (_) => page!));
      }
      return true;
    } finally {
      _returning = false;
    }
  }
}
