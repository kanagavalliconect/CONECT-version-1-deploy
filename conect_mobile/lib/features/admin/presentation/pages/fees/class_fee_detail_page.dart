import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/admin_fees_provider.dart';

class ClassFeeDetailPage extends ConsumerStatefulWidget {
  final String classRoomId;
  final String className;
  const ClassFeeDetailPage({
    super.key,
    required this.classRoomId,
    this.className = 'Class',
  });

  @override
  ConsumerState<ClassFeeDetailPage> createState() => _ClassFeeDetailPageState();
}

class _ClassFeeDetailPageState extends ConsumerState<ClassFeeDetailPage> {
  String? _status;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(
      classFeeDetailProvider(
        (classRoomId: widget.classRoomId, status: _status),
      ),
    );

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        title: async.when(
          data: (d) => Text(
            '${d['classRoom']?['label'] ?? widget.className} - Fees',
          ),
          loading: () => Text(widget.className),
          error: (_, __) => Text(widget.className),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(classFeeDetailProvider(
              (classRoomId: widget.classRoomId, status: _status),
            )),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (d) {
          final summary = (d['summary'] as Map?)?.cast<String, dynamic>() ?? {};
          final rows = (d['rows'] as List?) ?? [];
          final filtered = rows.where((r) {
            if (_search.isEmpty) return true;
            final m = (r as Map).cast<String, dynamic>();
            final name = (m['name'] ?? '').toString().toLowerCase();
            final adm = (m['admissionNo'] ?? '').toString().toLowerCase();
            return name.contains(_search) || adm.contains(_search);
          }).toList();

          return Column(
            children: [
              _summaryCard(summary, t),
              _filterBar(t),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: TextField(
                  onChanged: (v) =>
                      setState(() => _search = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search name or admission no',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    filled: true,
                    fillColor: t.surface,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text('No students match',
                            style: TextStyle(color: t.textMuted)))
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final r =
                              (filtered[i] as Map).cast<String, dynamic>();
                          return _studentCard(r, t);
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _summaryCard(Map<String, dynamic> s, ThemeTokens t) {
    final pct = (s['collectionPercent'] ?? 0) as int;
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.primary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Rs ${_fmt(s['paid'] ?? 0)} collected',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800)),
                    Text('of Rs ${_fmt(s['expected'] ?? 0)} expected',
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.8),
                            fontSize: 12)),
                  ],
                ),
              ),
              Text('$pct%',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: pct / 100,
              minHeight: 8,
              backgroundColor: Colors.white.withOpacity(0.2),
              valueColor: const AlwaysStoppedAnimation(Colors.white),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip('Fully Paid', s['fullyPaid'] ?? 0, t),
              _chip('Pending', s['pending'] ?? 0, t),
              _chip('Overdue', s['overdue'] ?? 0, t),
              _chip('No Fees', s['noFees'] ?? 0, t),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, dynamic value, ThemeTokens t) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text('$label - $value',
          style: const TextStyle(
              color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }

  Widget _filterBar(ThemeTokens t) {
    final tabs = [
      (null, 'All'),
      ('PAID', 'Paid'),
      ('PENDING', 'Pending'),
      ('OVERDUE', 'Overdue'),
      ('NO_FEES', 'No Fees'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: tabs.map((tab) {
          final active = _status == tab.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _status = tab.$1),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: active ? t.primary : t.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: active ? t.primary : t.border),
                ),
                child: Text(tab.$2,
                    style: TextStyle(
                        color: active ? Colors.white : t.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _studentCard(Map<String, dynamic> r, ThemeTokens t) {
    final status = r['overallStatus'] as String? ?? 'NO_FEES';
    final tone = _statusTone(status, t);
    final lastPaid = r['lastPaymentDate'] as String?;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => context.push('/admin/fees/list?search=${r['name']}'),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: tone.withOpacity(0.12),
                  child: Text(
                    (r['name'] as String? ?? 'S').substring(0, 1),
                    style: TextStyle(color: tone, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r['name'] ?? '',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: t.textPrimary)),
                      Text(
                          'Roll ${r['rollNo'] ?? '-'} - Adm ${r['admissionNo'] ?? '-'}',
                          style: TextStyle(fontSize: 11, color: t.textMuted)),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: tone.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(status.replaceAll('_', ' '),
                      style: TextStyle(
                          color: tone,
                          fontSize: 10,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                    child: _miniStat(
                        'Expected', r['expected'] ?? 0, t.textPrimary, t)),
                Expanded(
                    child: _miniStat('Paid', r['paid'] ?? 0, t.success, t)),
                Expanded(
                    child:
                        _miniStat('Pending', r['pending'] ?? 0, t.warning, t)),
                Expanded(
                    child:
                        _miniStat('Overdue', r['overdue'] ?? 0, t.danger, t)),
              ],
            ),
            if (lastPaid != null) ...[
              const SizedBox(height: 6),
              Text(
                  'Last payment: ${DateFormat.yMMMd().format(DateTime.parse(lastPaid))}',
                  style: TextStyle(fontSize: 10, color: t.textMuted)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String label, dynamic value, Color color, ThemeTokens t) {
    final n = (value as num?)?.toInt() ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Rs ${_fmt(n)}',
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, color: color)),
        Text(label,
            style: TextStyle(
                fontSize: 9, color: t.textMuted, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Color _statusTone(String s, ThemeTokens t) {
    switch (s) {
      case 'PAID':
        return t.success;
      case 'OVERDUE':
        return t.danger;
      case 'PENDING':
        return t.warning;
      default:
        return t.textMuted;
    }
  }

  String _fmt(dynamic v) {
    final n = (v as num?)?.toInt() ?? 0;
    if (n >= 100000) return '${(n / 100000).toStringAsFixed(1)}L';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toString();
  }
}
