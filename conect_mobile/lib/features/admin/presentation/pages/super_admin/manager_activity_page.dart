import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../providers/managers_provider.dart';

class ManagerActivityPage extends ConsumerWidget {
  final String managerId;
  const ManagerActivityPage({super.key, required this.managerId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activityAsync = ref.watch(managerActivityProvider(managerId));

    return activityAsync.when(
      loading: () => const Center(
          child:
              CircularProgressIndicator(color: SuperAdminTheme.maroonPrimary)),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (activities) {
        if (activities.isEmpty) {
          return const Center(
            child: Text('No activity recorded for this manager yet',
                style: TextStyle(color: SuperAdminTheme.textMuted)),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Manager Activity Log',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('${activities.length} recorded events',
                  style: const TextStyle(color: SuperAdminTheme.textMuted)),
              const SizedBox(height: 24),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SuperAdminTheme.border),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: activities.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final a = activities[i];
                    final createdAt = a['createdAt'] != null
                        ? DateTime.tryParse(a['createdAt'].toString())
                        : null;

                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: SuperAdminTheme.maroonPrimary
                                  .withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.history,
                                color: SuperAdminTheme.maroonPrimary, size: 18),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (a['action'] ?? '')
                                      .toString()
                                      .replaceAll('_', ' '),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14),
                                ),
                                if (a['details'] != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    a['details'].toString(),
                                    style: const TextStyle(
                                        fontSize: 13,
                                        color: SuperAdminTheme.textMuted),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (createdAt != null)
                            Text(
                              DateFormat('MMM dd, hh:mm a').format(createdAt),
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: SuperAdminTheme.textMuted),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
