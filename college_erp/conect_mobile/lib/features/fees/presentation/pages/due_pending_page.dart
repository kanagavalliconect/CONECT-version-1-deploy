import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../core/navigation/auto_refresh.dart';
import '../../data/fees_models.dart';
import '../fees_providers.dart';

// ═══════════════════════════════════════════════════════════════════════════
//  DUE & PENDING PAGE — real data via FeesRepository.
//  Outstanding fees tracker with search, status chips, summary and per-student
//  due cards. (Reminder sending is a future integration — shows confirmation.)
// ═══════════════════════════════════════════════════════════════════════════

class _C {
  static const Color primary = AppColors.primary;
  static const Color primaryDark = AppColors.secondary;
  static const Color primaryLight = AppColors.surfaceAlt;
  static const Color background = Color(0xFFFAF9FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color success = Color(0xFF16834A);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFE53935);
  static const Color textPrimary = Color(0xFF1F1420);
  static const Color textMuted = Color(0xFF6B6472);
  static const Color border = Color(0xFFECE7EE);
  static const LinearGradient gradient = LinearGradient(
    colors: [primary, primaryDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class DuePendingPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const DuePendingPage({super.key, this.collegeId});

  @override
  ConsumerState<DuePendingPage> createState() => _DuePendingPageState();
}

class _DuePendingPageState extends ConsumerState<DuePendingPage>
    with AutoRefreshOnResume<DuePendingPage> {
  final TextEditingController _search = TextEditingController();

  String _statusFilter = 'All'; // All | Overdue | Due Soon

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  @override
  void refreshOnResume() {
    final query = _search.text.trim().isEmpty ? null : _search.text.trim();
    final status = _statusFilter == 'All' ? null : _statusFilter;
    ref.invalidate(feesStudentsProvider((
      collegeId: _college,
      search: query,
      status: status,
      department: null,
      academicYear: ref.read(feesAcademicYearProvider),
      course: null,
      semester: null,
    )));
  }

  String _money(double v) {
    if (v >= 100000) return '₹${(v / 100000).toStringAsFixed(2)} L';
    final digits = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return '₹$buf';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'OVERDUE':
        return _C.danger;
      case 'PENDING':
        return _C.warning;
      case 'PARTIAL':
        return _C.primary;
      default:
        return _C.success;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'OVERDUE':
        return 'Overdue';
      case 'PENDING':
        return 'Due Soon';
      case 'PARTIAL':
        return 'Partially Paid';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().isEmpty ? null : _search.text.trim();
    final status = _statusFilter == 'All' ? null : _statusFilter;
    final sharedYear = ref.watch(feesAcademicYearProvider);
    final studentsAsync = ref.watch(feesStudentsProvider((
      collegeId: _college,
      search: query,
      status: status,
      department: null,
      academicYear: sharedYear,
      course: null,
      semester: null,
    )));

    return Scaffold(
      backgroundColor: _C.background,
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            if (studentsAsync.isLoading && studentsAsync.hasValue)
              const LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.transparent,
                color: _C.primary,
              ),
            _searchRow(),
            _statusChips(),
            Expanded(
              child: studentsAsync.when(
                skipLoadingOnRefresh: true,
                loading: () => const Center(
                    child: CircularProgressIndicator(color: _C.primary)),
                error: (e, _) => _empty(
                  icon: Icons.error_outline_rounded,
                  title: 'Could not load',
                  subtitle: e.toString().replaceFirst('Exception: ', ''),
                  onRetry: () => ref.invalidate(feesStudentsProvider((
                        collegeId: _college,
                        search: query,
                        status: status,
                        department: null,
                        academicYear: sharedYear,
                        course: null,
                        semester: null,
                      ))),
                ),
                data: (result) {
                  final dues = result.students
                      .where((s) => !s.isPaid && s.pending > 0)
                      .toList();
                  return Column(
                    children: [
                      _summaryCards(result.summary, dues),
                      Expanded(
                        child: dues.isEmpty
                            ? _empty(
                                icon: Icons.check_circle_rounded,
                                title: 'All clear!',
                                subtitle:
                                    'No outstanding dues match your filters.',
                                onRetry: null,
                              )
                            : _dueList(dues),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 18),
      decoration: BoxDecoration(
        gradient: _C.gradient,
        borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: _C.primary.withOpacity(0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const SizedBox(width: 4),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Due & Pending',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900)),
                SizedBox(height: 3),
                Text('Outstanding Fees Tracker',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.pending_actions_rounded,
                color: Colors.white, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _searchRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _C.border),
        ),
        child: TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search name or admission no.',
            border: InputBorder.none,
            prefixIcon: const Icon(Icons.search_rounded, color: _C.primary),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded,
                        size: 18, color: _C.textMuted),
                    onPressed: () => setState(() => _search.clear()),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _statusChips() {
    final chips = <List<String>>[
      ['All', 'All'],
      ['Overdue', 'OVERDUE'],
      ['Due Soon', 'PENDING'],
    ];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final label = chips[i][0];
          final key = chips[i][1];
          final active = _statusFilter == key;
          return InkWell(
            onTap: () => setState(() => _statusFilter = key),
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: active ? _C.primary : _C.surface,
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: active ? _C.primary : _C.border),
              ),
              child: Text(label,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                      color: active ? Colors.white : _C.textPrimary)),
            ),
          );
        },
      ),
    );
  }

  Widget _summaryCards(FeeStudentsSummary summary, List<FeeStudentRow> dues) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: _C.gradient,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: _C.primary.withOpacity(0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total Outstanding',
                          style: TextStyle(
                              color: Colors.white.withOpacity(0.85),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Text(_money(summary.totalOutstanding),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(Icons.account_balance_wallet_rounded,
                      color: Colors.white, size: 26),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _miniStat('Overdue', '${summary.overdue}', _C.danger,
                  Icons.error_rounded),
              const SizedBox(width: 12),
              _miniStat('Due Soon', '${summary.dueSoon}', _C.warning,
                  Icons.schedule_rounded),
              const SizedBox(width: 12),
              _miniStat('Total Dues', '${dues.length}', _C.primary,
                  Icons.event_rounded),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniStat(
      String label, String value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _C.border),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 6),
            Text(value,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: color)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _C.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _dueList(List<FeeStudentRow> list) {
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        16, 2, 16, 2 + MediaQuery.of(context).padding.bottom,
      ),
      itemCount: list.length,
      itemBuilder: (_, i) => _dueCard(list[i]),
    );
  }

  Widget _dueCard(FeeStudentRow s) {
    final initials = s.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
        .join();
    final paidPercent =
        s.total <= 0 ? 0.0 : (s.paid / s.total).clamp(0.0, 1.0);
    final dueDate = _formatDate(s.dueDate);
    final overdue = s.status == 'OVERDUE';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _C.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _C.border),
        boxShadow: [
          BoxShadow(
            color: _C.primary.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: _C.primaryLight,
                child: Text(initials.isEmpty ? 'S' : initials,
                    style: const TextStyle(
                        color: _C.primary,
                        fontSize: 15,
                        fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _C.textPrimary)),
                    const SizedBox(height: 2),
                    Text('${s.admissionNo} · ${s.course ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _C.textMuted)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _statusColor(s.status).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(_statusLabel(s.status),
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: _statusColor(s.status))),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _col('Pending', _money(s.pending), _C.danger)),
              Expanded(child: _col('Total Fee', _money(s.total), _C.textPrimary)),
              Expanded(child: _col('Paid', _money(s.paid), _C.success)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: paidPercent,
                    minHeight: 8,
                    backgroundColor: _C.background,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(_C.success),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text('${(paidPercent * 100).round()}% paid',
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _C.textMuted)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: _C.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(overdue ? Icons.warning_rounded : Icons.event_rounded,
                          size: 15,
                          color: overdue ? _C.danger : _C.textMuted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('Due $dueDate',
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color:
                                    overdue ? _C.danger : _C.textPrimary)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                onTap: () => _sendReminder(s),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: _C.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.notifications_active_rounded,
                          color: Colors.white, size: 15),
                      SizedBox(width: 5),
                      Text('Remind',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _col(String label, String value, Color color) {
    return Column(
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: _C.textMuted)),
        const SizedBox(height: 3),
        Text(value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: color)),
      ],
    );
  }

  Widget _empty(
      {required IconData icon,
      required String title,
      required String subtitle,
      VoidCallback? onRetry}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: _C.primaryLight,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(icon, color: _C.success, size: 34),
            ),
            const SizedBox(height: 16),
            Text(title,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _C.textPrimary)),
            const SizedBox(height: 6),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: _C.textMuted)),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                style: FilledButton.styleFrom(backgroundColor: _C.primary),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _sendReminder(FeeStudentRow s) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Send Reminder',
            style: TextStyle(fontWeight: FontWeight.w800, color: _C.primary)),
        content: Text(
          'Send a payment reminder to ${s.name} (${s.admissionNo}) for the '
          'outstanding amount of ${_money(s.pending)}?',
          style: const TextStyle(fontSize: 13.5, color: _C.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel',
                style: TextStyle(
                    color: _C.textMuted, fontWeight: FontWeight.w700)),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Reminder sent to ${s.name}')),
              );
            },
            style: FilledButton.styleFrom(
                backgroundColor: _C.primary, foregroundColor: Colors.white),
            child: const Text('Send',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}

String _formatDate(String iso) {
  final dt = DateTime.tryParse(iso);
  if (dt == null) return '—';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
}

