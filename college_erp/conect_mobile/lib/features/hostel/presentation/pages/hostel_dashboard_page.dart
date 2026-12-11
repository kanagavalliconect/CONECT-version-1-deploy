import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';
import '../widgets/hostel_premium_widgets.dart';

/// ═════════════════════════════════════════════════════════════════════════════
/// Hostel Dashboard — Premium Enterprise Redesign
/// ═════════════════════════════════════════════════════════════════════════════
class HostelDashboardPage extends ConsumerWidget {
  final String? collegeId;
  const HostelDashboardPage({super.key, this.collegeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(hostelStatsProvider);

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      body: CustomScrollView(
        slivers: [
          // ─── MAROON HEADER ───
          SliverAppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
            pinned: true,
            elevation: 0,
            scrolledUnderElevation: 0,
            automaticallyImplyLeading: false,
            flexibleSpace: Container(
              decoration: const BoxDecoration(
                gradient: AppColors.primaryGradient,
              ),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white, size: 18),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Hostel Management',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        letterSpacing: 0.2)),
                const SizedBox(height: 2),
                Text('Manage campus accommodation',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontWeight: FontWeight.w500,
                        fontSize: 12)),
              ],
            ),
            actions: [
              Container(
                margin: const EdgeInsets.only(right: 12),
                child: HPrimaryButton(
                  text: 'Refresh',
                  onPressed: () => ref.read(hostelStatsProvider.notifier).load(
                    overrideCollegeId: collegeId,
                  ),
                  icon: Icons.refresh_rounded,
                  color: Colors.white.withOpacity(0.15),
                ),
              ),
            ],
          ),

          // ─── CONTENT ───
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            sliver: statsAsync.when(
              loading: () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primary,
                  ),
                ),
              ),
              error: (e, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: HErrorState(
                  message: e.toString().replaceAll('Exception: ', ''),
                  onRetry: () => ref.read(hostelStatsProvider.notifier).load(
                    overrideCollegeId: collegeId,
                  ),
                ),
              ),
              data: (s) {
                final stats = s!;
                final occupancyRate =
                    stats.totalBeds > 0
                        ? (stats.occupiedBeds / stats.totalBeds) * 100
                        : 0.0;
                final width = MediaQuery.of(context).size.width;
                final statCols = width < 600 ? 2 : width < 1024 ? 3 : 4;
                final qaCols = width < 600 ? 1 : 2;

                return SliverMainAxisGroup(
                  slivers: [
                    // ── Statistics Overview ──
                    SliverToBoxAdapter(
                      child: _buildStatOverview(stats, statCols),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 24),
                    ),

                    // ── Occupancy Overview ──
                    SliverToBoxAdapter(
                      child: _buildOccupancyOverview(stats, occupancyRate),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 24),
                    ),

                    // ── Quick Access ──
                    SliverToBoxAdapter(
                      child: _buildQuickAccess(context, qaCols),
                    ),
                    const SliverToBoxAdapter(
                      child: SizedBox(height: 32),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // STATISTICS OVERVIEW
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildStatOverview(HostelStats s, int crossAxisCount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HSectionHeader(
          title: 'Statistics Overview',
          subtitle: 'Hostel statistics for your college',
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: 1.35,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: 6,
          itemBuilder: (ctx, i) {
            final items = [
              HStatCard(
                title: 'Total Hostels',
                value: s.totalHostels.toString(),
                icon: Icons.apartment_rounded,
                color: AppColors.primary,
              ),
              HStatCard(
                title: 'Total Rooms',
                value: s.totalRooms.toString(),
                icon: Icons.meeting_room_rounded,
                color: AppColors.accent,
              ),
              HStatCard(
                title: 'Total Beds',
                value: s.totalBeds.toString(),
                icon: Icons.bed_rounded,
                color: AppColors.purple,
              ),
              HStatCard(
                title: 'Occupied Beds',
                value: s.occupiedBeds.toString(),
                icon: Icons.house_rounded,
                color: AppColors.danger,
              ),
              HStatCard(
                title: 'Available Beds',
                value: s.availableBeds.toString(),
                icon: Icons.check_circle_rounded,
                color: AppColors.success,
              ),
              HStatCard(
                title: 'Hostel Students',
                value: s.totalHostelStudents.toString(),
                icon: Icons.school_rounded,
                color: AppColors.orange,
              ),
            ];
            return items[i];
          },
        ),
      ],
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // OCCUPANCY OVERVIEW
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildOccupancyOverview(HostelStats s, double rate) {
    final available = s.totalBeds > 0 ? s.availableBeds : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HSectionHeader(
          title: 'Occupancy Overview',
          subtitle: 'Bed occupancy at a glance',
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                  color: AppColors.primary.withOpacity(0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 6)),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _occMiniCard(
                      'Occupied',
                      s.occupiedBeds.toString(),
                      AppColors.danger,
                      Icons.house_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _occMiniCard(
                      'Available',
                      available.toString(),
                      AppColors.success,
                      Icons.check_circle_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _occMiniCard(
                      'Capacity',
                      s.totalBeds.toString(),
                      AppColors.accent,
                      Icons.bed_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Occupancy Rate',
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMuted)),
                        const SizedBox(height: 8),
                        Text(
                          '${rate.toStringAsFixed(1)}%',
                          style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                              letterSpacing: -1),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          rate >= 75
                              ? 'High occupancy — consider adding more beds'
                              : rate >= 40
                                  ? 'Moderate occupancy'
                                  : 'Low occupancy — plenty of space available',
                          style: TextStyle(
                              fontSize: 12,
                              color: rate >= 75
                                  ? AppColors.danger
                                  : rate >= 40
                                      ? AppColors.warning
                                      : AppColors.success,
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 3,
                    child: _circularProgress(rate),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _occMiniCard(
    String label,
    String value,
    Color color,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(value,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: color)),
          const SizedBox(height: 4),
          Text(label,
              style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted)),
        ],
      ),
    );
  }

  Widget _circularProgress(double rate) {
    return Column(
      children: [
        SizedBox(
          width: 110,
          height: 110,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CircularProgressIndicator(
                value: rate.clamp(0, 100) / 100,
                strokeWidth: 8,
                backgroundColor: AppColors.border,
                valueColor: AlwaysStoppedAnimation<Color>(
                  rate >= 75
                      ? AppColors.danger
                      : rate >= 40
                          ? AppColors.warning
                          : AppColors.success,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bed_rounded,
                      color: AppColors.primary, size: 20),
                  const SizedBox(height: 4),
                  Text('Beds',
                      style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // QUICK ACCESS
  // ════════════════════════════════════════════════════════════════════════════

  Widget _buildQuickAccess(BuildContext context, int crossAxisCount) {
    final items = [
      _QAItem(
        title: 'Hostel Buildings',
        subtitle: 'Manage hostel buildings and details',
        icon: Icons.apartment_rounded,
        color: AppColors.primary,
        route: '/college/${collegeId ?? ''}/hostel/buildings',
      ),
      _QAItem(
        title: 'Rooms & Beds',
        subtitle: 'View rooms and manage bed availability',
        icon: Icons.meeting_room_rounded,
        color: AppColors.accent,
        route: '/college/${collegeId ?? ''}/hostel/rooms',
      ),
      _QAItem(
        title: 'Student Allotment',
        subtitle: 'Allot and vacate beds for students',
        icon: Icons.people_rounded,
        color: AppColors.purple,
        route: '/college/${collegeId ?? ''}/hostel/allotments',
      ),
      _QAItem(
        title: 'Applications',
        subtitle: 'Review and approve hostel applications',
        icon: Icons.description_rounded,
        color: AppColors.warning,
        route: '/college/${collegeId ?? ''}/hostel/applications',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HSectionHeader(
          title: 'Quick Access',
          subtitle: 'Manage your hostel operations',
        ),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: 2.9,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: items.length,
          itemBuilder: (ctx, i) => _QACard(item: items[i]),
        ),
      ],
    );
  }
}

/// ═════════════════════════════════════════════════════════════════════════════
/// Quick Access Item Data
/// ═════════════════════════════════════════════════════════════════════════════

class _QAItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String route;
  _QAItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.route,
  });
}

/// ═════════════════════════════════════════════════════════════════════════════
/// Quick Access Card
/// ═════════════════════════════════════════════════════════════════════════════

class _QACard extends StatelessWidget {
  final _QAItem item;
  const _QACard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push(item.route),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                  color: item.color.withOpacity(0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4)),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: item.color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, color: item.color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(item.title,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: 2),
                    Text(item.subtitle,
                        style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  color: AppColors.textMuted, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
