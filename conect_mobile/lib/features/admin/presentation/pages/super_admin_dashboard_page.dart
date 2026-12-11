import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/analytics_provider.dart';

final moderationStatsProvider =
    FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final res =
      await DioClient.instance.client.get('/admin/super/moderation/stats');
  return res.data as Map<String, dynamic>;
});

class SuperAdminDashboardPage extends ConsumerStatefulWidget {
  const SuperAdminDashboardPage({super.key});

  @override
  ConsumerState<SuperAdminDashboardPage> createState() =>
      _SuperAdminDashboardPageState();
}

class _SuperAdminDashboardPageState
    extends ConsumerState<SuperAdminDashboardPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _currentTab = 0;
  int _growthPeriodMonths = 6;

  ThemeTokens get _tokens => ref.watch(themeTokensProvider);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) return;
      if (_currentTab != _tabController.index) {
        setState(() => _currentTab = _tabController.index);
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _refreshAll() {
    ref.invalidate(overviewStatsProvider);
    ref.invalidate(revenueByPlanProvider);
    ref.invalidate(growthByMonthProvider);
    ref.invalidate(moduleAdoptionProvider);
    ref.invalidate(topSchoolsProvider);
    ref.invalidate(recentRegistrationsProvider);
    ref.invalidate(realTrendsProvider);
    ref.invalidate(weeklyInsightsProvider);
    ref.invalidate(moderationStatsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final t = _tokens;

    return Container(
      color: t.background,
      child: RefreshIndicator(
        color: t.primary,
        onRefresh: () async => _refreshAll(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: _buildDashboardIntro(
                displayName: user?.displayName ?? 'Admin',
              ),
            ),
            SliverToBoxAdapter(
              child: _buildKpiGrid(),
            ),
            SliverToBoxAdapter(
              child: _buildQuickActions(),
            ),
            SliverToBoxAdapter(
              child: _buildSectionTabs(),
            ),
            SliverToBoxAdapter(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _buildTabContent(),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardIntro({required String displayName}) {
    final t = _tokens;
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600;

    return Container(
      margin: EdgeInsets.fromLTRB(compact ? 16 : 28, 16, compact ? 16 : 28, 8),
      padding: EdgeInsets.all(compact ? 18 : 22),
      decoration: BoxDecoration(
        color: t.primary,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: t.primary.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('CONECT PLATFORM',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.76),
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              )),
          const SizedBox(height: 5),
          Text('Welcome back, $displayName',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 21 : 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4)),
          const SizedBox(height: 4),
          Text('Your platform at a glance',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82), fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildKpiGrid() {
    final overviewAsync = ref.watch(overviewStatsProvider);
    final trendsAsync = ref.watch(realTrendsProvider);
    final moderationAsync = ref.watch(moderationStatsProvider);

    return overviewAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => _buildErrorCard(
        message: 'Failed to load dashboard statistics.',
        onRetry: () => ref.invalidate(overviewStatsProvider),
      ),
      data: (stats) {
        final trends = trendsAsync.valueOrNull;
        final moderation = moderationAsync.valueOrNull;
        final pendingModeration = (moderation?['escalated'] as num? ?? 0) +
            (moderation?['pendingAppeals'] as num? ?? 0);

        final cards = <Widget>[
          _kpiCard(
            label: 'Total Institutions',
            value: '${stats.totalSchools}',
            icon: Icons.apartment_outlined,
            subtitle: '${stats.activeSchools} active',
            trend: trends?.format(trends.schools),
            onTap: () => context.push('/admin/institutions'),
          ),
          _kpiCard(
            label: 'Active Institutions',
            value: '${stats.activeSchools}',
            icon: Icons.domain_verification_outlined,
            subtitle: 'Currently active',
            onTap: () => context.push('/admin/institutions'),
          ),
          _kpiCard(
            label: 'Total Users',
            value: '${stats.totalUsers}',
            icon: Icons.people_alt_outlined,
            subtitle: 'Across ${stats.totalSchools} institutions',
            trend: trends?.format(trends.users),
          ),
          _kpiCard(
            label: 'Revenue',
            value: '₹${_fmtAmount(stats.totalRevenue)}',
            icon: Icons.account_balance_wallet_outlined,
            subtitle: '${stats.paidTransactions} payments',
            trend: trends?.format(trends.revenue),
          ),
          _kpiCard(
            label: 'Institutions at Risk',
            value: '${stats.suspendedSchools + stats.pendingSchools}',
            icon: Icons.warning_amber_outlined,
            subtitle:
                '${stats.suspendedSchools} suspended · ${stats.pendingSchools} pending',
          ),
          _kpiCard(
            label: 'Moderation',
            value: '$pendingModeration',
            icon: Icons.shield_outlined,
            subtitle: 'Reports and appeals to review',
            onTap: () => context.push('/admin/super/moderation'),
          ),
        ];

        return LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth < 600 ? 16.0 : 28.0;
            final contentWidth = (constraints.maxWidth - horizontalPadding * 2)
                .clamp(0.0, double.infinity);
            final columns = contentWidth >= 960
                ? 4
                : contentWidth >= 680
                    ? 3
                    : contentWidth >= 332
                        ? 2
                        : 1;

            final baseCardHeight = columns == 2 ? 108.0 : 94.0;

            final textScale =
                MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
            final cardHeight = baseCardHeight + (textScale - 1.0) * 44;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                16,
                horizontalPadding,
                8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle(
                    'Dashboard Overview',
                    'Key platform statistics',
                  ),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: cards.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      mainAxisExtent: cardHeight,
                    ),
                    itemBuilder: (context, index) => cards[index],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _kpiCard({
    required String label,
    required String value,
    required IconData icon,
    String? subtitle,
    String? trend,
    VoidCallback? onTap,
  }) {
    final t = _tokens;
    final accent = t.primary;

    return Material(
      color: t.surface,
      elevation: 1,
      shadowColor: accent.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap();
              },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 215;
              final iconSize = compact ? 36.0 : 40.0;

              return Row(
                children: [
                  Container(
                    width: iconSize,
                    height: iconSize,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      icon,
                      color: accent,
                      size: compact ? 19 : 21,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                value,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textPrimary,
                                  fontSize: compact ? 20 : 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.6,
                                  height: 1.05,
                                ),
                              ),
                            ),
                            if (!compact && trend != null) ...[
                              const SizedBox(width: 5),
                              Flexible(child: _trendBadge(trend)),
                            ],
                            if (!compact && onTap != null) ...[
                              const SizedBox(width: 3),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 17,
                                color: t.textMuted,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        _kpiLabel(label, t, compact: compact),
                        if (subtitle != null) ...[
                          const SizedBox(height: 1),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textMuted,
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              height: 1.15,
                            ),
                          ),
                        ],
                        if (compact && trend != null) ...[
                          const SizedBox(height: 2),
                          Align(
                            alignment: Alignment.centerRight,
                            child: _trendBadge(trend, compact: true),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _kpiLabel(String label, ThemeTokens tokens, {required bool compact}) {
    return Text(
      label,
      maxLines: compact ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: tokens.textPrimary,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        height: 1.15,
      ),
    );
  }

  Widget _trendBadge(String trend, {bool compact = false}) {
    final t = _tokens;
    final isDown = trend.startsWith('-');
    final color = isDown ? t.danger : t.success;

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: compact ? 76 : double.infinity),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 5 : 7,
          vertical: compact ? 3 : 4,
        ),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isDown ? Icons.trending_down_rounded : Icons.trending_up_rounded,
              color: color,
              size: compact ? 10 : 12,
            ),
            SizedBox(width: compact ? 2 : 3),
            Flexible(
              child: Text(
                trend,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: compact ? 9 : 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    final width = MediaQuery.sizeOf(context).width;
    final padding = width < 600 ? 20.0 : 32.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(padding, 16, padding, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Quick Actions', 'Existing platform tools'),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final actions = [
                _quickAction(
                  title: 'Create Post',
                  subtitle: 'Publish to institution feeds',
                  icon: Icons.edit_note_outlined,
                  onTap: () => context.push('/admin/super/create-post'),
                ),
                _quickAction(
                  title: 'Content Moderation',
                  subtitle: 'Review posts and blocked users',
                  icon: Icons.shield_outlined,
                  onTap: () => context.push('/admin/super/content-moderation'),
                ),
              ];

              return Column(children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: _tokens.border),
                  actions[i],
                ],
              ]);
            },
          ),
        ],
      ),
    );
  }

  Widget _quickAction({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final t = _tokens;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF2F6),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: t.primary, size: 21),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.textMuted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: t.primary, size: 21),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTabs() {
    final width = MediaQuery.sizeOf(context).width;

    return Padding(
      padding: EdgeInsets.fromLTRB(
          width < 600 ? 16 : 28, 14, width < 600 ? 16 : 28, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Analytics', 'Live platform data'),
          const SizedBox(height: 12),
          Row(
            children: [
              _tabButton(0, Icons.bar_chart_outlined, 'Overview'),
              _tabButton(1, Icons.apartment_outlined, 'Institutions'),
              _tabButton(2, Icons.trending_up_outlined, 'Growth'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tabButton(int index, IconData icon, String label) {
    final t = _tokens;
    final isActive = _currentTab == index;

    return Expanded(
      child: Semantics(
        button: true,
        selected: isActive,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              _tabController.animateTo(index);
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 42,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon, size: 16, color: t.primary),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isActive ? t.primary : t.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: 2.5,
                    width: isActive ? 32 : 0,
                    decoration: BoxDecoration(
                      color: t.primary,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent() {
    switch (_currentTab) {
      case 0:
        return Column(
          key: const ValueKey('overview'),
          children: [
            _buildSectionHeader('Revenue by Plan', 'Live from payments'),
            _buildRevenueChart(),
            _buildSectionHeader('Module Adoption', 'Across all institutions'),
            _buildModuleAdoption(),
          ],
        );
      case 1:
        return Column(
          key: const ValueKey('institutions'),
          children: [
            _buildSectionHeader('Top Institutions', 'By user count'),
            _buildTopSchools(),
            _buildSectionHeader('Recent Registrations'),
            _buildRecentRegistrations(),
          ],
        );
      case 2:
        return Column(
          key: const ValueKey('growth'),
          children: [
            _buildGrowthSectionHeader(),
            _buildGrowthChart(),
            _buildSectionHeader('Weekly Insights', 'Platform activity'),
            _buildWeeklyDigest(),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _sectionTitle(String title, String subtitle) {
    final t = _tokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: t.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: TextStyle(color: t.textMuted, fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String title, [String? subtitle]) {
    final t = _tokens;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 420;
        final titleWidget = Text(
          title,
          maxLines: compact ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: t.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        );
        final subtitleWidget = subtitle == null
            ? const SizedBox.shrink()
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: t.primary.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.primary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              );

        return Padding(
          padding: EdgeInsets.fromLTRB(constraints.maxWidth < 600 ? 16 : 28, 22,
              constraints.maxWidth < 600 ? 16 : 28, 11),
          child: compact && subtitle != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleWidget,
                    const SizedBox(height: 6),
                    subtitleWidget,
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: titleWidget),
                    if (subtitle != null) ...[
                      const SizedBox(width: 8),
                      Flexible(child: subtitleWidget),
                    ],
                  ],
                ),
        );
      },
    );
  }

  Widget _buildWeeklyDigest() {
    final t = _tokens;
    final insightsAsync = ref.watch(weeklyInsightsProvider);

    return insightsAsync.when(
      loading: () => const SizedBox(
        height: 150,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => _buildErrorCard(
        message: 'Failed to load weekly insights.',
        onRetry: () => ref.invalidate(weeklyInsightsProvider),
      ),
      data: (insights) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF1E293B).withValues(alpha: 0.035),
              blurRadius: 18,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: t.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(Icons.auto_awesome_outlined,
                      color: t.primary, size: 17),
                ),
                const SizedBox(width: 10),
                Text(
                  'Weekly Insights',
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _insightRow(
              Icons.trending_up_outlined,
              'Best performing plan',
              insights.bestPlan?.label ?? 'No data yet',
            ),
            const SizedBox(height: 10),
            _insightRow(
              Icons.star_outline_rounded,
              'Top module',
              insights.topModule?.label ?? 'No data yet',
            ),
            const SizedBox(height: 10),
            _insightRow(
              Icons.schedule_outlined,
              'Fastest growing',
              insights.fastestSchool != null
                  ? '${insights.fastestSchool!.name} '
                      '(+${insights.fastestSchool!.newUsers} users)'
                  : 'No data yet',
            ),
          ],
        ),
      ),
    );
  }

  Widget _insightRow(IconData icon, String label, String value) {
    final t = _tokens;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 390;
        final labelText = Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: t.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        );
        final valueText = Text(
          value,
          maxLines: compact ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          textAlign: compact ? TextAlign.left : TextAlign.right,
          style: TextStyle(
            color: t.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        );

        return Row(
          crossAxisAlignment:
              compact ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
            Icon(icon, color: t.primary, size: 16),
            const SizedBox(width: 10),
            Expanded(
              child: compact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        labelText,
                        const SizedBox(height: 3),
                        valueText,
                      ],
                    )
                  : labelText,
            ),
            if (!compact) ...[
              const SizedBox(width: 12),
              Flexible(child: valueText),
            ],
          ],
        );
      },
    );
  }

  Widget _buildRevenueChart() {
    final t = _tokens;
    final revenueAsync = ref.watch(revenueByPlanProvider);

    return revenueAsync.when(
      loading: () => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => _buildErrorCard(
        message: 'Failed to load revenue data.',
        onRetry: () => ref.invalidate(revenueByPlanProvider),
      ),
      data: (plans) {
        if (plans.isEmpty || plans.every((plan) => plan.amount == 0)) {
          return _buildEmptyCard(
            'No revenue data yet',
            'Revenue appears after paid transactions.',
          );
        }

        final maxAmount =
            plans.map((plan) => plan.amount).reduce((a, b) => a > b ? a : b);

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.border),
          ),
          child: Column(
            children: plans.map((plan) {
              final fraction = maxAmount > 0 ? plan.amount / maxAmount : 0.0;
              final color = _planColor(plan.plan);

              return Padding(
                padding: const EdgeInsets.only(bottom: 15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            plan.plan,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '₹${_fmtAmount(plan.amount)}',
                          style: TextStyle(
                            color: t.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: fraction.clamp(0.0, 1.0).toDouble(),
                        minHeight: 8,
                        backgroundColor: t.surfaceAlt,
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${plan.count} payments',
                      style: TextStyle(color: t.textMuted, fontSize: 10),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildGrowthChart() {
    final t = _tokens;
    final growthAsync = ref.watch(growthByMonthProvider);

    return growthAsync.when(
      loading: () => const SizedBox(
        height: 180,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => _buildErrorCard(
        message: 'Failed to load institution growth.',
        onRetry: () => ref.invalidate(growthByMonthProvider),
      ),
      data: (points) {
        if (points.isEmpty) {
          return _buildEmptyCard(
            'No growth data',
            'Institutions will appear here as they register.',
          );
        }

        final visiblePoints = points.length > _growthPeriodMonths
            ? points.sublist(points.length - _growthPeriodMonths)
            : points;

        final maxCount = visiblePoints
            .map((point) => point.count)
            .fold<int>(0, (a, b) => a > b ? a : b);
        final divisor = maxCount == 0 ? 1 : maxCount;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final minChartWidth = visiblePoints.length * 54.0;
              final chartWidth = constraints.maxWidth > minChartWidth
                  ? constraints.maxWidth
                  : minChartWidth;

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: chartWidth,
                  height: 196,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: visiblePoints.map((point) {
                      final parts = point.month.split('-');
                      final monthName = parts.length > 1
                          ? _monthName(int.tryParse(parts[1]) ?? 1)
                          : point.month;
                      final fraction = point.count / divisor;

                      return SizedBox(
                        width: chartWidth / visiblePoints.length,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                '${point.count}',
                                maxLines: 1,
                                style: TextStyle(
                                  color: t.primary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Expanded(
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: LayoutBuilder(
                                      builder: (context, constraints) {
                                    final isZero = point.count == 0;
                                    final proportionalHeight =
                                        constraints.maxHeight *
                                            fraction.clamp(0.0, 1.0).toDouble();
                                    final barHeight = isZero
                                        ? 2.0
                                        : proportionalHeight
                                            .clamp(3.0, constraints.maxHeight)
                                            .toDouble();
                                    return Align(
                                      alignment: Alignment.bottomCenter,
                                      child: TweenAnimationBuilder<double>(
                                        key: ValueKey(
                                            '${point.month}-${point.count}'),
                                        tween: Tween(begin: 0, end: barHeight),
                                        duration:
                                            const Duration(milliseconds: 650),
                                        curve: Curves.easeOutCubic,
                                        builder: (context, height, _) =>
                                            Container(
                                          height: height,
                                          width: constraints.maxWidth * 0.72,
                                          decoration: BoxDecoration(
                                            color: isZero
                                                ? const Color(0xFFD9DDE3)
                                                : t.primary,
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                    top: Radius.circular(8)),
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
                                ),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                monthName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildGrowthSectionHeader() {
    final t = _tokens;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
          22,
          MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
          8),
      child: Row(children: [
        Expanded(
            child: Text('Institution Growth',
                style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2))),
        PopupMenuButton<int>(
          tooltip: 'Choose growth period',
          initialValue: _growthPeriodMonths,
          onSelected: (months) => setState(() => _growthPeriodMonths = months),
          itemBuilder: (context) => const [3, 6, 12]
              .map((months) => PopupMenuItem<int>(
                  value: months, child: Text('Last $months months')))
              .toList(),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF2F6),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text('Last $_growthPeriodMonths months',
                  style: TextStyle(
                      color: t.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700)),
              const SizedBox(width: 3),
              Icon(Icons.keyboard_arrow_down_rounded,
                  size: 17, color: t.primary),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _buildModuleAdoption() {
    final t = _tokens;
    final modulesAsync = ref.watch(moduleAdoptionProvider);

    return modulesAsync.when(
      loading: () => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => _buildErrorCard(
        message: 'Failed to load module adoption.',
        onRetry: () => ref.invalidate(moduleAdoptionProvider),
      ),
      data: (modules) {
        if (modules.isEmpty) return _buildEmptyCard('No module data', '');

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.border),
          ),
          child: Column(
            children: modules.take(6).map((module) {
              final label = module.module
                  .replaceAll('_', ' ')
                  .split(' ')
                  .map((word) => word.isEmpty
                      ? ''
                      : word[0].toUpperCase() + word.substring(1))
                  .join(' ');

              return Padding(
                padding: const EdgeInsets.only(bottom: 13),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 5,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value:
                              (module.percent / 100).clamp(0.0, 1.0).toDouble(),
                          minHeight: 7,
                          backgroundColor: t.surfaceAlt,
                          valueColor: AlwaysStoppedAnimation<Color>(t.primary),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 42,
                      child: Text(
                        '${module.percent}%',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: t.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildTopSchools() {
    final t = _tokens;
    final topAsync = ref.watch(topSchoolsProvider);

    return topAsync.when(
      loading: () => const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => _buildErrorCard(
        message: 'Failed to load institutions.',
        onRetry: () => ref.invalidate(topSchoolsProvider),
      ),
      data: (schools) {
        if (schools.isEmpty) {
          return _buildEmptyCard(
            'No institutions yet',
            'Register your first institution.',
          );
        }

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5E7EB)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1E293B).withValues(alpha: 0.035),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Column(
              children: List<Widget>.generate(schools.take(5).length, (index) {
                final school = schools[index];
                final displayName = school.name.trim().isEmpty
                    ? 'Unnamed institution'
                    : school.name;
                return Column(
                  children: [
                    if (index > 0)
                      const Divider(
                        height: 1,
                        indent: 65,
                        endIndent: 14,
                        color: Color(0xFFE5E7EB),
                      ),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () =>
                            context.push('/admin/institutions/${school.id}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 14),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF2F6),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  displayName[0].toUpperCase(),
                                  style: TextStyle(
                                    color: t.primary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${school.userCount} users · '
                                      '${school.modulesEnabled}/12 modules',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.textMuted,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                constraints: const BoxConstraints(maxWidth: 94),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF2F6),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  school.subscriptionPlan,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.primary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRecentRegistrations() {
    final t = _tokens;
    final recentAsync = ref.watch(recentRegistrationsProvider);

    return recentAsync.when(
      loading: () => const SizedBox(
        height: 100,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => _buildErrorCard(
        message: 'Failed to load recent registrations.',
        onRetry: () => ref.invalidate(recentRegistrationsProvider),
      ),
      data: (recent) {
        if (recent.isEmpty) {
          return _buildEmptyCard(
            'No registrations yet',
            'Your next institution will appear here.',
          );
        }

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5E7EB)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1E293B).withValues(alpha: 0.035),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Column(
              children: recent.asMap().entries.map((entry) {
                final index = entry.key;
                final registration = entry.value;
                final displayName = registration.name.trim().isEmpty
                    ? registration.code
                    : registration.name;
                return Column(
                  children: [
                    if (index > 0)
                      const Divider(
                        height: 1,
                        indent: 48,
                        endIndent: 14,
                        color: Color(0xFFE5E7EB),
                      ),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => context
                            .push('/admin/institutions/${registration.id}'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 15, vertical: 14),
                          child: Row(
                            children: [
                              Icon(Icons.check_circle_outline_rounded,
                                  color: t.primary, size: 21),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${registration.code} · '
                                      '${registration.city ?? "—"}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.textMuted,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                DateFormat('MMM dd')
                                    .format(registration.createdAt),
                                style: TextStyle(
                                  color: t.textMuted,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyCard(String title, String subtitle) {
    final t = _tokens;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.035),
            blurRadius: 18,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: Color(0xFFEFF2F6),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.inbox_outlined, color: t.primary, size: 23),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: t.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (subtitle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: t.textMuted, fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorCard({
    required String message,
    required VoidCallback onRetry,
  }) {
    final t = _tokens;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.border),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, color: t.danger),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: t.textPrimary, fontSize: 13),
              ),
            ),
            TextButton(
              onPressed: onRetry,
              child: Text(
                'Retry',
                style: TextStyle(
                  color: t.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _planColor(String plan) {
    final t = _tokens;
    switch (plan.toLowerCase()) {
      case 'premium':
        return t.warning;
      case 'standard':
        return t.primary;
      case 'custom':
        return t.purple;
      default:
        return t.accent;
    }
  }

  String _fmtAmount(int amount) {
    if (amount >= 100000) return '${(amount / 100000).toStringAsFixed(1)}L';
    if (amount >= 1000) return '${(amount / 1000).toStringAsFixed(1)}K';
    return amount.toString();
  }

  String _monthName(int month) => const [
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
        'Dec',
      ][month - 1];
}
