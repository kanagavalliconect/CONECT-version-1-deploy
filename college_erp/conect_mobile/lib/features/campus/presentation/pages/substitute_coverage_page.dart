import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../core/network/dio_client.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../data/substitutions/substitution_repository.dart';
import '../providers/substitution_providers.dart';

const _statusColors = {
  'ASSIGNED': AppColors.success,
  'CANCELLED': AppColors.danger,
  'COMPLETED': AppColors.accent,
};

class SubstituteCoveragePage extends ConsumerStatefulWidget {
  final String? collegeId;
  const SubstituteCoveragePage({super.key, this.collegeId});

  @override
  ConsumerState<SubstituteCoveragePage> createState() => _SubstituteCoveragePageState();
}

class _SubstituteCoveragePageState extends ConsumerState<SubstituteCoveragePage> with AutomaticKeepAliveClientMixin {
  final _repository = SubstitutionRepository();
  DateTime _selectedDate = DateTime.now();
  String? _statusFilter;
  String? _staffFilter;
  int _page = 1;
  final int _limit = 20;
  bool _hasMore = true;

  @override
  bool get wantKeepAlive => true;

  String? get _collegeId => widget.collegeId ?? ref.read(authProvider).user?.collegeId;

  String get _dateLabel => DateFormat('dd MMM yyyy').format(_selectedDate);
  String get _dateIso => DateFormat('yyyy-MM-dd').format(_selectedDate);

  @override
  void initState() {
    super.initState();
    _page = 1;
    _hasMore = true;
  }

  Future<void> _refresh() async {
    setState(() {
      _page = 1;
      _hasMore = true;
    });
    ref.invalidate(substitutionListProvider((
      collegeId: _collegeId ?? '',
      fromDate: null,
      toDate: null,
      date: _dateIso,
      status: _statusFilter,
      staffId: _staffFilter,
      courseOfferingId: null,
      semesterId: null,
      page: 1,
      limit: _limit,
    )));
    ref.invalidate(mySubstitutionsListProvider((
      collegeId: _collegeId ?? '',
      fromDate: null,
      toDate: null,
      date: _dateIso,
      status: _statusFilter,
      page: 1,
      limit: _limit,
    )));
  }

  Future<void> _chooseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 90)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        _page = 1;
        _hasMore = true;
      });
      ref.invalidate(substitutionListProvider((
        collegeId: _collegeId ?? '',
        fromDate: null,
        toDate: null,
        date: _dateIso,
        status: _statusFilter,
        staffId: _staffFilter,
        courseOfferingId: null,
        semesterId: null,
        page: 1,
        limit: _limit,
      )));
      ref.invalidate(mySubstitutionsListProvider((
        collegeId: _collegeId ?? '',
        fromDate: null,
        toDate: null,
        date: _dateIso,
        status: _statusFilter,
        page: 1,
        limit: _limit,
      )));
    }
  }

  Future<void> _openCreateForm() async {
    if (_collegeId == null) return;

    final staffOptions = await ref.read(substitutionStaffOptionsProvider(_collegeId!).future);
    if (staffOptions.isEmpty) {
      _showToast('No active staff found for this college');
      return;
    }

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _SubstitutionCreateForm(
        collegeId: _collegeId!,
        staffOptions: staffOptions,
        defaultDate: _selectedDate,
      ),
    );

    if (result == true && mounted) {
      _refresh();
    }
  }

  Future<void> _cancelAssignment(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cancel Cover?'),
        content: const Text('This will mark the substitute assignment as cancelled.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Yes, Cancel', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _repository.cancel(collegeId: _collegeId!, id: id);
      _refresh();
      _showToast('Substitute cover cancelled');
    } catch (e) {
      _showToast('Failed to cancel: ${DioClient.handleError(e as dynamic)}');
    }
  }

  void _showToast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: AppColors.textPrimary,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Color _statusColor(String status) => _statusColors[status] ?? AppColors.textMuted;

  Widget _statusChip(String status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        status.toLowerCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  Widget _buildListTab(AsyncValue<SubstitutionsPageResponse> async) {
    return async.when(
      data: (page) {
        final items = page.items;
        if (items.isEmpty) {
          return _emptyState(
            Icons.event_available_rounded,
            'No cover periods',
            'No substitute teacher is assigned for ${_dateLabel}.',
          );
        }
        _hasMore = page.hasMore;
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length + (_hasMore ? 1 : 0),
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (ctx, i) {
              if (i >= items.length) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                );
              }
              final item = items[i];
              return _substitutionCard(item);
            },
          ),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => _errorState('Failed to load cover periods', e.toString()),
    );
  }

  Widget _substitutionCard(SubstituteAssignmentModel item) {
    final isAdmin = ref.read(authProvider).user?.role == 'SUPER_ADMIN' ||
        ref.read(authProvider).user?.role == 'COLLEGE_ADMIN';
    final canCancel = isAdmin && item.isAssigned;

    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: _statusColor(item.status).withValues(alpha: 0.12),
                  child: Text(
                    'P${item.period}',
                    style: TextStyle(
                      color: _statusColor(item.status),
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.subjectName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (item.subjectCode.isNotEmpty)
                        Text(
                          item.subjectCode,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
                _statusChip(item.status),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.person_outline, size: 16, color: AppColors.textMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Absent: ${item.originalTeacher}',
                    style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.person_add_rounded, size: 16, color: AppColors.textMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Cover teacher: ${item.substituteTeacher}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            if (item.reason != null && item.reason!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.note_rounded, size: 16, color: AppColors.textMuted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Reason: ${item.reason}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            if (canCancel)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _cancelAssignment(item.id),
                  icon: const Icon(Icons.cancel_outlined, size: 16, color: AppColors.danger),
                  label: const Text('Cancel cover', style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(IconData icon, String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.textPrimary)),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
            ),
            const SizedBox(height: 20),
            if (_collegeId != null && ref.read(authProvider).user?.role == 'COLLEGE_ADMIN')
              ElevatedButton.icon(
                onPressed: _openCreateForm,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Assign Substitute'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _errorState(String title, String detail) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: AppColors.danger),
            const SizedBox(height: 16),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
            const SizedBox(height: 6),
            Text(detail, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    final isAdmin = ref.read(authProvider).user?.role == 'SUPER_ADMIN' ||
        ref.read(authProvider).user?.role == 'COLLEGE_ADMIN';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Filters', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textMuted)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilterChip(
              label: const Text('Status: Assigned', style: TextStyle(fontSize: 11)),
              selected: _statusFilter == 'ASSIGNED',
              onSelected: (v) {
                setState(() => _statusFilter = v ? 'ASSIGNED' : null);
                _page = 1;
                _hasMore = true;
                ref.invalidate(substitutionListProvider((
                  collegeId: _collegeId ?? '',
                  fromDate: null,
                  toDate: null,
                  date: _dateIso,
                  status: _statusFilter,
                  staffId: _staffFilter,
                  courseOfferingId: null,
                  semesterId: null,
                  page: 1,
                  limit: _limit,
                )));
              },
            ),
            if (isAdmin)
              OutlinedButton.icon(
                onPressed: _showStaffFilterPicker,
                icon: const Icon(Icons.filter_list, size: 16),
                label: const Text('Staff', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  side: BorderSide(color: AppColors.border),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _showStaffFilterPicker() async {
    try {
      final staff = await ref.read(substitutionStaffOptionsProvider(_collegeId!).future);
      if (staff.isEmpty) return;
      final picked = await showModalBottomSheet<String?>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: const Text('Filter by Staff', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: staff.length + 1,
                  itemBuilder: (ctx, i) {
                    if (i == 0) {
                      return ListTile(
                        title: const Text('All Staff'),
                        trailing: _staffFilter == null ? const Icon(Icons.check, color: AppColors.primary) : null,
                        onTap: () {
                          setState(() => _staffFilter = null);
                          _page = 1;
                          _hasMore = true;
                          Navigator.pop(ctx);
                          ref.invalidate(substitutionListProvider((
                            collegeId: _collegeId ?? '',
                            fromDate: null,
                            toDate: null,
                            date: _dateIso,
                            status: _statusFilter,
                            staffId: null,
                            courseOfferingId: null,
                            semesterId: null,
                            page: 1,
                            limit: _limit,
                          )));
                        },
                      );
                    }
                    final s = staff[i - 1];
                    return ListTile(
                      title: Text(s.displayLabel, style: const TextStyle(fontSize: 13)),
                      trailing: _staffFilter == s.id ? const Icon(Icons.check, color: AppColors.primary) : null,
                      onTap: () {
                        setState(() => _staffFilter = s.id);
                        _page = 1;
                        _hasMore = true;
                        Navigator.pop(ctx);
                        ref.invalidate(substitutionListProvider((
                          collegeId: _collegeId ?? '',
                          fromDate: null,
                          toDate: null,
                          date: _dateIso,
                          status: _statusFilter,
                          staffId: s.id,
                          courseOfferingId: null,
                          semesterId: null,
                          page: 1,
                          limit: _limit,
                        )));
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      _showToast('Failed to load staff: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isAdmin = ref.read(authProvider).user?.role == 'SUPER_ADMIN' ||
        ref.read(authProvider).user?.role == 'COLLEGE_ADMIN';

    final tab1Async = ref.watch(substitutionListProvider((
      collegeId: _collegeId ?? '',
      fromDate: null,
      toDate: null,
      date: _dateIso,
      status: _statusFilter,
      staffId: _staffFilter,
      courseOfferingId: null,
      semesterId: null,
      page: _page,
      limit: _limit,
    )));

    final tab2Async = ref.watch(mySubstitutionsListProvider((
      collegeId: _collegeId ?? '',
      fromDate: null,
      toDate: null,
      date: _dateIso,
      status: _statusFilter,
      page: _page,
      limit: _limit,
    )));

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        title: const Text('Substitute Coverage'),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month_rounded, size: 22),
            onPressed: _chooseDate,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.border, width: 0.5)),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _chooseDate,
                    icon: const Icon(Icons.edit_calendar, size: 16),
                    label: Text(_dateLabel, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      side: BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                if (isAdmin)
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    child: FloatingActionButton.small(
                      onPressed: _openCreateForm,
                      backgroundColor: AppColors.primary,
                      child: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
                    ),
                  ),
              ],
            ),
          ),

          if (isAdmin) _buildFilters(),

          Expanded(
            child: DefaultTabController(
              length: isAdmin ? 2 : 1,
              child: Column(
                children: [
                  if (isAdmin)
                    TabBar(
                      tabs: const [
                        Tab(text: 'All Substitutions'),
                        Tab(text: 'My Coverage'),
                      ],
                      labelColor: AppColors.primary,
                      unselectedLabelColor: AppColors.textMuted,
                      indicatorColor: AppColors.primary,
                      indicatorWeight: 3,
                    ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        _buildListTab(tab1Async),
                        _buildListTab(tab2Async),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════
//  CREATE SUBSTITUTE FORM (bottom sheet)
// ════════════════════════════════════════════════════════════════

class _SubstitutionCreateForm extends ConsumerStatefulWidget {
  final String collegeId;
  final List<StaffOption> staffOptions;
  final DateTime defaultDate;

  const _SubstitutionCreateForm({
    required this.collegeId,
    required this.staffOptions,
    required this.defaultDate,
  });

  @override
  ConsumerState<_SubstitutionCreateForm> createState() => _SubstitutionCreateFormState();
}

class _SubstitutionCreateFormState extends ConsumerState<_SubstitutionCreateForm> {
  final _formKey = GlobalKey<FormState>();
  DateTime _date = DateTime.now();
  int _period = 1;
  TimetableSlot? _selectedSlot;
  StaffOption? _originalStaff;
  StaffOption? _substituteStaff;
  String? _reason;
  bool _loading = false;
  bool _slotsLoading = false;
  List<TimetableSlot> _timetableSlots = [];

  // Academic filters — Department → Course → Semester → Timetable slots
  Department? _department;
  Course? _course;
  Semester? _semester;
  List<Course> _courses = [];
  List<Semester> _semesters = [];

  @override
  void initState() {
    super.initState();
    _date = widget.defaultDate;
    _loadAcademicData();
  }

  Future<void> _loadAcademicData() async {
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadDepartments(widget.collegeId);
    if (mounted) setState(() {});
  }

  Future<void> _loadCoursesForDepartment() async {
    if (_department == null) return;
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadCourses(widget.collegeId, departmentId: _department!.id);
    if (mounted) {
      setState(() {
        _courses = academic.courses;
        _course = null;
        _semester = null;
        _semesters = [];
        _timetableSlots = [];
        _selectedSlot = null;
        _originalStaff = null;
        _substituteStaff = null;
      });
    }
  }

  Future<void> _loadSemestersForCourse() async {
    if (_course == null) return;
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadOfferings(widget.collegeId);
    final offerings = academic.offerings.where((o) => o.courseId == _course!.id).toList();
    if (offerings.isEmpty) {
      if (mounted) {
        setState(() {
          _semesters = [];
          _semester = null;
          _timetableSlots = [];
          _selectedSlot = null;
        });
      }
      return;
    }
    await academic.loadSemesters(widget.collegeId, courseOfferingId: offerings.first.id);
    if (mounted) {
      setState(() {
        _semesters = academic.semesters;
        _semester = _semesters.isNotEmpty ? _semesters.first : null;
        _loadTimetableSlots();
      });
    }
  }

  Future<void> _loadTimetableSlots() async {
    if (_semester == null) return;
    setState(() => _slotsLoading = true);
    try {
      final slots = ref.read(
        substitutionTimetableSlotsProvider(
          (collegeId: widget.collegeId, date: DateFormat('yyyy-MM-dd').format(_date)),
        ),
      ).when(
        data: (data) => data,
        loading: () => <TimetableSlot>[],
        error: (_, __) => <TimetableSlot>[],
      );
      if (mounted) {
        setState(() {
          _timetableSlots = slots;
          _slotsLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _slotsLoading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _date = picked);
      if (_semester != null) _loadTimetableSlots();
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedSlot == null || _originalStaff == null || _substituteStaff == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please fill all required fields')),
        );
      }
      return;
    }
    if (_originalStaff!.id == _substituteStaff!.id) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Substitute must be different from scheduled teacher')),
        );
      }
      return;
    }

    setState(() => _loading = true);

    try {
      await ref.read(substitutionRepositoryProvider).create(
        collegeId: widget.collegeId,
        courseOfferingId: _selectedSlot!.courseOfferingId ?? '',
        semesterId: _selectedSlot!.semesterId ?? '',
        subjectId: _selectedSlot!.subjectId,
        date: DateFormat('yyyy-MM-dd').format(_date),
        period: _selectedSlot!.period,
        originalStaffId: _originalStaff!.id,
        substituteStaffId: _substituteStaff!.id,
        reason: _reason,
      );
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      final msg = DioClient.handleError(e as dynamic).toString();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Assign Substitute Teacher',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                'Fill all fields to create a cover assignment',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 20),

              // ── Department ─────────────────────────────────────────
              _fieldLabel('Department'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                items: ref.read(collegeAcademicProvider.notifier).departments
                    .map((d) => DropdownMenuItem(value: d.id, child: Text(d.name)))
                    .toList(),
                value: _department?.id,
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _department = ref.read(collegeAcademicProvider.notifier).departments.firstWhere((d) => d.id == v);
                    _course = null;
                    _semester = null;
                    _semesters = [];
                    _timetableSlots = [];
                    _selectedSlot = null;
                  });
                  _loadCoursesForDepartment();
                },
                validator: (v) => v == null ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              // ── Course ─────────────────────────────────────────────
              _fieldLabel('Course'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                items: _courses
                    .map((c) => DropdownMenuItem(value: c.id, child: Text('${c.name} (${c.code})')))
                    .toList(),
                value: _course?.id,
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _course = _courses.firstWhere((c) => c.id == v);
                    _semester = null;
                    _semesters = [];
                    _timetableSlots = [];
                    _selectedSlot = null;
                    _originalStaff = null;
                    _substituteStaff = null;
                    _period = 1;
                  });
                  _loadSemestersForCourse();
                },
                validator: (v) => v == null ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              // ── Semester ───────────────────────────────────────────
              _fieldLabel('Semester'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                items: _semesters
                    .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                    .toList(),
                value: _semester?.id,
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _semester = _semesters.firstWhere((s) => s.id == v);
                    _timetableSlots = [];
                    _selectedSlot = null;
                    _originalStaff = null;
                    _substituteStaff = null;
                    _period = 1;
                  });
                  _loadTimetableSlots();
                },
                validator: (v) => v == null ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              // ── Date ───────────────────────────────────────────────
              _fieldLabel('Date'),
              const SizedBox(height: 8),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_rounded, size: 18, color: AppColors.primary),
                      const SizedBox(width: 10),
                      Text(
                        DateFormat('dd MMM yyyy').format(_date),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.textPrimary),
                      ),
                      const Spacer(),
                      const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.textMuted),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ── Subject (from timetable slots) ─────────────────────
              _fieldLabel('Subject'),
              const SizedBox(height: 8),
              if (_slotsLoading)
                const SizedBox(
                  height: 56,
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                DropdownButtonFormField<String>(
                  items: _timetableSlots
                      .fold<Map<String, TimetableSlot>>({}, (map, slot) {
                        if (!map.containsKey(slot.subjectId)) map[slot.subjectId] = slot;
                        return map;
                      })
                      .values
                      .map((s) => DropdownMenuItem(
                            value: s.subjectId,
                            child: Text('${s.subjectName} (${s.subjectCode}) - P${s.period}'),
                          ))
                      .toList(),
                  value: _selectedSlot?.subjectId,
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() {
                      _selectedSlot = _timetableSlots.firstWhere((s) => s.subjectId == v);
                      _period = _selectedSlot!.period;
                      _originalStaff = widget.staffOptions.firstWhere(
                        (s) => s.id == _selectedSlot!.staffId,
                        orElse: () => widget.staffOptions.first,
                      );
                    });
                  },
                  validator: (v) => v == null ? 'Required' : null,
                ),
              if (_timetableSlots.isEmpty && !_slotsLoading && _semester != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Text(
                    'No timetable slots found for this date and semester',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ),
              const SizedBox(height: 16),

              // ── Scheduled Teacher ──────────────────────────────────
              _fieldLabel('Scheduled Teacher'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                items: widget.staffOptions
                    .map((s) => DropdownMenuItem(value: s.id, child: Text(s.displayLabel)))
                    .toList(),
                value: _originalStaff?.id,
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _originalStaff = widget.staffOptions.firstWhere((s) => s.id == v));
                },
                validator: (v) => v == null ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              // ── Substitute Teacher ─────────────────────────────────
              _fieldLabel('Substitute Teacher'),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                items: widget.staffOptions
                    .where((s) => s.id != _originalStaff?.id)
                    .map((s) => DropdownMenuItem(value: s.id, child: Text(s.displayLabel)))
                    .toList(),
                value: _substituteStaff?.id,
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _substituteStaff = widget.staffOptions.firstWhere((s) => s.id == v));
                },
                validator: (v) => v == null ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              // ── Reason ─────────────────────────────────────────────
              _fieldLabel('Reason (optional)'),
              const SizedBox(height: 8),
              TextFormField(
                decoration: _inputDecoration('e.g. On leave, medical, personal'),
                maxLines: 2,
                onSaved: (v) => _reason = v?.trim(),
              ),
              const SizedBox(height: 24),

              // ── Save ───────────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _loading ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _loading
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Assign Cover', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fieldLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textMuted)),
      );

  InputDecoration _inputDecoration(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary)),
        filled: true,
        fillColor: AppColors.surface,
      );
}
