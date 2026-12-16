import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/attendance_models.dart';
import '../../data/repositories/attendance_repository.dart';

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceRepository();
});

final attendanceDashboardProvider =
    FutureProvider.autoDispose<AttendanceDashboardModel>((ref) async {
  return ref.watch(attendanceRepositoryProvider).dashboard();
});

class TeacherAttendanceFilter {
  final DateTime date;
  final String session;
  final String? teacherId;
  final String? department;

  const TeacherAttendanceFilter({
    required this.date,
    this.session = 'MORNING',
    this.teacherId,
    this.department,
  });

  @override
  bool operator ==(Object other) =>
      other is TeacherAttendanceFilter &&
      other.date.year == date.year &&
      other.date.month == date.month &&
      other.date.day == date.day &&
      other.session == session &&
      other.teacherId == teacherId &&
      other.department == department;

  @override
  int get hashCode =>
      Object.hash(date.year, date.month, date.day, session, teacherId, department);
}

final teacherRecordsProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, TeacherAttendanceFilter>((ref, filter) {
  final timer = Timer.periodic(const Duration(seconds: 20), (_) {
    ref.invalidateSelf();
  });
  ref.onDispose(timer.cancel);
  return ref.watch(attendanceRepositoryProvider).teacherRecords(
        date: filter.date,
        session: filter.session,
        teacherId: filter.teacherId,
        department: filter.department,
      );
});

final attendanceCorrectionsProvider =
    FutureProvider.autoDispose<List<CorrectionLogModel>>((ref) async {
  return ref.watch(attendanceRepositoryProvider).corrections();
});

class DailyAttendanceParams {
  final String classRoomId;
  final DateTime date;
  final String session;
  const DailyAttendanceParams({
    required this.classRoomId,
    required this.date,
    this.session = 'MORNING',
  });

  @override
  bool operator ==(Object other) =>
      other is DailyAttendanceParams &&
      other.classRoomId == classRoomId &&
      other.date.year == date.year &&
      other.date.month == date.month &&
      other.date.day == date.day &&
      other.session == session;

  @override
  int get hashCode =>
      Object.hash(classRoomId, date.year, date.month, date.day, session);
}

final dailyAttendanceProvider = FutureProvider.autoDispose
    .family<DailyAttendanceModel, DailyAttendanceParams>((ref, p) async {
  return ref
      .watch(attendanceRepositoryProvider)
      .daily(
        classRoomId: p.classRoomId,
        date: p.date,
        session: p.session,
      );
});

class MonthlyParams {
  final String classRoomId;
  final String month; // "2026-11"
  const MonthlyParams({required this.classRoomId, required this.month});

  @override
  bool operator ==(Object other) =>
      other is MonthlyParams &&
      other.classRoomId == classRoomId &&
      other.month == month;

  @override
  int get hashCode => classRoomId.hashCode ^ month.hashCode;
}

final monthlyAttendanceProvider = FutureProvider.autoDispose
    .family<MonthlyAttendanceModel, MonthlyParams>((ref, p) async {
  return ref
      .watch(attendanceRepositoryProvider)
      .monthly(classRoomId: p.classRoomId, month: p.month);
});
