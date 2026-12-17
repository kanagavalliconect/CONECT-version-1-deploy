import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../data/models/student_model.dart';
import '../providers/student_provider.dart';
import 'bulk_import_students_page.dart';
import 'class_wise_students_page.dart';

class StudentListPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const StudentListPage({super.key, this.collegeId});

  @override
  ConsumerState<StudentListPage> createState() => _StudentListPageState();
}

class _StudentListPageState extends ConsumerState<StudentListPage> {
  String _filter = 'all';
  String _search = '';
  final _scrollController = ScrollController();

  // ── Premium UI tokens (UI only) ──────────────────────────
  static const Color _bg = Color(0xFFF7F4F5);
  static const Color _ink = Color(0xFF1F1A1D);
  static const Color _muted = Color(0xFF8C8589);
  static const Color _line = Color(0xFFEFE9EB);

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          title: const Text(
            'Student Management',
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
          bottom: const TabBar(
            labelColor: AppColors.textWhite,
            unselectedLabelColor: Color(0xCCFFFFFF),
            indicatorColor: AppColors.textWhite,
            indicatorWeight: 3,
            labelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            unselectedLabelStyle:
                TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            tabs: [
              Tab(text: 'All Students'),
              Tab(text: 'Class-wise'),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.arrow_back_ios_rounded,
                  color: AppColors.textWhite, size: 19),
              onPressed: () => context.push('/college/dashboard'),
              tooltip: 'Back to College Dashboard',
            ),
            IconButton(
              icon:
                  const Icon(Icons.refresh_rounded, color: AppColors.textWhite),
              onPressed: () {
                ref.invalidate(studentListProvider);
                ref.invalidate(studentStatsProvider);
              },
            ),
            IconButton(
              icon: const Icon(Icons.upload_file_rounded,
                  color: AppColors.textWhite),
              tooltip: 'Bulk upload students',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        BulkImportStudentsPage(collegeId: widget.collegeId)),
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        drawer: const AppDrawer(),
        body: TabBarView(
          children: [
            _allStudentsTab(),
            ClassWiseStudentsBody(collegeId: widget.collegeId),
          ],
        ),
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
            onPressed: () => context.push('/students/add'),
            icon: const Icon(Icons.person_add_rounded,
                size: 20, color: AppColors.textWhite),
            label: const Text('Add Student',
                style: TextStyle(
                  color: AppColors.textWhite,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  letterSpacing: 0.2,
                )),
            backgroundColor: AppColors.primary,
            elevation: 0,
            highlightElevation: 0,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
        ),
        ),
      ),
    );
  }

  // ── TAB 1: ALL STUDENTS (list) ───────────────────────────────
  Widget _allStudentsTab() {
    final paginatedAsync = ref.watch(studentListProvider);
    final statsAsync = ref.watch(studentStatsProvider);

    return SafeArea(
      child: Column(
        children: [
          // ─── STATS HERO ───
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: statsAsync.when(
              loading: () => Container(
                height: 88,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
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
                suspended: '${stats.suspended}',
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
                  hintText: 'Search by name, admission no, roll number...',
                  hintStyle: const TextStyle(
                    color: Color(0xFFB0A9AD),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  prefixIcon: Icon(Icons.search_rounded,
                      color: AppColors.primary, size: 22),
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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
                _filterChip(
                    'All', _filter == 'all', () => setState(() => _filter = 'all')),
                _filterChip('Active', _filter == 'active',
                    () => setState(() => _filter = 'active')),
                _filterChip('On Leave', _filter == 'onleave',
                    () => setState(() => _filter = 'onleave')),
                _filterChip('Suspended', _filter == 'suspended',
                    () => setState(() => _filter = 'suspended')),
                _filterChip('Graduated', _filter == 'graduated',
                    () => setState(() => _filter = 'graduated')),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ─── STUDENT LIST ───
          Expanded(
            child: paginatedAsync.when(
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
                        'Failed to load students',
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
                        onPressed: () => ref.invalidate(studentListProvider),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Retry',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textWhite,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              data: (result) {
                final students = result.students;
                final filtered = students.where((s) {
                  final matchesFilter =
                      _filter == 'all' || s.status.toLowerCase() == _filter;
                  final matchesSearch = _search.isEmpty ||
                      s.name.toLowerCase().contains(_search.toLowerCase()) ||
                      s.studentId
                          .toLowerCase()
                          .contains(_search.toLowerCase()) ||
                      s.admissionNo
                          .toLowerCase()
                          .contains(_search.toLowerCase()) ||
                      s.rollNumber?.toLowerCase().contains(_search.toLowerCase()) ==
                          true;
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
                            'No students found',
                            style: TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Add your first student to get started',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _muted,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 22),
                          ElevatedButton.icon(
                            onPressed: () => context.push('/students/add'),
                            icon: const Icon(Icons.person_add_rounded, size: 18),
                            label: const Text('Add Student',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.textWhite,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 26, vertical: 14),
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
                        controller: _scrollController,
                        padding: EdgeInsets.fromLTRB(
                          20, 0, 20, 16 + MediaQuery.of(context).padding.bottom,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) => _studentCard(filtered[i]),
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
                                ? () {
                                    ref.read(studentPageProvider.notifier).state--;
                                  }
                                : null,
                            color: result.hasPrev
                                ? AppColors.primary
                                : AppColors.textMuted,
                            style: IconButton.styleFrom(
                              backgroundColor: result.hasPrev
                                  ? AppColors.primary.withOpacity(0.08)
                                  : _bg,
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 14),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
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
                                ? () {
                                    ref.read(studentPageProvider.notifier).state++;
                                  }
                                : null,
                            color: result.hasNext
                                ? AppColors.primary
                                : AppColors.textMuted,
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
    );
  }

  // ── HERO HEADER ──────────────────────────────────────────
  Widget _heroHeader({
    required String total,
    required String active,
    required String onLeave,
    required String suspended,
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
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 8),
                    child: Row(
                      children: [
                        Icon(Icons.school_rounded,
                            color: Colors.white, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'Student Overview',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: 8, horizontal: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                      border:
                          Border.all(color: Colors.white.withOpacity(0.14)),
                    ),
                    child: Row(
                      children: [
                        _statCard('Total', total, Icons.people_rounded),
                        _heroDivider(),
                        _statCard('Active', active, Icons.check_circle_rounded),
                        _heroDivider(),
                        _statCard(
                            'On Leave', onLeave, Icons.person_off_rounded),
                        _heroDivider(),
                        _statCard('Suspended', suspended, Icons.block_rounded),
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
      height: 30,
      color: Colors.white.withOpacity(0.18),
    );
  }

  Widget _statCard(String label, String value, IconData icon) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 13, color: const Color(0xCCFFFFFF)),
          const SizedBox(height: 3),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xCCFFFFFF),
              fontSize: 8.5,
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

  // ── STUDENT CARD ─────────────────────────────────────────
  Widget _studentCard(StudentModel s) {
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
      case 'GRADUATED':
        statusColor = Colors.purple;
        statusIcon = Icons.school;
        break;
      case 'DROPPED_OUT':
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
          onTap: () => context.push('/students/detail/${s.id}'),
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
                          backgroundImage: s.photoUrl != null
                              ? NetworkImage(s.photoUrl!)
                              : null,
                          child: s.photoUrl == null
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
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            s.department ?? 'Department',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (s.course != null)
                            Text(
                              '· ${s.course}',
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          if (s.semester != null)
                            Text(
                              '· Sem ${s.semester}',
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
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
                                  s.studentId,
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