import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:conect_college_erp/features/colleges/data/college_api.dart';
import 'package:conect_college_erp/shared/widgets/cached_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/parent_repository.dart';

/// Dedicated Parent profile — separate from the feed profile.
/// Shows the parent account identity and all linked children (son / daughter).
class ParentProfilePage extends ConsumerStatefulWidget {
  const ParentProfilePage({super.key});

  @override
  ConsumerState<ParentProfilePage> createState() => _ParentProfilePageState();
}

class _ParentProfilePageState extends ConsumerState<ParentProfilePage> {
  late Future<Map<String, dynamic>> _future;
  late Future<Map<String, dynamic>> _collegeFuture;

  @override
  void initState() {
    super.initState();
    _future = parentRepositoryProvider.dashboard();
    _collegeFuture = _loadCollege();
  }

  Future<void> _refresh() async {
    setState(() => _future = parentRepositoryProvider.dashboard());
    await _future;
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  Future<Map<String, dynamic>> _loadCollege() async {
    final user = ref.read(authProvider).user;
    final collegeId = user?.collegeId?.toString() ?? '';
    if (collegeId.isEmpty) return <String, dynamic>{};
    return CollegeApi.instance.detail(collegeId);
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).take(2).toList();
    final s = parts.map((w) => w.isEmpty ? '' : w[0].toUpperCase()).join();
    return s.isEmpty ? 'P' : s;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final name = user?.name ?? 'Parent';
    final email = user?.email ?? '';
    final avatarUrl = user?.avatarUrl;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.surfaceAlt,
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
          title: const Text('My Profile',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh',
              onPressed: _refresh,
            ),
            IconButton(
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Logout',
              onPressed: _logout,
            ),
            const SizedBox(width: 4),
          ],
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [
              Tab(text: 'Profile'),
              Tab(text: 'About College'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _profileTab(user, name, email, avatarUrl),
            _aboutCollegeTab(user),
          ],
        ),
      ),
    );
  }

  Widget _profileTab(dynamic user, String name, String email, String? avatarUrl) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _headerCard(name, email, avatarUrl),
          const SizedBox(height: 20),
          const Text('Your Children',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 12),
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                      child: CircularProgressIndicator(color: AppColors.primary)),
                );
              }
              final children = (snapshot.data?['children'] as List?) ?? const [];
              if (children.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Text(
                    'No children linked yet. Please contact the college office.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                );
              }
              return Column(
                children: [
                  for (final c in children)
                    _childRow((c as Map).cast<String, dynamic>()),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: ListTile(
              leading: const Icon(Icons.lock_outline_rounded,
                  color: AppColors.primary),
              title: const Text('Change Password',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () => context.push('/parent/change-password'),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Logout'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _aboutCollegeTab(dynamic user) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _collegeFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: AppColors.primary));
        }
        final c = snapshot.data ?? <String, dynamic>{};
        if (c.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.school_outlined,
                    size: 48, color: AppColors.textMuted),
                const SizedBox(height: 12),
                const Text('College details not available',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 6),
                const Text('Please contact the college office.',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
              ],
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            _aboutCollegeHeader(c),
            const SizedBox(height: 20),
            const Text('College Details',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 10),
            _aboutCollegeDetails(c),
            const SizedBox(height: 20),
            const Text('Leadership',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 10),
            _aboutCollegeLeadership(c),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }

  Widget _aboutCollegeHeader(Map<String, dynamic> c) {
    final name = c['name']?.toString() ?? 'College';
    final code = c['code']?.toString() ?? '';
    final logoUrl = c['logoUrl']?.toString() ?? '';
    final bannerUrl = c['bannerUrl']?.toString() ?? '';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.30),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (bannerUrl.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedImage(bannerUrl,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: 120,
                  errorBuilder: (_, __, ___) => Container(
                    height: 120,
                    color: AppColors.primary.withOpacity(0.2),
                    child: const Icon(Icons.school_rounded,
                        color: Colors.white, size: 34),
                  )),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Container(
                height: 64,
                width: 64,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.18),
                        blurRadius: 10,
                        offset: const Offset(0, 4))
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: CachedImage(
                    logoUrl.isNotEmpty ? logoUrl : '',
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    errorBuilder: (_, __, ___) => Container(
                      color: AppColors.primary.withOpacity(0.2),
                      child: const Icon(Icons.school_rounded,
                          color: Colors.white, size: 30),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            height: 1.2)),
                    if (code.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text('Code · $code',
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.80),
                              fontWeight: FontWeight.w600)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _aboutCollegeDetails(Map<String, dynamic> c) {
    final rows = <_DetailRow>[
      _DetailRow('College Code', c['code']?.toString() ?? '', Icons.badge_rounded),
      _DetailRow('Type', c['type']?.toString() ?? '', Icons.category_rounded),
      _DetailRow('Category', c['category']?.toString() ?? '', Icons.label_rounded),
      _DetailRow('Affiliated University',
          c['affiliatedUniversity']?.toString() ?? '', Icons.school_rounded),
      _DetailRow('Established Year',
          c['establishedYear']?.toString() ?? '', Icons.calendar_today_outlined),
      _DetailRow('Academic Year', c['academicYear']?.toString() ?? '',
          Icons.event_available_outlined),
      _DetailRow('Status', c['status']?.toString() ?? '', Icons.info_outlined),
      _DetailRow('Website', c['website']?.toString() ?? '', Icons.language),
      _DetailRow('Email', c['email']?.toString() ?? '', Icons.email_outlined),
      _DetailRow('Phone', c['phone']?.toString() ?? '', Icons.phone_outlined),
      _DetailRow('Address',
          '${c['addressLine1']?.toString() ?? ''}, ${c['city']?.toString() ?? ''}, ${c['state']?.toString() ?? ''} - ${c['pincode']?.toString() ?? ''}',
          Icons.location_on_outlined),
    ]..removeWhere((r) => r.value.isEmpty);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            _detailTile(rows[i]),
            if (i != rows.length - 1)
              const Divider(height: 1, color: AppColors.border),
          ],
        ],
      ),
    );
  }

  Widget _aboutCollegeLeadership(Map<String, dynamic> c) {
    final chairmanName = c['chairmanName']?.toString() ?? '';
    final chairmanPhoto = c['chairmanPhotoUrl']?.toString() ?? '';
    final principalName = c['principalName']?.toString() ?? '';
    final principalPhoto = c['principalPhotoUrl']?.toString() ?? '';
    final boardMembers = (c['boardMembers'] as List?) ?? [];
    final hods = (c['hods'] as List?) ?? [];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (chairmanName.isNotEmpty) ...[
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundImage:
                      chairmanPhoto.isNotEmpty
                          ? NetworkImage(chairmanPhoto)
                          : null,
                  child: chairmanPhoto.isEmpty
                      ? Text(_initials(chairmanName),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900))
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Chairman',
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted)),
                      const SizedBox(height: 2),
                      Text(chairmanName,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          if (principalName.isNotEmpty) ...[
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundImage:
                      principalPhoto.isNotEmpty
                          ? NetworkImage(principalPhoto)
                          : null,
                  child: principalPhoto.isEmpty
                      ? Text(_initials(principalName),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900))
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Principal',
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted)),
                      const SizedBox(height: 2),
                      Text(principalName,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          if (boardMembers.isNotEmpty) ...[
            Text('Board Members',
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: boardMembers.map((e) {
                final m = e as Map;
                return _peopleChip(m['name']?.toString() ?? 'Member',
                    m['photoUrl']?.toString() ?? '');
              }).toList(),
            ),
            const SizedBox(height: 16),
          ],
          if (hods.isNotEmpty) ...[
            Text('Heads of Departments',
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textMuted)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: hods.map((e) {
                final h = e as Map;
                return _peopleChip(
                    '${h['name']?.toString() ?? 'HOD'} (${h['department']?.toString() ?? ''})',
                    h['photoUrl']?.toString() ?? '');
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _peopleChip(String name, String photoUrl) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withOpacity(0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (photoUrl.isNotEmpty) ...[
            CircleAvatar(
              radius: 10,
              backgroundImage: NetworkImage(photoUrl),
              backgroundColor: Colors.transparent,
            ),
            const SizedBox(width: 6),
          ],
          Text(name,
              style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary)),
        ],
      ),
    );
  }

  Widget _headerCard(String name, String email, String? avatarUrl) {
    final hasUrl = avatarUrl != null && avatarUrl.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.25),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: Colors.white.withOpacity(0.2),
            backgroundImage: hasUrl ? NetworkImage(avatarUrl!) : null,
            child: hasUrl
                ? null
                : Text(_initials(name),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900)),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.85), fontSize: 13)),
                ],
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('Parent',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _childRow(Map<String, dynamic> c) {
    final name = c['name']?.toString() ?? 'Child';
    final relation = c['relation']?.toString();
    final college = c['collegeName']?.toString();
    final attendance = (c['attendancePercent'] as num?)?.toInt() ?? 0;
    final totalDue = (c['totalDue'] as num?)?.toInt() ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.primary.withOpacity(0.12),
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : 'C',
              style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 15),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary)),
                    ),
                    if (relation != null && relation.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.purple.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(relation,
                            style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.purple)),
                      ),
                    ],
                  ],
                ),
                if (college != null && college.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(college,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.textMuted)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _chip(Icons.fact_check_rounded, '$attendance%'),
              const SizedBox(height: 4),
              _chip(Icons.account_balance_wallet_rounded, '₹$totalDue'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.textMuted),
        const SizedBox(width: 3),
        Text(text,
            style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
      ],
    );
  }

  Widget _detailTile(_DetailRow r) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(r.icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.label,
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted)),
                const SizedBox(height: 2),
                Text(r.value!,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow {
  final String label;
  final String value;
  final IconData icon;
  const _DetailRow(this.label, this.value, this.icon);
}
