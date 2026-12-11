import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/conect_card.dart';

class PrincipalRadarPage extends StatelessWidget {
  const PrincipalRadarPage({super.key});

  @override
  Widget build(BuildContext context) {
    final alerts = [
      ('🔴', '5 students overdue on fees', 'Fees', AppColors.danger),
      ('🟡', '3 teachers requested leaves', 'HR', AppColors.warning),
      ('🟢', 'Science Fair prep on track', 'Events', AppColors.success),
      (
        '🟡',
        'Bus 14A late by 12 mins (3 days)',
        'Transport',
        AppColors.warning
      ),
      ('🔴', '1 attendance anomaly detected', 'Attendance', AppColors.danger),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Principal Radar')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Campus Pulse',
                    style: TextStyle(color: Colors.white70, fontSize: 13)),
                SizedBox(height: 6),
                Text('All Systems Normal',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
                SizedBox(height: 8),
                Text('5 alerts require attention',
                    style: TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const Text('Live Alerts',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 10),
          ...alerts.map((a) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ConectCard(
                  child: Row(
                    children: [
                      Text(a.$1, style: const TextStyle(fontSize: 24)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.$2,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 13)),
                            Text(a.$3,
                                style: TextStyle(
                                    color: a.$4,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right,
                          color: AppColors.textMuted),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }
}
