import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/college_academic_api.dart';
import '../../data/admissions_repository.dart';
import '../../data/models/admission_model.dart';
import 'admission_form_page.dart';

class AdmissionDetailPage extends ConsumerStatefulWidget {
  final String id;
  final String? collegeId;
  const AdmissionDetailPage({super.key, required this.id, this.collegeId});

  @override
  ConsumerState<AdmissionDetailPage> createState() =>
      _AdmissionDetailPageState();
}

class _AdmissionDetailPageState extends ConsumerState<AdmissionDetailPage> {
  AdmissionModel? _a;
  bool _loading = true;
  bool _busy = false;

  final Map<String, String> _courseNames = {};
  final Map<String, String> _deptNames = {};
  final Map<String, String> _yearNames = {};
  final Map<String, String> _semesterNames = {};

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final a = await admissionsRepositoryProvider.getOne(widget.id,
          overrideCollegeId: widget.collegeId);
      if (mounted) {
        setState(() {
          _a = a;
          _loading = false;
        });
      }
      await _loadNames();
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack('Error: $e');
      }
    }
  }

  Future<void> _loadNames() async {
    final cid = _college;
    if (cid.isEmpty) return;
    try {
      final api = CollegeAcademicApi.instance;
      final r = await Future.wait([
        api.listCourses(cid),
        api.listDepartments(cid),
        api.listAcademicYears(cid),
        api.listSemesters(cid),
      ]);
      final courses = r[0] as List;
      final depts = r[1] as List;
      final years = r[2] as List;
      final sems = r[3] as List;
      if (mounted) {
        setState(() {
          for (final c in courses) {
            _courseNames[c.id.toString()] = c.name.toString();
          }
          for (final d in depts) {
            _deptNames[d.id.toString()] = d.name.toString();
          }
          for (final y in years) {
            _yearNames[y.id.toString()] = y.name.toString();
          }
          for (final s in sems) {
            _semesterNames[s.id.toString()] = s.semesterLabel.toString();
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _setStatus(String s) async {
    setState(() => _busy = true);
    try {
      await admissionsRepositoryProvider.setStatus(widget.id, s,
          overrideCollegeId: widget.collegeId);
      await _load();
      if (mounted) _snack('Status updated to $s');
    } catch (e) {
      if (mounted) _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Admission',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.danger)),
        content: Text(
            'Delete application ${_a?.applicationNo ?? ''}? This cannot be undone.',
            style:
                const TextStyle(fontSize: 13.5, color: AppColors.textMuted)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: AppColors.textWhite),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await admissionsRepositoryProvider.delete(widget.id,
          overrideCollegeId: widget.collegeId);
      if (mounted) {
        _snack('Admission deleted');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) _snack('Error: $e');
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Color _statusColor(String s) {
    switch (s) {
      case 'ADMITTED':
        return AppColors.success;
      case 'REJECTED':
      case 'WITHDRAWN':
        return AppColors.danger;
      case 'SHORTLISTED':
        return AppColors.accent;
      case 'CONTACTED':
        return AppColors.warning;
      default:
        return AppColors.textMuted;
    }
  }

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

  String _or(String? v) => (v == null || v.trim().isEmpty) ? '-' : v;

  String _name(Map<String, String> map, String? id) =>
      (id == null || id.isEmpty) ? '-' : (map[id] ?? id);

  @override
  Widget build(BuildContext context) {
    final a = _a;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(children: [
            _header(a),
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
                        : a == null
                            ? _notFound()
                            : RefreshIndicator(
                                color: AppColors.primary,
                                onRefresh: _load,
                                child: _content(a),
                              ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header(AdmissionModel? a) => ClipPath(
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
                  _t('Admission Details', 18, Colors.white, FontWeight.w800),
                  if (a != null) _t(a.applicationNo, 12, Colors.white),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_rounded, color: Colors.white),
              onPressed: a == null
                  ? null
                  : () async {
                      await Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => AdmissionFormPage(
                                  collegeId: widget.collegeId, initial: a)));
                      _load();
                    },
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_forever_rounded,
                  color: Colors.white),
              onPressed: a == null ? null : _delete,
            ),
          ]),
        ),
      );

  Widget _notFound() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: _tint(AppColors.primary),
            child: const Icon(Icons.search_off_rounded,
                color: AppColors.primary, size: 36),
          ),
          const SizedBox(height: 16),
          _t('Not found', 16, AppColors.primary, FontWeight.w800),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () {
              setState(() => _loading = true);
              _load();
            },
            child: const Text('Retry'),
          ),
        ]),
      );

  Widget _content(AdmissionModel a) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
          12, 10, 12, 24 + MediaQuery.of(context).padding.bottom),
      children: [
        _profileBanner(a),
        const SizedBox(height: 14),
        if (_busy)
          const Center(
              child: CircularProgressIndicator(color: AppColors.primary))
        else
          _statusActions(a),
        _section('Student', Icons.person_rounded, [
          _row('Date of Birth', _or(a.dateOfBirth)),
          _row('Gender', _or(a.gender)),
          _row('Blood Group', _or(a.bloodGroup)),
        ]),
        _section('Parent', Icons.family_restroom_rounded, [
          _row('Father',
              _or('${a.fatherName ?? ''} ${a.fatherMobile ?? ''}'.trim())),
          _row('Mother',
              _or('${a.motherName ?? ''} ${a.motherMobile ?? ''}'.trim())),
          _row('Guardian', _or(a.guardianName)),
        ]),
        _section('Contact', Icons.call_rounded, [
          _row('Mobile', _or(a.studentMobile)),
          _row('Email', _or(a.studentEmail)),
          _row('Address', _or(a.permanentAddress)),
          _row('State / District', '${_or(a.state)} / ${_or(a.district)}'),
          _row('Pincode', _or(a.pincode)),
        ]),
        _section('Academic', Icons.school_rounded, [
          _row('Course', _name(_courseNames, a.courseId)),
          _row('Department', _name(_deptNames, a.departmentId)),
          _row('Academic Year', _name(_yearNames, a.academicYearId)),
          _row('Semester', _name(_semesterNames, a.semesterId)),
          _row('Batch', _or(a.admissionBatch)),
          _row('Year of Study', '${a.yearOfStudy}'),
          _row('Previous Qualification', _or(a.previousQualification)),
          _row('Previous Institution', _or(a.previousInstitution)),
          _row('Previous Marks', _or(a.previousMarks)),
        ]),
        _section('Documents', Icons.folder_rounded, [
          _docRow('Student Photo', a.studentPhotoUrl),
          _docRow('10th Marksheet', a.tenthMarksheetUrl),
          _docRow('12th Marksheet', a.twelfthMarksheetUrl),
          _docRow('Transfer Certificate', a.transferCertificateUrl),
        ]),
        if ((a.notes ?? '').isNotEmpty)
          _section('Notes', Icons.notes_rounded, [
            Text(a.notes!,
                style: const TextStyle(
                    fontSize: 13.5, color: AppColors.textPrimary)),
          ]),
      ],
    );
  }

  Widget _profileBanner(AdmissionModel a) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: Colors.white24,
            child: _t(
                a.studentName.isEmpty ? '?' : a.studentName[0].toUpperCase(),
                22,
                Colors.white,
                FontWeight.w900),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t(a.studentName, 17, Colors.white, FontWeight.w800, 2),
                const SizedBox(height: 2),
                _t(a.admissionType.replaceAll('_', ' '), 12, Colors.white70),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20)),
                  child: _t(a.status, 10.5, _statusColor(a.status),
                      FontWeight.w900),
                ),
              ],
            ),
          ),
        ]),
      );

  Widget _statusActions(AdmissionModel a) {
    const actions = [
      'CONTACTED',
      'SHORTLISTED',
      'ADMITTED',
      'REJECTED',
      'WITHDRAWN'
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: actions.where((s) => s != a.status).map((s) {
        final color = _statusColor(s);
        return ActionChip(
          label: _t(s[0] + s.substring(1).toLowerCase(), 12.5, color,
              FontWeight.w800),
          backgroundColor: _tint(color, .14),
          side: BorderSide(color: color.withOpacity(.3)),
          shape: const StadiumBorder(),
          onPressed: () => _setStatus(s),
        );
      }).toList(),
    );
  }

  Widget _section(String title, IconData icon, List<Widget> rows) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: ClipPath(
                clipper: _TabClipper(),
                child: Container(
                  width: 200,
                  height: 36,
                  padding: const EdgeInsets.only(left: 14),
                  decoration: const BoxDecoration(
                      gradient: AppColors.primaryGradient),
                  child: Row(children: [
                    Icon(icon, size: 18, color: Colors.white),
                    const SizedBox(width: 8),
                    _t(title, 14, Colors.white, FontWeight.w800),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
              decoration: _cardDeco(),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: rows),
            ),
          ],
        ),
      );

  // Side by side when there is room, stacked on narrow phones.
  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: LayoutBuilder(builder: (context, box) {
          final label = Text(k,
              style:
                  const TextStyle(fontSize: 12.5, color: AppColors.textMuted));
          final value = SelectableText(v,
              style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary));
          if (box.maxWidth < 300) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [label, const SizedBox(height: 2), value],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: box.maxWidth * .38, child: label),
              const SizedBox(width: 8),
              Expanded(child: value),
            ],
          );
        }),
      );

  Widget _docRow(String label, String? url) {
    final has = url != null && url.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Icon(has ? Icons.check_circle_rounded : Icons.cancel_outlined,
            size: 18, color: has ? AppColors.success : AppColors.textMuted),
        const SizedBox(width: 8),
        Expanded(child: _t(label, 13, AppColors.textPrimary, FontWeight.w600, 2)),
        if (has)
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              _snack('Link copied');
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copy link'),
          )
        else
          _t('Not uploaded', 12, AppColors.textMuted),
      ]),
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