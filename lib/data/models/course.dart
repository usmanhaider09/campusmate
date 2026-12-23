import 'package:flutter/material.dart';

class Course {
  const Course({
    required this.id,
    required this.name,
    required this.code,
    required this.creditHours,
    required this.colorValue,
    required this.semester,
    this.teacher = '',
    this.days = const [],
    this.startTime,
    this.endTime,
    this.room = '',
    this.kind = kindUniversity,
  });

  /// A course of the student's university (counts in GPA).
  static const kindUniversity = 'university';

  /// A course outside the university (YouTube, Coursera...). It has no credit
  /// hours and is never counted in GPA.
  static const kindSelfStudy = 'selfStudy';

  final String id;
  final String name;
  final String code;
  final String teacher;
  final int creditHours;
  final int colorValue;
  final String semester;

  /// [kindUniversity] or [kindSelfStudy]. Older courses have no kind and are
  /// university courses.
  final String kind;

  /// Weekdays the class meets: 1 = Monday ... 7 = Sunday.
  final List<int> days;

  /// 24-hour "HH:mm" strings, e.g. "10:00".
  final String? startTime;
  final String? endTime;
  final String room;

  static const dayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const dayLong = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  Color get color => Color(colorValue);

  bool get isSelfStudy => kind == kindSelfStudy;

  /// Only university courses can be graded and counted in GPA.
  bool get countsForGpa => !isSelfStudy;

  /// Normalised code used to detect duplicates ("cs 201" and "CS 201").
  String get codeKey => code.trim().toUpperCase();

  bool get hasSchedule =>
      days.isNotEmpty && startTime != null && endTime != null;

  int? get startMinutes => _minutes(startTime);
  int? get endMinutes => _minutes(endTime);

  String get daysLabel {
    final sorted = [...days]..sort();
    return sorted.map((d) => dayShort[d - 1]).join(', ');
  }

  String get timeLabel =>
      (startTime != null && endTime != null) ? '$startTime–$endTime' : '';

  String get scheduleLabel =>
      hasSchedule ? '$daysLabel · $timeLabel' : 'No schedule set';

  /// The old plum default becomes the new blue; other colours are kept.
  static int _migrateColor(int? value) {
    if (value == null || value == 0xFF5A2A62) return 0xFF2F5BD3;
    return value;
  }

  static int? _minutes(String? value) {
    if (value == null) return null;
    final parts = value.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  factory Course.fromMap(String id, Map<String, dynamic> data) {
    final rawDays = (data['days'] as List?) ?? const [];
    return Course(
      id: id,
      name: (data['name'] as String?) ?? '',
      code: (data['code'] as String?) ?? '',
      teacher: (data['teacher'] as String?) ?? '',
      creditHours: (data['creditHours'] as num?)?.toInt() ?? 3,
      colorValue: _migrateColor((data['colorValue'] as num?)?.toInt()),
      semester: (data['semester'] as String?) ?? '',
      days: rawDays
          .whereType<num>()
          .map((e) => e.toInt())
          .where((d) => d >= 1 && d <= 7)
          .toList(),
      startTime: data['startTime'] as String?,
      endTime: data['endTime'] as String?,
      room: (data['room'] as String?) ?? '',
      kind: data['kind'] == kindSelfStudy ? kindSelfStudy : kindUniversity,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'code': code,
    'codeKey': codeKey,
    'teacher': teacher,
    'creditHours': creditHours,
    'colorValue': colorValue,
    'semester': semester,
    'days': days,
    'startTime': startTime,
    'endTime': endTime,
    'room': room,
    'kind': kind,
  };
}
