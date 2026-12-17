import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/receipt_export.dart';
import '../../../student/data/student_dashboard_model.dart';
import '../../../student_panel/presentation/providers/student_workspace_provider.dart';
import '../../data/exam_models.dart';
import '../../data/exam_repository.dart';
import '../../data/hall_ticket_pdf.dart';

/// Premium student exam dashboard: overview, next exam, timetable, hall
/// ticket and results — all from the real `/me/exams` + `/me/results` data.
class StudentExamsPage extends ConsumerStatefulWidget {
  const StudentExamsPage({super.key});

  @override
  ConsumerState<StudentExamsPage> createState() => _StudentExamsPageState();
}

enum _ExStatus { upcoming, ongoing, completed, cancelled, postponed }

const _green = Color(0xFF2E7D32);
const _orange = Color(0xFFB8860B);

class _ExamBundle {
  final List<StudentExam> exams;
  final List<StudentResult> results;
  final StudentDashboardData dash;
  const _ExamBundle(this.exams, this.results, this.dash);
}

class _StudentExamsPageState extends ConsumerState<StudentExamsPage>
    with SingleTickerProviderStateMixin {
  late Future<_ExamBundle> _future;
  late final TabController _tab;
  bool _pdfBusy = false;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
    _future = _load();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<_ExamBundle> _load() async {
    final repo = examRepositoryProvider;
    final results = await Future.wait<dynamic>([
      repo.myExams(),
      repo.myResults(),
      ref.read(studentWorkspaceProvider).load(),
    ]);
    return _ExamBundle(
      results[0] as List<StudentExam>,
      results[1] as List<StudentResult>,
      results[2] as StudentDashboardData,
    );
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  // ── Date / status helpers ──────────────────────────────────────────

  DateTime _start(StudentExam e) {
    final d = DateTime.tryParse(e.examDate) ?? DateTime.now();
    final p = e.startTime.split(':');
    final h = int.tryParse(p.isNotEmpty ? p[0] : '') ?? 0;
    final m = int.tryParse(p.length > 1 ? p[1] : '') ?? 0;
    return DateTime(d.year, d.month, d.day, h, m);
  }

  DateTime _end(StudentExam e) => _start(e).add(Duration(minutes: e.durationMins));

  _ExStatus _statusOf(StudentExam e, DateTime now) {
    final s = e.status.toUpperCase();
    if (s == 'CANCELLED') return _ExStatus.cancelled;
    if (s == 'POSTPONED') return _ExStatus.postponed;
    final st = _start(e);
    final en = _end(e);
    if (s == 'CLOSED' || !now.isBefore(en)) return _ExStatus.completed;
    if (now.isBefore(st)) return _ExStatus.upcoming;
    return _ExStatus.ongoing;
  }

  Color _statusColor(_ExStatus s) => switch (s) {
        _ExStatus.upcoming => AppColors.purple,
        _ExStatus.ongoing => AppColors.primary,
        _ExStatus.completed => _green,
        _ExStatus.cancelled => AppColors.danger,
        _ExStatus.postponed => _orange,
      };

  String _statusLabel(_ExStatus s) => switch (s) {
        _ExStatus.upcoming => 'UPCOMING',
        _ExStatus.ongoing => 'ONGOING',
        _ExStatus.completed => 'COMPLETED',
        _ExStatus.cancelled => 'CANCELLED',
        _ExStatus.postponed => 'POSTPONED',
      };

  String _countdown(DateTime start, DateTime now) {
    final diff = start.difference(now);
    if (diff.inSeconds <= 0) return 'Starting now';
    final d = diff.inDays;
    final h = diff.inHours % 24;
    final m = diff.inMinutes % 60;
    if (d > 0) return 'in ${d}d ${h}h';
    if (h > 0) return 'in ${h}h ${m}m';
    return 'in ${m}m';
  }

  String _fmtDate(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    const m = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day.toString().padLeft(2, '0')} ${m[d.month - 1]} ${d.year}';
  }

  String _fmtDay(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return '';
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[d.weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('My Examinations',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: AppColors.textOnPrimary,
          indicatorWeight: 3,
          labelColor: AppColors.textOnPrimary,
          unselectedLabelColor: Colors.white70,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
          unselectedLabelStyle:
              const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
          tabs: const [
            Tab(text: 'Timetable', icon: Icon(Icons.event_note_rounded)),
            Tab(text: 'Hall Ticket', icon: Icon(Icons.confirmation_number_rounded)),
            Tab(text: 'Results', icon: Icon(Icons.emoji_events_rounded)),
          ],
        ),
      ),
      body: SafeArea(
        child: FutureBuilder<_ExamBundle>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary));
            }
            if (snap.hasError) return _errorState(snap.error);
            final b = snap.data ??
                const _ExamBundle([], [], StudentDashboardData());
            final vm = _vm(b);
            return TabBarView(
              controller: _tab,
              children: [
                _timetableTab(vm),
                _hallTab(vm),
                _resultsTab(vm),
              ],
            );
          },
        ),
      ),
    );
  }

  _Vm _vm(_ExamBundle b) {
    final now = DateTime.now();
    final exams = [...b.exams]
      ..sort((a, c) {
        final d = _start(a).compareTo(_start(c));
        return d != 0 ? d : a.startTime.compareTo(c.startTime);
      });
    final upcoming =
        exams.where((e) => _statusOf(e, now) == _ExStatus.upcoming).toList();
    final completed =
        exams.where((e) => _statusOf(e, now) == _ExStatus.completed).toList();
    final resultsPublished =
        exams.where((e) => e.resultStatus.toUpperCase() == 'PUBLISHED').length;
    final resultsPending = completed
        .where((e) => e.resultStatus.toUpperCase() != 'PUBLISHED')
        .length;
    final next = upcoming.isNotEmpty ? upcoming.first : null;
    final groups = _groupByExam(exams);
    final primaryGroup = next != null
        ? groups.firstWhere(
            (g) => g.papers.any((p) => p.examId == next.examId),
            orElse: () =>
                groups.isEmpty ? _ExamGroup('', '', []) : groups.first)
        : (groups.isNotEmpty ? groups.first : _ExamGroup('', '', []));
    return _Vm(
      bundle: b,
      now: now,
      exams: exams,
      upcoming: upcoming,
      completed: completed,
      resultsPublished: resultsPublished,
      resultsPending: resultsPending,
      next: next,
      primaryGroup: primaryGroup,
      profile: b.dash.profile,
      results: b.results,
    );
  }

  Widget _timetableTab(_Vm vm) {
    return RefreshIndicator(
      onRefresh: _refresh,
      color: AppColors.primary,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16, 14, 16, 16 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
          _hero(vm),
          const SizedBox(height: 16),
          _summaryGrid(vm.upcoming.length, vm.completed.length,
              vm.resultsPublished, vm.resultsPending),
          const SizedBox(height: 18),
          if (vm.next != null) ...[
            _nextExamCard(vm.next!, vm.now),
            const SizedBox(height: 18),
          ],
          _sectionTitle(
              'Exam Timetable', Icons.event_note_rounded, vm.exams.length),
          const SizedBox(height: 10),
          if (vm.exams.isEmpty)
            _stateCard(Icons.event_busy_rounded, 'No exams scheduled',
                'Your exams will appear here once published.')
          else
            ...vm.exams.map((e) => _examCard(e, vm.now)),
        ],
      ),
    );
  }

  Widget _hallTab(_Vm vm) {
    return RefreshIndicator(
      onRefresh: _refresh,
      color: AppColors.primary,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
          _hallTicketCard(vm.primaryGroup, vm.profile, vm.now),
          const SizedBox(height: 20),
          _sectionTitle(
              'Exam Updates', Icons.notifications_active_rounded, null),
          const SizedBox(height: 10),
          ..._updatesSection(vm.next, vm.results, vm.now),
        ],
      ),
    );
  }

  Widget _resultsTab(_Vm vm) {
    return RefreshIndicator(
      onRefresh: _refresh,
      color: AppColors.primary,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
        ),
        children: _resultsSection(vm.results),
      ),
    );
  }

  // ── Hero + summary ─────────────────────────────────────────────────

  Widget _hero(_Vm vm) {
    final profile = vm.profile;
    final college = (profile?.college?.name.isNotEmpty ?? false)
        ? profile!.college!.name
        : 'College';
    final period = [
      if (profile?.academicYear != null && profile!.academicYear!.isNotEmpty)
        'AY ${profile.academicYear}',
      if (profile?.semester != null) 'Semester ${profile!.semester}',
    ].join(' · ');
    final total = vm.exams.length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.assignment_rounded,
                color: Colors.white, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(college,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 3),
                Text(period.isEmpty ? 'My Examinations' : period,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text('$total exams',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _summaryGrid(
      int upcoming, int completed, int published, int pending) {
    final items = [
      ('Upcoming', upcoming, AppColors.purple, Icons.schedule_rounded),
      ('Completed', completed, _green, Icons.task_alt_rounded),
      ('Results Out', published, AppColors.primary, Icons.grade_rounded),
      ('Results Pending', pending, _orange, Icons.hourglass_top_rounded),
    ];
    return Row(
      children: [
        for (int i = 0; i < items.length; i++) ...[
          if (i == 2) const SizedBox(width: 10),
          if (i == 1) const SizedBox(width: 10),
          Expanded(child: _summaryCard(items[i].$1, items[i].$2, items[i].$3, items[i].$4)),
        ],
      ],
    );
  }

  Widget _summaryCard(String label, int count, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text('$count',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: color)),
          const SizedBox(height: 2),
          Text(label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted)),
        ],
      ),
    );
  }

  // ── Next exam ──────────────────────────────────────────────────────

  Widget _nextExamCard(StudentExam e, DateTime now) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.purple, Color(0xFF8A5BB0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.purple.withOpacity(0.30),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.20),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(_countdown(_start(e), now).toUpperCase(),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6)),
              ),
              const Spacer(),
              _badge(e.type.toUpperCase(), Colors.white),
            ],
          ),
          const SizedBox(height: 12),
          Text(e.subjectName ?? e.name,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          _heroMeta(Icons.calendar_month_rounded,
              '${_fmtDay(e.examDate)}, ${_fmtDate(e.examDate)}'),
          _heroMeta(Icons.schedule_rounded,
              '${e.startTime}${e.endTime.isNotEmpty ? ' – ${e.endTime}' : ''}'
              '${e.session.isNotEmpty ? '  ·  ${e.session}' : ''}'),
          if (e.room != null && e.room!.trim().isNotEmpty)
            _heroMeta(Icons.room_rounded, 'Hall ${e.room!}'),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Icon(Icons.info_outline_rounded,
                    color: Colors.white, size: 15),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                      'Arrive 30 minutes early. Carry your hall ticket and a valid photo ID.',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroMeta(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Row(
          children: [
            Icon(icon, color: Colors.white70, size: 15),
            const SizedBox(width: 7),
            Expanded(
              child: Text(text,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );

  // ── Exam timetable ─────────────────────────────────────────────────

  Widget _examCard(StudentExam e, DateTime now) {
    final status = _statusOf(e, now);
    final color = _statusColor(status);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: status == _ExStatus.ongoing ? color : AppColors.border,
            width: status == _ExStatus.ongoing ? 1.5 : 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(_dayNum(e.examDate),
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: color)),
                Text(_mon(e.examDate).toUpperCase(),
                    style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: color)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        [
                          e.subjectName ?? e.name,
                          if (e.subjectCode != null && e.subjectCode!.isNotEmpty)
                            '(${e.subjectCode})',
                        ].join(' '),
                        style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            decoration: status == _ExStatus.cancelled
                                ? TextDecoration.lineThrough
                                : null),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _statusBadge(status, color),
                  ],
                ),
                const SizedBox(height: 3),
                Text(e.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded,
                        size: 14, color: AppColors.accent),
                    const SizedBox(width: 5),
                    Text(
                        '${e.startTime}${e.endTime.isNotEmpty ? ' – ${e.endTime}' : ''}'
                        '${e.session.isNotEmpty ? ' · ${e.session}' : ''}',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent)),
                    const SizedBox(width: 12),
                    _chip(e.type, AppColors.textMuted),
                    if (e.room != null && e.room!.trim().isNotEmpty) ...[
                      const SizedBox(width: 10),
                      const Icon(Icons.room_rounded,
                          size: 14, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(e.room!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMuted)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Hall ticket ────────────────────────────────────────────────────

  Widget _hallTicketCard(
      _ExamGroup group, StudentProfile? profile, DateTime now) {
    final published = group.papers.isNotEmpty;
    if (!published) {
      return _stateCard(Icons.confirmation_number_outlined,
          'Hall ticket not yet published',
          'Your hall ticket will appear here once the college publishes it.');
    }
    return Container(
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
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.badge_rounded,
                    color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(group.name.isEmpty ? 'Examination Hall Ticket' : group.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: 2),
                    Text('${group.papers.length} subject(s) · Ready to download',
                        style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _actionButton(
                    icon: Icons.visibility_rounded,
                    label: 'View',
                    onTap: () => _showHallTicket(group, profile)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _actionButton(
                    icon: _pdfBusy
                        ? Icons.hourglass_top_rounded
                        : Icons.download_rounded,
                    label: _pdfBusy ? 'Preparing' : 'PDF',
                    onTap: _pdfBusy ? null : () => _downloadHallTicket(group, profile)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _actionButton(
                    icon: Icons.share_rounded,
                    label: 'Share',
                    onTap: _pdfBusy ? null : () => _downloadHallTicket(group, profile)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionButton(
      {required IconData icon,
      required String label,
      VoidCallback? onTap}) {
    return Material(
      color: AppColors.primary.withOpacity(0.08),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Column(
            children: [
              Icon(icon, color: AppColors.primary, size: 19),
              const SizedBox(height: 4),
              Text(label,
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary)),
            ],
          ),
        ),
      ),
    );
  }

  void _showHallTicket(_ExamGroup group, StudentProfile? profile) {
    final p = profile;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceAlt,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.9,
          builder: (ctx2, controller) => ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(group.name.isEmpty ? 'Hall Ticket' : group.name,
                  style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 12),
              _kv('College', p?.college?.name ?? 'College'),
              _kv('Student', p?.name ?? 'Student'),
              _kv('Register No', p?.studentId ?? '—'),
              if (p?.course != null) _kv('Course', p!.course!),
              if (p?.department != null) _kv('Department', p!.department!),
              if (p?.academicYear != null) _kv('Academic Year', p!.academicYear!),
              if (p?.semester != null) _kv('Semester', '${p!.semester}'),
              const Divider(height: 22, color: AppColors.border),
              const Text('Subject-wise Schedule',
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary)),
              const SizedBox(height: 8),
              for (int i = 0; i < group.papers.length; i++) ...[
                _scheduleRow(i + 1, group.papers[i]),
                const SizedBox(height: 8),
              ],
              const Divider(height: 22, color: AppColors.border),
              const Text('Important Instructions',
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary)),
              const SizedBox(height: 6),
              for (final line in const [
                'Report 30 minutes before the exam start time.',
                'Carry this hall ticket and a valid photo ID.',
                'Electronic devices are not allowed in the hall.',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('•  ',
                          style: TextStyle(color: AppColors.textMuted)),
                      Expanded(
                        child: Text(line,
                            style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 110,
              child: Text(k,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted)),
            ),
            Expanded(
              child: Text(v.isEmpty ? '—' : v,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary)),
            ),
          ],
        ),
      );

  Widget _scheduleRow(int i, StudentExam e) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.10),
                shape: BoxShape.circle,
              ),
              child: Text('$i',
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      e.subjectName ?? '',
                      if (e.subjectCode != null && e.subjectCode!.isNotEmpty)
                        '(${e.subjectCode})',
                    ].join(' '),
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                  const SizedBox(height: 2),
                  Text(
                      '${_fmtDate(e.examDate)} · ${e.startTime}'
                      '${e.endTime.isNotEmpty ? '–${e.endTime}' : ''}'
                      '${e.room != null && e.room!.trim().isNotEmpty ? ' · ${e.room}' : ''}',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted)),
                ],
              ),
            ),
          ],
        ),
      );

  Future<void> _downloadHallTicket(
      _ExamGroup group, StudentProfile? profile) async {
    if (_pdfBusy) return;
    setState(() => _pdfBusy = true);
    try {
      final p = profile;
      final bytes = await buildHallTicketPdf(
        collegeName: p?.college?.name ?? 'College',
        collegeLogoUrl: p?.college?.logoUrl,
        studentName: p?.name ?? 'Student',
        registerNumber: p?.studentId ?? '',
        course: p?.course,
        department: p?.department,
        academicYear: p?.academicYear,
        semester: p?.semester,
        examName: group.name.isEmpty ? 'Examination' : group.name,
        papers: group.papers,
      );
      final reg = (p?.studentId ?? 'hallticket').replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
      await exportReceipt(bytes, 'hallticket_$reg.pdf',
          mime: 'application/pdf');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Hall ticket ready')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create hall ticket: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _pdfBusy = false);
    }
  }

  // ── Results ────────────────────────────────────────────────────────

  List<Widget> _resultsSection(List<StudentResult> results) {
    if (results.isEmpty) {
      return [
        _stateCard(Icons.emoji_events_outlined, 'No published results',
            'Official results will appear here once published.'),
      ];
    }
    final obtained =
        results.fold<int>(0, (s, r) => s + r.marksObtained);
    final maxTotal = results.fold<int>(0, (s, r) => s + r.totalMarks);
    final percent = maxTotal > 0 ? (obtained / maxTotal * 100).round() : 0;
    final allPassed = results.every((r) => r.passed);

    return [
      _overallCard(obtained, maxTotal, percent, allPassed, results.length),
      const SizedBox(height: 12),
      ...results.map((r) => _resultCard(r)),
    ];
  }

  Widget _overallCard(
      int obtained, int maxTotal, int percent, bool allPassed, int count) {
    final color = allPassed ? _green : AppColors.danger;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text('$percent%',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: color)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$obtained / $maxTotal marks',
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 3),
                Text('$count subject(s) · Overall ${allPassed ? 'PASS' : 'FAIL'}',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted)),
              ],
            ),
          ),
          _badge(allPassed ? 'PASS' : 'FAIL', color),
        ],
      ),
    );
  }

  Widget _resultCard(StudentResult r) {
    final color = r.passed ? _green : AppColors.danger;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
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
                child: Text(
                  [
                    r.subjectName ?? r.examName,
                    if (r.subjectCode != null && r.subjectCode!.isNotEmpty)
                      '(${r.subjectCode})',
                  ].join(' '),
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary)),
              ),
              const SizedBox(width: 8),
              _badge(r.grade != null && r.grade!.isNotEmpty
                  ? r.grade!
                  : (r.passed ? 'PASS' : 'FAIL'), color),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _markCell('Internal', r.internalMarks),
              _markCell('External', r.externalMarks),
              _markCell('Total', '${r.marksObtained}/${r.totalMarks}',
                  highlight: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _markCell(String label, dynamic value, {bool highlight = false}) {
    final text = value == null ? '—' : '$value';
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: highlight
              ? AppColors.primary.withOpacity(0.06)
              : AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(text,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: highlight ? AppColors.primary : AppColors.textPrimary)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }

  // ── Updates (derived from real data) ───────────────────────────────

  List<Widget> _updatesSection(
      StudentExam? next, List<StudentResult> results, DateTime now) {
    final items = <Widget>[];
    if (next != null) {
      items.add(_updateTile(
        icon: Icons.schedule_rounded,
        color: AppColors.purple,
        title: 'Upcoming: ${next.subjectName ?? next.name}',
        subtitle:
            '${_fmtDay(next.examDate)}, ${_fmtDate(next.examDate)} · ${next.startTime}'
            ' · ${_countdown(_start(next), now)}',
      ));
    }
    for (final r in results.take(3)) {
      items.add(_updateTile(
        icon: Icons.grade_rounded,
        color: r.passed ? _green : AppColors.danger,
        title: 'Result published: ${r.subjectName ?? r.examName}',
        subtitle:
            '${r.marksObtained}/${r.totalMarks} · ${r.grade ?? (r.passed ? 'PASS' : 'FAIL')}',
      ));
    }
    if (items.isEmpty) {
      items.add(_stateCard(Icons.notifications_none_rounded, 'No updates',
          'Exam reminders and result alerts will appear here.'));
    }
    return items;
  }

  Widget _updateTile(
      {required IconData icon,
      required Color color,
      required String title,
      required String subtitle}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Shared widgets ─────────────────────────────────────────────────

  Widget _sectionTitle(String title, IconData icon, int? count) => Row(
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Text(title,
              style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary)),
          if (count != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.10),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('$count',
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary)),
            ),
          ],
        ],
      );

  Widget _badge(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                color: color,
                letterSpacing: 0.3)),
      );

  Widget _statusBadge(_ExStatus status, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(_statusLabel(status),
            style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w900,
                color: color,
                letterSpacing: 0.3)),
      );

  Widget _chip(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: color)),
      );

  Widget _stateCard(IconData icon, String title, String subtitle) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Icon(icon, size: 34, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 4),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted)),
          ],
        ),
      );

  Widget _errorState(Object? error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded,
                  size: 46, color: AppColors.danger),
              const SizedBox(height: 14),
              const Text('Could not load exams',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 6),
              Text('$error',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted)),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _refresh,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 22, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      );

  String _dayNum(String iso) {
    final d = DateTime.tryParse(iso);
    return d == null ? '--' : d.day.toString().padLeft(2, '0');
  }

  String _mon(String iso) {
    const m = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final d = DateTime.tryParse(iso);
    return d == null ? '' : m[d.month - 1];
  }

  List<_ExamGroup> _groupByExam(List<StudentExam> exams) {
    final map = <String, _ExamGroup>{};
    for (final e in exams) {
      final g = map.putIfAbsent(
          e.examId, () => _ExamGroup(e.examId, e.name, []));
      g.papers.add(e);
    }
    return map.values.toList();
  }
}

class _ExamGroup {
  final String id;
  final String name;
  final List<StudentExam> papers;
  _ExamGroup(this.id, this.name, this.papers);
}

/// Derived view-model shared across the three tabs.
class _Vm {
  final _ExamBundle bundle;
  final DateTime now;
  final List<StudentExam> exams;
  final List<StudentExam> upcoming;
  final List<StudentExam> completed;
  final int resultsPublished;
  final int resultsPending;
  final StudentExam? next;
  final _ExamGroup primaryGroup;
  final StudentProfile? profile;
  final List<StudentResult> results;

  const _Vm({
    required this.bundle,
    required this.now,
    required this.exams,
    required this.upcoming,
    required this.completed,
    required this.resultsPublished,
    required this.resultsPending,
    required this.next,
    required this.primaryGroup,
    required this.profile,
    required this.results,
  });
}
