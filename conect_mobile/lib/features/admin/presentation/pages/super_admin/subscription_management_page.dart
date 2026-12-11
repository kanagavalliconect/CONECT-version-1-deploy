import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../providers/super_admin_provider.dart';

class SuperAdminSubscriptionPage extends ConsumerStatefulWidget {
  const SuperAdminSubscriptionPage({super.key});

  @override
  ConsumerState<SuperAdminSubscriptionPage> createState() =>
      _SuperAdminSubscriptionPageState();
}

class _SuperAdminSubscriptionPageState
    extends ConsumerState<SuperAdminSubscriptionPage> {
  String _filter = 'ALL';

  @override
  Widget build(BuildContext context) {
    final statsAsync = ref.watch(subscriptionStatsProvider);
    final institutionsAsync = ref.watch(superAdminInstitutionsProvider);

    return Scaffold(
      backgroundColor: SuperAdminTheme.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Subscription Management',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: SuperAdminTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 24),

            // ─── REAL KPI Data ───
            statsAsync.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(
                      color: SuperAdminTheme.maroonPrimary)),
              error: (e, _) => Text('Error loading stats: $e'),
              data: (stats) => Row(
                children: [
                  Expanded(
                      child: _buildKpiCard(
                          'Active Plans',
                          '${stats.activeCount}',
                          Icons.check_circle,
                          SuperAdminTheme.success)),
                  const SizedBox(width: 16),
                  Expanded(
                      child: _buildKpiCard(
                          'Expiring (30d)',
                          '${stats.expiringCount}',
                          Icons.warning,
                          SuperAdminTheme.warning)),
                  const SizedBox(width: 16),
                  Expanded(
                      child: _buildKpiCard(
                          'Monthly Revenue',
                          '₹${stats.monthlyRevenue}',
                          Icons.currency_rupee,
                          SuperAdminTheme.maroonPrimary)),
                ],
              ),
            ),
            const SizedBox(height: 32),

            Row(
              children: [
                const Text('Filter:',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 16),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'ALL', label: Text('All')),
                    ButtonSegment(value: 'ACTIVE', label: Text('Active')),
                    ButtonSegment(value: 'EXPIRED', label: Text('Expired')),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (s) => setState(() => _filter = s.first),
                  style: SegmentedButton.styleFrom(
                    selectedBackgroundColor: SuperAdminTheme.maroonPrimary,
                    selectedForegroundColor: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ─── REAL Subscription List ───
            institutionsAsync.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(
                      color: SuperAdminTheme.maroonPrimary)),
              error: (e, _) => Text('Error loading institutions: $e'),
              data: (institutions) {
                // Filter based on status
                final filtered = institutions.where((i) {
                  if (_filter == 'ALL') return true;
                  if (_filter == 'ACTIVE')
                    return i.status?.toUpperCase() == 'ACTIVE';
                  if (_filter == 'EXPIRED')
                    return i.status?.toUpperCase() != 'ACTIVE';
                  return true;
                }).toList();

                return Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: SuperAdminTheme.border),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 16),
                        decoration: BoxDecoration(
                          color: SuperAdminTheme.background,
                          borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(16),
                              topRight: Radius.circular(16)),
                        ),
                        child: const Row(
                          children: [
                            Expanded(
                                flex: 3,
                                child: Text('Institution',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13))),
                            Expanded(
                                flex: 2,
                                child: Text('Plan',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13))),
                            Expanded(
                                flex: 2,
                                child: Text('Expiry Date',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13))),
                            Expanded(
                                flex: 2,
                                child: Text('Status',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13))),
                          ],
                        ),
                      ),

                      // Render real rows
                      ...filtered.map((inst) => _buildSubscriptionRow(
                          inst.name,
                          inst.subscriptionPlan ?? 'Basic',
                          inst.createdAt, // Replace with real expiry date from your model
                          inst.status?.toUpperCase() == 'ACTIVE')),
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

  Widget _buildKpiCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SuperAdminTheme.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      color: SuperAdminTheme.textMuted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
              Text(value,
                  style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: SuperAdminTheme.textPrimary)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSubscriptionRow(
      String school, String plan, DateTime date, bool isActive) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: SuperAdminTheme.border)),
      ),
      child: Row(
        children: [
          Expanded(
              flex: 3,
              child: Text(school,
                  style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(flex: 2, child: Text(plan)),
          Expanded(
              flex: 2, child: Text(DateFormat('MMM dd, yyyy').format(date))),
          Expanded(
            flex: 2,
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                      color: isActive
                          ? SuperAdminTheme.success
                          : SuperAdminTheme.danger,
                      shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Text(isActive ? 'Active' : 'Expired',
                    style: TextStyle(
                        color: isActive
                            ? SuperAdminTheme.success
                            : SuperAdminTheme.danger,
                        fontWeight: FontWeight.w700,
                        fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
