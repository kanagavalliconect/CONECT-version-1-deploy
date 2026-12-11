import 'package:conect_college_erp/core/theme/app_colors.dart';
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

  String get _staffId => ref.read(authProvider).user?.staffId ?? '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<StaffModel?> _load() async {
    final staffId = _staffId;
    if (staffId.isEmpty) return null;
    return ref.read(teacherWorkspaceProvider).loadProfile(staffId);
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
    final collegeName = user?.collegeName?.toString() ?? '';
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('My Profile',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<StaffModel?>(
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
        ),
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
      _DetailRow('Department',
          s.departmentName ?? s.department, Icons.groups_rounded),
      _DetailRow('Designation', s.designation, Icons.work_rounded),
      _DetailRow('Employment Type', s.employmentType, Icons.work_history_rounded),
      _DetailRow('Status', s.status, Icons.info_outline_rounded),
      _DetailRow('Date of Joining', _date(s.dateOfJoining), Icons.event_rounded),
      _DetailRow('Email', s.email, Icons.email_rounded),
      _DetailRow('Phone', s.phone, Icons.phone_rounded),
      _DetailRow('Qualifications', s.qualifications, Icons.school_rounded),
      _DetailRow('Experience (years)', s.experienceYears?.toString(),
          Icons.timeline_rounded),
      _DetailRow('Address', s.address, Icons.location_on_rounded),
      _DetailRow('Emergency Contact', s.emergencyContact, Icons.contact_phone_rounded),
    ].where((r) => r.value != null && r.value!.trim().isNotEmpty).toList();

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
  final String? value;
  final IconData icon;
  const _DetailRow(this.label, this.value, this.icon);
}
