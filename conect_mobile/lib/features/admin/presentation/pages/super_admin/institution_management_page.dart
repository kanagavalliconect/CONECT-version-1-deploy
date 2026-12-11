import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../providers/schools_provider.dart';

class InstitutionManagementPage extends ConsumerStatefulWidget {
  const InstitutionManagementPage({super.key});

  @override
  ConsumerState<InstitutionManagementPage> createState() =>
      _InstitutionManagementPageState();
}

class _InstitutionManagementPageState
    extends ConsumerState<InstitutionManagementPage> {
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  String _typeFilter = 'ALL';

  static const Color _burgundy = SuperAdminTheme.maroonPrimary;
  static const Color _pageBackground = Color(0xFFF8F9FB);
  static const Color _muted = Color(0xFF64748B);
  static const Color _divider = Color(0xFFE8E9ED);
  static const Color _softBurgundy = Color(0xFFEFF2F6);

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final institutionsAsync = ref.watch(schoolsListProvider);

    return Container(
      color: _pageBackground,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPageHeader(),
            const SizedBox(height: 24),
            _buildSearchField(),
            const SizedBox(height: 16),
            _buildTypeFilters(),
            const SizedBox(height: 28),
            institutionsAsync.when(
              loading: () => _buildLoadingState(),
              error: (error, stackTrace) => _buildErrorState(error),
              data: (institutions) {
                final filtered = institutions.where((institution) {
                  final query = _searchQuery.trim().toLowerCase();

                  final name = institution.name.toLowerCase();
                  final code = institution.code.toLowerCase();

                  final matchesSearch = query.isEmpty ||
                      name.contains(query) ||
                      code.contains(query);

                  final type = institution.type.toUpperCase();
                  final isCollege = type.contains('COLLEGE');

                  final matchesType = _typeFilter == 'ALL' ||
                      (_typeFilter == 'COLLEGE' && isCollege) ||
                      (_typeFilter == 'SCHOOL' && !isCollege);

                  return matchesSearch && matchesType;
                }).toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildResultsHeader(filtered.length),
                    const SizedBox(height: 12),
                    if (filtered.isEmpty)
                      _buildEmptyState()
                    else
                      _buildInstitutionList(filtered),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // PAGE HEADER
  // ------------------------------------------------------------

  Widget _buildPageHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Institution Management',
          style: TextStyle(
            fontSize: 25,
            height: 1.2,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: SuperAdminTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Manage registered schools and colleges across CONECT.',
          style: TextStyle(
            fontSize: 13.5,
            height: 1.5,
            color: SuperAdminTheme.textMuted,
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => context.push('/admin/institutions/create'),
            icon: const Icon(Icons.add_rounded, size: 21),
            label: const Text(
              'Add Institution',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: _burgundy,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // SEARCH
  // ------------------------------------------------------------

  Widget _buildSearchField() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _searchQuery.isNotEmpty ? _burgundy : _divider,
          width: _searchQuery.isNotEmpty ? 1.2 : 1,
        ),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() => _searchQuery = value);
        },
        style: const TextStyle(
          fontSize: 14,
          color: SuperAdminTheme.textPrimary,
        ),
        decoration: InputDecoration(
          hintText: 'Search institution name or code',
          hintStyle: TextStyle(
            color: _muted,
            fontSize: 13.5,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: _muted,
            size: 21,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                  icon: Icon(
                    Icons.close_rounded,
                    color: _muted,
                    size: 19,
                  ),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // TYPE FILTERS
  // ------------------------------------------------------------

  Widget _buildTypeFilters() {
    final filters = [
      ('ALL', 'All Institutions'),
      ('SCHOOL', 'Schools'),
      ('COLLEGE', 'Colleges'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((filter) {
          final selected = _typeFilter == filter.$1;

          return Padding(
            padding: const EdgeInsets.only(right: 9),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              child: Material(
                color: selected ? _burgundy : Colors.white,
                borderRadius: BorderRadius.circular(30),
                child: InkWell(
                  borderRadius: BorderRadius.circular(30),
                  onTap: () {
                    setState(() => _typeFilter = filter.$1);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 17,
                      vertical: 10,
                    ),
                    child: Text(
                      filter.$2,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? Colors.white : _muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ------------------------------------------------------------
  // RESULTS HEADER
  // ------------------------------------------------------------

  Widget _buildResultsHeader(int count) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Institutions',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: SuperAdminTheme.textPrimary,
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: _softBurgundy,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '$count ${count == 1 ? 'institution' : 'institutions'}',
            style: const TextStyle(
              color: _burgundy,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // INSTITUTION LIST
  // ------------------------------------------------------------

  Widget _buildInstitutionList(List<dynamic> institutions) {
    return Column(
      children: List.generate(institutions.length, (index) {
        final institution = institutions[index];

        return Column(
          children: [
            _buildInstitutionRow(institution),
            if (index != institutions.length - 1)
              const Divider(
                height: 1,
                thickness: 1,
                color: _divider,
              ),
          ],
        );
      }),
    );
  }

  Widget _buildInstitutionRow(dynamic institution) {
    final name = institution.name as String;
    final code = institution.code as String;
    final type = (institution.type ?? 'SCHOOL').toString();
    final status = institution.status as String?;
    final createdAt = institution.createdAt;

    final initial = name.trim().isNotEmpty
        ? name.trim().substring(0, 1).toUpperCase()
        : 'I';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (type.toUpperCase().contains('COLLEGE')) {
            context.push('/admin/colleges/${institution.id}');
          } else {
            context.push('/admin/institutions/${institution.id}');
          }
        },
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 17),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _softBurgundy,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: _burgundy,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SuperAdminTheme.textPrimary,
                        fontSize: 14,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      code,
                      style: TextStyle(
                        color: _muted,
                        fontSize: 11.5,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 7,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildTypeBadge(type),
                        _buildStatusBadge(status),
                      ],
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Icon(
                          Icons.person_outline_rounded,
                          size: 14,
                          color: _muted,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Manager:',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _muted,
                          ),
                        ),
                        SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Not Assigned',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _muted,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 13,
                          color: _muted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Joined ${DateFormat('MMM d, yyyy').format(createdAt)}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              _buildActionMenu(institution),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // TYPE BADGE
  // ------------------------------------------------------------

  Widget _buildTypeBadge(String type) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        type,
        style: const TextStyle(
          color: Color(0xFF475569),
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // STATUS BADGE
  // ------------------------------------------------------------

  Widget _buildStatusBadge(String? status) {
    final normalized = (status ?? 'PENDING').toUpperCase();
    final isActive = normalized == 'ACTIVE';
    final isDraft = normalized == 'DRAFT';
    final color = isActive
        ? const Color(0xFF16803C)
        : isDraft
            ? const Color(0xFF64748B)
            : const Color(0xFFB7791F);
    final background = isActive
        ? const Color(0xFFEAF7EE)
        : isDraft
            ? const Color(0xFFF1F5F9)
            : const Color(0xFFFFF6E5);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            normalized,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // ACTION MENU
  // ------------------------------------------------------------

  Widget _buildActionMenu(dynamic institution) {
    return PopupMenuButton<String>(
      tooltip: 'Institution actions',
      icon: Icon(
        Icons.more_vert_rounded,
        color: _muted,
        size: 21,
      ),
      padding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      onSelected: (value) {
        if (value == 'details') {
          context.push('/admin/institutions/${institution.id}');
        } else if (value == 'theme') {
          context.push('/admin/institutions/${institution.id}/theme');
        } else if (value == 'modules') {
          context.push('/admin/institutions/${institution.id}/modules');
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'details',
          child: _MenuItem(
            icon: Icons.info_outline_rounded,
            label: 'View Details',
          ),
        ),
        const PopupMenuItem(
          value: 'theme',
          child: _MenuItem(
            icon: Icons.palette_outlined,
            label: 'Manage Theme',
          ),
        ),
        const PopupMenuItem(
          value: 'modules',
          child: _MenuItem(
            icon: Icons.extension_outlined,
            label: 'Manage Modules',
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // LOADING / EMPTY / ERROR
  // ------------------------------------------------------------

  Widget _buildLoadingState() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 45),
      child: Center(
        child: CircularProgressIndicator(
          color: _burgundy,
          strokeWidth: 2.5,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Center(
        child: Column(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: const BoxDecoration(
                color: _softBurgundy,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.apartment_rounded,
                color: _burgundy,
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'No institutions found',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: SuperAdminTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Try changing your search or filter.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: _muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(Object error) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child: Column(
        children: [
          Icon(
            Icons.cloud_off_outlined,
            color: _muted,
            size: 35,
          ),
          const SizedBox(height: 12),
          const Text(
            'Unable to load institutions',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: SuperAdminTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            error.toString(),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _muted,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          TextButton.icon(
            onPressed: () => ref.invalidate(schoolsListProvider),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try Again'),
            style: TextButton.styleFrom(
              foregroundColor: _burgundy,
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MenuItem({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 19,
          color: const Color(0xFF64748B),
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
