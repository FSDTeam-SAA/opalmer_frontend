import 'package:opalmer_education/core/services/resource_content_service.dart';

class LearningTipSection {
  final String title;
  final String? description;
  final List<String>? bulletPoints;
  final List<String>? imageUrls;
  final String? footerText;

  const LearningTipSection({
    required this.title,
    this.description,
    this.bulletPoints,
    this.imageUrls,
    this.footerText,
  });

  factory LearningTipSection.fromJson(Map<String, dynamic> json) {
    return LearningTipSection(
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      bulletPoints: (json['bulletPoints'] as List?)
          ?.map((item) => item.toString())
          .toList(),
      imageUrls: (json['imageUrls'] as List?)
          ?.map((item) => item.toString())
          .toList(),
      footerText: json['footerText'] as String?,
    );
  }
}

class LearningTip {
  final String id;
  final String title;
  final String imageUrl;
  final String? description;
  final List<LearningTipSection>? sections;

  /// The tip's date (new tips: chosen/auto-filled; old tips: creation date).
  final DateTime? date;

  /// Videos (YouTube) and other links / educational resources.
  final List<ResourceLink> links;

  /// PDFs, photos/screenshots and Word documents.
  final List<ResourceAttachment> files;

  /// The author (teacher, administrator or admin).
  final String authorId;

  const LearningTip({
    this.id = '',
    required this.title,
    required this.imageUrl,
    this.description,
    this.sections,
    this.date,
    this.links = const [],
    this.files = const [],
    this.authorId = '',
  });

  factory LearningTip.fromJson(Map<String, dynamic> json) {
    final imgList = (json['img'] as List?)?.map((e) => e.toString()).toList();
    final hero = (json['imageUrl'] as String?)?.trim().isNotEmpty == true
        ? json['imageUrl'] as String
        : (imgList != null && imgList.isNotEmpty ? imgList.first : '');
    final rawSections = json['sections'] as List?;
    final author = json['administratorId'];
    return LearningTip(
      id: json['_id']?.toString() ?? '',
      title: json['title'] as String? ?? '',
      imageUrl: hero,
      description: json['description'] as String?,
      sections: rawSections
          ?.whereType<Map>()
          .map((s) => LearningTipSection.fromJson(Map<String, dynamic>.from(s)))
          .toList(),
      date: DateTime.tryParse(
        (json['tipDate'] ?? json['created_at'] ?? json['createdAt'] ?? '')
            .toString(),
      )?.toLocal(),
      links: ResourceLink.listFrom(json['links']),
      files: ResourceAttachment.listFrom(json['files']),
      authorId: (author is Map ? author['_id'] : author)?.toString() ?? '',
    );
  }

  bool get hasVideo => links.any((link) => link.isYoutube);
}
