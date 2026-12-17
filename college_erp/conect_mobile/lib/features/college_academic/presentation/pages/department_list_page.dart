import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';
import 'bulk_import_academic_page.dart';

class DepartmentListPage extends ConsumerStatefulWidget {
  final String collegeId;

  const DepartmentListPage({
    super.key,
    required this.collegeId,
  });

  @override
  ConsumerState<DepartmentListPage> createState() =>
      _DepartmentListPageState();
}

class _DepartmentListPageState
    extends ConsumerState<DepartmentListPage> {
  bool _isLoading = true;
  String _error = '';

  final TextEditingController _searchController =
      TextEditingController();

  String _selectedFilter = 'All';

  // ── Premium UI tokens (UI only) ──────────────────────────
  static const Color _bg = Color(0xFFF7F4F5);
  static const Color _ink = Color(0xFF1F1A1D);
  static const Color _muted = Color(0xFF8C8589);
  static const Color _line = Color(0xFFEFE9EB);
  static const Color _green = Color(0xFF0E9F6E);
  static const Color _amber = Color(0xFFE08A2E);
  static const Color _red = Color(0xFFD64545);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await ref
          .read(collegeAcademicProvider.notifier)
          .loadDepartments(widget.collegeId);

      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = '';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = e.toString();
        });
      }
    }
  }

  void _addDepartment() {
    context.push(
      '/college/${widget.collegeId}/academic/departments/add',
    );
  }

  List<dynamic> _filteredDepartments(List<dynamic> departments) {
    final query = _searchController.text.toLowerCase().trim();

    return departments.where((d) {
      final matchesSearch =
          d.name.toLowerCase().contains(query) ||
          d.code.toLowerCase().contains(query);

      final matchesFilter = _selectedFilter == 'All' ||
          (_selectedFilter == 'Active' && d.isActive) ||
          (_selectedFilter == 'Inactive' && !d.isActive);

      return matchesSearch && matchesFilter;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(collegeAcademicProvider.notifier);
    final depts = notifier.departments;

    final activeCount =
        depts.where((d) => d.isActive).length;
    final inactiveCount = depts.length - activeCount;

    final filtered = _filteredDepartments(depts);

    return Scaffold(
      backgroundColor: _bg,

      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        title: const Text(
          'Departments',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Bulk upload',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => BulkImportAcademicPage(
                  collegeId: widget.collegeId,
                  entity: BulkEntity.departments,
                ),
              ),
            ),
            icon: const Icon(Icons.upload_file_rounded),
          ),
        ],
      ),

      body: SafeArea(
        child: _isLoading
          ? const AcademicLoadingState(
              message: 'Loading departments…',
            )
          : _error.isNotEmpty
              ? AcademicErrorState(
                  message: _error,
                  onRetry: _load,
                )
              : RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: _load,
                  child: depts.isEmpty
                      ? ListView(
                          physics:
                              const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 100),
                            AcademicEmptyState(
                              icon: Icons.account_tree_rounded,
                              title: 'No departments yet',
                              subtitle:
                                  'Create your first department to organize courses and academic programs.',
                              onAction: _addDepartment,
                              actionLabel: 'Add Department',
                            ),
                          ],
                        )
                      : ListView(
                          physics:
                              const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                              20, 8, 20, 16 + MediaQuery.of(context).padding.bottom),
                          children: [
                            // HERO HEADER
                            _heroHeader(
                              total: depts.length,
                              active: activeCount,
                              inactive: inactiveCount,
                            ),

                            const SizedBox(height: 24),

                            // SEARCH
                            Container(
                              height: 54,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius:
                                    BorderRadius.circular(18),
                                border: Border.all(color: _line),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary
                                        .withOpacity(0.06),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: TextField(
                                controller: _searchController,
                                onChanged: (_) => setState(() {}),
                                cursorColor: AppColors.primary,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: _ink,
                                ),
                                decoration: InputDecoration(
                                  hintText:
                                      'Search department or code...',
                                  hintStyle: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: Color(0xFFB0A9AD),
                                  ),
                                  prefixIcon: Icon(
                                    Icons.search_rounded,
                                    color: AppColors.primary,
                                    size: 22,
                                  ),
                                  suffixIcon:
                                      _searchController.text.isNotEmpty
                                          ? IconButton(
                                              onPressed: () {
                                                _searchController.clear();
                                                setState(() {});
                                              },
                                              icon: const Icon(
                                                Icons.close_rounded,
                                                size: 18,
                                                color: _muted,
                                              ),
                                            )
                                          : null,
                                  border: InputBorder.none,
                                  contentPadding:
                                      const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 16),

                            // FILTERS
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: ['All', 'Active', 'Inactive']
                                    .map((filter) {
                                  final selected =
                                      _selectedFilter == filter;
                                  final count = filter == 'All'
                                      ? depts.length
                                      : filter == 'Active'
                                          ? activeCount
                                          : inactiveCount;

                                  return Padding(
                                    padding:
                                        const EdgeInsets.only(right: 10),
                                    child: GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          _selectedFilter = filter;
                                        });
                                      },
                                      child: AnimatedContainer(
                                        duration: const Duration(
                                            milliseconds: 220),
                                        curve: Curves.easeOut,
                                        padding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? AppColors.primary
                                              : Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(30),
                                          border: Border.all(
                                            color: selected
                                                ? AppColors.primary
                                                : _line,
                                          ),
                                          boxShadow: selected
                                              ? [
                                                  BoxShadow(
                                                    color: AppColors
                                                        .primary
                                                        .withOpacity(0.28),
                                                    blurRadius: 14,
                                                    offset: const Offset(
                                                        0, 6),
                                                  ),
                                                ]
                                              : [],
                                        ),
                                        child: Row(
                                          mainAxisSize:
                                              MainAxisSize.min,
                                          children: [
                                            Text(
                                              filter,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight:
                                                    FontWeight.w800,
                                                color: selected
                                                    ? Colors.white
                                                    : const Color(
                                                        0xFF5E565B),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding: const EdgeInsets
                                                  .symmetric(
                                                horizontal: 7,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: selected
                                                    ? Colors.white
                                                        .withOpacity(0.22)
                                                    : AppColors.primary
                                                        .withOpacity(0.08),
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        20),
                                              ),
                                              child: Text(
                                                '$count',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight:
                                                      FontWeight.w800,
                                                  color: selected
                                                      ? Colors.white
                                                      : AppColors.primary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),

                            const SizedBox(height: 26),

                            // SECTION TITLE
                            Row(
                              children: [
                                Container(
                                  width: 4,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius:
                                        BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'All Departments',
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                      color: _ink,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius:
                                        BorderRadius.circular(20),
                                    border: Border.all(color: _line),
                                  ),
                                  child: Text(
                                    '${filtered.length} Results',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: _muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 16),

                            // DEPARTMENT LIST
                            if (filtered.isEmpty)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 38,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius:
                                      BorderRadius.circular(22),
                                  border: Border.all(color: _line),
                                ),
                                child: Column(
                                  children: [
                                    Container(
                                      width: 66,
                                      height: 66,
                                      decoration: BoxDecoration(
                                        color: AppColors.primary
                                            .withOpacity(0.08),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.search_off_rounded,
                                        size: 30,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    const Text(
                                      'No departments found',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        color: _ink,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Try another search or filter.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: _muted,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              ...filtered.map((d) {
                                return _departmentCard(
                                  department: d,
                                  onEdit: () {
                                    context.push(
                                      '/college/${widget.collegeId}/academic/departments/${d.id}/edit',
                                    );
                                  },
                                  onDelete: () async {
                                    final confirmed =
                                        await showAcademicConfirmDialog(
                                      context,
                                      title: 'Delete Department',
                                      subtitle:
                                          'This will remove "${d.name}" and all its courses.',
                                    );

                                    if (confirmed == true && mounted) {
                                      final ok = await notifier
                                          .deleteDepartment(
                                        widget.collegeId,
                                        d.id,
                                      );

                                      if (!mounted) return;

                                      showAcademicSnackBar(
                                        context,
                                        message: ok
                                            ? 'Department deleted'
                                            : 'Failed to delete',
                                        isError: !ok,
                                      );

                                      if (ok) {
                                        _load();
                                      }
                                    }
                                  },
                                  onTap: () {
                                    context.push(
                                      '/college/${widget.collegeId}/academic/departments/${d.id}/edit',
                                    );
                                  },
                                );
                              }),
                          ],
                        ),
                ),
      ),

      floatingActionButton: Container(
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
          onPressed: _addDepartment,
          backgroundColor: AppColors.primary,
          elevation: 0,
          highlightElevation: 0,
          icon: const Icon(
            Icons.add_rounded,
            color: Colors.white,
          ),
          label: const Text(
            'Add Department',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              letterSpacing: 0.2,
              color: Colors.white,
            ),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }

  // ── HERO HEADER ──────────────────────────────────────────
  Widget _heroHeader({
    required int total,
    required int active,
    required int inactive,
  }) {
    final dark = Color.lerp(AppColors.primary, Colors.black, 0.38)!;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          colors: [AppColors.primary, dark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.32),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -40,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.07),
                ),
              ),
            ),
            Positioned(
              right: 30,
              bottom: -55,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.05),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.account_tree_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Academic Departments',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Manage departments and their status',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: Color(0xCCFFFFFF),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.14),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _heroStat(
                            'Total',
                            total.toString(),
                            Icons.layers_rounded,
                          ),
                        ),
                        _heroDivider(),
                        Expanded(
                          child: _heroStat(
                            'Active',
                            active.toString(),
                            Icons.check_circle_rounded,
                          ),
                        ),
                        _heroDivider(),
                        Expanded(
                          child: _heroStat(
                            'Inactive',
                            inactive.toString(),
                            Icons.pause_circle_rounded,
                          ),
                        ),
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
      height: 38,
      color: Colors.white.withOpacity(0.18),
    );
  }

  Widget _heroStat(String title, String value, IconData icon) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.5,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 12, color: const Color(0xCCFFFFFF)),
            const SizedBox(width: 4),
            Text(
              title,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
                color: Color(0xCCFFFFFF),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── DEPARTMENT CARD ──────────────────────────────────────
  Widget _departmentCard({
    required dynamic department,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
    required VoidCallback onTap,
  }) {
    final active = department.isActive;
    final statusColor = active ? _green : _amber;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _line),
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
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    // DEPARTMENT BADGE
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppColors.primary,
                            Color.lerp(
                                AppColors.primary, Colors.black, 0.3)!,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withOpacity(0.28),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        department.code.isNotEmpty
                            ? department.code[0].toUpperCase()
                            : 'D',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),

                    const SizedBox(width: 14),

                    // DEPARTMENT DETAILS
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            department.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                              color: _ink,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary
                                  .withOpacity(0.07),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              'CODE  •  ${department.code}',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 8),

                    // STATUS
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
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
                            active ? 'Active' : 'Inactive',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                Container(height: 1, color: _line),

                const SizedBox(height: 12),

                Row(
                  children: [
                    _actionButton(
                      icon: Icons.edit_rounded,
                      label: 'Edit',
                      color: AppColors.primary,
                      onTap: onEdit,
                    ),
                    const SizedBox(width: 10),
                    _actionButton(
                      icon: Icons.delete_rounded,
                      label: 'Delete',
                      color: _red,
                      onTap: onDelete,
                    ),
                    const Spacer(),
                    const Text(
                      'View details',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _muted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: _bg,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 11,
                        color: _muted,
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

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: color.withOpacity(0.09),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}