import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../core/navigation/auto_refresh.dart';
import '../../data/fees_models.dart';
import '../fees_providers.dart';
import '../../widgets/receipt_preview_dialog.dart';

// ═══════════════════════════════════════════════════════════════════════════
//  COLLECT FEES PAGE — real data via FeesRepository.
//  Search, filters, summary, student list, bulk selection, and a
//  collect-payment sheet that posts to /colleges/:id/fees/collect.
// ═══════════════════════════════════════════════════════════════════════════

class _C {
  static const Color primary = AppColors.primary;
  static const Color primaryDark = AppColors.secondary;
  static const Color primaryLight = AppColors.surfaceAlt;
  static const Color background = Color(0xFFFAF9FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color success = Color(0xFF16834A);
  static const Color warning = Color(0xFFF59E0B);
  static const Color textPrimary = Color(0xFF1F1420);
  static const Color textMuted = Color(0xFF6B6472);
  static const Color border = Color(0xFFECE7EE);
  static const LinearGradient gradient = LinearGradient(
    colors: [primary, primaryDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class CollectFeesPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const CollectFeesPage({super.key, this.collegeId});

  @override
  ConsumerState<CollectFeesPage> createState() => _CollectFeesPageState();
}

class _CollectFeesPageState extends ConsumerState<CollectFeesPage>
    with AutoRefreshOnResume<CollectFeesPage> {
  final TextEditingController _search = TextEditingController();

  bool _advancedOpen = false;
  String _statusFilter = 'All'; // All | pending | Partially Paid | Overdue

  String _year = 'All';
  String _dept = 'All';

  final Set<String> _selected = {}; // studentFeeIds

  // Current provider args — used to invalidate only the active family record.
  StudentsArgs _args = (
    collegeId: '',
    search: null,
    status: null,
    department: null,
    academicYear: null,
    course: null,
    semester: null,
  );

  @override
  void initState() {
    super.initState();
    // Inherit the academic year selected on the Dashboard.
    _year = ref.read(feesAcademicYearProvider) ?? 'All';
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  /// Invalidate only the currently-watched family records (not the whole family).
  void _refreshProviders() {
    ref.invalidate(feesStudentsProvider(_args));
    ref.invalidate(feesDashboardProvider((
      collegeId: _args.collegeId,
      academicYear: null,
    )));
  }

  @override
  void refreshOnResume() => _refreshProviders();

  String _money(double v) {
    if (v >= 100000) {
      return '₹${(v / 100000).toStringAsFixed(2)} L';
    }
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
      case 'PAID':
        return _C.success;
      case 'OVERDUE':
        return _C.warning;
      case 'PARTIAL':
        return _C.primary;
      default:
        return _C.textMuted;
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final college = _college;
    final query = (_search.text.trim().isEmpty
        ? null
        : _search.text.trim());
    final status = _statusFilter == 'All' ? null : _statusFilter;
    final dept = _dept == 'All' ? null : _dept;
    final year = _year == 'All' ? null : _year;

    _args = (
      collegeId: college,
      search: query,
      status: status,
      department: dept,
      academicYear: year,
      course: null,
      semester: null,
    );

    final studentsAsync = ref.watch(feesStudentsProvider(_args));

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
            if (_advancedOpen) _advancedPanel(),
            studentsAsync.when(
              skipLoadingOnRefresh: true,
              loading: () => const Expanded(
                  child: Center(
                      child: CircularProgressIndicator(color: _C.primary))),
              error: (e, _) => Expanded(
                child: _empty(
                  icon: Icons.error_outline_rounded,
                  title: 'Could not load',
                  subtitle: e.toString().replaceFirst('Exception: ', ''),
                  onRetry: _refreshProviders,
                ),
              ),
              data: (result) {
                final all = result.students;
                final filtered = _applyLocalFilters(all);
                final selectedRows =
                    all.where((s) => _selected.contains(s.studentFeeId)).toList();
                return Expanded(
                  child: Column(
                    children: [
                      _summaryCards(result.summary, filtered),
                      Expanded(
                        child: filtered.isEmpty
                            ? _empty(
                                icon: Icons.receipt_long_rounded,
                                title: 'No students',
                                subtitle:
                                    'Assign fees first, then collect payments.',
                                onRetry: null,
                              )
                            : _studentList(filtered),
                      ),
                      if (_selected.isNotEmpty)
                        _bulkBar(selectedRows),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  List<FeeStudentRow> _applyLocalFilters(List<FeeStudentRow> all) {
    final q = _search.text.trim().toLowerCase();
    return all.where((s) {
      if (s.isPaid) return false;
      if (q.isNotEmpty &&
          !s.name.toLowerCase().contains(q) &&
          !s.admissionNo.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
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
                Text('Collect Fees',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900)),
                SizedBox(height: 3),
                Text('Receive Student Payments',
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
            child: const Icon(Icons.school_rounded,
                color: Colors.white, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _searchRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: [
          Expanded(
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
                  prefixIcon:
                      const Icon(Icons.search_rounded, color: _C.primary),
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
          ),
          const SizedBox(width: 10),
          Material(
            color: _C.primary,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _advancedOpen = !_advancedOpen),
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: _C.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                    _advancedOpen
                        ? Icons.filter_list_off_rounded
                        : Icons.filter_list_rounded,
                    color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChips() {
    final chips = <List<String>>[
      ['All Students', 'All'],
      ['Pending Fees', 'pending'],
      ['Partially Paid', 'PARTIAL'],
      ['Overdue', 'OVERDUE'],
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

  Widget _advancedPanel() {
    final filtersAsync = ref.watch(feesFiltersProvider(_college));
    final filters = filtersAsync.maybeWhen(
      data: (f) => f,
      orElse: () => FeesFilters.empty,
    );
    final departments = ['All', ...filters.departments];
    final years = ['All', ...filters.academicYears];
    // Ensure current selection is valid.
    if (!departments.contains(_dept)) _dept = 'All';
    if (!years.contains(_year)) _year = 'All';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _C.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _C.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('Filters',
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: _C.textPrimary)),
              const Spacer(),
              TextButton(
                onPressed: () => setState(() {
                  _year = 'All';
                  _dept = 'All';
                }),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Reset',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _C.primary)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _dropdown('Year', _year, years, (v) {
                setState(() => _year = v);
                // Keep the Dashboard's shared year in sync.
                ref.read(feesAcademicYearProvider.notifier).state =
                    v == 'All' ? null : v;
              }),
              _dropdown('Department', _dept, departments,
                  (v) => setState(() => _dept = v)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dropdown(
      String label, String value, List<String> options, ValueChanged<String> on) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: _C.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _C.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: ',
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _C.textMuted)),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isDense: true,
              borderRadius: BorderRadius.circular(12),
              icon: const Icon(Icons.expand_more_rounded,
                  color: _C.primary, size: 16),
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _C.textPrimary),
              items: [
                for (final o in options)
                  DropdownMenuItem<String>(value: o, child: Text(o)),
              ],
              onChanged: (v) {
                if (v != null) on(v);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCards(FeeStudentsSummary summary, List<FeeStudentRow> filtered) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Row(
        children: [
          _summaryCard(
              'Outstanding', _money(summary.totalOutstanding), _C.warning),
          const SizedBox(width: 12),
          _summaryCard('Overdue', '${summary.overdue}', _C.primary),
          const SizedBox(width: 12),
          _summaryCard('Students', '${filtered.length}', _C.success),
        ],
      ),
    );
  }

  Widget _summaryCard(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _C.border),
        ),
        child: Column(
          children: [
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: color)),
            const SizedBox(height: 3),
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

  Widget _studentList(List<FeeStudentRow> list) {
    return RefreshIndicator(
      color: _C.primary,
      onRefresh: () async {
        _refreshProviders();
        await ref.read(feesStudentsProvider(_args).future);
      },
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16, 2, 16, 2 + MediaQuery.of(context).padding.bottom,
        ),
        itemCount: list.length,
        itemBuilder: (_, i) => _studentCard(list[i]),
      ),
    );
  }

  Widget _studentCard(FeeStudentRow s) {
    final selected = _selected.contains(s.studentFeeId);
    final initials = s.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
        .join();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _C.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: selected ? _C.primary : _C.border,
            width: selected ? 1.6 : 1),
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
              InkWell(
                onTap: () => setState(() {
                  if (selected) {
                    _selected.remove(s.studentFeeId);
                  } else {
                    _selected.add(s.studentFeeId);
                  }
                }),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: selected ? _C.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: selected ? _C.primary : _C.border, width: 1.6),
                  ),
                  child: selected
                      ? const Icon(Icons.check_rounded,
                          color: Colors.white, size: 18)
                      : null,
                ),
              ),
              const SizedBox(width: 12),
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
                    const SizedBox(height: 2),
                    Text(
                        '${s.semester ?? ''}${s.semester != null ? ' · ' : ''}${s.feeType}',
                        style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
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
                child: Text(s.displayStatus,
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: _statusColor(s.status))),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _amountBox('Total', _money(s.total), _C.textPrimary),
              _amountBox('Paid', _money(s.paid), _C.success),
              _amountBox('Pending', _money(s.pending), _C.warning),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: InkWell(
              onTap: () => _openCollect(s),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _C.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.payments_rounded, color: Colors.white, size: 18),
                    SizedBox(width: 6),
                    Text('Collect',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _amountBox(String label, String value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: _C.background,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: _C.textMuted)),
            const SizedBox(height: 2),
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: color)),
          ],
        ),
      ),
    );
  }

  Widget _bulkBar(List<FeeStudentRow> selectedRows) {
    final total = selectedRows.fold<double>(0, (s, r) => s + r.pending);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: _C.surface,
        border: const Border(top: BorderSide(color: _C.border)),
        boxShadow: [
          BoxShadow(
            color: _C.primary.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Collect Selected (${selectedRows.length})',
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: _C.textPrimary)),
                Text('Outstanding ${_money(total)}',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _C.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: () => _bulkCollect(selectedRows),
            style: FilledButton.styleFrom(
                backgroundColor: _C.primary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
            child: const Text('Collect',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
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
              child: Icon(icon, color: _C.primary, size: 34),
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

  Future<void> _openCollect(FeeStudentRow s) async {
    final result = await Navigator.of(context).push<Map<String, dynamic>?>(
      MaterialPageRoute(
          builder: (_) => _CollectPaymentSheet(
                student: s,
                collegeId: _college,
              )),
    );
    if (result != null && mounted) {
      if (result['showReceipt'] == true) {
        await _showSingleReceipt(result, s);
      }
      _refreshProviders();
    }
  }

  Future<void> _showSingleReceipt(Map<String, dynamic> result, FeeStudentRow s) async {
    try {
      final user = ref.read(authProvider).user;
      final receipt = ReceiptDetail(
        id: s.studentFeeId,
        receiptNo: result['receiptNo'] ?? '—',
        name: s.name,
        admissionNo: s.admissionNo,
        course: s.course,
        semester: s.semester,
        academicYear: s.academicYear,
        amount: result['amount'] ?? s.pending,
        mode: result['mode'] ?? 'Cash',
        reference: result['reference'],
        note: result['note'],
        status: 'SUCCESS',
        paidAt: result['paidAt'] ?? DateTime.now().toIso8601String(),
        collectedBy: user?.name,
      );
      await showReceiptPreview(
        context: context,
        receipt: receipt,
        collegeName: ref.read(authProvider).user?.schoolName ?? 'College',
        collegeAddress: '',
        collectedBy: user?.name ?? 'Staff',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Receipt PDF generated'),
            backgroundColor: Color(0xFF16834A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Receipt PDF failed: ${e.toString().replaceFirst('Exception: ', '')}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _bulkCollect(List<FeeStudentRow> rows) async {
    final result = await showModalBottomSheet<Map<String, dynamic>?>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _BulkCollectSheet(rows: rows, collegeId: _college),
    );
    if (result != null && mounted) {
      _refreshProviders();
      if (result['showReceipt'] == true) {
        try {
          final user = ref.read(authProvider).user;
          await showReceiptPreview(
            context: context,
            receipt: ReceiptDetail(
              id: rows.first.studentFeeId,
              receiptNo: result['receiptNo'] ?? '—',
              name: rows.first.name,
              admissionNo: rows.first.admissionNo,
              course: rows.first.course,
              semester: rows.first.semester,
              academicYear: rows.first.academicYear,
              amount: result['amount'] ?? rows.fold<double>(0, (s, r) => s + r.pending),
              mode: result['mode'] ?? 'Cash',
              reference: result['reference'],
              note: result['note'],
              status: 'SUCCESS',
              paidAt: result['paidAt'] ?? DateTime.now().toIso8601String(),
              collectedBy: user?.name,
            ),
            collegeName: ref.read(authProvider).user?.schoolName ?? 'College',
            collegeAddress: '',
            collectedBy: user?.name ?? 'Staff',
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Receipt PDF generated'),
                backgroundColor: Color(0xFF16834A),
              ),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Receipt PDF failed: ${e.toString().replaceFirst('Exception: ', '')}'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Payments recorded for ${rows.length} student(s)')),
      );
    }
  }
}

// ── Single collect sheet ───────────────────────────────────────────────
class _CollectPaymentSheet extends ConsumerStatefulWidget {
  final FeeStudentRow student;
  final String collegeId;
  const _CollectPaymentSheet(
      {required this.student, required this.collegeId});

  @override
  ConsumerState<_CollectPaymentSheet> createState() =>
      _CollectPaymentSheetState();
}

class _CollectPaymentSheetState extends ConsumerState<_CollectPaymentSheet> {
  static const _methods = ['UPI', 'CASH', 'CARD', 'BANK', 'OTHER'];
  String _method = 'UPI';
  late final TextEditingController _amount;
  final TextEditingController _reference = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _amount =
        TextEditingController(text: widget.student.pending.round().toString());
  }

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  String _money(double v) {
    final digits = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return '₹$buf';
  }

  Future<void> _submit() async {
    final amt = double.tryParse(_amount.text) ?? 0;
    if (amt <= 0) {
      _toast('Enter a valid amount');
      return;
    }
    if (amt > widget.student.pending) {
      _toast('Cannot exceed pending ${_money(widget.student.pending)}');
      return;
    }
    setState(() => _submitting = true);
    try {
      final repo = ref.read(feesRepositoryProvider);
      final res = await repo.collectPayments(
        collegeId: widget.collegeId,
        request: CollectPaymentRequest(
          mode: _method,
          reference: _reference.text.trim().isEmpty
              ? null
              : _reference.text.trim(),
          payments: [
            CollectPaymentItem(
                studentFeeId: widget.student.studentFeeId, amount: amt),
          ],
        ),
      );
      final receipts = (res['receipts'] as List?) ?? [];
      final receiptNo = receipts.isNotEmpty
          ? (receipts.first as Map).cast<String, dynamic>()['receiptNo'] as String?
          : '—';
      if (!mounted) return;
      final user = ref.read(authProvider).user;
      Navigator.of(context).pop({
        'showReceipt': true,
        'receiptNo': receiptNo,
        'amount': amt,
        'mode': _method,
        'reference': _reference.text.trim().isEmpty ? null : _reference.text.trim(),
        'note': null,
        'paidAt': DateTime.now().toIso8601String(),
        'collectedBy': user?.name,
      });
    } catch (e) {
      if (mounted) _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.student;
    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Material(
          type: MaterialType.transparency,
          child: Container(
            decoration: const BoxDecoration(
              color: _C.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _C.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text('Collect Payment',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: _C.textPrimary)),
              const SizedBox(height: 4),
              Text('${s.name} · ${s.admissionNo}',
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _C.textMuted)),
              const SizedBox(height: 16),
              _infoRow('Total Fee', _money(s.total)),
              _infoRow('Already Paid', _money(s.paid)),
              _infoRow('Pending Amount', _money(s.pending)),
              const SizedBox(height: 16),
              const Text('Payment Method',
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: _C.textPrimary)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in _methods)
                    _methodChip(m),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _amount,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Amount',
                  prefixText: '₹ ',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reference,
                decoration: InputDecoration(
                  labelText: 'Reference / Txn ID (optional)',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    backgroundColor: _C.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Record Payment',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
          ),
        );
      },
    );
  }

  Widget _methodChip(String m) {
    final active = _method == m;
    return InkWell(
      onTap: () => setState(() => _method = m),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: active ? _C.primary : _C.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? _C.primary : _C.border),
        ),
        child: Text(m,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: active ? Colors.white : _C.textPrimary)),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _C.textMuted)),
          ),
          Text(value,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: _C.textPrimary)),
        ],
      ),
    );
  }
}

// ── Bulk collect sheet ─────────────────────────────────────────────────
class _BulkCollectSheet extends ConsumerStatefulWidget {
  final List<FeeStudentRow> rows;
  final String collegeId;
  const _BulkCollectSheet({required this.rows, required this.collegeId});

  @override
  ConsumerState<_BulkCollectSheet> createState() => _BulkCollectSheetState();
}

class _BulkCollectSheetState extends ConsumerState<_BulkCollectSheet> {
  static const _methods = ['UPI', 'CASH', 'CARD', 'BANK', 'OTHER'];
  String _method = 'UPI';
  bool _submitting = false;

  String _money(double v) {
    final digits = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return '₹$buf';
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final repo = ref.read(feesRepositoryProvider);
      final collegeId = widget.collegeId;
      final res = await repo.collectPayments(
        collegeId: collegeId,
        request: CollectPaymentRequest(
          mode: _method,
          payments: [
            for (final r in widget.rows)
              CollectPaymentItem(
                  studentFeeId: r.studentFeeId, amount: r.pending),
          ],
        ),
      );
      final receipts = (res['receipts'] as List?) ?? [];
      final firstReceipt = receipts.isNotEmpty
          ? (receipts.first as Map).cast<String, dynamic>()
          : <String, dynamic>{};
      final totalAmount = (res['total'] as num?)?.toDouble() ??
          widget.rows.fold<double>(0, (s, r) => s + r.pending);
      if (!mounted) return;
      final user = ref.read(authProvider).user;
      Navigator.of(context).pop({
        'showReceipt': true,
        'receiptNo': firstReceipt['receiptNo'] ?? '—',
        'amount': totalAmount,
        'mode': _method,
        'reference': null,
        'note': null,
        'paidAt': DateTime.now().toIso8601String(),
        'collectedBy': user?.name,
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.rows.fold<double>(0, (s, r) => s + r.pending);
    return Container(
      decoration: const BoxDecoration(
        color: _C.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Collect Selected',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: _C.textPrimary)),
          const SizedBox(height: 4),
          Text(
            'Collect payments for ${widget.rows.length} student(s) with a total '
            'outstanding of ${_money(total)}? Each student\'s payment is recorded separately.',
            style: const TextStyle(fontSize: 13.5, color: _C.textPrimary),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in _methods) _methodChip(m),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(color: _C.border),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Cancel',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: _C.textPrimary)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    backgroundColor: _C.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Confirm',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _methodChip(String m) {
    final active = _method == m;
    return InkWell(
      onTap: () => setState(() => _method = m),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: active ? _C.primary : _C.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: active ? _C.primary : _C.border),
        ),
        child: Text(m,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: active ? Colors.white : _C.textPrimary)),
      ),
    );
  }
}
