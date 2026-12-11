import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../../features/admin/presentation/providers/schools_provider.dart';

class SuperAdminInstitutionDetailPage extends ConsumerWidget {
  final String institutionId;
  const SuperAdminInstitutionDetailPage(
      {super.key, required this.institutionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(schoolDetailProvider(institutionId));

    return detailAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: SuperAdminTheme.maroonPrimary),
      ),
      error: (e, _) => Center(
        child: Text('Error loading details: $e',
            style: const TextStyle(color: SuperAdminTheme.danger)),
      ),
      data: (school) {
        return DefaultTabController(
          length: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // â”€â”€â”€ Header Card â”€â”€â”€
              Container(
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: SuperAdminTheme.border),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth > 600;

                    final avatarAndInfo = Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundColor:
                              SuperAdminTheme.maroonPrimary.withOpacity(0.1),
                          child: Text(
                            school.name.isNotEmpty
                                ? school.name[0].toUpperCase()
                                : '?',
                            style: const TextStyle(
                              fontSize: 24,
                              color: SuperAdminTheme.maroonPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 20),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                school.name,
                                style: const TextStyle(
                                    fontSize: 22, fontWeight: FontWeight.w800),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Code: ${school.code} â€¢ Type: ${school.type}',
                                style: const TextStyle(
                                    color: SuperAdminTheme.textMuted),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    );

                    final statusBadge = Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: school.status == 'ACTIVE'
                            ? SuperAdminTheme.success.withOpacity(0.1)
                            : SuperAdminTheme.warning.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        school.status,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: school.status == 'ACTIVE'
                              ? SuperAdminTheme.success
                              : SuperAdminTheme.warning,
                        ),
                      ),
                    );

                    if (isWide) {
                      return Row(
                        children: [
                          Expanded(child: avatarAndInfo),
                          statusBadge,
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        avatarAndInfo,
                        const SizedBox(height: 16),
                        statusBadge,
                      ],
                    );
                  },
                ),
              ),

              // â”€â”€â”€ Tabs â”€â”€â”€
              Container(
                color: Colors.white,
                child: const TabBar(
                  labelColor: SuperAdminTheme.maroonPrimary,
                  unselectedLabelColor: SuperAdminTheme.textMuted,
                  indicatorColor: SuperAdminTheme.maroonPrimary,
                  tabs: [
                    Tab(text: 'Overview'),
                    Tab(text: 'Contact & Address'),
                    Tab(text: 'Subscription'),
                  ],
                ),
              ),

              // â”€â”€â”€ Tab Content â”€â”€â”€
              Expanded(
                child: TabBarView(
                  children: [
                    _buildOverviewTab(school),
                    _buildContactTab(school),
                    _buildSubscriptionTab(school, context),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOverviewTab(SchoolDetail school) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: SuperAdminTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Academic Information',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            _infoRow('Academic Year', school.academicYear),
            _infoRow('Board', school.board ?? 'N/A'),
            _infoRow('Medium', school.medium),
            _infoRow('Established Year',
                school.establishedYear?.toString() ?? 'N/A'),
            _infoRow('Registered On',
                DateFormat('MMM dd, yyyy').format(school.createdAt)),
            _infoRow('Total Users', '${school.userCount}'),
          ],
        ),
      ),
    );
  }

  Widget _buildContactTab(SchoolDetail school) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: SuperAdminTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Contact Details',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            _infoRow('Email', school.email ?? 'N/A'),
            _infoRow('Phone', school.phone ?? 'N/A'),
            _infoRow('Website', school.website ?? 'N/A'),
            const Divider(height: 32),
            const Text('Address',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            _infoRow('Address Line 1', school.addressLine1 ?? 'N/A'),
            _infoRow('City', school.city ?? 'N/A'),
            _infoRow('State', school.state ?? 'N/A'),
            _infoRow('Country', school.country),
            _infoRow('Pincode', school.pincode ?? 'N/A'),
          ],
        ),
      ),
    );
  }

  Widget _buildSubscriptionTab(SchoolDetail school, BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: SuperAdminTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Current Subscription',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            _infoRow('Plan', school.subscriptionPlan),
            _infoRow('Status', school.status),
            _infoRow(
                'Start Date',
                school.subscriptionStart != null
                    ? DateFormat('MMM dd, yyyy')
                        .format(school.subscriptionStart!)
                    : 'N/A'),
            _infoRow(
                'End Date',
                school.subscriptionEnd != null
                    ? DateFormat('MMM dd, yyyy').format(school.subscriptionEnd!)
                    : 'N/A'),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () =>
                        context.push('/admin/institutions/${school.id}/theme'),
                    style: FilledButton.styleFrom(
                      backgroundColor: SuperAdminTheme.maroonPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    icon: const Icon(Icons.palette),
                    label: const Text('Manage Theme'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => context
                        .push('/admin/institutions/${school.id}/modules'),
                    style: FilledButton.styleFrom(
                      backgroundColor: SuperAdminTheme.maroonPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    icon: const Icon(Icons.extension),
                    label: const Text('Manage Modules'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(label,
                style: const TextStyle(
                    color: SuperAdminTheme.textMuted,
                    fontWeight: FontWeight.w600)),
          ),
          Expanded(
              child: Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}
