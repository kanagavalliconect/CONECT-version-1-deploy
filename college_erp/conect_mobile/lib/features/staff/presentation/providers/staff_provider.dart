import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/staff_repository.dart';
import '../../data/models/staff_model.dart';

final staffRepositoryProvider = Provider<StaffRepository>((ref) {
  return StaffRepository();
});

final staffPageProvider = StateProvider<int>((ref) => 1);

// ─── STAFF LIST PROVIDER (paginated) ───
final staffListProvider = FutureProvider<StaffPaginatedResult>((ref) async {
  final page = ref.watch(staffPageProvider);
  final repo = ref.watch(staffRepositoryProvider);
  return repo.listStaff(page: page, take: 20);
});

// ─── STAFF STATS PROVIDER ───
final staffStatsProvider = FutureProvider<StaffStatsModel>((ref) async {
  final repo = ref.watch(staffRepositoryProvider);
  return repo.getStats();
});

// ─── LEAVE LIST PROVIDER ───
final staffLeaveListProvider =
    FutureProvider<List<StaffLeaveModel>>((ref) async {
  final repo = ref.watch(staffRepositoryProvider);
  return repo.listLeaves();
});

// ─── PAYROLL LIST PROVIDER ───
final staffPayrollListProvider =
    FutureProvider<List<StaffPayrollModel>>((ref) async {
  final repo = ref.watch(staffRepositoryProvider);
  return repo.listPayroll();
});

// ─── ATTENDANCE LIST PROVIDER ───
final staffAttendanceListProvider =
    FutureProvider<List<StaffAttendanceModel>>((ref) async {
  final repo = ref.watch(staffRepositoryProvider);
  return repo.listAttendance();
});
