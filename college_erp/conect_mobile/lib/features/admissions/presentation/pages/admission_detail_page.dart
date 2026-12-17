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
  ConsumerState<AdmissionDetailPage> createState() => _AdmissionDetailPageState();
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
      if (mounted) setState(() {
        _a = a;
        _loading = false;
      });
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Admission',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.danger)),
        content: Text('Delete application ${_a?.applicationNo ?? ''}? This cannot be undone.',
            style: const TextStyle(fontSize: 13.5, color: AppColors.textMuted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger, foregroundColor: AppColors.textWhite),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Admission Details',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded, color: AppColors.textWhite),
            onPressed: _a == null
                ? null
                : () async {
                    await Navigator.push(context,
                        MaterialPageRoute(builder: (_) => AdmissionFormPage(collegeId: widget.collegeId, initial: _a)));
                    _load();
                  },
          ),
          IconButton(
            icon: const Icon(Icons.delete_forever_rounded, color: AppColors.textWhite),
            onPressed: _delete,
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : _a == null
                ? const Center(child: Text('Not found'))
                : _content(_a!),
      ),
    );
  }

  Widget _content(AdmissionModel a) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16, 14, 16, 14 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(a.studentName,
                        style: const TextStyle(
                            fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: _statusColor(a.status).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(a.status,
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w800, color: _statusColor(a.status))),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('${a.applicationNo} · ${a.admissionType.replaceAll('_', ' ')}',
                  style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_busy) const Center(child: CircularProgressIndicator(color: AppColors.primary)),
        if (!_busy) _statusActions(a),
        const SizedBox(height: 8),
        _section('Student'),
        _row('Date of Birth', a.dateOfBirth ?? '-'),
        _row('Gender', a.gender ?? '-'),
        _row('Blood Group', a.bloodGroup ?? '-'),
        _section('Parent'),
        _row("Father", '${a.fatherName ?? '-'} ${a.fatherMobile ?? ''}'),
        _row("Mother", '${a.motherName ?? '-'} ${a.motherMobile ?? ''}'),
        _row('Guardian', a.guardianName ?? '-'),
        _section('Contact'),
        _row('Mobile', a.studentMobile ?? '-'),
        _row('Email', a.studentEmail ?? '-'),
        _row('Address', a.permanentAddress ?? '-'),
        _row('State / District', '${a.state ?? '-'} / ${a.district ?? '-'}'),
        _row('Pincode', a.pincode ?? '-'),
        _section('Academic'),
        _row('Course', _courseNames[a.courseId] ?? a.courseId),
        _row('Department', (a.departmentId == null || a.departmentId!.isEmpty) ? '-' : (_deptNames[a.departmentId] ?? a.departmentId!)),
        _row('Academic Year', _yearNames[a.academicYearId] ?? a.academicYearId),
        _row('Semester', (a.semesterId == null || a.semesterId!.isEmpty) ? '-' : (_semesterNames[a.semesterId] ?? a.semesterId!)),
        _row('Batch', a.admissionBatch ?? '-'),
        _row('Year of Study', '${a.yearOfStudy}'),
        _row('Previous Qualification', a.previousQualification ?? '-'),
        _row('Previous Institution', a.previousInstitution ?? '-'),
        _row('Previous Marks', a.previousMarks ?? '-'),
        _section('Documents'),
        _docRow('Student Photo', a.studentPhotoUrl),
        _docRow('10th Marksheet', a.tenthMarksheetUrl),
        _docRow('12th Marksheet', a.twelfthMarksheetUrl),
        _docRow('Transfer Certificate', a.transferCertificateUrl),
        if ((a.notes ?? '').isNotEmpty) ...[
          _section('Notes'),
          Text(a.notes!, style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary)),
        ],
      ],
    );
  }

  Widget _statusActions(AdmissionModel a) {
    final actions = <String>['CONTACTED', 'SHORTLISTED', 'ADMITTED', 'REJECTED', 'WITHDRAWN'];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: actions
          .where((s) => s != a.status)
          .map((s) => ActionChip(
                label: Text(s.toLowerCase(),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                backgroundColor: _statusColor(s).withOpacity(0.14),
                side: BorderSide(color: _statusColor(s).withOpacity(0.4)),
                onPressed: () => _setStatus(s),
              ))
          .toList(),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(t.toUpperCase(),
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textMuted, letterSpacing: 0.6)),
      );

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: 150,
                child: Text(k, style: const TextStyle(fontSize: 13, color: AppColors.textMuted))),
            Expanded(
                child: Text(v,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary))),
          ],
        ),
      );

  Widget _docRow(String label, String? url) {
    final has = url != null && url.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textMuted))),
          if (has)
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: url));
                _snack('Link copied');
              },
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Copy link'),
            )
          else
            const Text('Not uploaded',
                style: TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
        ],
      ),
    );
  }
}