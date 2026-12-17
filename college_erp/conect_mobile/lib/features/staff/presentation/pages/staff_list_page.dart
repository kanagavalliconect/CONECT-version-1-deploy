import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../data/models/staff_model.dart';
import '../providers/staff_provider.dart';
import 'bulk_import_staff_page.dart';

class StaffListPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const StaffListPage({super.key, this.collegeId});

  @override
  ConsumerState<StaffListPage> createState() => _StaffListPageState();
}

class _StaffListPageState extends ConsumerState<StaffListPage> {
  String _filter = 'all';
  String _search = '';
  // ── Premium UI tokens (UI only) ──────────────────────────
  static const Color _bg = AppColors.surfaceAlt;
  static const Color _ink = Color(0xFF24151B);
  static const Color _muted = Color(0xFF8C8589);
  static const Color _line = Color(0xFFEFE9EB);

  @override
  Widget build(BuildContext context) {
    final staffAsync = ref.watch(staffListProvider);
    final statsAsync = ref.watch(staffStatsProvider);

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.surfaceAlt, Color(0xFFF0E9EC), AppColors.border],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              PreferredSize(
                preferredSize: const Size.fromHeight(kToolbarHeight),
                child: AppBar(
                  title: const Text(
                    'Staff Management',
                    style: TextStyle(
                      color: AppColors.textWhite,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      letterSpacing: -0.3,
                    ),
                  ),
                  centerTitle: false,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textOnPrimary,
                  iconTheme: const IconThemeData(color: AppColors.textWhite),
                  flexibleSpace: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primary,
                          Color.lerp(AppColors.primary, Colors.black, 0.3)!,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                  ),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_rounded,
                          color: AppColors.textWhite, size: 19),
                      onPressed: () => context.push('/college/dashboard'),
                      tooltip: 'Back to College Dashboard',
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh_rounded,
                          color: AppColors.textWhite),
                      onPressed: () {
                        ref.invalidate(staffListProvider);
                        ref.invalidate(staffStatsProvider);
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.upload_file_rounded,
                          color: AppColors.textWhite),
                      tooltip: 'Bulk upload staff',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                BulkImportStaffPage(collegeId: widget.collegeId)),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
              // ─── STATS HERO ───
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: statsAsync.when(
                  loading: () => Container(
                    height: 110,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _line),
                    ),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                        strokeWidth: 3,
                      ),
                    ),
                  ),
                  error: (_, __) => const SizedBox(height: 90),
                  data: (stats) => _heroHeader(
                    total: '${stats.total}',
                    active: '${stats.active}',
                    onLeave: '${stats.onLeave}',
                    pending: '${stats.pendingLeaves}',
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // ─── SEARCH BAR ───
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _line, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withOpacity(0.06),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: TextField(
                    cursorColor: AppColors.primary,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _ink,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search by name, employee ID, email...',
                      hintStyle: const TextStyle(
                        color: Color(0xFFB0A9AD),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      prefixIcon: Icon(Icons.search_rounded, color: AppColors.primary, size: 22),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    ),
                    onChanged: (val) => setState(() => _search = val),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // ─── FILTER CHIPS ───
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    _filterChip('All', _filter == 'all', () => setState(() => _filter = 'all')),
                    _filterChip('Active', _filter == 'active', () => setState(() => _filter = 'active')),
                    _filterChip('On Leave', _filter == 'onleave', () => setState(() => _filter = 'onleave')),
                    _filterChip('Suspended', _filter == 'suspended', () => setState(() => _filter = 'suspended')),
                    _filterChip('Resigned', _filter == 'resigned', () => setState(() => _filter = 'resigned')),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ─── STAFF LIST ───
              Expanded(
                child: staffAsync.when(
                  loading: () => Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primary,
                      strokeWidth: 3,
                    ),
                  ),
                  error: (err, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              color: AppColors.danger.withOpacity(0.10),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.error_outline_rounded,
                                color: AppColors.danger, size: 40),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Failed to load staff',
                            style: TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '$err',
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _muted,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 18),
                          ElevatedButton.icon(
                            onPressed: () => ref.invalidate(staffListProvider),
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Retry',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.textWhite,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  data: (result) {
                    final staff = result.staff;
                    final filtered = staff.where((s) {
                      final matchesFilter = _filter == 'all' || s.status.toLowerCase() == _filter;
                      final matchesSearch = _search.isEmpty ||
                          s.name.toLowerCase().contains(_search.toLowerCase()) ||
                          s.employeeId.toLowerCase().contains(_search.toLowerCase()) ||
                          s.email?.toLowerCase().contains(_search.toLowerCase()) == true;
                      return matchesFilter && matchesSearch;
                    }).toList();

                    if (filtered.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 110,
                                height: 110,
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withOpacity(0.08),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.person_off_rounded,
                                  size: 46,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(height: 18),
                              const Text(
                                'No staff found',
                                style: TextStyle(
                                  color: _ink,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Add your first staff member to get started',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: _muted,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 22),
                              ElevatedButton.icon(
                                onPressed: () => context.push('/staff/add'),
                                icon: const Icon(Icons.person_add_rounded, size: 18),
                                label: const Text('Add Staff',
                                    style: TextStyle(fontWeight: FontWeight.w800)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: AppColors.textWhite,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: [
                        Expanded(
                          child: ListView.builder(
                            padding: EdgeInsets.fromLTRB(
                              20, 0, 20, 16 + MediaQuery.of(context).padding.bottom,
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (_, i) => _staffCard(filtered[i]),
                          ),
                        ),
                        // ─── PAGINATION CONTROLS ───
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border(top: BorderSide(color: _line)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.chevron_left_rounded),
                                onPressed: result.hasPrev
                                    ? () => ref.read(staffPageProvider.notifier).state--
                                    : null,
                                color: result.hasPrev ? AppColors.primary : AppColors.textMuted,
                                style: IconButton.styleFrom(
                                  backgroundColor: result.hasPrev
                                      ? AppColors.primary.withOpacity(0.08)
                                      : _bg,
                                ),
                              ),
                              Container(
                                margin: const EdgeInsets.symmetric(horizontal: 14),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: _bg,
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: Text(
                                  'Page ${result.page} of ${result.totalPages}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: _ink,
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.chevron_right_rounded),
                                onPressed: result.hasNext
                                    ? () => ref.read(staffPageProvider.notifier).state++
                                    : null,
                                color: result.hasNext ? AppColors.primary : AppColors.textMuted,
                                style: IconButton.styleFrom(
                                  backgroundColor: result.hasNext
                                      ? AppColors.primary.withOpacity(0.08)
                                      : _bg,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      drawer: const AppDrawer(),
      floatingActionButton: SafeArea(
        top: false,
        bottom: true,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withOpacity(0.38),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: FloatingActionButton.extended(
          onPressed: () => context.push('/staff/add'),
          icon: const Icon(Icons.person_add_rounded, size: 20, color: AppColors.textWhite),
          label: const Text('Add Staff',
              style: TextStyle(
                color: AppColors.textWhite,
                fontWeight: FontWeight.w800,
                fontSize: 13,
                letterSpacing: 0.2,
              )),
          backgroundColor: AppColors.primary,
          elevation: 0,
          highlightElevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
      ),
    );
  }

  // ── HERO HEADER ──────────────────────────────────────────
  Widget _heroHeader({
    required String total,
    required String active,
    required String onLeave,
    required String pending,
  }) {
    final dark = Color.lerp(AppColors.primary, Colors.black, 0.38)!;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [AppColors.primary, dark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.30),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned(
              right: -36,
              top: -44,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.07),
                ),
              ),
            ),
            Positioned(
              left: 40,
              bottom: -60,
              child: Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.05),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 12),
                    child: Row(
                      children: [
                        const Icon(Icons.groups_rounded,
                            color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        const Text(
                          'Staff Overview',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white.withOpacity(0.14)),
                    ),
                    child: Row(
                      children: [
                        _statCard('Total', total, Icons.people_rounded),
                        _heroDivider(),
                        _statCard('Active', active, Icons.check_circle_rounded),
                        _heroDivider(),
                        _statCard('On Leave', onLeave, Icons.person_off_rounded),
                        _heroDivider(),
                        _statCard('Pending Leave', pending, Icons.pending_actions_rounded),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroDivider() {
    return Container(
      width: 1,
      height: 40,
      color: Colors.white.withOpacity(0.18),
    );
  }

  Widget _statCard(String label, String value, IconData icon) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 15, color: const Color(0xCCFFFFFF)),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xCCFFFFFF),
              fontSize: 9.5,
              height: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // ── FILTER CHIP ──────────────────────────────────────────
  Widget _filterChip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: selected ? AppColors.primary : _line,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.primary.withOpacity(0.28),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : [],
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF5E565B),
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  // ── STAFF CARD ───────────────────────────────────────────
  Widget _staffCard(StaffModel s) {
    Color statusColor;
    IconData statusIcon;
    switch (s.status.toUpperCase()) {
      case 'ACTIVE':
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        break;
      case 'ON_LEAVE':
        statusColor = Colors.orange;
        statusIcon = Icons.person_off;
        break;
      case 'SUSPENDED':
        statusColor = Colors.red;
        statusIcon = Icons.block;
        break;
      case 'RESIGNED':
        statusColor = Colors.grey;
        statusIcon = Icons.exit_to_app;
        break;
      case 'TERMINATED':
        statusColor = Colors.redAccent;
        statusIcon = Icons.cancel;
        break;
      default:
        statusColor = AppColors.textMuted;
        statusIcon = Icons.help;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _line, width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2B1A20).withOpacity(0.05),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => context.push('/staff/detail/${s.id}'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // AVATAR WITH STATUS RING
                Stack(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            statusColor,
                            statusColor.withOpacity(0.35),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: CircleAvatar(
                          radius: 27,
                          backgroundColor: AppColors.primary.withOpacity(0.1),
                          backgroundImage:
                              s.profileUrl != null ? NetworkImage(s.profileUrl!) : null,
                          child: s.profileUrl == null
                              ? Icon(Icons.person_rounded,
                                  color: AppColors.primary, size: 28)
                              : null,
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: _line, width: 1.5),
                        ),
                        child: Icon(statusIcon, color: statusColor, size: 13),
                      ),
                    ),
                  ],
                ),

                const SizedBox(width: 14),

                // DETAILS
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          letterSpacing: -0.2,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              s.role,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.primary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (s.department != null) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                '· ${s.department}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: _muted,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: statusColor,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  s.status.replaceAll('_', ' '),
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.07),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.badge_outlined,
                                    size: 11, color: AppColors.primary),
                                const SizedBox(width: 4),
                                Text(
                                  s.employeeId,
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                // CHEVRON
                Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: _bg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 12,
                    color: _muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}