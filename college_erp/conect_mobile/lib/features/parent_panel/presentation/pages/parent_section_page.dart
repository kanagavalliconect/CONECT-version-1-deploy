import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../discipline/data/discipline_models.dart';
import '../../../discipline/data/discipline_repository.dart';
import '../../data/parent_repository.dart';
import 'parent_discipline_detail_page.dart';

enum ParentSection { homework, exams, results, subjects, attendance, fees, notifications, discipline }

class ParentSectionPage extends StatefulWidget {
  final ParentSection section;
  final String? childId;
  const ParentSectionPage({super.key, required this.section, this.childId});

  @override
  State<ParentSectionPage> createState() => _ParentSectionPageState();
}

class _Row {
  final String title;
  final String subtitle;
  final String? status;
  final Color color;
  final String? id;
  final String studentName;
  final bool isRead;
  _Row(this.title, this.subtitle, {
    this.status,
    required this.color,
    this.id,
    this.studentName = '',
    this.isRead = true,
  });
}

class _ParentSectionPageState extends State<ParentSectionPage> {
  bool _loading = true;
  List<_Row> _rows = [];

  String get _title => switch (widget.section) {
        ParentSection.homework => 'Homework',
        ParentSection.exams => 'Exams',
        ParentSection.results => 'Results',
        ParentSection.subjects => 'Subjects',
        ParentSection.attendance => 'Attendance',
        ParentSection.fees => 'Fees',
        ParentSection.notifications => 'Notifications',
        ParentSection.discipline => 'Discipline',
      };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Color _statusColor(String s) {
    switch (s.toUpperCase()) {
      case 'PRESENT':
      case 'PAID':
      case 'GRADED':
      case 'PASSED':
        return AppColors.success;
      case 'ABSENT':
      case 'OVERDUE':
      case 'FAILED':
        return AppColors.danger;
      case 'PENDING':
      case 'PARTIAL':
      case 'SUBMITTED':
      case 'LATE':
        return AppColors.warning;
      default:
        return AppColors.accent;
    }
  }

  String _date(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final repo = parentRepositoryProvider;
      List<_Row> rows;
      switch (widget.section) {
        case ParentSection.homework:
          final data = await repo.homework(childId: widget.childId);
          rows = data.map((h) {
            final sub = (h['submission'] as Map?)?.cast<String, dynamic>();
            final st = sub?['status']?.toString();
            return _Row(
              h['title']?.toString() ?? 'Homework',
              '${h['subjectName'] ?? ''} · Due ${_date(h['dueDate']?.toString() ?? '')}'
                  '${st != null ? ' · $st' : ' · Not submitted'}',
              status: st,
              color: st == null ? AppColors.textMuted : _statusColor(st),
            );
          }).toList();
          break;
        case ParentSection.exams:
          final data = await repo.exams(childId: widget.childId);
          rows = data.map((e) => _Row(
                e['name']?.toString() ?? 'Exam',
                '${e['subjectName'] ?? ''} · ${_date(e['examDate']?.toString() ?? '')}'
                    '${(e['room']?.toString() ?? '').isNotEmpty ? ' · ${e['room']}' : ''}',
                color: AppColors.accent,
              )).toList();
          break;
        case ParentSection.results:
          final data = await repo.results(childId: widget.childId);
          rows = data.map((r) {
            final passed = r['passed'] == true;
            return _Row(
              r['examName']?.toString() ?? 'Result',
              '${r['subjectName'] ?? ''} · ${r['marksObtained'] ?? 0}/${r['totalMarks'] ?? 0}'
                  '${(r['grade']?.toString() ?? '').isNotEmpty ? ' · Grade ${r['grade']}' : ''}',
              status: passed ? 'PASSED' : 'FAILED',
              color: passed ? AppColors.success : AppColors.danger,
            );
          }).toList();
          break;
        case ParentSection.subjects:
          final data = await repo.subjects(childId: widget.childId);
          rows = data.map((s) => _Row(
                s['name']?.toString() ?? 'Subject',
                s['code']?.toString() ?? '',
                color: AppColors.primary,
              )).toList();
          break;
        case ParentSection.attendance:
          final data = await repo.periodAttendance(childId: widget.childId);
          rows = data.map((a) {
            final st = a['status']?.toString() ?? '';
            final period = a['period']?.toString() ?? '';
            final subject = a['subjectName']?.toString() ?? '';
            final code = a['subjectCode']?.toString() ?? '';
            return _Row(
              '${_date(a['date']?.toString() ?? '')} · Period $period',
              '$subject${code.isNotEmpty ? ' ($code)' : ''}',
              status: st,
              color: _statusColor(st),
            );
          }).toList();
          break;
        case ParentSection.fees:
          final data = await repo.fees(childId: widget.childId);
          rows = data.map((f) {
            final st = f['status']?.toString() ?? '';
            return _Row(
              f['feeType']?.toString() ?? 'Fee',
              '${f['academicYear'] ?? ''} · Paid ₹${f['paidAmount'] ?? 0} of ₹${f['amount'] ?? 0}',
              status: st,
              color: _statusColor(st),
            );
          }).toList();
          break;
        case ParentSection.notifications:
          final data = await repo.notifications(childId: widget.childId);
          rows = data.map((n) => _Row(
                n['title']?.toString() ?? '',
                n['message']?.toString() ?? '',
                color: AppColors.accent,
                id: n['id']?.toString(),
                isRead: n['isRead'] == true,
              )).toList();
          break;
        case ParentSection.discipline:
          final data = await repo.discipline(childId: widget.childId);
          rows = data.map((d) {
            final sev = d['severity']?.toString() ?? 'LOW';
            return _Row(
              d['title']?.toString() ?? 'Discipline Case',
              '${d['caseNo'] ?? ''} · ${d['category'] ?? ''} · ${d['studentName'] ?? ''}',
              status: sev,
              color: sev == 'HIGH' || sev == 'CRITICAL' ? AppColors.danger : AppColors.warning,
              id: d['id']?.toString(),
              studentName: d['studentName']?.toString() ?? '',
            );
          }).toList();
          break;
      }
      if (mounted) setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack('Error: $e');
      }
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final isNotif = widget.section == ParentSection.notifications;
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: Text(_title,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        actions: [
          if (isNotif)
            IconButton(
              tooltip: 'Mark all read',
              icon: const Icon(Icons.done_all_rounded),
              onPressed: () async {
                await parentRepositoryProvider.markAllRead(childId: widget.childId);
                _load();
              },
            ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : _rows.isEmpty
                ? Center(child: Text('No $_title', style: const TextStyle(color: AppColors.textMuted)))
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      16, 14, 16, 14 + MediaQuery.of(context).padding.bottom,
                    ),
                    itemCount: _rows.length,
                    itemBuilder: (_, i) => _card(_rows[i], isNotif),
                  ),
      ),
    );
  }

  Widget _card(_Row r, bool isNotif) {
    return InkWell(
      onTap: isNotif && r.id != null && !r.isRead
          ? () async {
              await parentRepositoryProvider.markRead(r.id!, childId: widget.childId);
              _load();
            }
          : widget.section == ParentSection.discipline
              ? () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ParentDisciplineDetailPage(
                      caseId: r.id!,
                      childId: widget.childId,
                      childName: r.studentName.isNotEmpty ? r.studentName : r.title,
                    ),
                  ));
                }
              : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: (isNotif && !r.isRead) ? r.color.withOpacity(0.06) : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(top: 6),
              decoration: BoxDecoration(color: r.color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(r.title,
                            style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: (isNotif && !r.isRead)
                                    ? FontWeight.w800
                                    : FontWeight.w700,
                                color: AppColors.textPrimary)),
                      ),
                      if (isNotif && !r.isRead)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                              color: AppColors.danger, shape: BoxShape.circle),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(r.subtitle,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textMuted)),
                ],
              ),
            ),
            if (r.status != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: r.color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(r.status!,
                    style: TextStyle(
                        fontSize: 10.5, fontWeight: FontWeight.w800, color: r.color)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}