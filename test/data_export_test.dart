import 'dart:convert';

import 'package:campusmate/core/constants/user_role.dart';
import 'package:campusmate/core/utils/data_export.dart';
import 'package:campusmate/data/models/assignment.dart';
import 'package:campusmate/data/models/attendance_record.dart';
import 'package:campusmate/data/models/course.dart';
import 'package:campusmate/data/models/grade_record.dart';
import 'package:campusmate/data/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the export is valid JSON with readable dates', () {
    final text = buildExportJson(
      profile: const UserProfile(
        uid: 'u1',
        name: 'Usman',
        email: 'usman@example.com',
        role: UserRole.student,
        department: 'Computer Science',
      ),
      courses: const [
        Course(
          id: 'c1',
          name: 'Data Structures',
          code: 'CS201',
          creditHours: 3,
          colorValue: 0xFF5A2A62,
          semester: 'Fall 2026',
        ),
      ],
      assignments: [
        Assignment(
          id: 'a1',
          courseId: 'c1',
          title: 'BST',
          dueAt: DateTime(2026, 10, 21, 23, 59),
          notificationId: 7,
        ),
      ],
      attendance: [
        AttendanceRecord(
          id: 'c1_2026-10-19',
          courseId: 'c1',
          date: DateTime(2026, 10, 19),
          status: AttendanceStatus.attended,
        ),
      ],
      grades: const [
        GradeRecord(
          id: 'g1',
          courseName: 'Data Structures',
          creditHours: 3,
          semester: 'Fall 2026',
          gradeLabel: 'A',
        ),
      ],
      exportedAt: DateTime(2026, 12, 10, 12, 0),
    );

    final data = jsonDecode(text) as Map<String, dynamic>;
    expect(data['profile']['name'], 'Usman');
    expect(data['profile']['department'], 'Computer Science');
    expect(data['courses'], hasLength(1));
    expect(data['assignments'][0]['dueAt'], startsWith('2026-10-21T23:59'));
    expect(data['attendance'][0]['date'], '2026-10-19');
    expect(data['attendance'][0]['status'], 'attended');
    expect(data['grades'][0]['gradeLabel'], 'A');
  });
}
