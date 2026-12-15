import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/admin_fees_provider.dart';
import 'package:go_router/go_router.dart';

final _classWiseFeesProvider = FutureProvider.autoDispose<List<dynamic>>(
  (ref) async {
    final res = await DioClient.instance.client.get('/admin/analytics/fees');
    final data = res.data as Map<String, dynamic>;
    return (data['classWise'] as List?) ?? [];
  },
);

class FeesAnalyticsPage extends ConsumerWidget {
  const FeesAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(feesAnalyticsProvider);

    return Scaffold(
      backgroundColor: t.background,
      body: async.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off_outlined, size: 42, color: t.danger),
                const SizedBox(height: 10),
                Text('Unable to load fee analytics',
                    style: TextStyle(
                        color: t.textPrimary, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text('$e',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: t.textMuted, fontSize: 12)),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(feesAnalyticsProvider),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
        data: (a) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _statusBreakdown(t, a),
              const SizedBox(height: 24),
              Text('Class-wise Breakdown',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: t.textPrimary)),
              const SizedBox(height: 10),
              Consumer(
                builder: (ctx, r, _) {
                  final cwAsync = r.watch(_classWiseFeesProvider);
                  return cwAsync.when(
                    loading: () => Center(
                        child: CircularProgressIndicator(color: t.primary)),
                    error: (e, _) => _emptyCard(t, 'Unable to load class data'),
                    data: (rows) {
                      if (rows.isEmpty) {
                        return _emptyCard(t, 'No class-wise data yet');
                      }
                      return Column(
                        children: rows.map((raw) {
                          final row = (raw as Map).cast<String, dynamic>();
                          final expected =
                              (row['expected'] as num?)?.toInt() ?? 0;
                          final collected =
                              (row['collected'] as num?)?.toInt() ?? 0;
                          final pending =
                              (row['pending'] as num?)?.toInt() ?? 0;
                          final pct = expected > 0
                              ? ((collected / expected) * 100).round()
                              : 0;
                          final classRoomId =
                              row['classRoomId'] as String? ?? '';
                          final label =
                              '${row['className'] ?? ''}-${row['section'] ?? ''}';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: classRoomId.isEmpty
                                  ? null
                                  : () => context.push(
                                        '/admin/fees/by-class/$classRoomId?label=$label',
                                      ),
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
                                        Expanded(
                                          child: Text(label,
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13,
                                                  color: t.textPrimary)),
                                        ),
                                        Text('$pct%',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 14,
                                                color: pct >= 75
                                                    ? t.success
                                                    : pct >= 50
                                                        ? t.warning
                                                        : t.danger)),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: pct / 100,
                                        minHeight: 6,
                                        backgroundColor: t.surfaceAlt,
                                        valueColor: AlwaysStoppedAnimation(
                                          pct >= 75
                                              ? t.success
                                              : pct >= 50
                                                  ? t.warning
                                                  : t.danger,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Text(
                                            'Rs. ${NumberFormat.decimalPattern('en_IN').format(collected)} / Rs. ${NumberFormat.decimalPattern('en_IN').format(expected)}',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: t.textMuted)),
                                        const Spacer(),
                                        Text(
                                            'Pending Rs. ${NumberFormat.decimalPattern('en_IN').format(pending)}',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: t.warning,
                                                fontWeight: FontWeight.w700)),
                                        const SizedBox(width: 4),
                                        Icon(Icons.chevron_right,
                                            size: 16, color: t.textMuted),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 24),
              Text('Monthly Collection (last 6 months)',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: t.textPrimary)),
              const SizedBox(height: 10),
              if (a.monthlyTrend.isEmpty)
                _emptyCard(t, 'No collection data yet')
              else
                ...a.monthlyTrend.map((m) {
                  final maxVal = a.monthlyTrend
                      .map((e) => e.collected)
                      .reduce((x, y) => x > y ? x : y);
                  final ratio = maxVal > 0 ? m.collected / maxVal : 0.0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 62,
                          child: Text(_monthLabel(m.month),
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: t.textMuted,
                                  fontWeight: FontWeight.w700)),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: LinearProgressIndicator(
                              value: ratio.toDouble(),
                              minHeight: 12,
                              backgroundColor: t.border,
                              valueColor: AlwaysStoppedAnimation(t.success),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 90,
                          child: Text(
                              'Rs. ${NumberFormat.decimalPattern('en_IN').format(m.collected)}',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                  fontSize: 11.5,
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusBreakdown(ThemeTokens t, a) {
    final slices = [
      ('Paid', a.paid, t.success),
      ('Pending', a.pending, t.warning),
      ('Overdue', a.overdue, t.danger),
    ];
    return Column(
      children: slices.map((s) {
        final label = s.$1;
        final slice = s.$2;
        final color = s.$3;
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.border, width: 1.2),
          ),
          child: Row(
            children: [
              Container(
                width: 6,
                height: 34,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: t.textPrimary)),
                    Text('${slice.count} records',
                        style: TextStyle(fontSize: 11, color: t.textMuted)),
                  ],
                ),
              ),
              Text(
                  'Rs. ${NumberFormat.decimalPattern('en_IN').format(slice.amount)}',
                  style: TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 15, color: color)),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _emptyCard(ThemeTokens t, String text) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border, width: 1.2),
        ),
        child: Center(child: Text(text, style: TextStyle(color: t.textMuted))),
      );

  String _monthLabel(String ym) {
    final parts = ym.split('-');
    if (parts.length != 2) return ym;
    final year = parts[0];
    final month = int.tryParse(parts[1]) ?? 1;
    final names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${names[month - 1]} ${year.substring(2)}';
  }
}
