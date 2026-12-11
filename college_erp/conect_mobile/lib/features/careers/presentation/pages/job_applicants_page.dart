import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/careers_provider.dart';

/// College-admin view of applicants for a single job post.
/// Real data via GET /careers/:id/applications.
class JobApplicantsPage extends ConsumerStatefulWidget {
  final String jobId;
  final String? collegeId;
  const JobApplicantsPage({super.key, required this.jobId, this.collegeId});

  @override
  ConsumerState<JobApplicantsPage> createState() =>
      _JobApplicantsPageState();
}

class _JobApplicantsPageState extends ConsumerState<JobApplicantsPage> {
  late Future<List<JobApplicant>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<JobApplicant>> _load() =>
      ref.read(careersProvider(widget.collegeId).notifier).getApplicants(widget.jobId);

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    await next;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('Applicants',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<JobApplicant>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary));
            }
            final list = snapshot.data ?? const [];
            if (list.isEmpty) return _empty();
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              itemCount: list.length,
              itemBuilder: (_, i) => _card(list[i]),
            );
          },
        ),
      ),
    );
  }

  Widget _card(JobApplicant a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.primary.withOpacity(0.12),
                child: Text(
                  a.applicantName.isNotEmpty
                      ? a.applicantName[0].toUpperCase()
                      : 'A',
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w900,
                      fontSize: 16),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.applicantName,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: 2),
                    Text(a.applicantEmail,
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textMuted)),
                  ],
                ),
              ),
              _statusPill(a.status),
            ],
          ),
          const SizedBox(height: 12),
          if (a.applicantPhone != null && a.applicantPhone!.isNotEmpty)
            _info(Icons.phone_rounded, a.applicantPhone!),
          if (a.experience != null && a.experience!.isNotEmpty)
            _info(Icons.work_history_rounded, a.experience!),
          if (a.linkedin != null && a.linkedin!.isNotEmpty)
            _info(Icons.link_rounded, a.linkedin!),
          if (a.resumeUrl != null && a.resumeUrl!.isNotEmpty)
            _info(Icons.attach_file_rounded, 'Resume attached'),
          const SizedBox(height: 6),
          Text('Applied ${_date(a.createdAt)}',
              style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted)),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _statusPill(String status) {
    final color = status == 'PENDING'
        ? AppColors.warning
        : status == 'ACCEPTED'
            ? AppColors.success
            : AppColors.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status,
          style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: color)),
    );
  }

  String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Widget _empty() {
    return ListView(
      padding: const EdgeInsets.all(28),
      children: [
        const SizedBox(height: 60),
        const Icon(Icons.groups_outlined, size: 46, color: AppColors.textMuted),
        const SizedBox(height: 14),
        const Text('No applicants yet',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
        const SizedBox(height: 6),
        const Text('Applicants who applied to this post appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted)),
      ],
    );
  }
}