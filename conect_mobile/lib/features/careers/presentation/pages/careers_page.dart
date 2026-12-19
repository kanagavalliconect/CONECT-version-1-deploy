import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../../core/theme/super_admin_theme.dart';
import '../../../../features/auth/presentation/providers/auth_provider.dart';
import '../../../../features/admin/presentation/layouts/super_admin_shell.dart';
import '../../../shell/presentation/shell_page.dart';
import '../providers/careers_provider.dart';

final savedJobsProvider =
    FutureProvider.autoDispose<List<JobModel>>((ref) async {
  return ref.read(careersProvider.notifier).getSavedJobs();
});

class CareersPage extends ConsumerStatefulWidget {
  const CareersPage({super.key});

  @override
  ConsumerState<CareersPage> createState() => _CareersPageState();
}

class _CareersPageState extends ConsumerState<CareersPage> {
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  String _activeFilter = 'All';
  String _institutionFilter = 'ALL';
  Timer? _autoRefreshTimer;
  bool _autoRefreshing = false;

  static const List<String> _filterOptions = [
    'All',
    'Urgent',
    'Full-time',
    'Part-time',
    'Remote',
  ];

  @override
  void initState() {
    super.initState();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      final path = GoRouter.of(context).routeInformationProvider.value.uri.path;
      if (!mounted ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          (path != '/careers' && path != '/admin/super/careers') ||
          _autoRefreshing) {
        return;
      }
      _autoRefreshing = true;
      unawaited(
        ref
            .read(careersProvider.notifier)
            .refresh(source: _institutionFilter)
            .whenComplete(() => _autoRefreshing = false),
      );
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  bool _canPostJob(dynamic user) {
    final role = user?.role?.toString().toUpperCase();
    return role == 'ADMIN' || role == 'SUPER_ADMIN';
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final jobsAsync = ref.watch(careersProvider);
    final user = ref.watch(authProvider).user;
    final isSuperAdmin = user?.role.toUpperCase() == 'SUPER_ADMIN';

    return Container(
      color: isSuperAdmin ? SuperAdminTheme.background : t.background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final hPad = width > 932 ? (width - 900) / 2 : 16.0;

          return RefreshIndicator(
            color: t.primary,
            onRefresh: () async {
              ref.invalidate(careersProvider);
              await Future<void>.delayed(
                const Duration(milliseconds: 500),
              );
            },
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                _buildHeroHeader(t, width, isSuperAdmin),
                SliverToBoxAdapter(
                  child: _buildMainContent(
                    t,
                    jobsAsync,
                    user,
                    horizontalPadding: hPad,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ------------------------------------------------------------
  // HERO HEADER
  // ------------------------------------------------------------

  Widget _buildHeroHeader(ThemeTokens t, double width, bool isSuperAdmin) {
    return SliverAppBar(
      pinned: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      backgroundColor: t.header,
      surfaceTintColor: Colors.transparent,
      foregroundColor: t.appBarText,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      toolbarHeight: 64,
      titleSpacing: 0,
      leading: isSuperAdmin && width >= 1024
          ? null
          : Builder(
              builder: (_) => Padding(
                padding: const EdgeInsets.only(left: 10),
                child: _HeaderIconButton(
                  icon: Icons.menu_rounded,
                  tooltip: 'Open navigation menu',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    if (isSuperAdmin) {
                      SuperAdminShell.shellScaffoldKey.currentState
                          ?.openDrawer();
                    } else {
                      ShellPage.shellScaffoldKey.currentState?.openDrawer();
                    }
                  },
                ),
              ),
            ),
      title: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Campus Careers',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.appBarText,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Discover opportunities. Build your future.',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: t.appBarText.withValues(alpha: 0.78),
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: _HeaderIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh jobs',
            onTap: () {
              HapticFeedback.selectionClick();
              ref.invalidate(careersProvider);
            },
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // MAIN CONTENT
  // ------------------------------------------------------------

  Widget _buildMainContent(
    ThemeTokens t,
    AsyncValue<List<JobModel>> jobsAsync,
    dynamic user, {
    required double horizontalPadding,
  }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        16,
        horizontalPadding,
        110,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: _buildSectionHeading(
                  t,
                  'Explore opportunities',
                  'Find the right role for your career.',
                ),
              ),
              if (_canPostJob(user)) ...[
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    context.push('/careers/create');
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Post a Job'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: t.buttonPrimary,
                    foregroundColor: t.buttonText,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          _buildInstitutionFilter(t),
          const SizedBox(height: 14),
          _buildSearchBar(t),
          const SizedBox(height: 18),
          _buildFilterSection(t),
          const SizedBox(height: 22),
          jobsAsync.when(
            loading: () => _buildLoadingState(),
            error: (error, stackTrace) => _buildErrorState(t, error),
            data: (jobs) {
              final filteredJobs = _filterJobs(jobs);

              return _buildJobsList(
                t,
                filteredJobs,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeading(
    ThemeTokens t,
    String title,
    String subtitle,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: t.textPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            color: t.textMuted,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // SEARCH
  // ------------------------------------------------------------

  Widget _buildSearchBar(ThemeTokens t) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: t.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() {
            _searchQuery = value.trim().toLowerCase();
          });
        },
        decoration: InputDecoration(
          hintText: 'Search jobs, companies, departments...',
          hintStyle: TextStyle(
            fontSize: 13,
            color: t.textMuted,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: t.primary,
            size: 22,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                  icon: Icon(
                    Icons.close_rounded,
                    color: t.textMuted,
                    size: 19,
                  ),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 17,
            horizontal: 12,
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // FILTERS
  // ------------------------------------------------------------

  Widget _buildFilterSection(ThemeTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Filter opportunities',
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            if (_activeFilter != 'All' ||
                _institutionFilter != 'ALL' ||
                _searchQuery.isNotEmpty)
              TextButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                    _activeFilter = 'All';
                    _institutionFilter = 'ALL';
                  });
                  ref.read(careersProvider.notifier).refresh();
                },
                child: Text(
                  'Reset',
                  style: TextStyle(
                    color: t.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 9),
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _filterOptions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final option = _filterOptions[index];
              final selected = _activeFilter == option;

              return AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: Material(
                  color: selected ? t.primary : t.surface,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _activeFilter = option);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected ? t.primary : t.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (option == 'Urgent') ...[
                            Icon(
                              Icons.bolt_rounded,
                              size: 15,
                              color: selected ? Colors.white : t.danger,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            option,
                            style: TextStyle(
                              color: selected ? Colors.white : t.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildInstitutionFilter(ThemeTokens t) {
    const options = ['ALL', 'SCHOOL', 'COLLEGE'];
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final option = options[index];
          final selected = _institutionFilter == option;
          return ChoiceChip(
            label: Text(option == 'ALL'
                ? 'All institutions'
                : '${option[0]}${option.substring(1).toLowerCase()}'),
            selected: selected,
            showCheckmark: false,
            selectedColor: t.primary,
            backgroundColor: t.surface,
            side: BorderSide(color: selected ? t.primary : t.border),
            labelStyle: TextStyle(
              color: selected ? Colors.white : t.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
            onSelected: (_) {
              HapticFeedback.selectionClick();
              setState(() => _institutionFilter = option);
              ref.read(careersProvider.notifier).refresh(source: option);
            },
          );
        },
      ),
    );
  }

  List<JobModel> _filterJobs(List<JobModel> jobs) {
    var filtered = _institutionFilter == 'ALL'
        ? jobs
        : jobs.where((job) => job.source == _institutionFilter).toList();

    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((job) {
        return job.title.toLowerCase().contains(_searchQuery) ||
            job.description.toLowerCase().contains(_searchQuery) ||
            job.schoolName.toLowerCase().contains(_searchQuery) ||
            job.type.toLowerCase().contains(_searchQuery) ||
            job.experience.toLowerCase().contains(_searchQuery);
      }).toList();
    }

    switch (_activeFilter) {
      case 'Urgent':
        filtered = filtered.where((job) => job.urgent).toList();
        break;

      case 'Remote':
        filtered = filtered
            .where((job) => job.type.toLowerCase().contains('remote'))
            .toList();
        break;

      case 'Full-time':
        filtered = filtered
            .where((job) => job.type.toLowerCase() == 'full-time')
            .toList();
        break;

      case 'Part-time':
        filtered = filtered
            .where((job) => job.type.toLowerCase() == 'part-time')
            .toList();
        break;

      default:
        break;
    }

    return filtered;
  }

  // ------------------------------------------------------------
  // JOB LIST
  // ------------------------------------------------------------

  Widget _buildJobsList(
    ThemeTokens t,
    List<JobModel> jobs,
  ) {
    if (jobs.isEmpty) {
      return _buildEmptyState(t);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Available positions',
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 11,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: t.primary.withOpacity(0.09),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${jobs.length} ${jobs.length == 1 ? 'position' : 'positions'}',
                style: TextStyle(
                  color: t.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: jobs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 14),
          itemBuilder: (context, index) {
            return _JobCard(
              job: jobs[index],
            );
          },
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // LOADING STATE
  // ------------------------------------------------------------

  Widget _buildLoadingState() {
    return Column(
      children: List.generate(
        3,
        (_) => const Padding(
          padding: EdgeInsets.only(bottom: 14),
          child: _JobSkeletonCard(),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // ERROR STATE
  // ------------------------------------------------------------

  Widget _buildErrorState(
    ThemeTokens t,
    Object error,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: t.border),
      ),
      child: Column(
        children: [
          Icon(
            Icons.cloud_off_rounded,
            size: 48,
            color: t.danger,
          ),
          const SizedBox(height: 14),
          Text(
            'Unable to load opportunities',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: t.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            'Please check your connection and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: t.textMuted,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () => ref.invalidate(careersProvider),
            icon: const Icon(
              Icons.refresh_rounded,
              size: 18,
            ),
            label: const Text('Try again'),
            style: FilledButton.styleFrom(
              backgroundColor: t.buttonPrimary,
              foregroundColor: t.buttonText,
            ),
          ),
          const SizedBox(height: 8),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(
              'Technical details',
              style: TextStyle(
                color: t.textMuted,
                fontSize: 12,
              ),
            ),
            children: [
              SelectableText(
                error.toString(),
                style: TextStyle(
                  color: t.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // EMPTY STATE
  // ------------------------------------------------------------

  Widget _buildEmptyState(ThemeTokens t) {
    final hasFilters = _searchQuery.isNotEmpty || _activeFilter != 'All';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 38,
      ),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: t.border),
      ),
      child: Column(
        children: [
          Container(
            width: 78,
            height: 78,
            decoration: BoxDecoration(
              color: t.primary.withOpacity(0.09),
              shape: BoxShape.circle,
            ),
            child: Icon(
              hasFilters
                  ? Icons.search_off_rounded
                  : Icons.work_outline_rounded,
              color: t.primary,
              size: 36,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            hasFilters ? 'No matching opportunities' : 'No jobs available yet',
            style: TextStyle(
              color: t.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            hasFilters
                ? 'Try changing your search or selected filters.'
                : 'New career opportunities will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: t.textMuted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          if (hasFilters) ...[
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () {
                _searchController.clear();
                setState(() {
                  _searchQuery = '';
                  _activeFilter = 'All';
                });
              },
              icon: const Icon(
                Icons.filter_alt_off_rounded,
                size: 17,
              ),
              label: const Text('Clear all filters'),
              style: OutlinedButton.styleFrom(
                foregroundColor: t.primary,
                side: BorderSide(
                  color: t.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------
// HEADER ICON BUTTON
// ------------------------------------------------------------

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(
              icon,
              color: Colors.white,
              size: 21,
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------
// JOB CARD
// ------------------------------------------------------------

class _JobCard extends ConsumerWidget {
  final JobModel job;

  const _JobCard({
    required this.job,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    final isNew = DateTime.now().difference(job.createdAt).inHours < 24;

    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: t.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(19),
        child: InkWell(
          borderRadius: BorderRadius.circular(19),
          onTap: () => context.push('/careers/${job.id}'),
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 49,
                      height: 49,
                      decoration: BoxDecoration(
                        color: t.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        Icons.business_center_rounded,
                        color: t.textOnPrimary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 5,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (isNew)
                                _JobBadge(
                                  label: 'NEW',
                                  color: t.success,
                                ),
                              if (job.urgent)
                                _JobBadge(
                                  label: 'URGENT',
                                  color: t.danger,
                                ),
                            ],
                          ),
                          if (isNew || job.urgent) const SizedBox(height: 5),
                          Text(
                            job.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 14,
                                color: t.accent,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  job.schoolName.isNotEmpty
                                      ? job.schoolName
                                      : 'Unknown Institution',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 17),

                // Salary
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: t.primary.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.payments_outlined,
                        color: t.primary,
                        size: 19,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Salary / Compensation',
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              job.salaryRange,
                              style: TextStyle(
                                color: t.primary,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _JobInfoTag(
                      icon: Icons.timeline_rounded,
                      label: job.experience,
                      color: t.accent,
                    ),
                    _JobInfoTag(
                      icon: Icons.work_outline_rounded,
                      label: job.type,
                      color: t.success,
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                Divider(
                  height: 1,
                  color: t.border,
                ),

                const SizedBox(height: 13),

                Row(
                  children: [
                    Tooltip(
                      message:
                          job.isSaved ? 'Remove saved job' : 'Save this job',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          HapticFeedback.selectionClick();

                          try {
                            await ref
                                .read(careersProvider.notifier)
                                .toggleSaveJob(job.id);

                            ref.invalidate(savedJobsProvider);

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    job.isSaved
                                        ? 'Removed from saved jobs'
                                        : 'Job saved successfully',
                                  ),
                                  duration: const Duration(seconds: 1),
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Unable to save job: $e'),
                                  backgroundColor: t.danger,
                                ),
                              );
                            }
                          }
                        },
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: job.isSaved
                                ? t.primary.withOpacity(0.10)
                                : t.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: job.isSaved ? t.primary : t.border,
                            ),
                          ),
                          child: Icon(
                            job.isSaved
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: t.primary,
                            size: 21,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: ElevatedButton(
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            context.push('/careers/${job.id}');
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: t.buttonPrimary,
                            foregroundColor: t.buttonText,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'View & Apply',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(width: 7),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 17,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------
// JOB BADGE
// ------------------------------------------------------------

class _JobBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _JobBadge({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.11),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

// ------------------------------------------------------------
// JOB INFORMATION TAG
// ------------------------------------------------------------

class _JobInfoTag extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _JobInfoTag({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withOpacity(0.15),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: color,
            size: 13,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------
// JOB SKELETON
// ------------------------------------------------------------

class _JobSkeletonCard extends ConsumerWidget {
  const _JobSkeletonCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _skeleton(t, 49, 49, radius: 14),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _skeleton(t, 75, 10),
                    const SizedBox(height: 8),
                    _skeleton(t, 190, 15),
                    const SizedBox(height: 7),
                    _skeleton(t, 130, 10),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _skeleton(t, double.infinity, 52, radius: 12),
          const SizedBox(height: 14),
          Row(
            children: [
              _skeleton(t, 95, 27, radius: 8),
              const SizedBox(width: 8),
              _skeleton(t, 95, 27, radius: 8),
            ],
          ),
          const SizedBox(height: 18),
          _skeleton(t, double.infinity, 1),
          const SizedBox(height: 14),
          _skeleton(t, double.infinity, 44, radius: 12),
        ],
      ),
    );
  }

  Widget _skeleton(
    ThemeTokens t,
    double width,
    double height, {
    double radius = 6,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
