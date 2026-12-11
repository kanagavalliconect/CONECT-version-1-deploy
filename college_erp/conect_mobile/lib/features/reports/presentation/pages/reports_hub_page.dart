import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:go_router/go_router.dart';

import '../widgets/report_shared_widgets.dart';

class ReportsHubPage extends StatelessWidget {
  const ReportsHubPage({super.key});

  static const _tiles = [
    ('Fee Collection', 'Receipt-wise collection analytics', Icons.receipt_long_rounded, '/reports/fee-collection'),
    ('Pending Fees', 'Outstanding & overdue analysis', Icons.pending_actions_rounded, '/reports/pending-fees'),
    ('Student-wise Fees', 'Per-student fee breakdown', Icons.people_rounded, '/reports/student-wise'),
    ('Student Statement', 'Individual fee statement', Icons.person_search_rounded, '/reports/student-statement/CS22023'),
    ('Date-wise Transactions', 'Daily collection analysis', Icons.calendar_today_rounded, '/reports/date-wise'),
    ('Advance Payment', 'Excess/advance payments', Icons.trending_up_rounded, '/reports/advance-payment'),
    ('Refund Report', 'Refund details & summary', Icons.money_off_rounded, '/reports/refund'),
    ('Concession Report', 'Concession & scholarship analysis', Icons.card_giftcard_rounded, '/reports/concession'),
    ('Substitute Coverage', 'Substitute teacher coverage vs attendance', Icons.person_add_rounded, '/reports/substitute-coverage'),
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    int cols = width > 1024 ? 4 : (width > 600 ? 3 : 2);
    return Scaffold(
      backgroundColor: ReportColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Reports', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          childAspectRatio: 1.1,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: _tiles.length,
        itemBuilder: (_, i) {
          final t = _tiles[i];
          return Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.push(t.$4),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(color: ReportColors.maroonLight, shape: BoxShape.circle),
                      child: Icon(t.$3, color: ReportColors.maroon, size: 22),
                    ),
                    const SizedBox(height: 12),
                    Text(t.$1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: ReportColors.maroon)),
                    const SizedBox(height: 4),
                    Text(t.$2, style: const TextStyle(fontSize: 11, color: ReportColors.greyText), maxLines: 2, overflow: TextOverflow.ellipsis),
                    const Spacer(),
                    const Align(alignment: Alignment.bottomRight, child: Icon(Icons.chevron_right_rounded, color: ReportColors.greyText)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}