import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/schools_provider.dart';

class SchoolDetailPage extends ConsumerStatefulWidget {
  final String schoolId;
  const SchoolDetailPage({super.key, required this.schoolId});

  @override
  ConsumerState<SchoolDetailPage> createState() => _SchoolDetailPageState();
}

class _SchoolDetailPageState extends ConsumerState<SchoolDetailPage>
    with SingleTickerProviderStateMixin {
  bool _updatingStatus = false;
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 6, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────
  // Actions
  // ─────────────────────────────────────────────────────────────
  Future<void> _changeStatus(String newStatus) async {
    setState(() => _updatingStatus = true);
    try {
      await DioClient.instance.client.post(
        '/schools/${widget.schoolId}/status',
        data: {'status': newStatus},
      );
      ref.invalidate(schoolDetailProvider(widget.schoolId));
      ref.invalidate(schoolsListProvider);
      ref.invalidate(schoolsStatsProvider);
      if (mounted) {
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status changed to $newStatus'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed: $e'), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingStatus = false);
    }
  }

  Future<void> _changeAdminStatus(String adminUserId, bool activate) async {
    try {
      await DioClient.instance.client.post(
        '/schools/${widget.schoolId}/admin/$adminUserId/status',
        data: {'active': activate},
      );
      ref.invalidate(schoolDetailProvider(widget.schoolId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(activate ? 'Admin activated' : 'Admin deactivated'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  Future<void> _updateAdmin(Map<String, dynamic> admin) async {
    final nameCtrl = TextEditingController(text: admin['name']);
    final emailCtrl = TextEditingController(text: admin['email']);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Admin'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 12),
            TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(labelText: 'Email')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await DioClient.instance.client.put(
        '/schools/${widget.schoolId}/admin/${admin['id']}',
        data: {
          'name': nameCtrl.text.trim(),
          'email': emailCtrl.text.trim().toLowerCase()
        },
      );
      ref.invalidate(schoolDetailProvider(widget.schoolId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Admin updated'),
              backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  // ─────────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(schoolDetailProvider(widget.schoolId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Institution Details',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.palette_outlined, color: Colors.white),
            tooltip: 'Manage Theme',
            onPressed: () =>
                context.push('/admin/schools/${widget.schoolId}/theme'),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () =>
                ref.invalidate(schoolDetailProvider(widget.schoolId)),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle:
              const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'Institution'),
            Tab(text: 'Admin'),
            Tab(text: 'Subscription'),
            Tab(text: 'Theme'),
            Tab(text: 'Activity'),
          ],
        ),
      ),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline,
                    color: AppColors.danger, size: 42),
                const SizedBox(height: 12),
                Text('Failed to load: $e'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () =>
                      ref.invalidate(schoolDetailProvider(widget.schoolId)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (detail) {
          return TabBarView(
            controller: _tabs,
            children: [
              _overviewTab(detail),
              _institutionTab(detail),
              _adminTab(detail),
              _subscriptionTab(detail),
              _themeTab(detail),
              _activityTab(detail),
            ],
          );
        },
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // TAB 1 — Overview
  // ─────────────────────────────────────────────────────────────
  Widget _overviewTab(SchoolDetail detail) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(detail),
          const SizedBox(height: 16),
          _buildStatusSection(detail),
          const SizedBox(height: 16),
          _section(
            title: 'Quick Stats',
            icon: Icons.analytics_outlined,
            child: Column(
              children: [
                _row('Total Users', '${detail.userCount}'),
                _row('Total Modules', '${detail.modules.length}'),
                _row('Enabled Modules',
                    '${detail.modules.values.where((v) => v).length}'),
                _row('Registered',
                    DateFormat('MMM dd, yyyy').format(detail.createdAt)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildContactSection(detail),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // TAB 2 — Institution Information (all academic + location fields)
  // ─────────────────────────────────────────────────────────────
  Widget _institutionTab(SchoolDetail detail) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(
            title: 'Basic Information',
            icon: Icons.info_outline,
            child: Column(
              children: [
                _row('Name', detail.name),
                _row('Code', detail.code),
                _row('Type', detail.type),
                if (detail.board != null) _row('Board', detail.board!),
                if (detail.establishedYear != null)
                  _row('Established', '${detail.establishedYear}'),
                if (detail.website != null) _row('Website', detail.website!),
                if (detail.description != null)
                  _row('Description', detail.description!),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _section(
            title: 'Contact & Address',
            icon: Icons.location_on_outlined,
            child: Column(
              children: [
                if (detail.email != null) _row('Email', detail.email!),
                if (detail.phone != null) _row('Phone', detail.phone!),
                if (detail.altPhone != null)
                  _row('Alt Phone', detail.altPhone!),
                if (detail.addressLine1 != null)
                  _row('Address 1', detail.addressLine1!),
                if (detail.addressLine2 != null)
                  _row('Address 2', detail.addressLine2!),
                if (detail.city != null) _row('City', detail.city!),
                if (detail.district != null) _row('District', detail.district!),
                if (detail.state != null) _row('State', detail.state!),
                _row('Country', detail.country),
                if (detail.pincode != null) _row('Pincode', detail.pincode!),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildAcademicSection(detail),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // TAB 3 — Admin Account
  // ─────────────────────────────────────────────────────────────
  Widget _adminTab(SchoolDetail detail) {
    final admin = detail.primaryAdmin;
    if (admin == null) {
      return const Center(child: Text('No admin registered'));
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white.withOpacity(0.2),
                  child: Text(
                    admin['name'].toString().isNotEmpty
                        ? admin['name'][0].toUpperCase()
                        : 'A',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 22),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        admin['name'] ?? '',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        admin['email'] ?? '',
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _section(
            title: 'Admin Details',
            icon: Icons.person_outline,
            child: Column(
              children: [
                _row('Name', admin['name'] ?? '—'),
                _row('Email', admin['email'] ?? '—'),
                _row('Role', admin['role'] ?? 'ADMIN'),
                _row('Institution ID', widget.schoolId),
                _row('Account Status', admin['accountStatus'] ?? 'ACTIVE'),
                _row(
                    'Created',
                    admin['createdAt'] != null
                        ? DateFormat('MMM dd, yyyy')
                            .format(DateTime.parse(admin['createdAt']))
                        : '—'),
                _row('Last Login', admin['lastLogin'] ?? 'Never'),
                _row('Password', '•••••••• (hashed)'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _changeAdminStatus(admin['id'], true),
                  icon: const Icon(Icons.check_circle, size: 18),
                  label: const Text('Activate'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.success,
                    side: const BorderSide(color: AppColors.success),
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _changeAdminStatus(admin['id'], false),
                  icon: const Icon(Icons.block, size: 18),
                  label: const Text('Deactivate'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger),
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => _updateAdmin(admin),
            icon: const Icon(Icons.edit, size: 18),
            label: const Text('Update Admin Details'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              minimumSize: const Size(0, 48),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              try {
                await DioClient.instance.client.post(
                  '/schools/${widget.schoolId}/admin/${admin['id']}/resend-invite',
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Invitation sent'),
                        backgroundColor: AppColors.success),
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
            },
            icon: const Icon(Icons.mail_outline, size: 18),
            label: const Text('Resend Password Setup Invitation'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // TAB 4 — Subscription & Modules
  // ─────────────────────────────────────────────────────────────
  Widget _subscriptionTab(SchoolDetail detail) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSubscriptionSection(detail),
          const SizedBox(height: 16),
          _buildModulesSection(detail),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // TAB 5 — Theme & Branding
  // ─────────────────────────────────────────────────────────────
  Widget _themeTab(SchoolDetail detail) {
    final theme = detail.theme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(
            title: 'Current Theme',
            icon: Icons.palette_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (theme == null)
                  Text('No theme assigned — using default',
                      style: TextStyle(color: AppColors.textMuted))
                else ...[
                  _row('Theme Name',
                      theme['themeName']?.toString() ?? 'Default'),
                  _row('Mode', theme['themeMode']?.toString() ?? 'light'),
                  const SizedBox(height: 12),
                  _colorSwatchRow('Primary', theme['primaryColor']),
                  _colorSwatchRow('Secondary', theme['secondaryColor']),
                  _colorSwatchRow('Accent', theme['accentColor']),
                  _colorSwatchRow('Sidebar', theme['sidebarColor']),
                  _colorSwatchRow('Background', theme['backgroundColor']),
                  _colorSwatchRow('Surface', theme['surfaceColor']),
                  _colorSwatchRow('Text', theme['textColor']),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () =>
                context.push('/admin/schools/${widget.schoolId}/theme'),
            icon: const Icon(Icons.edit),
            label: const Text('Manage Theme'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              minimumSize: const Size(0, 48),
            ),
          ),
        ],
      ),
    );
  }

  Widget _colorSwatchRow(String label, dynamic hex) {
    Color? color;
    if (hex is String && hex.isNotEmpty) {
      try {
        final clean = hex.replaceFirst('#', '');
        color = Color(int.parse('FF$clean', radix: 16));
      } catch (_) {}
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: color ?? Colors.grey,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.border),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
              width: 100,
              child: Text(label,
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textMuted))),
          Text(hex?.toString() ?? '—',
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace')),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // TAB 6 — Account Activity
  // ─────────────────────────────────────────────────────────────
  Widget _activityTab(SchoolDetail detail) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(
            title: 'Institution Activity',
            icon: Icons.history,
            child: Column(
              children: [
                _row('Registered On',
                    DateFormat('MMM dd, yyyy HH:mm').format(detail.createdAt)),
                _row('Admin Account Created',
                    detail.primaryAdmin?['createdAt'] ?? '—'),
                _row('Last Modified', '—'),
                _row('Status', detail.status),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _section(
            title: 'User Summary',
            icon: Icons.people_outline,
            child: Column(
              children: [
                _row('Total Users', '${detail.userCount}'),
                _row('Admins', '${detail.allAdmins?.length ?? 0}'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // Reusable widgets (unchanged from before)
  // ─────────────────────────────────────────────────────────────
  Widget _buildHeader(SchoolDetail detail) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.2),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child:
                const Icon(Icons.school_rounded, color: Colors.white, size: 36),
          ),
          const SizedBox(height: 12),
          Text(detail.name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(detail.code,
              style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _chip(detail.type),
              if (detail.board != null) _chip(detail.board!),
              if (detail.establishedYear != null)
                _chip('Est. ${detail.establishedYear}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: const TextStyle(
              color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }

  Widget _buildStatusSection(SchoolDetail detail) {
    return _section(
      title: 'Status',
      icon: Icons.verified_outlined,
      child: Column(
        children: [
          _statusChip(detail.status),
          const SizedBox(height: 12),
          Row(
            children: [
              if (detail.status != 'ACTIVE')
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        _updatingStatus ? null : () => _changeStatus('ACTIVE'),
                    icon: const Icon(Icons.check_circle, size: 18),
                    label: const Text('Activate'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.success,
                      side: const BorderSide(color: AppColors.success),
                      minimumSize: const Size(0, 44),
                    ),
                  ),
                ),
              if (detail.status != 'ACTIVE' && detail.status != 'SUSPENDED')
                const SizedBox(width: 8),
              if (detail.status != 'SUSPENDED')
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _updatingStatus
                        ? null
                        : () => _changeStatus('SUSPENDED'),
                    icon: const Icon(Icons.block, size: 18),
                    label: const Text('Suspend'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                      minimumSize: const Size(0, 44),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String status) {
    final color = switch (status) {
      'ACTIVE' => AppColors.success,
      'PENDING' => AppColors.warning,
      'SUSPENDED' => AppColors.danger,
      _ => AppColors.textMuted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            status == 'ACTIVE'
                ? Icons.check_circle
                : status == 'SUSPENDED'
                    ? Icons.block
                    : Icons.hourglass_empty,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(status,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _buildContactSection(SchoolDetail detail) {
    return _section(
      title: 'Contact & Address',
      icon: Icons.location_on_outlined,
      child: Column(
        children: [
          if (detail.email != null) _row('Email', detail.email!),
          if (detail.phone != null) _row('Phone', detail.phone!),
          if (detail.altPhone != null) _row('Alt Phone', detail.altPhone!),
          if (detail.website != null) _row('Website', detail.website!),
          if (detail.addressLine1 != null)
            _row(
                'Address',
                [
                  detail.addressLine1,
                  if (detail.addressLine2 != null) detail.addressLine2!,
                  if (detail.city != null) detail.city!,
                  if (detail.state != null) detail.state!,
                  detail.country,
                  if (detail.pincode != null) detail.pincode!,
                ].join(', ')),
        ],
      ),
    );
  }

  Widget _buildAcademicSection(SchoolDetail detail) {
    return _section(
      title: 'Academic',
      icon: Icons.school_outlined,
      child: Column(
        children: [
          _row('Academic Year', detail.academicYear),
          _row('Medium', detail.medium),
          if (detail.classesOffered.isNotEmpty)
            _row('Classes', detail.classesOffered.join(', ')),
          if (detail.sections.isNotEmpty)
            _row('Sections', detail.sections.join(', ')),
          if (detail.workingDays.isNotEmpty)
            _row('Working Days', detail.workingDays.join(', ')),
          if (detail.studentCapacity != null)
            _row('Student Capacity', '${detail.studentCapacity}'),
          if (detail.staffCapacity != null)
            _row('Staff Capacity', '${detail.staffCapacity}'),
        ],
      ),
    );
  }

  Widget _buildSubscriptionSection(SchoolDetail detail) {
    return _section(
      title: 'Subscription',
      icon: Icons.workspace_premium_outlined,
      child: Column(
        children: [
          GestureDetector(
            onTap: () => _editSubscription(detail),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 130,
                  child: Text('Plan',
                      style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w500)),
                ),
                Expanded(
                  child: Row(
                    children: [
                      Text(detail.subscriptionPlan,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                              decoration: TextDecoration.underline)),
                      const SizedBox(width: 6),
                      Icon(Icons.edit,
                          size: 12, color: AppColors.primary),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          if (detail.subscriptionStart != null)
            _row('Start Date',
                DateFormat('MMM dd, yyyy').format(detail.subscriptionStart!)),
          if (detail.subscriptionEnd != null)
            _row('Expiry Date',
                DateFormat('MMM dd, yyyy').format(detail.subscriptionEnd!)),
          if (detail.subscriptionEnd != null)
            _row('Days Remaining',
                '${detail.subscriptionEnd!.difference(DateTime.now()).inDays} days'),
        ],
      ),
    );
  }

  Widget _buildModulesSection(SchoolDetail detail) {
    final enabledCount = detail.modules.values.where((v) => v).length;
    return _section(
      title: 'Modules ($enabledCount/${detail.modules.length} enabled)',
      icon: Icons.tune,
      child: Column(
        children: detail.modules.entries
            .map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(e.key.replaceAll('_', ' ').toUpperCase(),
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary)),
                      ),
                      Switch(
                        value: e.value,
                        onChanged: (v) => _toggleModule(e.key, v),
                        activeColor: AppColors.primary,
                      ),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _section(
      {required String title, required IconData icon, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 18),
              const SizedBox(width: 8),
              Text(title,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary)),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label,
                style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Text(value,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleModule(String moduleKey, bool enabled) async {
    final detail = ref.read(schoolDetailProvider(widget.schoolId)).valueOrNull;
    if (detail == null) return;
    final updated = Map<String, bool>.from(detail.modules);
    updated[moduleKey] = enabled;
    ref.invalidate(schoolDetailProvider(widget.schoolId));
    try {
      await DioClient.instance.client.post(
        '/schools/${widget.schoolId}/modules',
        data: {
          'modules': updated.entries
              .map((e) => {'moduleKey': e.key, 'enabled': e.value})
              .toList(),
        },
      );
      ref.invalidate(schoolDetailProvider(widget.schoolId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  Future<void> _editSubscription(SchoolDetail detail) async {
    String selectedPlan = detail.subscriptionPlan;
    DateTime? startDate = detail.subscriptionStart;
    DateTime? endDate = detail.subscriptionEnd;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text('Manage Subscription'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedPlan,
                  decoration: const InputDecoration(labelText: 'Plan'),
                  items: const [
                    DropdownMenuItem(value: 'Basic', child: Text('Basic')),
                    DropdownMenuItem(
                        value: 'Standard', child: Text('Standard')),
                    DropdownMenuItem(value: 'Premium', child: Text('Premium')),
                    DropdownMenuItem(value: 'Custom', child: Text('Custom')),
                  ],
                  onChanged: (v) => setState(() => selectedPlan = v!),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Start Date'),
                  subtitle: Text(startDate != null
                      ? DateFormat('MMM dd, yyyy').format(startDate!)
                      : 'Not set'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: startDate ?? DateTime.now(),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setState(() => startDate = picked);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Expiry Date'),
                  subtitle: Text(endDate != null
                      ? DateFormat('MMM dd, yyyy').format(endDate!)
                      : 'Not set'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: endDate ??
                          DateTime.now().add(const Duration(days: 365)),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setState(() => endDate = picked);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel')),
              FilledButton(
                style:
                    FilledButton.styleFrom(backgroundColor: AppColors.primary),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );

    if (result == true && mounted) {
      try {
        await DioClient.instance.client.post(
          '/schools/${widget.schoolId}/subscription',
          data: {
            'subscriptionPlan': selectedPlan,
            if (startDate != null)
              'subscriptionStart': startDate!.toIso8601String(),
            if (endDate != null) 'subscriptionEnd': endDate!.toIso8601String(),
          },
        );
        ref.invalidate(schoolDetailProvider(widget.schoolId));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Subscription updated'),
                backgroundColor: AppColors.success),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('Failed: $e'), backgroundColor: AppColors.danger),
          );
        }
      }
    }
  }
}
