import 'package:cloud_firestore/cloud_firestore.dart';

/// A course that belongs to a university (created by its admin), as opposed
/// to a student's personal course copy.
class MasterCourse {
  const MasterCourse({
    required this.id,
    required this.universityId,
    required this.name,
    required this.code,
    required this.creditHours,
    required this.semester,
    this.department = '',
    this.teacherId,
    this.teacherName = '',
    this.days = const [],
    this.startTime,
    this.endTime,
    this.room = '',
    this.isActive = true,
  });

  final String id;
  final String universityId;
  final String name;
  final String code;
  final int creditHours;
  final String semester;
  final String department;

  /// uid of the assigned teacher, or null while nobody is assigned.
  final String? teacherId;

  /// Copied from the teacher's profile so students can see it without
  /// being able to read the teacher's account.
  final String teacherName;

  /// 1 = Monday ... 7 = Sunday.
  final List<int> days;
  final String? startTime;
  final String? endTime;
  final String room;
  final bool isActive;

  static const dayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  String get codeKey => code.trim().toUpperCase();

  bool get hasSchedule =>
      days.isNotEmpty && startTime != null && endTime != null;

  String get scheduleLabel {
    if (!hasSchedule) return 'No class times yet';
    final sorted = [...days]..sort();
    final names = sorted.map((d) => dayShort[d - 1]).join(' ');
    return '$names · $startTime-$endTime';
  }

  factory MasterCourse.fromMap(String id, Map<String, dynamic> data) {
    return MasterCourse(
      id: id,
      universityId: (data['universityId'] as String?) ?? '',
      name: (data['name'] as String?) ?? '',
      code: (data['code'] as String?) ?? '',
      creditHours: (data['creditHours'] as num?)?.toInt() ?? 3,
      semester: (data['semester'] as String?) ?? '',
      department: (data['department'] as String?) ?? '',
      teacherId: data['teacherId'] as String?,
      teacherName: (data['teacherName'] as String?) ?? '',
      days:
          (data['days'] as List?)?.map((e) => (e as num).toInt()).toList() ??
          const [],
      startTime: data['startTime'] as String?,
      endTime: data['endTime'] as String?,
      room: (data['room'] as String?) ?? '',
      isActive: (data['isActive'] as bool?) ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
    'universityId': universityId,
    'name': name,
    'code': code,
    'codeKey': codeKey,
    'creditHours': creditHours,
    'semester': semester,
    'department': department,
    'teacherId': teacherId,
    'teacherName': teacherName,
    'days': days,
    'startTime': startTime,
    'endTime': endTime,
    'room': room,
    'isActive': isActive,
    'updatedAt': FieldValue.serverTimestamp(),
  };
}
