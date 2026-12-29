import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';
import '../widgets/hostel_premium_widgets.dart';

/// Hostel Attendance — overview of allotted students per hostel and the entry
/// point to the marking page (Hostel → Room → Student).
class HostelAttendancePage extends ConsumerStatefulWidget {
  final String? collegeId;
  const HostelAttendancePage({super.key, this.collegeId});

  @override
  ConsumerState<HostelAttendancePage> createState() => _HostelAttendancePageState();
}

class _HostelAttendancePageState extends ConsumerState<HostelAttendancePage> {
  // ── Controllers ──
  final _dateCtrl = TextEditingController();

  // ── Selection state ──
  DateTime _selectedDate = DateTime.now();
  List<Hostel> _hostels = [];
  Map<String, int> _allottedCounts = {}; // hostelId -> allotted student count

  // ── Loading / error ──
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _dateCtrl.dispose();
    super.dispose();
  }

  String? get _collegeId => widget.collegeId;
  bool get _hasCollege => _collegeId != null && _collegeId!.isNotEmpty;

  String _fmtDate(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String _fmtDisplay(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = now;
    _dateCtrl.text = _fmtDate(now);
    // Defer provider modification to avoid build-lifecycle violation
    Future.delayed(Duration.zero, () {
      if (mounted) _loadHostels();
    });
  }

  Future<void> _loadHostels() async {
    if (!_hasCollege) return;
    setState(() {
      _loading = true;
      _error = null;
      _allottedCounts.clear();
    });
    try {
      final repo = ref.read(hostelsProvider.notifier);
      await repo.load(overrideCollegeId: _collegeId);
      final hRepo = ref.read(hostelRepositoryProvider);
      final list = await hRepo.listHostels(overrideCollegeId: _collegeId);
      if (mounted) setState(() => _hostels = list);

      // Load allotted count per hostel from active allotments
      for (final h in list) {
        final allotments = await hRepo.listAllotments(
          overrideCollegeId: _collegeId,
          status: 'ACTIVE',
          page: 1,
          take: 500,
        );
        final hostelAllotments = allotments.where((a) => a.hostelId == h.id).length;
        if (mounted) setState(() => _allottedCounts[h.id] = hostelAllotments);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = picked;
        _dateCtrl.text = _fmtDate(picked);
      });
    }
  }

  int _totalAllotted() {
    return _allottedCounts.values.fold(0, (s, v) => s + v);
  }

  Future<void> _openMarkAttendance() async {
    if (_hostels.isEmpty) {
      _snack('No hostels found');
      return;
    }
    final marked = await context.push<bool>(
      '/college/${_collegeId}/hostel/attendance/mark',
      extra: {'collegeId': _collegeId, 'date': _selectedDate},
    );
    if (marked == true && mounted) {
      _snack('Attendance updated');
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // ═════════════════════════ UI ═════════════════════════

  Text _t(String v, double size,
          [Color c = AppColors.textPrimary, FontWeight w = FontWeight.w600]) =>
      Text(v,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: size, color: c, fontWeight: w, height: 1.25));

  Color _tint(Color c, [double o = 0.1]) =>
      Color.alphaBlend(c.withOpacity(o), AppColors.surface);

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(children: [
            _header(),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _loadHostels,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(12, 10, 12, 24 + bottom),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 600),
                        child: _body(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header() => ClipPath(
        clipper: _WaveClipper(),
        child: Container(
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
          padding: EdgeInsets.fromLTRB(
              4, MediaQuery.of(context).padding.top + 8, 12, 22),
          child: Row(children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            const Icon(Icons.fact_check_rounded, size: 32, color: Colors.white),
            const SizedBox(width: 10),
            Container(width: 1, height: 34, color: Colors.white38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _t('Hostel Attendance', 18, Colors.white, FontWeight.w800),
                  _t('Allotted students per hostel', 12, Colors.white),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Refresh',
              style: IconButton.styleFrom(backgroundColor: Colors.white12),
              icon: _loading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.refresh_rounded, color: Colors.white),
              onPressed: _loading ? null : _loadHostels,
            ),
          ]),
        ),
      );

  Widget _body() {
    if (_loading && _hostels.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 80),
        child: Center(
            child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }
    if (_error != null) {
      return Column(children: [_errorRow(_error!, _loadHostels)]);
    }
    if (_hostels.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 60),
        child: Column(children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: _tint(AppColors.primary),
            child: const Icon(Icons.apartment_rounded,
                size: 38, color: AppColors.primary),
          ),
          const SizedBox(height: 12),
          _t('No hostels found', 16, AppColors.primary, FontWeight.w800),
          const SizedBox(height: 4),
          _t('Add a hostel building to start marking attendance', 12,
              AppColors.textMuted),
        ]),
      );
    }

    return Column(children: [
      _summary(),
      const SizedBox(height: 12),
      _dateCard(),
      const SizedBox(height: 12),
      _markButton(),
      const SizedBox(height: 16),
      _sectionTab('Hostels (${_hostels.length})', Icons.apartment_rounded),
      const SizedBox(height: 10),
      for (final h in _hostels) _hostelCard(h),
    ]);
  }

  Widget _summary() {
    Widget stat(String label, String value, IconData icon) => Expanded(
          child: Row(children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: Colors.white24,
              child: Icon(icon, size: 22, color: Colors.white),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _t(value, 22, Colors.white, FontWeight.w800),
                  _t(label, 12, Colors.white),
                ],
              ),
            ),
          ]),
        );

    return Container(
      padding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(children: [
        Positioned(
          right: -10,
          top: -20,
          child: Icon(Icons.location_city_rounded,
              size: 100, color: Colors.white.withOpacity(.10)),
        ),
        Row(children: [
          stat('Total Hostels', '${_hostels.length}',
              Icons.apartment_rounded),
          Container(width: 1, height: 40, color: Colors.white38),
          const SizedBox(width: 12),
          stat('Allotted Students', '${_totalAllotted()}',
              Icons.groups_rounded),
        ]),
      ]),
    );
  }

  Widget _card(Widget child) => Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: AppColors.primary.withOpacity(.10),
                blurRadius: 12,
                offset: const Offset(0, 4)),
          ],
        ),
        child: child,
      );

  Widget _dateCard() => _card(Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _pickDate,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: _tint(AppColors.primary),
                child: const Icon(Icons.calendar_month_rounded,
                    color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _t('Attendance Date', 12, AppColors.textMuted),
                    _t(_fmtDisplay(_selectedDate), 16, AppColors.textPrimary,
                        FontWeight.w800),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                    color: _tint(AppColors.primary),
                    borderRadius: BorderRadius.circular(20)),
                child: _t('Change', 12, AppColors.primary, FontWeight.w800),
              ),
            ]),
          ),
        ),
      ));

  Widget _markButton() => Material(
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _openMarkAttendance,
          child: Ink(
            height: 52,
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.edit_calendar_rounded,
                  size: 22, color: Colors.white),
              const SizedBox(width: 10),
              _t('Mark Attendance', 15, Colors.white, FontWeight.w800),
            ]),
          ),
        ),
      );

  Widget _sectionTab(String title, IconData icon) => Align(
        alignment: Alignment.centerLeft,
        child: ClipPath(
          clipper: _TabClipper(),
          child: Container(
            width: 190,
            height: 38,
            padding: const EdgeInsets.only(left: 14),
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(children: [
              Icon(icon, size: 19, color: Colors.white),
              const SizedBox(width: 8),
              _t(title, 14, Colors.white, FontWeight.w800),
            ]),
          ),
        ),
      );

  Widget _hostelCard(Hostel h) {
    final allotted = _allottedCounts[h.id] ?? 0;
    final total = _totalAllotted();
    final share = total > 0 ? allotted / total : 0.0;
    final boys = h.type == 'BOYS';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _card(Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _openMarkAttendance,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primary,
                child: Icon(
                    boys ? Icons.male_rounded : Icons.female_rounded,
                    color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _t(h.name, 15, AppColors.textPrimary, FontWeight.w800),
                    const SizedBox(height: 4),
                    Row(children: [
                      _pill(boys ? 'Boys Hostel' : 'Girls Hostel',
                          AppColors.primary),
                      const SizedBox(width: 6),
                      Flexible(
                        child: _pill(
                            '$allotted student${allotted != 1 ? 's' : ''}',
                            AppColors.success),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: share.clamp(0.0, 1.0).toDouble(),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(3),
                      color: AppColors.primary,
                      backgroundColor: AppColors.border,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 14,
                backgroundColor: _tint(AppColors.primary, .14),
                child: const Icon(Icons.chevron_right_rounded,
                    size: 20, color: AppColors.primary),
              ),
            ]),
          ),
        ),
      )),
    );
  }

  Widget _pill(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
            color: _tint(color, .14), borderRadius: BorderRadius.circular(20)),
        child: _t(label, 11, color, FontWeight.w800),
      );

  Widget _errorRow(String message, VoidCallback onRetry) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.danger.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.danger.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 20, color: AppColors.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.danger)),
          ),
          const SizedBox(width: 10),
          TextButton(
            onPressed: onRetry,
            child: const Text('Retry', style: TextStyle(
                fontSize: 12, color: AppColors.primary,
                fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(0, s.height - 8)
    ..quadraticBezierTo(s.width * .45, s.height + 4, s.width * .75, s.height - 3)
    ..quadraticBezierTo(s.width * .9, s.height - 7, s.width, s.height - 18)
    ..lineTo(s.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _TabClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(s.width, 0)
    ..quadraticBezierTo(s.width - 14, s.height, s.width - 40, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}