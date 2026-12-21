import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:opalmer_education/core/constants/api_constants.dart';
import 'package:opalmer_education/core/services/api_client.dart';
import 'package:opalmer_education/parent_role/providers/parent_children_provider.dart';

List<Map<String, dynamic>> _listOf(dynamic body) {
  final data = body is Map ? body['data'] : null;
  final list = data is List
      ? data
      : (data is Map && data['items'] is List ? data['items'] as List : null);
  return (list ?? const [])
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

Future<List<Map<String, dynamic>>> _feed(String path, String studentId) async {
  final response = await ApiClient().get(
    path,
    queryParameters: {if (studentId.isNotEmpty) 'studentId': studentId},
  );
  return _listOf(response.data);
}

/// GET /feed/announcements?studentId= (newest first).
final studentAnnouncementsProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, studentId) {
      ref.watch(parentChildrenRevisionProvider);
      return _feed(ApiConstants.feedAnnouncements, studentId);
    });

/// GET /feed/homework-help?studentId=
final studentHomeworkHelpProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, studentId) {
      ref.watch(parentChildrenRevisionProvider);
      return _feed(ApiConstants.feedHomeworkHelp, studentId);
    });

/// GET /feed/resources?studentId=
final studentResourcesProvider = FutureProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, studentId) {
      ref.watch(parentChildrenRevisionProvider);
      return _feed(ApiConstants.feedResources, studentId);
    });
