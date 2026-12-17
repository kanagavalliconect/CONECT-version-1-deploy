import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/exam_models.dart';
import '../../data/exam_repository.dart';
import 'exam_detail_page.dart';

/// Teacher view: published exams only, with subject-wise marks entry.
class TeacherExamsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const TeacherExamsPage({super.key, this.collegeId});

  @override
  ConsumerState<TeacherExamsPage> createState() => _TeacherExamsPageState();
}

class _TeacherExamsPageState extends ConsumerState<TeacherExamsPage> {
  late Future<List<Exam>> _future;

  String? get _collegeId {
    final cid = widget.collegeId;
    if (cid != null && cid.isNotEmpty) return cid;
    return ref.read(authProvider).user?.collegeId;
  }

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Exam>> _load() => examRepositoryProvider
      .list(status: 'PUBLISHED', overrideCollegeId: _collegeId);

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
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
        title: const Text('Published Exams',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: FutureBuilder<List<Exam>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary));
            }
            final exams = snapshot.data ?? const [];
            return ListView(
              padding: EdgeInsets.fromLTRB(
                18, 16, 18, 16 + MediaQuery.of(context).padding.bottom,
              ),
              children: [
                _hero(exams),
                const SizedBox(height: 16),
                if (exams.isEmpty)
                  _empty()
                else
                  ...exams.map((e) => _card(e)),
              ],
            );
          },
        ),
      ),
      ),
    );
  }

  Widget _hero(List<Exam> exams) {
    final results = exams.where((e) => e.resultsPublished).length;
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
          const Text('My Examinations',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4)),
          const SizedBox(height: 4),
          Text('Published exams · enter subject marks',
              style: TextStyle(
                  color: Colors.white.withOpacity(0.85), fontSize: 13)),
          const SizedBox(height: 18),
          Row(
            children: [
              _stat('Exams', '${exams.length}'),
              const SizedBox(width: 12),
              _stat('Results Out', '$results'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.16),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _card(Exam e) {
    return InkWell(
      onTap: () => _open(e),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.assignment_rounded,
                  color: AppColors.primary, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(e.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary)),
                      ),
                      const SizedBox(width: 8),
                      _badge(e.type, AppColors.accent),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    [
                      if (e.courseName != null && e.courseName!.isNotEmpty)
                        e.courseName!,
                      if (e.semesterName != null && e.semesterName!.isNotEmpty)
                        e.semesterName!,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.menu_book_rounded,
                          size: 13, color: AppColors.accent),
                      const SizedBox(width: 4),
                      Text(
                          '${e.papersCount} '
                          '${e.papersCount == 1 ? 'subject' : 'subjects'}',
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accent)),
                      const SizedBox(width: 10),
                      Icon(
                          e.resultsPublished
                              ? Icons.lock_outline_rounded
                              : Icons.edit_rounded,
                          size: 13,
                          color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text(e.resultsPublished ? 'Results out' : 'Marks open',
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color)),
    );
  }

  Widget _empty() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(Icons.event_busy_rounded, size: 40, color: AppColors.textMuted),
          SizedBox(height: 12),
          Text('No published exams',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          SizedBox(height: 5),
          Text('Published exams appear here for marks entry.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted)),
        ],
      ),
    );
  }

  void _open(Exam e) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TeacherExamDetailPage(examId: e.id, collegeId: _collegeId),
    )).then((_) => _refresh());
  }
}

/// Teacher detail: subject papers with marks entry (no admin lifecycle actions).
class TeacherExamDetailPage extends ConsumerStatefulWidget {
  final String examId;
  final String? collegeId;
  const TeacherExamDetailPage({super.key, required this.examId, this.collegeId});

  @override
  ConsumerState<TeacherExamDetailPage> createState() =>
      _TeacherExamDetailPageState();
}

class _TeacherExamDetailPageState extends ConsumerState<TeacherExamDetailPage> {
  late Future<Exam> _future;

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Exam',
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
                child: Text('Error: ${snapshot.error}',
                    style: const TextStyle(color: AppColors.textMuted)),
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
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Text('Subject Papers',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                    const Spacer(),
                    if (e.resultsPublished)
                      _chip('Results Published', AppColors.success)
                    else
                      _chip('Marks Open', AppColors.warning),
                  ],
                ),
                const SizedBox(height: 12),
                if (e.papers.isEmpty)
                  _emptyPapers()
                else
                  ...e.papers.map((p) => _paperCard(e, p)),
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
              _glass(e.type),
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
              _stat(Icons.menu_book_rounded, '${e.papersCount}', 'Subjects'),
              const SizedBox(width: 10),
              _stat(Icons.people_alt_rounded, '${_totalMarks(e)}', 'Students'),
            ],
          ),
        ],
      ),
    );
  }

  int _totalMarks(Exam e) => e.papers.fold<int>(0, (s, p) => s + p.marksCount);

  Widget _glass(String label) => Container(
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

  Widget _stat(IconData icon, String value, String label) {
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

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: color)),
    );
  }

  Widget _paperCard(Exam e, ExamPaper p) {
    return InkWell(
      onTap: () {
        if (e.resultsPublished || p.editable) {
          _openMarks(e, p);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('You can only enter marks for your assigned subjects'),
          ));
        }
      },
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
                        child: Text(p.subjectName ?? 'General',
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
                  Text(
                      '${_fmtDate(p.examDate)} · ${p.startTime} · '
                      '${p.totalMarks} (pass ${p.passingMarks})',
                      style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.people_alt_rounded,
                          size: 13, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text('${p.marksCount} marks entered',
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
                e.resultsPublished
                    ? Icons.visibility_rounded
                    : (p.editable ? Icons.edit_rounded : Icons.lock_outline_rounded),
                color: (e.resultsPublished || !p.editable)
                    ? AppColors.textMuted
                    : AppColors.primary,
                size: 20),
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

  Widget _emptyPapers() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: const Text('No subject papers in this exam.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted)),
      );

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