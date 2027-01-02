import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../shared/widgets/app_drawer.dart';
import '../../../../features/auth/presentation/providers/auth_provider.dart';
import '../providers/careers_provider.dart';

// ─────────────────────────────────────────────────────────────
// Page palette follows the centralized College theme.
// ─────────────────────────────────────────────────────────────
class _Palette {
  static const Color primary = AppColors.primary;
  static const Color primaryDark = AppColors.primary;
  static const Color background = AppColors.background;
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = AppColors.primary;
  static const Color muted = AppColors.textMuted;
  static const Color border = AppColors.border;
  static const Color danger = Color(0xFFB71C1C);
  static const Color success = Color(0xFF1B8A5A);
  static const Color accent = Color(0xFF2456A6);

  static const LinearGradient gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, primaryDark],
  );
}

// Job type → gradient / solid / icon, used on the card's left tile.
({LinearGradient gradient, Color solid, IconData icon}) _typeStyle(String type) {
  switch (type.toLowerCase().trim()) {
    case 'part-time':
      return (
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2456A6), Color(0xFF15306B)],
        ),
        solid: const Color(0xFF2456A6),
        icon: Icons.schedule_rounded,
      );
    case 'remote':
      return (
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B8A5A), Color(0xFF0E5E3C)],
        ),
        solid: const Color(0xFF1B8A5A),
        icon: Icons.laptop_mac_rounded,
      );
    case 'internship':
      return (
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFC2591F), Color(0xFF8A3A12)],
        ),
        solid: const Color(0xFFC2591F),
        icon: Icons.school_rounded,
      );
    case 'contract':
      return (
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6A3E86), Color(0xFF43254F)],
        ),
        solid: const Color(0xFF6A3E86),
        icon: Icons.description_rounded,
      );
    case 'full-time':
      return (
        gradient: _Palette.gradient,
        solid: _Palette.primary,
        icon: Icons.business_center_rounded,
      );
    default:
      return (
        gradient: _Palette.gradient,
        solid: _Palette.primary,
        icon: Icons.work_outline_rounded,
      );
  }
}

// ✅ Saved Jobs provider
final savedJobsProvider =
    FutureProvider.autoDispose.family<List<JobModel>, String?>((ref, collegeId) async {
  return ref.read(careersProvider(collegeId).notifier).getSavedJobs();
});

class CareersPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const CareersPage({super.key, this.collegeId});
  @override
  ConsumerState<CareersPage> createState() => _CareersPageState();
}

class _CareersPageState extends ConsumerState<CareersPage> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _activeFilter = 'All';

  static const _filterOptions = ['All', 'Urgent', 'Full-time', 'Part-time', 'Remote'];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final jobsAsync = ref.watch(careersProvider(widget.collegeId));
    final isWide = MediaQuery.of(context).size.width > 800;
    final user = ref.watch(authProvider).user;
    final isAdmin =
        user?.role == 'COLLEGE_ADMIN' || user?.role == 'SUPER_ADMIN';

    return Scaffold(
      backgroundColor: _Palette.background,
      drawer: const AppDrawer(),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () {
                HapticFeedback.mediumImpact();
                final cid = widget.collegeId;
                context.push(cid != null && cid.isNotEmpty
                    ? '/careers/create?collegeId=$cid'
                    : '/careers/create');
              },
              backgroundColor: _Palette.primary,
              foregroundColor: Colors.white,
              elevation: 4,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Post Job',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            )
          : null,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(jobsAsync),
            _buildSearchBar(),
            _buildFilterChips(),
            Expanded(
              child: jobsAsync.when(
                loading: () => ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  children: const [
                    _JobSkeletonCard(),
                    _JobSkeletonCard(),
                    _JobSkeletonCard(),
                  ],
                ),
                error: (err, _) => _buildErrorState(),
                data: (jobs) {
                  var filtered = jobs;
                  if (_searchQuery.isNotEmpty) {
                    filtered = filtered
                        .where((j) =>
                            j.title.toLowerCase().contains(_searchQuery) ||
                            j.description
                                .toLowerCase()
                                .contains(_searchQuery) ||
                            j.collegeName
                                .toLowerCase()
                                .contains(_searchQuery))
                        .toList();
                  }
                  if (_activeFilter != 'All') {
                    if (_activeFilter == 'Urgent') {
                      filtered = filtered.where((j) => j.urgent).toList();
                    } else if (_activeFilter == 'Remote') {
                      filtered = filtered
                          .where((j) =>
                              j.type.toLowerCase().contains('remote'))
                          .toList();
                    } else {
                      filtered =
                          filtered.where((j) => j.type == _activeFilter).toList();
                    }
                  }

                  if (filtered.isEmpty) {
                    return _buildEmptyState();
                  }

                  return RefreshIndicator(
                    color: _Palette.primary,
                    onRefresh: () async => ref
                        .invalidate(careersProvider(widget.collegeId)),
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final job = filtered[i];
                        final card = _JobCard(
                            job: job, collegeId: widget.collegeId);
                        if (!isWide) return card;
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 680),
                            child: card,
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Header: compact gradient stats panel ──────────────────────
  Widget _buildHeader(AsyncValue<List<JobModel>> jobsAsync) {
    final jobs = jobsAsync.valueOrNull ?? [];
    final openCount = jobs.length;
    final departments = jobs.map((j) => j.type.toLowerCase()).toSet().length;
    final urgentCount = jobs.where((j) => j.urgent).length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
      decoration: const BoxDecoration(
        gradient: _Palette.gradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
        boxShadow: [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.work_outline_rounded,
                  color: Colors.white, size: 22),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Careers',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  urgentCount > 0 ? '🔥 HIRING' : 'OPEN',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.13),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.20)),
            ),
            child: Row(
              children: [
                _headerStat(Icons.work_outline_rounded, '$openCount',
                    'Open Roles'),
                _headerStat(Icons.apartment_rounded, '$departments',
                    'Departments'),
                _headerStat(Icons.local_fire_department_rounded, '$urgentCount',
                    'Urgent'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerStat(IconData icon, String count, String label) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white.withOpacity(0.92), size: 21),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  count,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.82),
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Search ────────────────────────────────────────────────────
  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          color: _Palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _Palette.border),
          boxShadow: [
            BoxShadow(
              color: _Palette.primary.withOpacity(0.07),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
          style: const TextStyle(fontSize: 14, color: _Palette.ink),
          decoration: InputDecoration(
            hintText: 'Search jobs, departments...',
            hintStyle: const TextStyle(fontSize: 14, color: _Palette.muted),
            prefixIcon: const Icon(Icons.search_rounded,
                color: _Palette.primary, size: 22),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded,
                        size: 20, color: _Palette.muted),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
          ),
        ),
      ),
    );
  }

  // ── Category chips ───────────────────────────────────────────
  Widget _buildFilterChips() {
    return SizedBox(
      height: 62,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        scrollDirection: Axis.horizontal,
        itemCount: _filterOptions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final option = _filterOptions[i];
          final isSelected = _activeFilter == option;
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _activeFilter = option);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              decoration: BoxDecoration(
                color: isSelected ? _Palette.primary : _Palette.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isSelected ? _Palette.primary : _Palette.border,
                  width: 1.2,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: _Palette.primary.withOpacity(0.28),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                option,
                style: TextStyle(
                  color: isSelected ? Colors.white : _Palette.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(26),
              decoration: const BoxDecoration(
                gradient: _Palette.gradient,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(Icons.work_off_rounded,
                  size: 46, color: Colors.white),
            ),
            const SizedBox(height: 20),
            const Text(
              'No positions match your filters',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _Palette.ink),
            ),
            const SizedBox(height: 6),
            const Text(
              'Try adjusting your search or filters',
              style:
                  TextStyle(fontSize: 13, color: _Palette.muted, height: 1.4),
            ),
            const SizedBox(height: 18),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: _Palette.primary,
                side: const BorderSide(color: _Palette.primary),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                _searchController.clear();
                setState(() {
                  _searchQuery = '';
                  _activeFilter = 'All';
                });
              },
              child: const Text('Clear Filters'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 42, color: _Palette.danger),
            const SizedBox(height: 12),
            const Text('Failed to load jobs',
                style:
                    TextStyle(fontWeight: FontWeight.w700, color: _Palette.ink)),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _Palette.primary),
              onPressed: () =>
                  ref.invalidate(careersProvider(widget.collegeId)),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// JOB CARD
// ─────────────────────────────────────────────────────────────
class _JobCard extends ConsumerWidget {
  final JobModel job;
  final String? collegeId;
  const _JobCard({required this.job, this.collegeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isNew = DateTime.now().difference(job.createdAt).inHours < 24;
    final style = _typeStyle(job.type);

    void openDetails() {
      HapticFeedback.selectionClick();
      final cid = collegeId;
      context.push(cid != null && cid.isNotEmpty
          ? '/careers/${job.id}?collegeId=$cid'
          : '/careers/${job.id}');
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: openDetails,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _Palette.border),
              boxShadow: [
                BoxShadow(
                  color: _Palette.primary.withOpacity(0.065),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left tile: type illustration + posted date badge
                Container(
                  width: 88,
                  height: 112,
                  decoration: BoxDecoration(
                    gradient: style.gradient,
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -12,
                        bottom: -10,
                        child: Icon(
                          style.icon,
                          size: 76,
                          color: Colors.white.withOpacity(0.16),
                        ),
                      ),
                      Align(
                        alignment: Alignment.center,
                        child:
                            Icon(style.icon, color: Colors.white, size: 37),
                      ),
                      Positioned(
                        left: 7,
                        top: 7,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Column(
                            children: [
                              Text(
                                DateFormat('MMM')
                                    .format(job.createdAt)
                                    .toUpperCase(),
                                style: const TextStyle(
                                  color: _Palette.primary,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                DateFormat('dd').format(job.createdAt),
                                style: const TextStyle(
                                  color: _Palette.ink,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  height: 1.05,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 13),

                // Right: details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              job.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _Palette.ink,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                                height: 1.2,
                              ),
                            ),
                          ),
                          if (isNew) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: _Palette.success.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'NEW',
                                style: TextStyle(
                                  color: _Palette.success,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Icon(Icons.verified_rounded,
                              size: 12, color: _Palette.accent),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              job.collegeName.isNotEmpty
                                  ? job.collegeName
                                  : 'College',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _Palette.muted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Text(
                        job.salaryRange,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _Palette.primary,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          _tag(job.experience, Icons.timeline_rounded,
                              _Palette.primary),
                          _tag(job.type, Icons.work_outline_rounded,
                              _Palette.success),
                          if (job.urgent)
                            _tag('Urgent', Icons.local_fire_department_rounded,
                                _Palette.danger),
                        ],
                      ),
                      if (job.requirements.isNotEmpty) ...[
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            const Icon(Icons.check_circle,
                                size: 14, color: _Palette.success),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                job.requirements.first,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _Palette.muted,
                                  fontSize: 11.5,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 11),
                      Row(
                        children: [
                          _saveButton(context, ref),
                          const SizedBox(width: 9),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: _Palette.primary,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(13),
                                ),
                              ),
                              onPressed: openDetails,
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('View & Apply',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13)),
                                  SizedBox(width: 6),
                                  Icon(Icons.arrow_forward_rounded, size: 15),
                                ],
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
          ),
        ),
      ),
    );
  }

  Widget _tag(String label, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _saveButton(BuildContext context, WidgetRef ref) {
    final saved = job.isSaved;
    return GestureDetector(
      onTap: () async {
        HapticFeedback.selectionClick();
        try {
          await ref
              .read(careersProvider(collegeId).notifier)
              .toggleSaveJob(job.id);
          ref.invalidate(savedJobsProvider(collegeId));
          if (context.mounted) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                      saved ? 'Removed from saved jobs' : 'Job saved'),
                  duration: const Duration(seconds: 2),
                ),
              );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed: $e'),
                backgroundColor: _Palette.danger,
              ),
            );
          }
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: saved ? _Palette.primary.withOpacity(0.10) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: saved ? _Palette.primary : _Palette.border,
            width: 1.4,
          ),
        ),
        child: Icon(
          saved ? Icons.bookmark : Icons.bookmark_border,
          color: _Palette.primary,
          size: 20,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// SKELETON
// ─────────────────────────────────────────────────────────────
class _JobSkeletonCard extends StatelessWidget {
  const _JobSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _Palette.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _Palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _shimmer(88, 112, radius: 17),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _shimmer(200, 16),
                const SizedBox(height: 8),
                _shimmer(120, 12),
                const SizedBox(height: 12),
                _shimmer(90, 14),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _shimmer(70, 22, radius: 8),
                    const SizedBox(width: 8),
                    _shimmer(70, 22, radius: 8),
                  ],
                ),
                const SizedBox(height: 14),
                _shimmer(double.infinity, 40, radius: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _shimmer(double w, double h, {double radius = 6}) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: _Palette.border.withOpacity(0.5),
          borderRadius: BorderRadius.circular(radius),
        ),
      );
}
