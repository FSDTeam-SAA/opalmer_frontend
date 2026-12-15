class TeacherClassModel {
  final String id;
  final String teacherId;
  final int grade;
  final String subject;
  final String? section;
  final String? schedule;

  /// School period (1-12); null when the teacher has not set one.
  final int? period;
  final int studentCount;
  final String attendance;
  final String performance;

  TeacherClassModel({
    required this.id,
    required this.teacherId,
    required this.grade,
    required this.subject,
    this.section,
    this.schedule,
    this.period,
    this.studentCount = 0,
    this.attendance = "0%",
    this.performance = "0%",
  });

  factory TeacherClassModel.fromJson(Map<String, dynamic> json) {
    final period = json['period'];
    return TeacherClassModel(
      id: json['_id'] ?? '',
      teacherId: json['teacherId'] is Map
          ? (json['teacherId']['_id'] ?? '')
          : (json['teacherId'] ?? ''),
      grade: json['grade'] ?? 0,
      subject: json['subject'] ?? '',
      section: json['section'],
      schedule: json['schedule'],
      period: period is num ? period.toInt() : int.tryParse('${period ?? ''}'),
    );
  }

  TeacherClassModel copyWith({
    int? studentCount,
    String? attendance,
    String? performance,
  }) {
    return TeacherClassModel(
      id: id,
      teacherId: teacherId,
      grade: grade,
      subject: subject,
      section: section,
      schedule: schedule,
      period: period,
      studentCount: studentCount ?? this.studentCount,
      attendance: attendance ?? this.attendance,
      performance: performance ?? this.performance,
    );
  }

  /// "Period 2", or null when no period is set.
  String? get periodLabel => period == null ? null : 'Period $period';

  /// Short name that tells same-subject classes apart:
  /// "Math · Gr 7 A · P2".
  String get shortLabel {
    final sec = section?.trim() ?? '';
    return [
      subject.isEmpty ? 'Class' : subject,
      'Gr $grade${sec.isEmpty ? '' : ' $sec'}',
      if (period != null) 'P$period',
    ].join(' · ');
  }

  static const _days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  /// Days from the schedule the class form writes ("Mon/Wed 9:00 AM - 9:50 AM").
  List<String> get scheduleDays {
    final first = schedule?.trim().split(RegExp(r'\s+')).first ?? '';
    return first.split('/').where(_days.contains).toList();
  }

  /// Start time in minutes after midnight, if the schedule has one.
  int? get startMinutes {
    final match = RegExp(
      r'(\d{1,2}):(\d{2})\s*([AaPp][Mm])?',
    ).firstMatch(schedule ?? '');
    if (match == null) return null;
    var hour = int.parse(match.group(1)!);
    final minute = int.parse(match.group(2)!);
    final half = match.group(3)?.toUpperCase();
    if (half == 'PM' && hour != 12) hour += 12;
    if (half == 'AM' && hour == 12) hour = 0;
    if (hour > 23 || minute > 59) return null;
    return hour * 60 + minute;
  }

  /// True when the schedule includes [day]'s weekday.
  bool meetsOn(DateTime day) => scheduleDays.contains(_days[day.weekday % 7]);

  /// Today's classes first (by start time, then period); then the rest in
  /// period order. Keeps the server order for ties.
  static List<TeacherClassModel> dayOrder(
    List<TeacherClassModel> classes, [
    DateTime? now,
  ]) {
    final today = now ?? DateTime.now();
    final indexed = classes.asMap().entries.toList();
    int rank(TeacherClassModel cls) => cls.meetsOn(today) ? 0 : 1;
    indexed.sort((a, b) {
      final byToday = rank(a.value) - rank(b.value);
      if (byToday != 0) return byToday;
      if (rank(a.value) == 0) {
        final byTime =
            (a.value.startMinutes ?? 9999) - (b.value.startMinutes ?? 9999);
        if (byTime != 0) return byTime;
      }
      final byPeriod = (a.value.period ?? 99) - (b.value.period ?? 99);
      if (byPeriod != 0) return byPeriod;
      return a.key - b.key;
    });
    return indexed.map((entry) => entry.value).toList();
  }
}
