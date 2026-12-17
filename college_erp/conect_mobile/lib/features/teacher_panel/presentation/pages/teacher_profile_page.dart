import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:conect_college_erp/features/colleges/data/college_api.dart';
import 'package:conect_college_erp/shared/widgets/cached_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../staff/data/models/staff_model.dart';
import '../providers/teacher_workspace_provider.dart';

/// Teacher profile page — real staff details, college info, and logout.
/// Data comes from GET /staff/:id via [TeacherWorkspace] (no dummy data).
class TeacherProfilePage extends ConsumerStatefulWidget {
  const TeacherProfilePage({super.key});

  @override
  ConsumerState<TeacherProfilePage> createState() =>
      _TeacherProfilePageState();
}

class _TeacherProfilePageState extends ConsumerState<TeacherProfilePage> {
  late Future<StaffModel?> _future;
  late Future<Map<String, dynamic>> _collegeFuture;

  String get _staffId => ref.read(authProvider).user?.staffId ?? '';

  @override
  void initState() {
    super.initState();
    _future = _load();
    _collegeFuture = _loadCollege();
  }

  Future<StaffModel?> _load() async {
    final staffId = _staffId;
    if (staffId.isEmpty) return null;
    return ref.read(teacherWorkspaceProvider).loadProfile(staffId);
  }

  Future<Map<String, dynamic>> _loadCollege() async {
    final user = ref.read(authProvider).user;
    final collegeId = user?.collegeId?.toString() ?? '';
    if (collegeId.isEmpty) return <String, dynamic>{};
    return CollegeApi.instance.detail(collegeId);
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    await next;
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).take(2).toList();
    final s = parts.map((w) => w.isEmpty ? '' : w[0].toUpperCase()).join();
    return s.isEmpty ? 'T' : s;
  }

  String _date(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    return iso.length >= 10 ? iso.substring(0, 10) : iso;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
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
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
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
            _profileTab(user),
            _aboutCollegeTab(user),
          ],
        ),
      ),
    );
  }

  Widget _profileTab(dynamic user) {
    final collegeName = user?.collegeName?.toString() ?? '';
    return FutureBuilder<StaffModel?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: AppColors.primary));
        }
        final staff = snapshot.data;
        final name = staff?.name ?? user?.name?.toString() ?? 'Teacher';
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children: [
            _headerCard(staff, name),
            const SizedBox(height: 16),
            if (staff != null) ...[
              _sectionTitle('Staff Details'),
              const SizedBox(height: 10),
              _detailsCard(staff),
              const SizedBox(height: 16),
            ],
            _sectionTitle('About College'),
            const SizedBox(height: 10),
            _collegeCard(collegeName, user?.collegeId),
            const SizedBox(height: 24),
            _logoutButton(),
          ],
        );
      },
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
            _sectionTitle('College Details'),
            const SizedBox(height: 10),
            _aboutCollegeDetails(c),
            const SizedBox(height: 20),
            _sectionTitle('Leadership'),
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

  Widget _headerCard(StaffModel? staff, String name) {
    final url = staff?.profileUrl;
    final hasUrl = url != null && url.trim().isNotEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primary, AppColors.primaryLight],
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
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: Colors.white.withOpacity(0.20),
            backgroundImage: hasUrl ? NetworkImage(url) : null,
            child: hasUrl
                ? null
                : Text(_initials(name),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900)),
          ),
          const SizedBox(height: 14),
          Text(name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4)),
          if (staff?.designation != null && staff!.designation!.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(staff.designation!,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _pill(Icons.workspace_premium_rounded, 'Faculty'),
              if (staff?.employeeId != null && staff!.employeeId!.isNotEmpty)
                _pill(Icons.confirmation_number_rounded, staff.employeeId!),
              if (staff?.departmentName != null &&
                  staff!.departmentName!.isNotEmpty)
                _pill(Icons.groups_rounded, staff.departmentName!),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 5),
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 18,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 10),
        Text(text,
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
      ],
    );
  }

  Widget _detailsCard(StaffModel s) {
    final rows = <_DetailRow>[
      _DetailRow('Employee ID', s.employeeId, Icons.confirmation_number_rounded),
      _DetailRow('Role', s.role, Icons.badge_rounded),
      _DetailRow('Department', (s.departmentName ?? s.department ?? ''), Icons.groups_rounded),
      _DetailRow('Designation', s.designation ?? '', Icons.work_rounded),
      _DetailRow('Employment Type', s.employmentType, Icons.work_history_rounded),
      _DetailRow('Status', s.status, Icons.info_outline_rounded),
      _DetailRow('Date of Joining', _date(s.dateOfJoining), Icons.event_rounded),
      _DetailRow('Email', s.email ?? '', Icons.email_rounded),
      _DetailRow('Phone', s.phone ?? '', Icons.phone_rounded),
      _DetailRow('Qualifications', s.qualifications ?? '', Icons.school_rounded),
      _DetailRow('Experience (years)', s.experienceYears?.toString() ?? '',
          Icons.timeline_rounded),
      _DetailRow('Address', s.address ?? '', Icons.location_on_rounded),
      _DetailRow('Emergency Contact', s.emergencyContact ?? '', Icons.contact_phone_rounded),
    ].where((r) => r.value.isNotEmpty).toList();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            _detailTile(rows[i]),
            if (i != rows.length - 1)
              const Divider(height: 1, color: AppColors.border),
          ],
        ],
      ),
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

  Widget _collegeCard(String collegeName, String? collegeId) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.account_balance_rounded,
                color: AppColors.primary, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(collegeName.isNotEmpty ? collegeName : 'College',
                    style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 3),
                Text(
                    collegeId != null && collegeId.isNotEmpty
                        ? 'College ID: $collegeId'
                        : 'Your college',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _logoutButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _logout,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.danger,
          side: BorderSide(color: AppColors.danger.withOpacity(0.5)),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        icon: const Icon(Icons.logout_rounded, size: 20),
        label: const Text('Logout',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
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
