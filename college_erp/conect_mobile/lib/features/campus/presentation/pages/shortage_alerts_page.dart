import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../../attendance/data/attendance_models.dart';
import '../../../attendance/presentation/attendance_providers.dart';

class ShortageAlertsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const ShortageAlertsPage({super.key, this.collegeId});

  @override
  ConsumerState<ShortageAlertsPage> createState() => _ShortageAlertsPageState();
}

class _ShortageAlertsPageState extends ConsumerState<ShortageAlertsPage> {
  static const _red = Color(0xFFDC2626);
  static const _amber = Color(0xFFD97706);
  static const _maroon = AppColors.primary;

  String? _collegeId;
  bool _loading = false;

  List<CourseOffering> _offerings = [];
  CourseOffering? _offering;
  List<Semester> _semesters = [];
  Semester? _semester;

  ShortageResult? _result;
  String _tab = 'ALL'; // ALL | CRITICAL | WARNING

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  Future<void> _bootstrap() async {
    _collegeId = _college;
    if (_collegeId == null || _collegeId!.isEmpty) {
      _toast('No college context', AppColors.danger);
      return;
    }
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
    if (_semester != null) await _load();
  }

  Future<void> _load() async {
    if (_offering == null || _semester == null) return;
    setState(() => _loading = true);
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final res = await repo.getShortage(
        collegeId: _collegeId!,
        courseOfferingId: _offering!.id,
        semesterId: _semester!.id,
      );
      if (!mounted) return;
      setState(() => _result = res);
    } catch (e) {
      _toast('Failed: $e', AppColors.danger);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color, behavior: SnackBarBehavior.floating),
    );
  }

  List<ShortageItem> get _filtered {
    final list = _result?.students ?? [];
    if (_tab == 'CRITICAL') return list.where((s) => s.level == 'CRITICAL').toList();
    if (_tab == 'WARNING') return list.where((s) => s.level == 'WARNING').toList();
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Shortage Alerts',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 19, letterSpacing: -0.3)),
      ),
      body: _collegeId == null || _collegeId!.isEmpty
          ? Center(child: Text('No college context', style: TextStyle(color: AppColors.textMuted)))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _filterCard(),
                  const SizedBox(height: 14),
                  _summaryRow(),
                  const SizedBox(height: 14),
                  _tabs(),
                  const SizedBox(height: 12),
                  if (_loading)
                    const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
                  else
                    ..._buildList(),
                ],
              ),
            ),
    );
  }

  Widget _filterCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: _maroon.withOpacity(0.06), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Expanded(child: _dropdownBox('Course', _offering == null ? 'Select' : _offeringShort(_offering!), _offerings.map((o) => DropdownMenuItem(value: o, child: Text(_offeringShort(o), overflow: TextOverflow.ellipsis))).toList(), _offering, (v) async {
            setState(() { _offering = v; _semesters = []; _semester = null; _result = null; });
            if (v != null) await _loadSemesters(v);
          })),
          const SizedBox(width: 12),
          Expanded(child: _dropdownBox('Semester', _semester?.name ?? 'Select', _semesters.map((s) => DropdownMenuItem(value: s, child: Text(s.name, overflow: TextOverflow.ellipsis))).toList(), _semester, (v) async {
            setState(() => _semester = v);
            if (v != null) await _load();
          })),
        ],
      ),
    );
  }

  String _offeringShort(CourseOffering o) {
    final code = o.courseCode.isNotEmpty ? o.courseCode : o.courseName;
    return '$code • ${o.yearLabel}';
  }

  Widget _dropdownBox<T>(String label, String hint, List<DropdownMenuItem<T>> items, T? selected, ValueChanged<T?> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF9C8A90), fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F7FA),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE3E7EE)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              isExpanded: true,
              value: selected,
              hint: Text(hint, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF24151B))),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _summaryRow() {
    final critical = _result?.critical ?? 0;
    final warning = _result?.warning ?? 0;
    return Row(
      children: [
        Expanded(child: _summaryCard('Critical (< ${ _result?.minEligibility ?? 75}% )', '$critical', _red, Icons.dangerous_rounded)),
        const SizedBox(width: 12),
        Expanded(child: _summaryCard('Warning (< ${ _result?.earlyWarning ?? 80}% )', '$warning', _amber, Icons.warning_amber_rounded)),
      ],
    );
  }

  Widget _summaryCard(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: color.withOpacity(0.08), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22, color: color)),
                Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF9C8A90), fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs() {
    final tabs = [
      {'key': 'ALL', 'label': 'All'},
      {'key': 'CRITICAL', 'label': 'Critical'},
      {'key': 'WARNING', 'label': 'Warning'},
    ];
    return Row(
      children: tabs.map((t) {
        final active = _tab == t['key'];
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onTap: () => setState(() => _tab = t['key'] as String),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: active ? _maroon : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: active ? _maroon : const Color(0xFFE3E7EE)),
              ),
              child: Text(t['label'] as String, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? Colors.white : const Color(0xFF374151))),
            ),
          ),
        );
      }).toList(),
    );
  }

  List<Widget> _buildList() {
    final list = _filtered;
    if (list.isEmpty) {
      return [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 40),
          child: Center(child: Text('No shortage alerts for this class', style: TextStyle(color: Color(0xFF9C8A90)))),
        ),
      ];
    }
    return list.map((s) => _studentCard(s)).toList();
  }

  Widget _studentCard(ShortageItem s) {
    final color = s.level == 'CRITICAL' ? _red : _amber;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: const Color(0xFF2B4C9B).withOpacity(0.05), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: color.withOpacity(0.12), shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(
              s.name.trim().isNotEmpty ? s.name.trim()[0].toUpperCase() : '?',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: color),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF1F2937))),
                Text('${s.rollNumber ?? '-'}  •  ${s.presentDays}/${s.totalDays} days', style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (s.percent / 100).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: const Color(0xFFF1F5F9),
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${s.percent.toStringAsFixed(0)}%', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: color)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                child: Text(s.level, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: color)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
