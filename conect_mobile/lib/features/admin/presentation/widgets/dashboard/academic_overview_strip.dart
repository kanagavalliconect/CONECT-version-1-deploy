import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../data/models/dashboard_v3_models.dart';

class AcademicOverviewStrip extends ConsumerWidget {
  final AcademicOverview data;
  const AcademicOverviewStrip({super.key, required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final cardBorder = Color.lerp(t.border, t.surface, 0.45) ?? t.border;
    final stats = [
      ('Appeared', '${data.appeared}', t.primary),
      ('Passed', '${data.passed}', t.success),
      ('Failed', '${data.failed}', t.danger),
      ('Pass %', '${data.passPercent}%', t.secondary),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.assignment_turned_in_rounded,
                color: t.primary, size: 18),
            const SizedBox(width: 8),
            Text('Academic Performance',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: t.textPrimary)),
            const Spacer(),
            TextButton(
              onPressed: () => context.push('/admin/exams'),
              child: Text('View',
                  style: TextStyle(fontSize: 11, color: t.primary)),
            ),
          ]),
          if (data.appeared == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('No published exam results yet',
                  style: TextStyle(fontSize: 12, color: t.textMuted)),
            )
          else
            Row(
              children: stats.map((s) {
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: s.$3.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.$2,
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: s.$3)),
                        Text(s.$1,
                            style: TextStyle(
                                fontSize: 10,
                                color: t.textMuted,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
