import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../data/models/staff_model.dart';
import '../providers/staff_provider.dart';

class StaffDetailPage extends ConsumerStatefulWidget {
  final String id;
  final String? collegeId;
  const StaffDetailPage({super.key, required this.id, this.collegeId});

  @override
  ConsumerState<StaffDetailPage> createState() => _StaffDetailPageState();
}

class _StaffDetailPageState extends ConsumerState<StaffDetailPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ── Premium UI tokens (UI only) ──────────────────────────
  static const Color _bg = Color(0xFFF7F4F5);
  static const Color _ink = Color(0xFF1F1A1D);
  static const Color _muted = Color(0xFF8C8589);
  static const Color _line = Color(0xFFEFE9EB);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text(
          'Staff Details',
          style: TextStyle(
            color: AppColors.textWhite,
            fontWeight: FontWeight.w800,
            fontSize: 18,
            letterSpacing: -0.3,
          ),
        ),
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
            icon: const Icon(Icons.arrow_back_ios_rounded, color: AppColors.textWhite, size: 19),
            onPressed: () => context.pop(),
            tooltip: 'Back',
          ),
          IconButton(
            icon: const Icon(Icons.edit_rounded, color: AppColors.textWhite, size: 21),
            onPressed: () => context.push('/staff/edit/${widget.id}'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      drawer: const AppDrawer(),
      body: SafeArea(
        child: FutureBuilder<StaffModel>(
          future: ref.read(staffRepositoryProvider).getStaff(widget.id, overrideCollegeId: widget.collegeId),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Center(
                child: CircularProgressIndicator(
                  color: AppColors.primary,
                  strokeWidth: 3,
                ),
              );
            }
            if (snapshot.hasError) {
              return Center(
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
                      Text(
                        'Failed to load staff: ${snapshot.error}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              );
            }

            final staff = snapshot.data!;
            return Column(
              children: [
                // ─── HEADER CARD ───
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: _heroHeader(staff),
                ),

                const SizedBox(height: 16),

                // ─── TABS ───
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _line),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withOpacity(0.06),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: TabBar(
                    controller: _tabController,
                    labelColor: Colors.white,
                    unselectedLabelColor: _muted,
                    indicatorSize: TabBarIndicatorSize.tab,
                    dividerColor: Colors.transparent,
                    splashBorderRadius: BorderRadius.circular(14),
                    labelStyle: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                    indicator: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withOpacity(0.30),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    tabs: const [
                      Tab(
                        height: 52,
                        icon: Icon(Icons.person_outlined, size: 19),
                        text: 'Profile',
                      ),
                      Tab(
                        height: 52,
                        icon: Icon(Icons.calendar_today_outlined, size: 18),
                        text: 'Leave',
                      ),
                      Tab(
                        height: 52,
                        icon: Icon(Icons.payments_outlined, size: 19),
                        text: 'Payroll',
                      ),
                      Tab(
                        height: 52,
                        icon: Icon(Icons.access_time_outlined, size: 19),
                        text: 'Attendance',
                      ),
                      Tab(
                        height: 52,
                        icon: Icon(Icons.menu_book_outlined, size: 18),
                        text: 'Teaching',
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 6),

                // ─── TAB VIEWS ───
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildProfileTab(staff),
                      _buildLeaveTab(),
                      _buildPayrollTab(),
                      _buildAttendanceTab(),
                      _buildTeachingTab(staff),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ── HERO HEADER ──────────────────────────────────────────
  Widget _heroHeader(StaffModel staff) {
    final dark = Color.lerp(AppColors.primary, Colors.black, 0.38)!;
    final sColor = _statusColor(staff.status);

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
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withOpacity(0.5),
                            width: 2,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 36,
                          backgroundColor: AppColors.textWhite.withOpacity(0.2),
                          backgroundImage: staff.profileUrl != null
                              ? NetworkImage(staff.profileUrl!)
                              : null,
                          child: staff.profileUrl == null
                              ? const Icon(Icons.person_rounded,
                                  size: 36, color: AppColors.textWhite)
                              : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              staff.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textWhite,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${staff.employeeId} · ${staff.role.replaceAll('_', ' ')}',
                              style: const TextStyle(
                                color: Color(0xCCFFFFFF),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white,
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
                                      color: sColor,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    staff.status.replaceAll('_', ' '),
                                    style: TextStyle(
                                      color: sColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.3,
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
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withOpacity(0.14)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _infoChip('Department', staff.department ?? 'Not set', Icons.school_rounded),
                        ),
                        Container(
                          width: 1,
                          height: 34,
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          color: Colors.white.withOpacity(0.18),
                        ),
                        Expanded(
                          child: _infoChip('Employment', staff.employmentType, Icons.work_rounded),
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

  Widget _infoChip(String label, String value, IconData icon) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.16),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.white, size: 16),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xCCFFFFFF),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'ACTIVE': return Colors.green;
      case 'ON_LEAVE': return Colors.orange;
      case 'SUSPENDED': return Colors.red;
      case 'RESIGNED': return Colors.grey;
      case 'TERMINATED': return Colors.redAccent;
      default: return AppColors.textMuted;
    }
  }

  // ── SECTION TITLE ────────────────────────────────────────
  Widget _sectionTitle(String text) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          text,
          style: const TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 17,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }

  // ── PROFILE TAB ──────────────────────────────────────────
  Widget _buildProfileTab(StaffModel s) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Personal Information'),
          const SizedBox(height: 14),
          _profileRow('Name', s.name, Icons.person),
          _profileRow('Employee ID', s.employeeId, Icons.badge),
          _profileRow('Email', s.email ?? 'Not provided', Icons.email),
          _profileRow('Phone', s.phone ?? 'Not provided', Icons.phone),
          _profileRow('Role', s.role.replaceAll('_', ' '), Icons.work),
          _profileRow('Department', s.department ?? 'Not set', Icons.school),
          _profileRow('Designation', s.designation ?? 'Not set', Icons.label),
          _profileRow('Employment Type', s.employmentType.replaceAll('_', ' '), Icons.work_outline),
          _profileRow('Status', s.status.replaceAll('_', ' '), Icons.info),
          _profileRow('Salary', s.salary != null ? '₹${s.salary}' : 'Not set', Icons.attach_money),
          _profileRow('Date of Joining', s.dateOfJoining ?? 'Not set', Icons.calendar_today),
          _profileRow('Date of Leaving', s.dateOfLeaving ?? 'Not set', Icons.calendar_today),
          _profileRow('Qualifications', s.qualifications ?? 'Not set', Icons.school_outlined),
          _profileRow('Experience', '${s.experienceYears ?? 'N/A'} years', Icons.timeline),
          _profileRow('Address', s.address ?? 'Not set', Icons.location_on),
          _profileRow('Emergency Contact', s.emergencyContact ?? 'Not set', Icons.emergency),
          _profileRow('Profile URL', s.profileUrl ?? 'Not set', Icons.image),
          const SizedBox(height: 20),
          _sectionTitle('Account'),
          const SizedBox(height: 14),
          _profileRow('Has User Account', s.hasUserAccount ? 'Yes' : 'No', Icons.account_circle),
          const SizedBox(height: 10),
          if (!s.hasUserAccount)
            _accountActionButton(
              label: 'Create Login',
              icon: Icons.login_rounded,
              color: AppColors.primary,
              onTap: () => _createLoginDialog(s),
            )
          else
            _accountActionButton(
              label: 'Reset Password',
              icon: Icons.lock_reset_rounded,
              color: AppColors.warning,
              onTap: () => _resetPasswordDialog(s),
            ),
          const SizedBox(height: 8),
          _profileRow('Created At', s.createdAt ?? 'Not set', Icons.create),
          _profileRow('Updated At', s.updatedAt ?? 'Not set', Icons.update),
          const SizedBox(height: 20),
          _sectionTitle('Actions'),
          const SizedBox(height: 14),
          _accountActionButton(
            label: s.status.toUpperCase() == 'ACTIVE'
                ? 'Deactivate Staff'
                : 'Activate Staff',
            icon: s.status.toUpperCase() == 'ACTIVE'
                ? Icons.person_off_rounded
                : Icons.person_add_rounded,
            color: s.status.toUpperCase() == 'ACTIVE'
                ? AppColors.warning
                : AppColors.success,
            onTap: () => _toggleActive(s),
          ),
          const SizedBox(height: 8),
          _accountActionButton(
            label: 'Delete Staff',
            icon: Icons.delete_forever_rounded,
            color: AppColors.danger,
            onTap: () => _deleteStaff(s),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _profileRow(String label, String value, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line, width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2B1A20).withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── ACCOUNT ACTIONS (Create Login / Reset Password) ──────
  Future<void> _toggleActive(StaffModel s) async {
    final active = s.status.toUpperCase() == 'ACTIVE';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(active ? 'Deactivate Staff' : 'Activate Staff',
            style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
        content: Text(
          active
              ? 'Deactivate ${s.name}? Their login will be disabled and status set to SUSPENDED.'
              : 'Activate ${s.name}? Their status will be set to ACTIVE.',
          style: const TextStyle(fontSize: 13.5, color: AppColors.textMuted),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: active ? AppColors.warning : AppColors.success,
                foregroundColor: AppColors.textWhite),
            child: Text(active ? 'Deactivate' : 'Activate'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(staffRepositoryProvider).setActiveStaff(
            s.id,
            !active,
            overrideCollegeId: widget.collegeId,
          );
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(active ? 'Staff deactivated' : 'Staff activated')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _deleteStaff(StaffModel s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Staff',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.danger)),
        content: Text(
          'Permanently delete ${s.name} (${s.employeeId})? This also removes their attendance, payroll, leave and teaching assignments. This cannot be undone.',
          style: const TextStyle(fontSize: 13.5, color: AppColors.textMuted),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: AppColors.textWhite),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref
          .read(staffRepositoryProvider)
          .deleteStaff(s.id, overrideCollegeId: widget.collegeId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Staff deleted')));
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Widget _accountActionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Future<void> _createLoginDialog(StaffModel s) async {
    final emailCtrl =
        TextEditingController(text: s.email ?? '');
    final passCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Login',
            style: TextStyle(fontWeight: FontWeight.w800)),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Login Email',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Email is required' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: passCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  hintText: 'Min 6 characters',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.length < 6)
                    ? 'Min 6 characters'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ref.read(staffRepositoryProvider).createLogin(
              s.id,
              email: emailCtrl.text.trim(),
              password: passCtrl.text,
              overrideCollegeId: widget.collegeId,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Login created successfully'),
                backgroundColor: Colors.green),
          );
          // refresh to reflect hasUserAccount
          setState(() {});
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Failed: $e'),
                backgroundColor: AppColors.danger),
          );
        }
      }
    }
  }

  Future<void> _resetPasswordDialog(StaffModel s) async {
    final passCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Password',
            style: TextStyle(fontWeight: FontWeight.w800)),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: passCtrl,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'New Password',
              hintText: 'Min 6 characters',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                (v == null || v.length < 6) ? 'Min 6 characters' : null,
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ref.read(staffRepositoryProvider).resetPassword(
              s.id,
              password: passCtrl.text,
              overrideCollegeId: widget.collegeId,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Password reset successfully'),
                backgroundColor: Colors.green),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Failed: $e'),
                backgroundColor: AppColors.danger),
          );
        }
      }
    }
  }

  // ── SHARED TAB HELPERS (UI only) ─────────────────────────
  Widget _tabLoading() {
    return Center(
      child: CircularProgressIndicator(
        color: AppColors.primary,
        strokeWidth: 3,
      ),
    );
  }

  Widget _tabMessage(String text, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ink,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _recordCard({
    required Widget leading,
    required String title,
    required List<Widget> body,
    Widget? trailing,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          leading,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 8),
                ...body,
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing,
          ],
        ],
      ),
    );
  }

  Widget _gradientBadge(Widget child) {
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary,
            Color.lerp(AppColors.primary, Colors.black, 0.3)!,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.28),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _bodyText(String text, {Color? color, FontWeight? weight}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          color: color ?? _muted,
          fontSize: 12,
          fontWeight: weight ?? FontWeight.w600,
        ),
      ),
    );
  }

  Widget _statePill(String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(top: 2, bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _trailingIcon(IconData icon, Color color) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: 18),
    );
  }

  // ── LEAVE TAB ────────────────────────────────────────────
  Widget _buildLeaveTab() {
    return FutureBuilder(
      future: ref.read(staffRepositoryProvider).listLeaves(
            staffId: widget.id,
            overrideCollegeId: widget.collegeId,
          ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _tabLoading();
        }
        if (snapshot.hasError) {
          return _tabMessage('Error: ${snapshot.error}', Icons.error_outline_rounded);
        }
        final leaves = snapshot.data ?? [];
        if (leaves.isEmpty) {
          return _tabMessage('No leave records', Icons.event_busy_rounded);
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          itemCount: leaves.length,
          itemBuilder: (_, i) {
            final l = leaves[i];
            return _recordCard(
              leading: _gradientBadge(
                Text(
                  l.leaveType.substring(0, 1),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              title: '${l.leaveType.replaceAll('_', ' ')} Leave',
              body: [
                _bodyText('${l.startDate} → ${l.endDate} (${l.days} days)'),
                _statePill('Status: ${l.status}', AppColors.primary),
                if (l.reason != null) _bodyText('Reason: ${l.reason}'),
              ],
              trailing: l.status == 'PENDING'
                  ? _trailingIcon(Icons.pending, Colors.orange)
                  : null,
            );
          },
        );
      },
    );
  }

  // ── PAYROLL TAB ──────────────────────────────────────────
  Widget _buildPayrollTab() {
    return FutureBuilder(
      future: ref.read(staffRepositoryProvider).listPayroll(
            staffId: widget.id,
            overrideCollegeId: widget.collegeId,
          ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _tabLoading();
        }
        if (snapshot.hasError) {
          return _tabMessage('Error: ${snapshot.error}', Icons.error_outline_rounded);
        }
        final payroll = snapshot.data ?? [];
        if (payroll.isEmpty) {
          return _tabMessage('No payroll records', Icons.payments_outlined);
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          itemCount: payroll.length,
          itemBuilder: (_, i) {
            final p = payroll[i];
            return _recordCard(
              leading: _gradientBadge(
                const Icon(Icons.payments_rounded, color: Colors.white, size: 22),
              ),
              title: '${p.year} - Month ${p.month}',
              body: [
                _bodyText('Basic: ₹${p.basic} · Allowances: ₹${p.allowances} · Deductions: ₹${p.deductions}'),
                _bodyText(
                  'Net Pay: ₹${p.netPay}',
                  color: AppColors.primary,
                  weight: FontWeight.w800,
                ),
                _bodyText('Status: ${p.status}'),
                if (p.paidAt != null) _bodyText('Paid at: ${p.paidAt}'),
              ],
              trailing: p.status == 'PAID'
                  ? _trailingIcon(Icons.check_circle, Colors.green)
                  : _trailingIcon(Icons.pending, Colors.orange),
            );
          },
        );
      },
    );
  }

  // ── ATTENDANCE TAB ───────────────────────────────────────
  Widget _buildAttendanceTab() {
    return FutureBuilder(
      future: ref.read(staffRepositoryProvider).listAttendance(
            staffId: widget.id,
            overrideCollegeId: widget.collegeId,
          ),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _tabLoading();
        }
        if (snapshot.hasError) {
          return _tabMessage('Error: ${snapshot.error}', Icons.error_outline_rounded);
        }
        final attendance = snapshot.data ?? [];
        if (attendance.isEmpty) {
          return _tabMessage('No attendance records', Icons.access_time_rounded);
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          itemCount: attendance.length,
          itemBuilder: (_, i) {
            final a = attendance[i];
            return _recordCard(
              leading: _gradientBadge(
                const Icon(Icons.event_available_rounded, color: Colors.white, size: 22),
              ),
              title: '${a.date}',
              body: [
                _bodyText(
                  'Status: ${a.status}',
                  color: _ink,
                  weight: FontWeight.w800,
                ),
                if (a.checkIn != null) _bodyText('Check-in: ${a.checkIn}'),
                if (a.checkOut != null) _bodyText('Check-out: ${a.checkOut}'),
              ],
              trailing: a.status.toUpperCase() == 'PRESENT'
                  ? _trailingIcon(Icons.check_circle, Colors.green)
                  : _trailingIcon(Icons.cancel, Colors.red),
            );
          },
        );
      },
    );
  }

  // ── TEACHING TAB (Teacher → Subject assignments) ─────────
  Widget _buildTeachingTab(StaffModel s) {
    return FutureBuilder<List<TeachingAssignmentModel>>(
      future: ref
          .read(staffRepositoryProvider)
          .listTeachingAssignments(
              staffId: widget.id, overrideCollegeId: widget.collegeId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _tabLoading();
        }
        if (snapshot.hasError) {
          return _tabMessage('Error: ${snapshot.error}', Icons.error_outline_rounded);
        }
        final assignments = snapshot.data ?? [];
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: () {
                    context.push(
                      '/staff/${widget.id}/teaching'
                      '?name=${Uri.encodeComponent(s.name)}'
                      '${widget.collegeId != null ? '&collegeId=${widget.collegeId}' : ''}',
                    );
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Assign Subjects',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
            Expanded(
              child: assignments.isEmpty
                  ? _tabMessage('No subjects assigned yet',
                      Icons.menu_book_outlined)
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                      itemCount: assignments.length,
                      itemBuilder: (_, i) {
                        final a = assignments[i];
                        return _recordCard(
                          leading: _gradientBadge(
                            const Icon(Icons.menu_book_rounded,
                                color: Colors.white, size: 22),
                          ),
                          title: a.subjectName,
                          body: [
                            _bodyText('${a.subjectCode}'),
                            _bodyText(
                                'Year ${a.yearOfStudy} · ${a.semesterName}'),
                            _statePill(
                                a.isPrimary ? 'Primary' : 'Secondary',
                                AppColors.primary),
                          ],
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}