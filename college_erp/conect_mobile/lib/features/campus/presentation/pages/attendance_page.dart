import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../attendance/data/attendance_models.dart';
import '../../../attendance/presentation/attendance_providers.dart';

class AttendancePage extends ConsumerStatefulWidget {
  final String? collegeId;
  const AttendancePage({super.key, this.collegeId});

  @override
  ConsumerState<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends ConsumerState<AttendancePage> {
  String? _collegeId;
  bool _loading = false;

  DateTime _date = DateTime.now();

  AttendanceStatsModel? _overallStats;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  String get _college => widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  String _fmtDate(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  Future<void> _bootstrap() async {
    _collegeId = _college;
    if (_collegeId == null || _collegeId!.isEmpty) return;
    await _loadOverallStats();
  }

  Future<void> _loadOverallStats() async {
    if (_collegeId == null || _collegeId!.isEmpty) return;
    setState(() => _loading = true);
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final s = await repo.getOverallStats(
        collegeId: _collegeId!,
        date: _fmtDate(_date),
      );
      if (!mounted) return;
      setState(() => _overallStats = s);
    } catch (_) {
      // Non-fatal for the hub; keep zeros.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _total => _overallStats?.total ?? 0;
  int get _present => _overallStats?.present ?? 0;
  int get _absent => _overallStats?.absent ?? 0;
  int get _late => _overallStats?.late ?? 0;
  int get _unmarked => _overallStats?.unmarked ?? 0;
  double get _percent => _overallStats?.percent ?? 0;

  int _crossAxisCount(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width < 600) return 2;
    if (width < 1024) return 3;
    return 4;
  }

  // ───────────────────────── UI ONLY BELOW ─────────────────────────

  static const Color _ink = Color(0xFF24151B);
  static const Color _muted = Color(0xFF9C8A90);
  static const Color _surface = Color(0xFFF5F7FA);

  Color get _primaryDark => Color.lerp(AppColors.primary, Colors.black, 0.28)!;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final hPad = width < 600 ? 16.0 : 24.0;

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
      body: _collegeId == null || _collegeId!.isEmpty
          ? const Center(child: Text('No college context', style: TextStyle(color: AppColors.textMuted)))
          : SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 20 + MediaQuery.of(context).padding.bottom),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _summarySection(),
                        const SizedBox(height: 22),
                        _quickActionsGrid(),
                        const SizedBox(height: 18),
                        _infoCard(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  // ── Summary card: gradient header (ring + date) + stats ──
  Widget _summarySection() {
    final pct = (_percent / 100).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.12), blurRadius: 22, offset: const Offset(0, 10))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          children: [
            // Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primary, _primaryDark],
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 84,
                    height: 84,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 84,
                          height: 84,
                          child: CircularProgressIndicator(
                            value: _loading ? null : pct,
                            strokeWidth: 8,
                            strokeCap: StrokeCap.round,
                            backgroundColor: Colors.white.withOpacity(0.20),
                            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                        Text(
                          '${_percent.toStringAsFixed(0)}%',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: -0.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Student Attendance',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17, letterSpacing: -0.3),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Overall attendance across all classes for the selected day',
                          style: TextStyle(color: Colors.white.withOpacity(0.78), fontSize: 11.5, fontWeight: FontWeight.w600),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _headerChip(Icons.calendar_today_rounded, _fmtDate(_date)),
                            _headerChip(Icons.pending_actions_rounded, 'Unmarked: $_unmarked'),
                            _headerChip(Icons.group_work_rounded, 'All Classes'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Body
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Date picker
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                      );
                      if (picked != null && picked != _date) {
                        setState(() => _date = picked);
                        _loadOverallStats();
                      }
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: _surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today_rounded, size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Text(
                            'Date: ${_fmtDate(_date)}',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _ink),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Stats grid
                  _loading
                      ? const SizedBox(
                          height: 140,
                          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : _statsWrap(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 12),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _statsWrap() {
    final stats = <Map<String, dynamic>>[
      {'label': 'Total', 'value': '$_total', 'color': AppColors.primary, 'icon': Icons.people_rounded},
      {'label': 'Present', 'value': '$_present', 'color': const Color(0xFF10B981), 'icon': Icons.check_circle_outline},
      {'label': 'Absent', 'value': '$_absent', 'color': const Color(0xFFEF4444), 'icon': Icons.cancel_outlined},
      {'label': 'Late', 'value': '$_late', 'color': const Color(0xFFF97316), 'icon': Icons.access_time_rounded},
    ];

    return LayoutBuilder(builder: (context, c) {
      const spacing = 10.0;
      final cols = c.maxWidth >= 720 ? 5 : (c.maxWidth >= 440 ? 3 : 2);
      final itemWidth = (c.maxWidth - spacing * (cols - 1)) / cols;

      return Wrap(
        alignment: WrapAlignment.center,
        spacing: spacing,
        runSpacing: spacing,
        children: List.generate(stats.length, (i) {
          final isLastRowSingle = i == stats.length - 1 && stats.length % cols == 1;
          return SizedBox(
            width: isLastRowSingle ? c.maxWidth : itemWidth,
            child: _statBox(stats[i]),
          );
        }),
      );
    });
  }

  Widget _statBox(Map<String, dynamic> s) {
    final color = s['color'] as Color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: color.withOpacity(0.14), borderRadius: BorderRadius.circular(10)),
            child: Icon(s['icon'] as IconData, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    s['value'] as String,
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: color, height: 1.1),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  s['label'] as String,
                  style: const TextStyle(fontSize: 10.5, color: _muted, fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Quick actions ──
  Widget _quickActionsGrid() {
    final features = <Map<String, dynamic>>[
      {'title': 'Daily Attendance', 'subtitle': 'Mark student attendance', 'icon': Icons.calendar_today_rounded, 'color': AppColors.primary, 'route': '/daily-attendance'},
      {'title': 'Period Attendance', 'subtitle': 'Subject and hour-wise', 'icon': Icons.access_time_rounded, 'color': AppColors.primary, 'route': '/period-attendance'},
      {'title': 'Student Attendance', 'subtitle': 'Individual records', 'icon': Icons.person_outline_rounded, 'color': Color(0xFF10B981), 'route': '/student-attendance'},
      {'title': 'Staff Attendance', 'subtitle': 'Faculty attendance', 'icon': Icons.work_outline_rounded, 'color': AppColors.primary, 'route': '/staff-attendance'},
      {'title': 'Attendance Reports', 'subtitle': 'Reports and analytics', 'icon': Icons.analytics_outlined, 'color': AppColors.primary, 'route': '/attendance-reports'},
      {'title': 'Shortage Alerts', 'subtitle': 'Attendance below limit', 'icon': Icons.notification_important_rounded, 'color': Color(0xFFEF4444), 'route': '/shortage-alerts'},
      {'title': 'Attendance Settings', 'subtitle': 'Rules and configuration', 'icon': Icons.settings_outlined, 'color': Color(0xFF6B7280), 'route': '/attendance-settings'},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 16,
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(4)),
            ),
            const SizedBox(width: 8),
            const Text('Quick Actions',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: _ink, letterSpacing: -0.2)),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: _crossAxisCount(context),
            mainAxisExtent: 150,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: features.length,
          itemBuilder: (_, i) => _featureCard(features[i]),
        ),
      ],
    );
  }

  Widget _featureCard(Map<String, dynamic> f) {
    final color = f['color'] as Color;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [BoxShadow(color: const Color(0xFF2B1A20).withOpacity(0.05), blurRadius: 14, offset: const Offset(0, 5))],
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
          child: Stack(
            children: [
              Positioned(
                top: 10,
                right: 10,
                child: Icon(Icons.arrow_outward_rounded, size: 15, color: color.withOpacity(0.55)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [color.withOpacity(0.18), color.withOpacity(0.08)],
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(f['icon'] as IconData, color: color, size: 22),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      f['title'] as String,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: _ink, height: 1.2),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      f['subtitle'] as String,
                      style: const TextStyle(fontSize: 10.5, color: _muted, fontWeight: FontWeight.w500, height: 1.25),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Info card ──
  Widget _infoCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withOpacity(0.15)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 18),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Tap any quick action to manage attendance. Student and staff panels open their respective screens.',
              style: TextStyle(fontSize: 12, color: Color(0xFF4B5563), fontWeight: FontWeight.w600, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}