
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/teacher_attendance_repository.dart';

final teacherAttendanceRepositoryProvider =
    Provider<TeacherAttendanceRepository>((ref) {
  return TeacherAttendanceRepository();
});

final teacherSelfAttendanceProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) {
  return ref.read(teacherAttendanceRepositoryProvider).getSelfAttendance();
});

// Key format: classRoomId::YYYY-MM-DD
final teacherAttendanceProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, key) async {
  final parts = key.split('::');
  if (parts.length != 2) {
    throw Exception('Invalid attendance request');
  }

  return ref.read(teacherAttendanceRepositoryProvider).getAttendance(
        classRoomId: parts[0],
        date: parts[1],
      );
});

// Key format: classRoomId::YYYY-MM
final teacherAttendanceHistoryProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, key) async {
  final parts = key.split('::');
  if (parts.length != 2) {
    throw Exception('Invalid attendance history request');
  }

  return ref
      .read(teacherAttendanceRepositoryProvider)
      .getAttendanceHistory(
        classRoomId: parts[0],
        month: parts[1],
      );
});
