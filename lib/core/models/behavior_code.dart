import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/teacher_provider.dart';

/// A numbered behavior code (client: "1 skipping, 2 fighting and so on").
class BehaviorCode {
  final int code;
  final String label;
  final String state;

  const BehaviorCode({
    required this.code,
    required this.label,
    required this.state,
  });

  String get display => '$code – $label';

  factory BehaviorCode.fromJson(Map<String, dynamic> json) => BehaviorCode(
    code: int.tryParse(json['code'].toString()) ?? 0,
    label: (json['label'] ?? '').toString(),
    state: (json['state'] ?? 'neutral').toString(),
  );

  /// Same list as the backend (constants/behaviorCodes.ts), used when offline.
  static const fallback = <BehaviorCode>[
    BehaviorCode(code: 1, label: 'Skipping class', state: 'negative'),
    BehaviorCode(code: 2, label: 'Fighting', state: 'negative'),
    BehaviorCode(code: 3, label: 'Disrespect', state: 'negative'),
    BehaviorCode(code: 4, label: 'Disrupting class', state: 'negative'),
    BehaviorCode(code: 5, label: 'Bullying', state: 'negative'),
    BehaviorCode(code: 6, label: 'Late to class', state: 'corrective'),
    BehaviorCode(code: 7, label: 'Phone / device misuse', state: 'corrective'),
    BehaviorCode(code: 8, label: 'Unprepared for class', state: 'corrective'),
    BehaviorCode(code: 9, label: 'Dress code', state: 'corrective'),
    BehaviorCode(code: 10, label: 'Great participation', state: 'positive'),
    BehaviorCode(code: 11, label: 'Helping others', state: 'positive'),
    BehaviorCode(code: 12, label: 'Excellent work', state: 'positive'),
    BehaviorCode(code: 13, label: 'Improved behavior', state: 'positive'),
    BehaviorCode(code: 99, label: 'Other', state: 'neutral'),
  ];
}

final behaviorCodesProvider = FutureProvider<List<BehaviorCode>>((ref) async {
  try {
    final response = await ref.read(apiClientProvider).get('/behavior/codes');
    final data = response.data is Map ? response.data['data'] : null;
    if (data is List && data.isNotEmpty) {
      return data
          .whereType<Map>()
          .map((item) => BehaviorCode.fromJson(Map<String, dynamic>.from(item)))
          .where((item) => item.code > 0)
          .toList();
    }
  } catch (_) {}
  return BehaviorCode.fallback;
});
