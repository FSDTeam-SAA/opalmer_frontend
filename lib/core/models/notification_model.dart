class NotificationModel {
  final String id;
  final String to;
  final String message;
  final String type;

  /// Normalized deep-link kind from the server (grade|homework|message|
  /// announcement|attendance|behavior|quiz|resource|other); null on old rows.
  final String? category;
  final String? refId;
  final String? studentId;

  /// Class the notification is about, when the server sent one.
  final String? classId;
  final bool isViewed;
  final DateTime? createdAt;

  const NotificationModel({
    required this.id,
    required this.to,
    required this.message,
    required this.type,
    this.category,
    this.refId,
    this.studentId,
    this.classId,
    required this.isViewed,
    this.createdAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      to: (json['to'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      type: (json['type'] ?? 'general').toString(),
      category: json['category']?.toString(),
      // `referenceId` is the id of the thing (contract §6); legacy rows use `id`.
      refId: _idOf(json['referenceId']) ?? _idOf(json['id']),
      studentId: _idOf(json['studentId']),
      classId: _idOf(json['classId']),
      isViewed: json['isViewed'] == true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  NotificationModel copyWith({bool? isViewed}) {
    return NotificationModel(
      id: id,
      to: to,
      message: message,
      type: type,
      category: category,
      refId: refId,
      studentId: studentId,
      classId: classId,
      isViewed: isViewed ?? this.isViewed,
      createdAt: createdAt,
    );
  }

  /// Id from a raw value or a populated `{ _id }` object.
  static String? _idOf(dynamic value) {
    final id = value is Map ? value['_id'] ?? value['id'] : value;
    final text = id?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  /// Human-friendly title derived from notification type.
  String get title {
    switch (type.toLowerCase()) {
      case 'quiz':
        return 'New Assessment';
      case 'quiz_result':
      case 'grade':
      case 'assignment_grade':
        return 'New Grades Posted';
      case 'homework':
        return 'New Homework';
      case 'lesson':
        return 'New Lesson';
      case 'attendance':
        return 'Attendance Update';
      case 'behavior':
        return 'Behavior Update';
      case 'message':
        return 'New Message';
      case 'schedule':
        return "Today's Schedule";
      case 'exam':
        return 'Upcoming Exam';
      case 'announcement':
      case 'admin_announcement':
        return 'Announcement';
      case 'academicdocument':
      case 'academic_document':
        return 'Academic Document';
      case 'homework_help':
        return 'Homework Help';
      case 'resource':
        return 'New Resource';
      case 'submission':
        return 'Assignment Submitted';
      case 'class':
        return 'Class Update';
      default:
        return 'Notification';
    }
  }
}
