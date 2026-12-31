import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../reports/data/report_pdf_export.dart';
import '../../data/admissions_repository.dart';
import '../../data/models/admission_model.dart';

const _maleColor = Color(0xFF3B82F6);
const _femaleColor = Color(0xFFEC4899);

class AdmissionAnalyticsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const AdmissionAnalyticsPage({super.key, this.collegeId});

  @override
  ConsumerState<AdmissionAnalyticsPage> createState() =>
      _AdmissionAnalyticsPageState();
}

class _AdmissionAnalyticsPageState
    extends ConsumerState<AdmissionAnalyticsPage> {
  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  AdmissionGenderStats? _genderStats;
  AdmissionReport? _report;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final repo = admissionsRepositoryProvider;
      final override = _college.isEmpty ? null : _college;
      final genderStats = await repo.genderStats(overrideCollegeId: override);
      final report = await repo.report(
        academicYearId: genderStats.academicYearId,
        overrideCollegeId: override,
      );
      if (mounted) {
        setState(() {
          _genderStats = genderStats;
          _report = report;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_genderStats == null) _error = '$e';
      });
      if (_genderStats != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  // ═════════════════════════ UI ═════════════════════════

  Text _t(String v, double size,
          [Color c = AppColors.textPrimary,
          FontWeight w = FontWeight.w600,
          int lines = 1]) =>
      Text(v,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
          style:
              TextStyle(fontSize: size, color: c, fontWeight: w, height: 1.25));

  Color _tint(Color c, [double o = 0.1]) =>
      Color.alphaBlend(c.withOpacity(o), AppColors.surface);

  BoxDecoration _cardDeco() => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: AppColors.primary.withOpacity(.10),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      );

  Color _genderColor(String g) => g == 'MALE'
      ? _maleColor
      : (g == 'FEMALE' ? _femaleColor : AppColors.textMuted);

  @override
  Widget build(BuildContext context) {
    final ready = !_loading && _error == null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(children: [
            _header(ready),
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: _loading
                        ? const Center(
                            child: CircularProgressIndicator(
                                color: AppColors.primary))
                        : _error != null
                            ? _errorState()
                            : _content(),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header(bool ready) => ClipPath(
        clipper: _WaveClipper(),
        child: Container(
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
          padding: EdgeInsets.fromLTRB(
              4, MediaQuery.of(context).padding.top + 8, 4, 24),
          child: Row(children: [
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.maybePop(context),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _t('Admission Analytics', 18, Colors.white, FontWeight.w800),
                  _t(_genderStats?.academicYear ?? 'Current Year', 12,
                      Colors.white),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Export PDF',
              icon: const Icon(Icons.picture_as_pdf_rounded),
              color: Colors.white,
              disabledColor: Colors.white38,
              onPressed: ready ? _confirmExportPdf : null,
            ),
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              onPressed: () => _load(),
            ),
          ]),
        ),
      );

  Widget _content() {
    final rows = _report?.rows ?? [];
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => _load(showSpinner: false),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
            12, 10, 12, 24 + MediaQuery.of(context).padding.bottom),
        // Item 0 is the summary block; records are built as they scroll in.
        itemCount: rows.length + 1,
        itemBuilder: (_, i) =>
            i == 0 ? _summary(rows.length) : _recordCard(rows[i - 1]),
      ),
    );
  }

  Widget _summary(int records) {
    final s = _genderStats;
    final male = s?.male ?? 0;
    final female = s?.female ?? 0;
    final other = s?.other ?? 0;
    final sum = male + female + other;
    final peak = [male, female, other, 1].reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          _tile('Total', s?.total ?? 0, AppColors.primary, Icons.groups_rounded),
          const SizedBox(width: 8),
          _tile('Male', male, _maleColor, Icons.male_rounded),
          const SizedBox(width: 8),
          _tile('Female', female, _femaleColor, Icons.female_rounded),
        ]),
        const SizedBox(height: 16),
        _tabTitle('Gender Distribution', Icons.bar_chart_rounded),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: _cardDeco(),
          child: Row(children: [
            _bar('Male', male, peak, sum, _maleColor),
            _bar('Female', female, peak, sum, _femaleColor),
            if (other > 0)
              _bar('Other', other, peak, sum, AppColors.textMuted),
          ]),
        ),
        const SizedBox(height: 16),
        _tabTitle('Records ($records)', Icons.checklist_rounded),
        const SizedBox(height: 10),
        if (records == 0)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: _cardDeco(),
            child: const Text('No admission records found',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
          ),
      ],
    );
  }

  Widget _tile(String label, int value, Color color, IconData icon) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          decoration: BoxDecoration(
            color: _tint(color, .08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withOpacity(.18)),
          ),
          child: Column(children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            _t('$value', 18, color, FontWeight.w900),
            _t(label, 10.5, AppColors.textPrimary, FontWeight.w700),
          ]),
        ),
      );

  Widget _bar(String label, int value, int peak, int sum, Color color) {
    final percent = sum > 0 ? (value / sum * 100).round() : 0;
    return Expanded(
      child: Column(children: [
        _t('$value', 14, color, FontWeight.w900),
        const SizedBox(height: 6),
        SizedBox(
          height: 130,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: 40,
              height: 130 * value / peak,
              decoration: BoxDecoration(
                color: color,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(10)),
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        const SizedBox(height: 6),
        _t(label, 12, AppColors.textPrimary, FontWeight.w700),
        _t('$percent%', 11, AppColors.textMuted),
      ]),
    );
  }

  Widget _tabTitle(String title, IconData icon) => Align(
        alignment: Alignment.centerLeft,
        child: ClipPath(
          clipper: _TabClipper(),
          child: Container(
            width: 220,
            height: 36,
            padding: const EdgeInsets.only(left: 14),
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(children: [
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              _t(title, 14, Colors.white, FontWeight.w800),
            ]),
          ),
        ),
      );

  Widget _info(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Icon(icon, size: 14, color: AppColors.textMuted),
          const SizedBox(width: 6),
          Expanded(child: _t(text, 12, AppColors.textMuted, FontWeight.w600, 2)),
        ]),
      );

  Widget _pill(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: _tint(color, .14), borderRadius: BorderRadius.circular(20)),
        child: _t(text, 10.5, color, FontWeight.w900),
      );

  Widget _recordCard(dynamic r) {
    final color = _genderColor(r.gender);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: _cardDeco(),
        child: Container(
          decoration: BoxDecoration(
              border: Border(left: BorderSide(color: color, width: 5))),
          padding: const EdgeInsets.all(12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              _pill(r.status, AppColors.primary),
              _pill(r.gender, color),
            ]),
            const SizedBox(height: 8),
            _t(r.studentName, 15, AppColors.textPrimary, FontWeight.w800, 2),
            _info(Icons.badge_outlined, r.applicationNo),
            _info(Icons.menu_book_rounded, r.courseName),
            _info(Icons.event_rounded, r.admissionDate),
          ]),
        ),
      ),
    );
  }

  Widget _errorState() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: _tint(AppColors.danger),
              child: const Icon(Icons.cloud_off_rounded,
                  size: 32, color: AppColors.danger),
            ),
            const SizedBox(height: 14),
            _t('Could not load analytics', 16, AppColors.textPrimary,
                FontWeight.w800, 2),
            const SizedBox(height: 6),
            _t(_error ?? '', 12.5, AppColors.textMuted, FontWeight.w500, 4),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => _load(),
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          ]),
        ),
      );

  // ═════════════════════════ Export ═════════════════════════

  Future<void> _confirmExportPdf() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Export PDF'),
        content: const Text('Download "Admission Report" as PDF?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white),
            child: const Text('Download'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) _exportPdf();
  }

  Future<void> _exportPdf() async {
    final s = _genderStats;
    final rows = _report?.rows ?? [];
    final messenger = ScaffoldMessenger.of(context);

    try {
      final collegeName = ref.read(authProvider).user?.collegeName ?? 'College';
      await exportReportPdf(
        filename: 'admission_report',
        title: 'Admission Report',
        subtitle:
            'Gender-wise Analytics | ${s?.academicYear ?? 'Current Year'}',
        headers: [
          'Application No',
          'Student Name',
          'Gender',
          'Admission Date',
          'Course Name',
          'Status'
        ],
        rows: rows
            .map((r) => [
                  r.applicationNo,
                  r.studentName,
                  r.gender,
                  r.admissionDate,
                  r.courseName,
                  r.status,
                ])
            .toList(),
        collegeName: collegeName,
        academicYear: s?.academicYear ?? '2026-27',
      );
      messenger.showSnackBar(const SnackBar(
          content: Text('Admission report exported as PDF')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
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