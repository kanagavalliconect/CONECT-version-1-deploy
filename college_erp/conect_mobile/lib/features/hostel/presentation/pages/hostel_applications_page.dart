import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';
import '../widgets/hostel_premium_widgets.dart';

class HostelApplicationsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const HostelApplicationsPage({super.key, this.collegeId});

  @override
  ConsumerState<HostelApplicationsPage> createState() => _HostelApplicationsPageState();
}

class _HostelApplicationsPageState extends ConsumerState<HostelApplicationsPage> {
  String _statusFilter = 'PENDING';

  static const _filters = [
    ('PENDING', 'Pending'),
    ('APPROVED', 'Approved'),
    ('REJECTED', 'Rejected'),
  ];

  @override
  Widget build(BuildContext context) {
    final appsAsync = ref.watch(hostelApplicationsProvider);
    final myAppAsync = ref.watch(myHostelApplicationProvider);

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
            pinned: true,
            elevation: 0,
            scrolledUnderElevation: 0,
            automaticallyImplyLeading: false,
            flexibleSpace: Container(
              decoration: const BoxDecoration(
                gradient: AppColors.primaryGradient,
              ),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white, size: 18),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: const Text('Hostel Applications',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                    letterSpacing: 0.2)),
          ),
          SliverToBoxAdapter(child: _myApplicationCard(myAppAsync.value)),
          SliverToBoxAdapter(child: _filterBar()),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            sliver: appsAsync.when(
              data: (apps) => apps.isEmpty
                  ? SliverFillRemaining(
                      hasScrollBody: false,
                      child: HEmptyState(
                        icon: Icons.description_rounded,
                        title: 'No applications yet',
                        message: 'Students will appear here when they apply for hostel',
                        action: null,
                      ),
                    )
                  : SliverPadding(
                      padding: const EdgeInsets.only(bottom: 100),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (ctx, i) => _applicationCard(apps[i]),
                          childCount: apps.length,
                        ),
                      ),
                    ),
              loading: () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              ),
              error: (e, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: HErrorState(
                  message: e.toString().replaceAll('Exception: ', ''),
                  onRetry: () => ref.read(hostelApplicationsProvider.notifier).load(
                    overrideCollegeId: widget.collegeId,
                    status: _statusFilter,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _myApplicationCard(HostelApplication? app) {
    if (app == null || app.isPending == false) return const SizedBox.shrink();
    return HPremiumCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.warning.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.pending_actions_rounded, color: AppColors.warning, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Your Application',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.warning)),
                    const SizedBox(height: 4),
                    Text('Hostel Type: ${app.hostelType == 'BOYS' ? 'Boys' : 'Girls'}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('Status: Pending Review',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.warning,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('PENDING',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterBar() {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (ctx, i) {
          final f = _filters[i];
          final active = _statusFilter == f.$1;
          return GestureDetector(
            onTap: () {
              setState(() => _statusFilter = f.$1);
              ref.read(hostelApplicationsProvider.notifier).load(
                overrideCollegeId: widget.collegeId,
                status: _statusFilter,
              );
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                gradient: active ? AppColors.primaryGradient : null,
                color: active ? null : AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: active ? AppColors.primary : AppColors.border),
                boxShadow: active
                    ? [
                        BoxShadow(
                            color: AppColors.primary.withOpacity(0.28),
                            blurRadius: 10,
                            offset: const Offset(0, 4)),
                      ]
                    : null,
              ),
              child: Text(f.$2,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : AppColors.textPrimary)),
            ),
          );
        },
      ),
    );
  }

  Widget _applicationCard(HostelApplication a) {
    final statusColor = hStatusColor(a.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: HPremiumCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Icon(
                    a.isPending ? Icons.pending_actions_rounded :
                    a.isApproved ? Icons.check_circle_rounded : Icons.cancel_rounded,
                    color: statusColor, size: 24,
                  ),
                ),
              ),
              title: Text(a.studentName,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Text('${a.studentAdmissionNo}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      HChip(
                        label: a.hostelType == 'BOYS' ? 'Boys Hostel' : 'Girls Hostel',
                        color: AppColors.accent,
                      ),
                      if (a.hostelName != null) ...[
                        const SizedBox(width: 10),
                        Text('Prefers: ${a.hostelName}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(a.status.toUpperCase(),
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: statusColor)),
                  ),
                ],
              ),
              trailing: a.isPending && _canReview()
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.check_rounded, color: AppColors.success, size: 24),
                          onPressed: () => _review(a.id, 'APPROVED'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: AppColors.danger, size: 24),
                          onPressed: () => _review(a.id, 'REJECTED'),
                        ),
                      ],
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  bool _canReview() {
    final user = ref.read(authProvider).user;
    return user?.role == 'SUPER_ADMIN' || user?.role == 'COLLEGE_ADMIN';
  }

  Future<void> _review(String id, String status) async {
    final remarksCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: (status == 'APPROVED' ? AppColors.success : AppColors.danger).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(status == 'APPROVED' ? Icons.check_rounded : Icons.close_rounded,
                      color: status == 'APPROVED' ? AppColors.success : AppColors.danger, size: 24),
                ),
                const SizedBox(height: 16),
                Text(status == 'APPROVED' ? 'Approve Application' : 'Reject Application',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                const SizedBox(height: 16),
                HTextField(
                  controller: remarksCtrl,
                  label: 'Remarks',
                  hint: status == 'REJECTED' ? 'Reason for rejection' : 'Optional remarks',
                  maxLines: 2,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: HPrimaryButton(
                        text: 'Cancel',
                        onPressed: () => Navigator.pop(context, false),
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: HPrimaryButton(
                        text: 'Submit',
                        onPressed: () => Navigator.pop(context, true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(hostelApplicationsProvider.notifier).review(
        id,
        status: status,
        remarks: remarksCtrl.text.trim().isEmpty ? null : remarksCtrl.text.trim(),
        overrideCollegeId: widget.collegeId,
      );
      if (mounted) _snack('Application $status');
    } catch (e) {
      if (mounted) _snack('Error: $e');
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
}
