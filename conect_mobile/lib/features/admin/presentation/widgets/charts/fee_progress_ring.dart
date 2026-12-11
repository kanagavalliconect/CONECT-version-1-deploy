import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/charts_provider.dart';

class FeeProgressRing extends ConsumerWidget {
  const FeeProgressRing({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(feeProgressRingProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) => Text('$e', style: TextStyle(color: t.danger)),
      data: (p) {
        final tone = p.percent >= 75
            ? t.success
            : p.percent >= 50
                ? t.warning
                : t.danger;
        final inr = NumberFormat.decimalPattern('en_IN');
        return Center(
          child: SizedBox(
            width: 140,
            height: 140,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 140,
                  height: 140,
                  child: CircularProgressIndicator(
                    value: (p.percent / 100).clamp(0, 1).toDouble(),
                    strokeWidth: 14,
                    backgroundColor: t.surfaceAlt,
                    valueColor: AlwaysStoppedAnimation(tone),
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${p.percent}%',
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: tone)),
                    Text('₹${inr.format(p.collected)}',
                        style: TextStyle(
                            fontSize: 11,
                            color: t.textPrimary,
                            fontWeight: FontWeight.w700)),
                    Text('of ₹${inr.format(p.expected)}',
                        style: TextStyle(fontSize: 10, color: t.textMuted)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
