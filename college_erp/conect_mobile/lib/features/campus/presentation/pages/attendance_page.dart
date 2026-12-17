import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../../attendance/data/attendance_models.dart';
import '../../../attendance/presentation/attendance_providers.dart';

class AttendancePage extends ConsumerStatefulWidget {
  final String? collegeId;
  const AttendancePage({super.key, this.collegeId});

  @override
  ConsumerState<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends ConsumerState<AttendancePage> {
  static const _maroon = AppColors.primary;

  String? _collegeId;
  bool _loading = false;

  List<CourseOffering> _offerings = [];
  CourseOffering? _offering;
  List<Semester> _semesters = [];
  Semester? _semester;
  DateTime _date = DateTime.now();

  AttendanceStatsModel? _stats;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  String _fmtDate(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  String _fmtDisplay(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  Future<void> _bootstrap() async {
    _collegeId = _college;
    if (_collegeId == null || _collegeId!.isEmpty) return;
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadOfferings(_collegeId!);
    if (!mounted) return;
    setState(() {
      _offerings = List<CourseOffering>.from(academic.offerings);
      _offering = _offerings.isNotEmpty ? _offerings.first : null;
    });
    if (_offering != null) await _loadSemesters(_offering!);
  }

  Future<void> _loadSemesters(CourseOffering offering) async {
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadSemesters(_collegeId!, courseOfferingId: offering.id);
    if (!mounted) return;
    setState(() {
      _semesters = List<Semester>.from(academic.semesters);
      _semester = _semesters.isNotEmpty ? _semesters.first : null;
    });
    if (_semester != null) await _loadStats();
  }

  Future<void> _loadStats() async {
    if (_offering == null || _semester == null) return;
    setState(() => _loading = true);
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final s = await repo.getStats(
        collegeId: _collegeId!,
        courseOfferingId: _offering!.id,
        semesterId: _semester!.id,
        date: _fmtDate(_date),
      );
      if (!mounted) return;
      setState(() => _stats = s);
    } catch (_) {
      // Non-fatal for the hub; keep zeros.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _date = picked);
      await _loadStats();
    }
  }

  int get _total => _stats?.total ?? 0;
  int get _present => _stats?.present ?? 0;
  int get _absent => _stats?.absent ?? 0;
  int get _leave => _stats?.leave ?? 0;
  double get _percent => _stats?.percent ?? 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F0F3),
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Attendance Management',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 19, letterSpacing: -0.4)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _selector(),
            const SizedBox(height: 4),
            _heroCard(),
            const SizedBox(height: 12),
            Expanded(
              child: GridView.builder(
                padding: EdgeInsets.fromLTRB(
                  16, 0, 16, 16 + MediaQuery.of(context).padding.bottom,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: MediaQuery.of(context).size.width < 600 ? 2 : 4,
                  childAspectRatio: 1.18,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: _features.length,
                itemBuilder: (_, i) => _featureCard(_features[i]),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _selector() {
    if (_collegeId == null || _collegeId!.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: _maroon.withOpacity(0.08), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Expanded(child: _miniDropdown('Course', _offering == null ? 'Select' : _offeringShort(_offering!), _offerings.map((o) => DropdownMenuItem(value: o, child: Text(_offeringShort(o), overflow: TextOverflow.ellipsis))).toList(), _offering, (v) async {
            setState(() { _offering = v; _semesters = []; _semester = null; _stats = null; });
            if (v != null) await _loadSemesters(v);
          })),
          const SizedBox(width: 10),
          Expanded(child: _miniDropdown('Semester', _semester?.name ?? 'Select', _semesters.map((s) => DropdownMenuItem(value: s, child: Text(s.name, overflow: TextOverflow.ellipsis))).toList(), _semester, (v) async {
            setState(() => _semester = v);
            if (v != null) await _loadStats();
          })),
          const SizedBox(width: 10),
          InkWell(
            onTap: _pickDate,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              decoration: BoxDecoration(color: const Color(0xFFF5F7FA), borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
              child: const Icon(Icons.today_rounded, size: 18, color: _maroon),
            ),
          ),
        ],
      ),
    );
  }

  String _offeringShort(CourseOffering o) {
    final code = o.courseCode.isNotEmpty ? o.courseCode : o.courseName;
    return '$code • ${o.yearLabel}';
  }

  Widget _miniDropdown<T>(String label, String hint, List<DropdownMenuItem<T>> items, T? selected, ValueChanged<T?> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF9C8A90), fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(color: const Color(0xFFF5F7FA), borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              isExpanded: true,
              value: selected,
              hint: Text(hint, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFF24151B))),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _heroCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: _maroon.withOpacity(0.16), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 130,
            height: 130,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 130,
                  height: 130,
                  child: CircularProgressIndicator(
                    value: (_percent / 100).clamp(0.0, 1.0),
                    strokeWidth: 10,
                    backgroundColor: AppColors.border,
                    valueColor: const AlwaysStoppedAnimation(_maroon),
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(color: const Color(0xFF10B981).withOpacity(0.15), borderRadius: BorderRadius.circular(6)),
                      child: const Text('TODAY', style: TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.w900, fontSize: 9, letterSpacing: 0.4)),
                    ),
                    const SizedBox(height: 6),
                    Text('${_percent.toStringAsFixed(0)}%', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 32, color: Color(0xFF24151B), letterSpacing: -1)),
                    Text(_fmtDisplay(_date), style: const TextStyle(color: Color(0xFF9C8A90), fontSize: 10, fontWeight: FontWeight.w600)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              children: [
                _statBox('Total', '$_total', _maroon, Icons.people_rounded),
                _statBox('Absent', '$_absent', const Color(0xFFEF4444), Icons.cancel_outlined),
                _statBox('Present', '$_present', const Color(0xFF10B981), Icons.check_circle_outline),
                _statBox('On Leave', '$_leave', const Color(0xFFF59E0B), Icons.event_busy),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statBox(String label, String value, Color color, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: color.withOpacity(0.10), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 8),
          Text(value, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: color)),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF9C8A90), fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  final List<Map<String, dynamic>> _features = [
    {'title': 'Daily Attendance', 'subtitle': 'Mark student attendance', 'icon': Icons.calendar_today_rounded, 'color': AppColors.primary, 'route': '/daily-attendance'},
    {'title': 'Period Attendance', 'subtitle': 'Subject and hour-wise', 'icon': Icons.access_time_rounded, 'color': AppColors.primary, 'route': '/period-attendance'},
    {'title': 'Student Attendance', 'subtitle': 'Individual records', 'icon': Icons.person_outline_rounded, 'color': Color(0xFF10B981), 'route': '/student-attendance'},
    {'title': 'Staff Attendance', 'subtitle': 'Faculty attendance', 'icon': Icons.work_outline_rounded, 'color': AppColors.primary, 'route': '/staff-attendance'},
    {'title': 'Attendance Reports', 'subtitle': 'Reports and analytics', 'icon': Icons.analytics_outlined, 'color': AppColors.primary, 'route': '/attendance-reports'},
    {'title': 'Shortage Alerts', 'subtitle': 'Attendance below limit', 'icon': Icons.notification_important_rounded, 'color': Color(0xFFEF4444), 'route': '/shortage-alerts'},
    {'title': 'Attendance Settings', 'subtitle': 'Rules and configuration', 'icon': Icons.settings_outlined, 'color': Color(0xFF6B7280), 'route': '/attendance-settings'},
  ];

  Widget _featureCard(Map<String, dynamic> f) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: const Color(0xFF2B1A20).withOpacity(0.04), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            final route = f['route'] as String;
            final cid = _collegeId;
            context.push(cid != null && cid.isNotEmpty ? '$route?collegeId=$cid' : route);
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: (f['color'] as Color).withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
                  child: Icon(f['icon'] as IconData, color: f['color'] as Color, size: 22),
                ),
                const SizedBox(height: 12),
                Text(f['title'] as String, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF24151B)), textAlign: TextAlign.center),
                const SizedBox(height: 4),
                Text(f['subtitle'] as String, style: const TextStyle(fontSize: 11, color: Color(0xFF9C8A90)), textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
