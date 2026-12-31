import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../data/exam_models.dart';
import '../../data/exam_repository.dart';

class ExamDetailPage extends ConsumerStatefulWidget {
  final String examId;
  final String? collegeId;
  const ExamDetailPage({super.key, required this.examId, this.collegeId});

  @override
  ConsumerState<ExamDetailPage> createState() => _ExamDetailPageState();
}

class _ExamDetailPageState extends ConsumerState<ExamDetailPage> {
  late Future<Exam> _future;
  bool _busy = false;

  String? get _cid {
    final c = widget.collegeId;
    if (c != null && c.isNotEmpty) return c;
    return ref.read(authProvider).user?.collegeId;
  }

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Exam> _load() =>
      examRepositoryProvider.getOne(widget.examId, overrideCollegeId: _cid);

  Future<void> _reload() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(success)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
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
        title: const Text('Exam Details',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: FutureBuilder<Exam>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary));
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.textMuted),
                      const SizedBox(height: 12),
                      Text('Failed to load exam details',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      const SizedBox(height: 6),
                      Text('${snapshot.error}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => setState(() => _future = _load()),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }
            final e = snapshot.data!;
            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  18, 16, 18, 16 + MediaQuery.of(context).padding.bottom,
                ),
              children: [
                _hero(e),
                const SizedBox(height: 16),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                        child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: AppColors.primary))),
                  ),
                _actions(e),
                const SizedBox(height: 16),
                _papersSection(e),
              ],
            ),
          );
        },
      ),
      ),
    );
  }

  Widget _hero(Exam e) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.30),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(e.name,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.4)),
              ),
              _glassChip(e.type),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            [
              if (e.courseName != null && e.courseName!.isNotEmpty) e.courseName!,
              if (e.semesterName != null && e.semesterName!.isNotEmpty)
                e.semesterName!,
            ].join(' · '),
            style: TextStyle(
                color: Colors.white.withOpacity(0.88),
                fontSize: 13,
                fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _glassStat(Icons.menu_book_rounded, '${e.papersCount}', 'Subjects'),
              const SizedBox(width: 10),
              _glassStat(
                  Icons.assignment_rounded,
                  e.status == 'DRAFT'
                      ? 'Draft'
                      : (e.status == 'PUBLISHED' ? 'Published' : 'Closed'),
                  'Status'),
              const SizedBox(width: 10),
              _glassStat(
                  Icons.emoji_events_rounded,
                  e.resultsPublished ? 'Out' : 'Pending',
                  'Results'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _glassChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(label,
          style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w800)),
    );
  }

  Widget _glassStat(IconData icon, String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.16),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, size: 17, color: Colors.white.withOpacity(0.95)),
            const SizedBox(height: 5),
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 1),
            Text(label,
                style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _actions(Exam e) {
    final actions = <Widget>[];
    if (e.status == 'DRAFT') {
      actions.add(_btn('Publish Exam', Icons.publish_rounded,
          () => _run(() => examRepositoryProvider.publish(widget.examId, overrideCollegeId: _cid), 'Exam published')));
      actions.add(_btn('Delete', Icons.delete_outline_rounded, _confirmDelete,
          danger: true));
    } else if (e.status == 'PUBLISHED') {
      actions.add(_btn('Close Exam', Icons.lock_outline_rounded,
          () => _run(() => examRepositoryProvider.close(widget.examId, overrideCollegeId: _cid), 'Exam closed')));
      if (!e.resultsPublished) {
        actions.add(_btn('Publish Results', Icons.verified_rounded,
            () => _run(() => examRepositoryProvider.publishResults(widget.examId, overrideCollegeId: _cid), 'Results published')));
      } else {
        actions.add(_btn('Reopen Results', Icons.replay_rounded,
            () => _run(() => examRepositoryProvider.reopenResults(widget.examId, overrideCollegeId: _cid), 'Results reopened')));
      }
    }
    if (actions.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 10, runSpacing: 10, children: actions);
  }

  Widget _btn(String label, IconData icon, VoidCallback onTap,
      {bool danger = false}) {
    final color = danger ? AppColors.danger : AppColors.primary;
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: _busy ? null : onTap,
        borderRadius: BorderRadius.circular(13),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: AppColors.textOnPrimary),
              const SizedBox(width: 8),
              Text(label,
                  style: const TextStyle(
                      color: AppColors.textOnPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete exam?'),
        content: const Text(
            'This permanently removes the exam, its subject papers and marks.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete',
                  style: TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (ok == true) {
      await _run(() async {
        await examRepositoryProvider.remove(widget.examId,
            overrideCollegeId: _cid);
      }, 'Exam deleted');
      if (mounted) Navigator.of(context).pop();
    }
  }

  // ── Papers ─────────────────────────────────────────────────────────────
  Widget _papersSection(Exam e) {
    final editable = e.status != 'CLOSED';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Subject Papers',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const Spacer(),
            if (editable)
              TextButton.icon(
                onPressed: _busy ? null : () => _openPaperForm(e, null),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Paper'),
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    textStyle: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 13.5)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (e.papers.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                const Icon(Icons.menu_book_outlined,
                    size: 36, color: AppColors.textMuted),
                const SizedBox(height: 10),
                const Text('No subject papers yet',
                    style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 4),
                Text(
                    editable
                        ? 'Add papers for each subject in this exam.'
                        : 'No papers were added to this exam.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted)),
              ],
            ),
          )
        else
          ...e.papers.map((p) => _paperCard(e, p, editable)),
      ],
    );
  }

  Widget _paperCard(Exam e, ExamPaper p, bool editable) {
    return InkWell(
      onTap: () => _openMarks(e, p),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.accent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.menu_book_rounded,
                  color: AppColors.accent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                            p.subjectName ??
                                (p.subjectCode?.isNotEmpty == true
                                    ? p.subjectCode!
                                    : 'General'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary)),
                      ),
                      if (p.subjectCode != null && p.subjectCode!.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        _badge(p.subjectCode!, AppColors.textMuted),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(Icons.calendar_today_rounded,
                          size: 13, color: AppColors.accent),
                      const SizedBox(width: 4),
                      Text(_fmtDate(p.examDate),
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accent)),
                      const SizedBox(width: 10),
                      const Icon(Icons.schedule_rounded,
                          size: 13, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text('${p.startTime} · ${p.durationMins}m',
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.emoji_events_rounded,
                          size: 13, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text('${p.totalMarks} · pass ${p.passingMarks}',
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted)),
                      const SizedBox(width: 10),
                      const Icon(Icons.people_alt_rounded,
                          size: 13, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text('${p.marksCount} marks',
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted)),
                    ],
                  ),
                ],
              ),
            ),
            if (editable)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded,
                    size: 20, color: AppColors.textMuted),
                onSelected: (v) {
                  if (v == 'edit') _openPaperForm(e, p);
                  if (v == 'delete') _confirmDeletePaper(e, p);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit paper')),
                  PopupMenuItem(value: 'delete', child: Text('Remove paper')),
                ],
              )
            else
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color)),
    );
  }

  Future<void> _openPaperForm(Exam e, ExamPaper? existing) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PaperFormPage(
          examId: e.id,
          collegeId: _cid,
          courseOfferingId: e.courseOfferingId,
          semesterId: e.semesterId,
          existing: existing,
        ),
      ),
    );
    if (changed == true) _reload();
  }

  Future<void> _confirmDeletePaper(Exam e, ExamPaper p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove paper?'),
        content: const Text('Marks for this subject paper will be deleted.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove',
                  style: TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (ok == true) {
      await _run(
          () => examRepositoryProvider.removePaper(e.id, p.id,
              overrideCollegeId: _cid),
          'Paper removed');
    }
  }

  void _openMarks(Exam e, ExamPaper p) {
    Navigator.of(context)
        .push(MaterialPageRoute(
      builder: (_) => PaperMarksPage(
        examId: e.id,
        paper: p,
        collegeId: _cid,
        resultsPublished: e.resultsPublished,
      ),
    ))
        .then((_) => _reload());
  }

  String _fmtDate(String iso) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }
}

// ════════════════════════════════════════════════════════════
// PAPER FORM (add / edit a subject paper)
// ════════════════════════════════════════════════════════════
class PaperFormPage extends ConsumerStatefulWidget {
  final String examId;
  final String? collegeId;
  final String courseOfferingId;
  final String semesterId;
  final ExamPaper? existing;
  const PaperFormPage({
    super.key,
    required this.examId,
    this.collegeId,
    required this.courseOfferingId,
    required this.semesterId,
    this.existing,
  });

  @override
  ConsumerState<PaperFormPage> createState() => _PaperFormPageState();
}

class _PaperFormPageState extends ConsumerState<PaperFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _startCtrl = TextEditingController(text: '09:00');
  final _durationCtrl = TextEditingController(text: '180');
  final _totalCtrl = TextEditingController(text: '100');
  final _passCtrl = TextEditingController(text: '35');
  final _internalMaxCtrl = TextEditingController(text: '0');
  final _practicalMaxCtrl = TextEditingController(text: '0');
  final _roomCtrl = TextEditingController();

  DateTime? _date;
  String? _subjectId;
  List<CourseSubject> _assigned = [];
  bool _loading = false;
  bool _catalogLoading = true;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _startCtrl.text = ex.startTime;
      _durationCtrl.text = '${ex.durationMins}';
      _totalCtrl.text = '${ex.totalMarks}';
      _passCtrl.text = '${ex.passingMarks}';
      _internalMaxCtrl.text = '${ex.internalMaxMarks}';
      _practicalMaxCtrl.text = '${ex.practicalMaxMarks}';
      _roomCtrl.text = ex.room ?? '';
      _date = DateTime.tryParse(ex.examDate);
      _subjectId = ex.subjectId;
    }
    _loadAssignedSubjects();
  }

  Future<void> _loadAssignedSubjects() async {
    final cid = widget.collegeId;
    if (cid == null) {
      setState(() => _catalogLoading = false);
      return;
    }
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadCourseSubjects(
      collegeId: cid,
      courseOfferingId: widget.courseOfferingId,
      semesterId: widget.semesterId,
    );
    final assigned = List<CourseSubject>.from(academic.courseSubjects);
    if (_subjectId != null &&
        !assigned.any((c) => c.subjectId == _subjectId)) {
      _subjectId = null;
    }
    if (mounted) {
      setState(() {
        _assigned = assigned;
        _catalogLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _startCtrl.dispose();
    _durationCtrl.dispose();
    _totalCtrl.dispose();
    _passCtrl.dispose();
    _internalMaxCtrl.dispose();
    _practicalMaxCtrl.dispose();
    _roomCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_date == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a date')),
      );
      return;
    }
    setState(() => _loading = true);
    final body = {
      if (_subjectId != null) 'subjectId': _subjectId,
      'examDate': _fmtDate(_date!),
      'startTime': _startCtrl.text.trim().isEmpty ? '09:00' : _startCtrl.text.trim(),
      'durationMins': int.tryParse(_durationCtrl.text) ?? 180,
      'totalMarks': int.tryParse(_totalCtrl.text) ?? 100,
      'passingMarks': int.tryParse(_passCtrl.text) ?? 35,
      'internalMaxMarks': int.tryParse(_internalMaxCtrl.text) ?? 0,
      'practicalMaxMarks': int.tryParse(_practicalMaxCtrl.text) ?? 0,
      if (_roomCtrl.text.trim().isNotEmpty) 'room': _roomCtrl.text.trim(),
    };
    try {
      if (_isEdit) {
        await examRepositoryProvider.updatePaper(
            widget.examId, widget.existing!.id, body,
            overrideCollegeId: widget.collegeId);
      } else {
        await examRepositoryProvider.addPaper(widget.examId, body,
            overrideCollegeId: widget.collegeId);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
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
        title: Text(_isEdit ? 'Edit Paper' : 'Add Subject Paper',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20, 16, 20, 16 + MediaQuery.of(context).padding.bottom,
          ),
          child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                value: _subjectId,
                isExpanded: true,
                decoration: _dec('Subject (optional)', null),
                hint: Text(
                    _catalogLoading
                        ? 'Loading subjects...'
                        : (_assigned.isEmpty
                            ? 'No subjects assigned to this class'
                            : 'General / any'),
                    style: const TextStyle(
                        fontSize: 13.5, color: AppColors.textMuted)),
                items: _assigned
                    .map((cs) => DropdownMenuItem(
                          value: cs.subjectId,
                          child: Text(_subjectLabel(cs),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600)),
                        ))
                    .toList(),
                onChanged: (_catalogLoading || _assigned.isEmpty)
                    ? null
                    : (v) => setState(() => _subjectId = v),
              ),
              const SizedBox(height: 14),
              _dateField(),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                      child: _field('Start time', _startCtrl, '09:00')),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _field('Duration (min)', _durationCtrl, '180',
                          keyboardType: TextInputType.number)),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                      child: _field('Total marks', _totalCtrl, '100',
                          keyboardType: TextInputType.number)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _field('Passing marks', _passCtrl, '35',
                          keyboardType: TextInputType.number)),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                      child: _field('Internal max', _internalMaxCtrl, '0',
                          keyboardType: TextInputType.number)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _field('Practical max', _practicalMaxCtrl, '0',
                          keyboardType: TextInputType.number)),
                ],
              ),
              const SizedBox(height: 8),
              _externalHint(),
              const SizedBox(height: 14),
              _field('Room (optional)', _roomCtrl, 'e.g. Block A-101'),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _loading ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.textOnPrimary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.4, color: Colors.white))
                      : Text(_isEdit ? 'Save Changes' : 'Add Paper',
                          style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800)),
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _subjectLabel(CourseSubject cs) {
    final name = cs.subjectName.trim();
    final code = cs.subjectCode.trim();
    if (name.isNotEmpty && code.isNotEmpty) return '$name ($code)';
    if (name.isNotEmpty) return name;
    if (code.isNotEmpty) return code;
    return 'Subject';
  }

  Widget _externalHint() {
    final total = int.tryParse(_totalCtrl.text) ?? 0;
    final internal = int.tryParse(_internalMaxCtrl.text) ?? 0;
    final practical = int.tryParse(_practicalMaxCtrl.text) ?? 0;
    final external = (total - internal - practical);
    final valid = external >= 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: (valid ? AppColors.primary : AppColors.danger).withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: (valid ? AppColors.primary : AppColors.danger)
                .withOpacity(0.30)),
      ),
      child: Row(
        children: [
          Icon(valid ? Icons.info_outline_rounded : Icons.error_outline_rounded,
              size: 16, color: valid ? AppColors.primary : AppColors.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              valid
                  ? 'External (exam) max: $external  ·  Total $total = Internal $internal + Practical $practical + External $external'
                  : 'Internal + Practical cannot exceed Total marks',
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: valid ? AppColors.textPrimary : AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController c, String hint,
      {TextInputType? keyboardType}) {
    return TextFormField(
      controller: c,
      keyboardType: keyboardType,
      decoration: _dec(label, hint),
    );
  }

  Widget _dateField() {
    return TextFormField(
      readOnly: true,
      controller:
          TextEditingController(text: _date == null ? '' : _fmtDate(_date!)),
      decoration: _dec('Exam date', null).copyWith(
        suffixIcon: const Icon(Icons.calendar_today_rounded,
            size: 18, color: AppColors.textMuted),
      ),
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: _date ?? now,
          firstDate: DateTime(now.year - 1),
          lastDate: DateTime(now.year + 2),
        );
        if (picked != null) setState(() => _date = picked);
      },
      validator: (v) => _date == null ? 'Required' : null,
    );
  }

  InputDecoration _dec(String label, String? hint) => InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary, width: 2)),
      );

  String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

// ════════════════════════════════════════════════════════════
// PAPER MARKS (entry or read-only)
// ════════════════════════════════════════════════════════════
class PaperMarksPage extends ConsumerStatefulWidget {
  final String examId;
  final ExamPaper paper;
  final String? collegeId;
  final bool resultsPublished;
  const PaperMarksPage({
    super.key,
    required this.examId,
    required this.paper,
    this.collegeId,
    required this.resultsPublished,
  });

  @override
  ConsumerState<PaperMarksPage> createState() => PaperMarksPageState();
}

class PaperMarksPageState extends ConsumerState<PaperMarksPage> {
  late Future<List<RosterEntry>> _roster;
  final _ctrls = <String, TextEditingController>{};
  final _iCtrl = <String, TextEditingController>{};
  final _pCtrl = <String, TextEditingController>{};
  final _eCtrl = <String, TextEditingController>{};
  List<RosterEntry> _rosterList = const [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _roster = examRepositoryProvider.roster(widget.examId,
        overrideCollegeId: widget.collegeId);
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    for (final c in _iCtrl.values) {
      c.dispose();
    }
    for (final c in _pCtrl.values) {
      c.dispose();
    }
    for (final c in _eCtrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _ctrl(RosterEntry r) {
    return _ctrls.putIfAbsent(r.studentId, () {
      final existing = widget.paper.marks
          .where((m) => m.studentId == r.studentId)
          .firstOrNull;
      return TextEditingController(
          text: existing?.marksObtained.toString() ?? '');
    });
  }

  ExamMark? _existing(RosterEntry r) => widget.paper.marks
      .where((m) => m.studentId == r.studentId)
      .firstOrNull;

  TextEditingController _i(RosterEntry r) {
    return _iCtrl.putIfAbsent(r.studentId, () {
      final m = _existing(r);
      return TextEditingController(
          text: m?.internalMarks?.toString() ?? '');
    });
  }

  TextEditingController _p(RosterEntry r) {
    return _pCtrl.putIfAbsent(r.studentId, () {
      final m = _existing(r);
      return TextEditingController(
          text: m?.practicalMarks?.toString() ?? '');
    });
  }

  TextEditingController _e(RosterEntry r) {
    return _eCtrl.putIfAbsent(r.studentId, () {
      final m = _existing(r);
      final ext = m == null
          ? null
          : (m.marksObtained - (m.internalMarks ?? 0) - (m.practicalMarks ?? 0));
      return TextEditingController(text: ext?.toString() ?? '');
    });
  }

  int _parseOrZero(TextEditingController c) {
    final raw = c.text.trim();
    if (raw.isEmpty) return 0;
    return int.tryParse(raw) ?? 0;
  }

  Future<void> _save() async {
    final components = widget.paper.hasComponents;
    final marks = <Map<String, dynamic>>[];
    for (final r in _rosterList) {
      if (components) {
        marks.add({
          'studentId': r.studentId,
          'internalMarks': _parseOrZero(_i(r)),
          'practicalMarks': _parseOrZero(_p(r)),
          'externalMarks': _parseOrZero(_e(r)),
        });
      } else {
        final raw = _ctrl(r).text.trim();
        final val = int.tryParse(raw);
        if (raw.isEmpty || val == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Enter valid marks for all students')),
          );
          return;
        }
        marks.add({'studentId': r.studentId, 'marksObtained': val});
      }
    }
    if (marks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No students to save marks for')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await examRepositoryProvider.saveMarks(
          widget.examId, widget.paper.id, marks,
          overrideCollegeId: widget.collegeId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Marks saved')),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.paper;
    final readOnly = widget.resultsPublished;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: Text(p.subjectName ?? 'Marks',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: AppColors.surface,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  _info(Icons.calendar_today_rounded, _fmtDate(p.examDate)),
                  const SizedBox(width: 16),
                  _info(Icons.schedule_rounded, p.startTime),
                  const Spacer(),
                  _info(Icons.emoji_events_rounded,
                      '${p.totalMarks} (pass ${p.passingMarks})'),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<RosterEntry>>(
                future: _roster,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(
                        child:
                            CircularProgressIndicator(color: AppColors.primary));
                  }
                  final roster = snap.data ?? const [];
                  if (roster.isEmpty) {
                    return const Center(
                      child: Text(
                          'No students enrolled for this semester.',
                          style: TextStyle(
                              color: AppColors.textMuted, fontSize: 13)),
                    );
                  }
                  if (readOnly) {
                    final markMap = {
                      for (final m in p.marks) m.studentId: m
                    };
                    _rosterList = roster;
                    return ListView(
                      padding: EdgeInsets.fromLTRB(
                        16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
                      ),
                      children: roster
                          .map((r) => _readonlyCard(r, markMap[r.studentId], p))
                          .toList(),
                    );
                  }
                  _rosterList = roster;
                  return ListView(
                    padding: EdgeInsets.fromLTRB(
                      16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
                    ),
                  children: [
                    ...roster.map((r) => _editableCard(r, p)),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textOnPrimary,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13)),
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.4, color: Colors.white))
                            : const Text('Save Marks',
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      )),
    );
  }

  Widget _nameBlock(RosterEntry r) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r.name,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary)),
          if ((r.rollNumber ?? '').isNotEmpty || (r.code ?? '').isNotEmpty)
            Text(
                [
                  if ((r.rollNumber ?? '').isNotEmpty) r.rollNumber!,
                  if ((r.code ?? '').isNotEmpty) r.code!,
                ].join(' · '),
                style: const TextStyle(
                    fontSize: 11.5, color: AppColors.textMuted)),
        ],
      );

  Widget _miniField(
      TextEditingController ctrl, String label, int max, double width) {
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted)),
          const SizedBox(height: 3),
          TextFormField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              isDense: true,
              hintText: '0',
              filled: true,
              fillColor: AppColors.surfaceAlt,
              contentPadding:
                  const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide:
                    const BorderSide(color: AppColors.primary, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _editableCard(RosterEntry r, ExamPaper p) {
    final card = Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: p.hasComponents
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _nameBlock(r),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _miniField(_i(r), 'Internal /${p.internalMaxMarks}',
                        p.internalMaxMarks, 70),
                    const SizedBox(width: 8),
                    _miniField(_p(r), 'Practical /${p.practicalMaxMarks}',
                        p.practicalMaxMarks, 70),
                    const SizedBox(width: 8),
                    _miniField(_e(r), 'External /${p.externalMaxMarks}',
                        p.externalMaxMarks, 70),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Total = sum',
                        style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted),
                      ),
                    ),
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: _nameBlock(r)),
                SizedBox(
                  width: 88,
                  height: 42,
                  child: TextFormField(
                    controller: _ctrl(r),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: '0',
                      filled: true,
                      fillColor: AppColors.surfaceAlt,
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                            color: AppColors.primary, width: 2),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
    return card;
  }

  Widget _readonlyCard(RosterEntry r, ExamMark? m, ExamPaper p) {
    final external = m == null
        ? null
        : (m.marksObtained - (m.internalMarks ?? 0) - (m.practicalMarks ?? 0));
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _nameBlock(r)),
              if (m != null && m.grade != null && m.grade!.isNotEmpty) ...[
                _badge(m.grade!, AppColors.accent),
                const SizedBox(width: 8),
              ],
              Text(m == null ? '—' : '${m.marksObtained}',
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary)),
              const SizedBox(width: 4),
              Text('/${p.totalMarks}',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textMuted)),
              const SizedBox(width: 8),
              Icon(
                  m == null
                      ? Icons.remove
                      : (m.passed ? Icons.check_circle : Icons.cancel),
                  size: 18,
                  color: m == null
                      ? AppColors.textMuted
                      : (m.passed ? AppColors.success : AppColors.danger)),
            ],
          ),
          if (p.hasComponents && m != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                _breakdown('Internal', m.internalMarks),
                const SizedBox(width: 8),
                _breakdown('Practical', m.practicalMarks),
                const SizedBox(width: 8),
                _breakdown('External', external),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _breakdown(String label, int? value) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              Text(value == null ? '—' : '$value',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary)),
              Text(label,
                  style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted)),
            ],
          ),
        ),
      );

  Widget _info(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.accent),
        const SizedBox(width: 4),
        Flexible(
          child: Text(text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted)),
        ),
      ],
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color)),
    );
  }

  String _fmtDate(String iso) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }
}