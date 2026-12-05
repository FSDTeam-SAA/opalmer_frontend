import 'dart:async';
import 'package:flutter/widgets.dart';

/// Every `dataChanged` socket event is re-broadcast here so plain
/// StatefulWidgets (not only Riverpod providers) can reload in real time.
/// Client requirement: what a teacher enters, the parent sees immediately.
class RealtimeBus {
  RealtimeBus._();

  static final StreamController<Map<String, dynamic>> _controller =
      StreamController<Map<String, dynamic>>.broadcast();

  static Stream<Map<String, dynamic>> get events => _controller.stream;

  static void publish(Map<String, dynamic> event) {
    if (!_controller.isClosed) _controller.add(event);
  }
}

/// Mix into a State to reload when matching realtime events arrive.
/// Bursts (e.g. attendance for a whole class) collapse into one reload.
mixin RealtimeRefresh<T extends StatefulWidget> on State<T> {
  StreamSubscription<Map<String, dynamic>>? _realtimeSub;
  Timer? _realtimeDebounce;

  /// Event types this screen cares about; empty means every type.
  Set<String> get realtimeTypes => const {};

  /// Only events about this student (null = any student).
  String? get realtimeStudentId => null;

  /// Called after matching events, at most once per short burst.
  void onRealtimeChange();

  @override
  void initState() {
    super.initState();
    _realtimeSub = RealtimeBus.events.listen(_handleRealtime);
  }

  void _handleRealtime(Map<String, dynamic> event) {
    final type = event['type']?.toString().toLowerCase() ?? '';
    if (type == 'message') return;
    if (realtimeTypes.isNotEmpty && !realtimeTypes.contains(type)) return;
    final studentId = realtimeStudentId;
    final eventStudent = event['studentId']?.toString();
    if (studentId != null &&
        eventStudent != null &&
        eventStudent.isNotEmpty &&
        eventStudent != studentId) {
      return;
    }
    _realtimeDebounce?.cancel();
    _realtimeDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) onRealtimeChange();
    });
  }

  @override
  void dispose() {
    _realtimeDebounce?.cancel();
    _realtimeSub?.cancel();
    super.dispose();
  }
}
