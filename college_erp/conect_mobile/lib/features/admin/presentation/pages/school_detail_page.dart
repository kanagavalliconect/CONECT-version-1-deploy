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
  ConsumerState<SchoolDetailPage> createState() =>
      _SchoolDetailPageState();
}

class _SchoolDetailPageState extends ConsumerState<SchoolDetailPage> {
  bool _updatingStatus = false;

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
                    DropdownMenuItem(value: 'Standard', child: Text('Standard')),
                    DropdownMenuItem(value: 'Premium', child: Text('Premium')),
                    DropdownMenuItem(value: 'Custom', child: Text('Custom')),
                  ],
                  onChanged: (v) => setState(() => selectedPlan = v!),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Start Date'),
                  subtitle: Text(startDate != null ? DateFormat('MMM dd, yyyy').format(startDate!) : 'Not set'),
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
                  subtitle: Text(endDate != null ? DateFormat('MMM dd, yyyy').format(endDate!) : 'Not set'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: endDate ?? DateTime.now().add(const Duration(days: 365)),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setState(() => endDate = picked);
                  },
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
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
            if (startDate != null) 'subscriptionStart': startDate!.toIso8601String(),
            if (endDate != null) 'subscriptionEnd': endDate!.toIso8601String(),
          },
        );
        ref.invalidate(schoolDetailProvider(widget.schoolId));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Subscription updated'), backgroundColor: AppColors.success),
          );
        }
      } catch (e) {
         if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger),
          );
        }
      }
    }
  }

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
            content: Text('Failed: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingStatus = false);
    }
  }





  Future<void> _toggleModule(String moduleKey, bool enabled) async {
    final detail = ref.read(schoolDetailProvider(widget.schoolId)).valueOrNull;
    if (detail == null) return;

    final updated = Map<String, bool>.from(detail.modules);
    updated[moduleKey] = enabled;

    // Optimistic UI
    ref.invalidate(schoolDetailProvider(widget.schoolId));

    try {
      await DioClient.instance.client.post(
        '/colleges/${widget.schoolId}/modules',
        data: {
          'modules': updated.entries
              .map((e) => {
                    'moduleKey': e.key,
                    'enabled': e.value,
                  })
              .toList(),
        },
      );
      ref.invalidate(schoolDetailProvider(widget.schoolId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync =
        ref.watch(schoolDetailProvider(widget.schoolId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Institution Details',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () => ref
                .invalidate(schoolDetailProvider(widget.schoolId)),
          ),
        ],
      ),
      body: detailAsync.when(
        loading: () =>
            const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: AppColors.danger,
                  size: 42,
                ),
                const SizedBox(height: 12),
                Text('Failed to load: $e'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref
                      .invalidate(schoolDetailProvider(widget.schoolId)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (detail) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(detail),
                const SizedBox(height: 16),
                _buildStatusSection(detail),
                const SizedBox(height: 16),
                _buildContactSection(detail),
                const SizedBox(height: 16),
                _buildAcademicSection(detail),
                const SizedBox(height: 16),
                _buildSubscriptionSection(detail),
                const SizedBox(height: 16),
                _buildModulesSection(detail),
                const SizedBox(height: 100),
              ],
            ),
          );
        },
      ),
    );
  }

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
            child: const Icon(
              Icons.school_rounded,
              color: Colors.white,
              size: 36,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            detail.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            detail.code,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
            ),
          ),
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
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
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
                    onPressed: _updatingStatus
                        ? null
                        : () => _changeStatus('ACTIVE'),
                    icon: const Icon(Icons.check_circle, size: 18),
                    label: const Text('Activate'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.success,
                      side: const BorderSide(
                        color: AppColors.success,
                      ),
                      minimumSize: const Size(0, 44),
                    ),
                  ),
                ),
              if (detail.status != 'ACTIVE' &&
                  detail.status != 'SUSPENDED')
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
                      side: const BorderSide(
                        color: AppColors.danger,
                      ),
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
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 8,
      ),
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
          Text(
            status,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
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
          if (detail.email != null)
            _row('Email', detail.email!),
          if (detail.phone != null)
            _row('Phone', detail.phone!),
          if (detail.altPhone != null)
            _row('Alt Phone', detail.altPhone!),
          if (detail.website != null)
            _row('Website', detail.website!),
          if (detail.addressLine1 != null)
            _row(
              'Address',
              [
                detail.addressLine1,
                if (detail.addressLine2 != null)
                  detail.addressLine2!,
                if (detail.city != null) detail.city!,
                if (detail.state != null) detail.state!,
                detail.country,
                if (detail.pincode != null) detail.pincode!,
              ].join(', '),
            ),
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
            _row(
              'Classes',
              detail.classesOffered.join(', '),
            ),
          if (detail.sections.isNotEmpty)
            _row('Sections', detail.sections.join(', ')),
          if (detail.workingDays.isNotEmpty)
            _row('Working Days', detail.workingDays.join(', ')),
          if (detail.studentCapacity != null)
            _row(
              'Student Capacity',
              '${detail.studentCapacity}',
            ),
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
          // 👇 NEW: Clickable plan row
          GestureDetector(
            onTap: () => _editSubscription(detail),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(
                  width: 130,
                  child: Text(
                    'Plan',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        detail.subscriptionPlan,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.edit, size: 12, color: AppColors.primary),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          if (detail.subscriptionStart != null)
            _row(
              'Start Date',
              DateFormat('MMM dd, yyyy').format(detail.subscriptionStart!),
            ),
          if (detail.subscriptionEnd != null)
            _row(
              'Expiry Date',
              DateFormat('MMM dd, yyyy').format(detail.subscriptionEnd!),
            ),
          if (detail.subscriptionEnd != null)
            _row(
              'Days Remaining',
              '${detail.subscriptionEnd!.difference(DateTime.now()).inDays} days',
            ),
        ],
      ),
    );
  }

 

  Widget _buildModulesSection(SchoolDetail detail) {
    final enabledCount =
        detail.modules.values.where((v) => v).length;

    return _section(
      title: 'Modules ($enabledCount/${detail.modules.length} enabled)',
      icon: Icons.tune,
      child: Column(
        children: detail.modules.entries
            .map(
              (e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        e.key.replaceAll('_', ' ').toUpperCase(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    Switch(
                      value: e.value,
                      onChanged: (v) => _toggleModule(e.key, v),
                      activeColor: AppColors.primary,
                    ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _section({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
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
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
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
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}