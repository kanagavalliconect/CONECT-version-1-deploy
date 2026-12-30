import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/lesson_plan_model.dart';
import '../repository/lesson_plan_repository.dart';

final lessonPlanRepositoryProvider = Provider<LessonPlanRepository>((ref) {
  return LessonPlanRepository();
});

// ─── LIST STATE NOTIFIER ───

class LessonPlanListState {
  final List<LessonPlanModel> items;
  final bool isLoading;
  final bool isRefreshing;
  final String? error;
  final int total;
  final int page;
  final int take;
  final bool hasNext;

  LessonPlanListState({
    this.items = const [],
    this.isLoading = false,
    this.isRefreshing = false,
    this.error,
    this.total = 0,
    this.page = 1,
    this.take = 20,
    this.hasNext = false,
  });

  LessonPlanListState copyWith({
    List<LessonPlanModel>? items,
    bool? isLoading,
    bool? isRefreshing,
    String? error,
    int? total,
    int? page,
    int? take,
    bool? hasNext,
    bool clearError = false,
  }) {
    return LessonPlanListState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      error: clearError ? null : (error ?? this.error),
      total: total ?? this.total,
      page: page ?? this.page,
      take: take ?? this.take,
      hasNext: hasNext ?? this.hasNext,
    );
  }
}

class LessonPlanListNotifier
    extends StateNotifier<LessonPlanListState> {
  LessonPlanListNotifier(this.ref, this.role) : super(LessonPlanListState()) {
    load();
  }

  final Ref ref;
  final String role;

  String _collegeId = '';
  String _search = '';
  String? _academicYearId;
  String? _termId;
  String? _courseOfferingId;
  String? _semesterId;
  String? _subjectId;
  String? _staffId;
  String? _approvalStatus;
  String? _executionStatus;
  String? _startDate;
  String? _endDate;
  int _page = 1;
  int _take = 20;

  LessonPlanRepository get _repo => ref.read(lessonPlanRepositoryProvider);

  void setFilters({
    required String collegeId,
    String? search,
    String? academicYearId,
    String? termId,
    String? courseOfferingId,
    String? semesterId,
    String? subjectId,
    String? staffId,
    String? approvalStatus,
    String? executionStatus,
    String? startDate,
    String? endDate,
    int page = 1,
    int take = 20,
  }) {
    _collegeId = collegeId;
    _search = search ?? '';
    _academicYearId = academicYearId;
    _termId = termId;
    _courseOfferingId = courseOfferingId;
    _semesterId = semesterId;
    _subjectId = subjectId;
    _staffId = staffId;
    _approvalStatus = approvalStatus;
    _executionStatus = executionStatus;
    _startDate = startDate;
    _endDate = endDate;
    _page = page;
    _take = take;
    load();
  }

  Future<void> load({bool refresh = false}) async {
    if (refresh) {
      state = state.copyWith(isRefreshing: true, clearError: true);
    } else {
      state = state.copyWith(isLoading: true, clearError: true);
    }
    try {
      final res = await _repo.list(
        collegeId: _collegeId,
        role: role,
        search: _search.isEmpty ? null : _search,
        academicYearId: _academicYearId,
        termId: _termId,
        courseOfferingId: _courseOfferingId,
        semesterId: _semesterId,
        subjectId: _subjectId,
        staffId: _staffId,
        approvalStatus: _approvalStatus,
        executionStatus: _executionStatus,
        startDate: _startDate,
        endDate: _endDate,
        page: _page,
        take: _take,
      );
      state = LessonPlanListState(
        items: _dedupe(res.data),
        total: res.total,
        page: res.page,
        take: res.take,
        hasNext: res.hasNext,
      );
    } catch (e, st) {
      state = state.copyWith(error: e.toString());
    } finally {
      state = state.copyWith(isLoading: false, isRefreshing: false);
    }
  }

  Future<void> refresh() => load(refresh: true);

  Future<void> loadMore() async {
    if (state.isLoading || state.isRefreshing || !state.hasNext) return;
    final nextPage = state.page + 1;
    try {
      final res = await _repo.list(
        collegeId: _collegeId,
        role: role,
        search: _search.isEmpty ? null : _search,
        academicYearId: _academicYearId,
        termId: _termId,
        courseOfferingId: _courseOfferingId,
        semesterId: _semesterId,
        subjectId: _subjectId,
        staffId: _staffId,
        approvalStatus: _approvalStatus,
        executionStatus: _executionStatus,
        startDate: _startDate,
        endDate: _endDate,
        page: nextPage,
        take: _take,
      );
      state = LessonPlanListState(
        items: _dedupe([...state.items, ...res.data]),
        total: res.total,
        page: res.page,
        take: res.take,
        hasNext: res.hasNext,
      );
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  List<LessonPlanModel> _dedupe(List<LessonPlanModel> items) {
    final seen = <String>{};
    return items.where((p) => seen.add(p.id)).toList();
  }
}

final lessonPlanListProvider =
    StateNotifierProvider.family<LessonPlanListNotifier, LessonPlanListState, String>(
        (ref, role) {
  return LessonPlanListNotifier(ref, role);
});

// ─── DETAIL FUTURE PROVIDER ───

final lessonPlanDetailProvider = FutureProvider.autoDispose
    .family<LessonPlanModel, String>((ref, id) async {
  final repo = ref.read(lessonPlanRepositoryProvider);
  return repo.getOne(id: id);
});

// ─── STATS FUTURE PROVIDER ───

final lessonPlanStatsProvider = FutureProvider.autoDispose<LessonPlanStatsModel>(
  (ref) async {
    final repo = ref.read(lessonPlanRepositoryProvider);
    return repo.dashboardStats();
  },
);

// ─── TEACHER OPTIONS — dropdown data for create form ───

final teacherOptionsProvider = FutureProvider.autoDispose.family
    <List<TeacherAssignmentOption>, String>((ref, collegeId) async {
  final repo = ref.read(lessonPlanRepositoryProvider);
  return repo.getTeacherOptions(collegeId: collegeId);
});

final teacherBatchDivisionsProvider = FutureProvider.autoDispose.family
    <List<String>, String>((ref, collegeId) async {
  final repo = ref.read(lessonPlanRepositoryProvider);
  return repo.getTeacherBatchDivisions(collegeId: collegeId);
});
