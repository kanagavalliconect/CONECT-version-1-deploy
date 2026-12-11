import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

class StudentDashboardData {
  final Map<String, dynamic> student;
  final Map<String, dynamic> attendance;
  final Map<String, dynamic> fees;
  final Map<String, dynamic> homework;
  final Map<String, dynamic> exams;

  const StudentDashboardData({
    required this.student,
    required this.attendance,
    required this.fees,
    required this.homework,
    required this.exams,
  });

  factory StudentDashboardData.fromJson(Map<String, dynamic> json) {
    return StudentDashboardData(
      student: Map<String, dynamic>.from(json['student'] ?? {}),
      attendance: Map<String, dynamic>.from(json['attendance'] ?? {}),
      fees: Map<String, dynamic>.from(json['fees'] ?? {}),
      homework: Map<String, dynamic>.from(json['homework'] ?? {}),
      exams: Map<String, dynamic>.from(json['exams'] ?? {}),
    );
  }

  String get studentName => student['name']?.toString() ?? 'Student';
  String get className =>
      student['classRoom']?['name']?.toString() ?? 'Class not assigned';
  String get section => student['classRoom']?['section']?.toString() ?? '';
  String get rollNo => student['rollNo']?.toString() ?? '—';
  String get admissionNo => student['admissionNo']?.toString() ?? '—';

  int get attendancePercentage =>
      (attendance['percentage'] as num?)?.toInt() ?? 0;

  double get pendingFees => (fees['pendingAmount'] as num?)?.toDouble() ?? 0;

  int get pendingHomework => (homework['pendingCount'] as num?)?.toInt() ?? 0;

  int get upcomingExams => (exams['upcomingCount'] as num?)?.toInt() ?? 0;

  List<Map<String, dynamic>> get examItems {
    final items = exams['items'] as List? ?? [];
    return items.map((item) => Map<String, dynamic>.from(item)).toList();
  }
}

class StudentTimetableData {
  final Map<String, dynamic>? classRoom;
  final int? dayOfWeek;
  final List<int> workingDays;
  final List<Map<String, dynamic>> items;

  const StudentTimetableData({
    required this.classRoom,
    required this.dayOfWeek,
    this.workingDays = const [],
    required this.items,
  });

  factory StudentTimetableData.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List? ?? [];

    return StudentTimetableData(
      classRoom: json['classRoom'] == null
          ? null
          : Map<String, dynamic>.from(json['classRoom']),
      dayOfWeek: (json['dayOfWeek'] as num?)?.toInt(),
      workingDays: ((json['workingDays'] as List?) ?? const [])
          .whereType<num>()
          .map((value) => value.toInt())
          .toList(),
      items: rawItems.map((item) => Map<String, dynamic>.from(item)).toList(),
    );
  }
}

final studentDashboardProvider =
    FutureProvider<StudentDashboardData>((ref) async {
  final response = await DioClient.instance.client.get(
    '/campus/student-dashboard',
  );

  final data = Map<String, dynamic>.from(response.data as Map);
  return StudentDashboardData.fromJson(data);
});

final studentTimetableProvider =
    FutureProvider<StudentTimetableData>((ref) async {
  final response = await DioClient.instance.client.get(
    '/campus/student/timetable',
  );

  final data = Map<String, dynamic>.from(response.data as Map);
  return StudentTimetableData.fromJson(data);
});

final studentTimetableForDayProvider =
    FutureProvider.family<StudentTimetableData, int>((ref, dayOfWeek) async {
  final response = await DioClient.instance.client.get(
    '/campus/student/timetable',
    queryParameters: {'dayOfWeek': dayOfWeek},
  );

  final data = Map<String, dynamic>.from(response.data as Map);
  return StudentTimetableData.fromJson(data);
});

final studentTimetableWeekProvider =
    FutureProvider<StudentTimetableData>((ref) async {
  final response = await DioClient.instance.client.get(
    '/campus/student/timetable/week',
  );
  return StudentTimetableData.fromJson(
    Map<String, dynamic>.from(response.data as Map),
  );
});
