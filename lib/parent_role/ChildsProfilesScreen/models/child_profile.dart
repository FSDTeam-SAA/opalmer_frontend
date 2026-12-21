import 'package:material_ui/material_ui.dart';
import 'package:opalmer_education/core/theme/app_colors.dart';

class ChildProfile {
  final String? relationId;
  final String? mongoId; // Mongo ObjectId for API endpoints that use findById
  final String? studentId;

  /// School-issued student ID (`Id` from the API); shown next to the name.
  final String? schoolId;
  final String name;
  final String gradeAge;
  final double progress;
  final bool hasProgress;
  final String tagText;
  final Color tagColor;
  final Color barColor;
  final Color leftBorderColor;
  final String imageUrl;

  const ChildProfile({
    this.relationId,
    this.mongoId,
    this.studentId,
    this.schoolId,
    required this.name,
    required this.gradeAge,
    required this.progress,
    this.hasProgress = true,
    required this.tagText,
    required this.tagColor,
    required this.barColor,
    required this.leftBorderColor,
    required this.imageUrl,
  });

  factory ChildProfile.fromJson(
    Map<String, dynamic> json, {
    String? relationId,
  }) {
    final hasProgress = json['progress'] is num;
    double prog = hasProgress
        ? (json['progress'] as num).toDouble().clamp(0.0, 1.0)
        : 0;
    String tag = hasProgress
        ? (json['tagText'] ?? 'Evaluating')
        : 'Awaiting grades';

    // Auto-map colors based on tagText
    Color tColor = const Color(0xFF4CB07D);
    Color lBorderColor = const Color(0xFF4CB07D);

    if (tag == "Excellent") {
      tColor = const Color(0xFF4CB07D);
      lBorderColor = const Color(0xFF4CB07D);
    } else if (tag == "Good") {
      tColor = const Color(0xFFF4B84F);
      lBorderColor = const Color(0xFFF4B84F);
    } else if (tag == "Fair") {
      tColor = const Color(0xFFE91E63);
      lBorderColor = const Color(0xFFE91E63);
    } else {
      tColor = Colors.grey;
      lBorderColor = Colors.grey;
    }

    return ChildProfile(
      relationId: relationId,
      mongoId: json['_id']?.toString(),
      studentId: json['Id'] ?? json['_id'],
      schoolId: (json['Id']?.toString().trim().isNotEmpty ?? false)
          ? json['Id'].toString().trim()
          : null,
      name: json['username'] ?? 'Unknown',
      gradeAge:
          'Grade ${json['gradeLevel'] ?? 'N/A'} - Age ${json['age'] ?? 'N/A'}',
      progress: prog,
      hasProgress: hasProgress,
      tagText: tag,
      tagColor: tColor,
      barColor: AppColors.primaryMid,
      leftBorderColor: lBorderColor,
      imageUrl: json['avatar'] is String
          ? json['avatar'] as String
          : (json['avatar'] is Map &&
                json['avatar']['url'] != null &&
                json['avatar']['url'].toString().isNotEmpty)
          ? json['avatar']['url']
          : '',
    );
  }
}

// Dummy data to use across screens
final List<ChildProfile> mockChildProfiles = [
  ChildProfile(
    name: "Mia Johnson",
    gradeAge: "Grade 6 - Age 12",
    progress: 0.93,
    tagText: "Excellent",
    tagColor: const Color(0xFF4CB07D),
    barColor: AppColors.primaryMid,
    leftBorderColor: const Color(0xFF4CB07D),
    imageUrl: "",
  ),
  ChildProfile(
    name: "Alex Johnson",
    gradeAge: "Grade 4 - Age 10",
    progress: 0.85,
    tagText: "Good",
    tagColor: const Color(0xFFF4B84F),
    barColor: AppColors.primaryMid,
    leftBorderColor: const Color(0xFFF4B84F),
    imageUrl: "",
  ),
  ChildProfile(
    name: "Mia Johnson",
    gradeAge: "Grade 6 - Age 12",
    progress: 0.93,
    tagText: "Excellent",
    tagColor: const Color(0xFF4CB07D),
    barColor: AppColors.primaryMid,
    leftBorderColor: const Color(0xFF3892A8),
    imageUrl: "",
  ),
];
