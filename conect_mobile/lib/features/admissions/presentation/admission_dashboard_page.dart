import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/admissions_provider.dart';

class AdmissionDashboardPage extends ConsumerWidget {
  const AdmissionDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboardAsync = ref.watch(admissionDashboardProvider);

    return dashboardAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(),
      ),
      error: (error, stackTrace) => _ErrorView(
        message: error.toString(),
        onRetry: () => ref.invalidate(admissionDashboardProvider),
      ),
      data: (data) {
        final counts = _extractCounts(data);
        final applications = _extractApplications(data);

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(admissionDashboardProvider);
            await ref.read(admissionDashboardProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Admission Overview',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.55,
                children: [
                  _CountCard(
                    title: 'Total Applications',
                    count: counts['total'] ?? 0,
                    icon: Icons.people_alt_outlined,
                    color: Colors.blue,
                  ),
                  _CountCard(
                    title: 'Pending',
                    count: counts['pending'] ?? 0,
                    icon: Icons.hourglass_empty,
                    color: Colors.orange,
                  ),
                  _CountCard(
                    title: 'Under Review',
                    count: counts['underReview'] ?? 0,
                    icon: Icons.rate_review_outlined,
                    color: Colors.purple,
                  ),
                  _CountCard(
                    title: 'Approved',
                    count: counts['approved'] ?? 0,
                    icon: Icons.check_circle_outline,
                    color: Colors.green,
                  ),
                  _CountCard(
                    title: 'Admitted',
                    count: counts['admitted'] ?? 0,
                    icon: Icons.school_outlined,
                    color: Colors.teal,
                  ),
                  _CountCard(
                    title: 'Rejected',
                    count: counts['rejected'] ?? 0,
                    icon: Icons.cancel_outlined,
                    color: Colors.red,
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Recent Applications',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        context.pushNamed('admission-applications'),
                    child: const Text('View All'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (applications.isEmpty)
                const _EmptyApplications()
              else
                ...applications.take(10).map(
                      (application) => _ApplicationCard(
                        application: application,
                        onTap: () {
                          final id = application['id']?.toString();

                          if (id == null || id.isEmpty) return;

                          context.pushNamed(
                            'admission-details',
                            pathParameters: {'id': id},
                          );
                        },
                      ),
                    ),
            ],
          ),
        );
      },
    );
  }

  Map<String, int> _extractCounts(Map<String, dynamic> data) {
    final source = data['counts'] is Map
        ? Map<String, dynamic>.from(data['counts'] as Map)
        : data;

    int readCount(List<String> keys) {
      for (final key in keys) {
        final value = source[key];

        if (value is num) return value.toInt();
        if (value != null) {
          return int.tryParse(value.toString()) ?? 0;
        }
      }
      return 0;
    }

    return {
      'total': readCount(['total', 'totalApplications', 'totalCount']),
      'pending': readCount([
        'pendingApplications',
        'pending',
        'pendingCount',
      ]),
      'underReview': readCount([
        'underReviewApplications',
        'underReview',
        'under_review',
        'underReviewCount',
      ]),
      'approved': readCount([
        'approvedApplications',
        'approved',
        'approvedCount',
      ]),
      'admitted': readCount([
        'admittedStudents',
        'admitted',
        'admittedCount',
      ]),
      'rejected': readCount([
        'rejectedApplications',
        'rejected',
        'rejectedCount',
      ]),
    };
  }

  List<Map<String, dynamic>> _extractApplications(
    Map<String, dynamic> data,
  ) {
    final value =
        data['recentApplications'] ?? data['recent'] ?? data['applications'];

    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}

class _CountCard extends StatelessWidget {
  final String title;
  final int count;
  final IconData icon;
  final Color color;

  const _CountCard({
    required this.title,
    required this.count,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: 26),
            Text(
              count.toString(),
              style: const TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ApplicationCard extends StatelessWidget {
  final Map<String, dynamic> application;
  final VoidCallback onTap;

  const _ApplicationCard({
    required this.application,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final firstName = application['firstName']?.toString() ?? '';
    final lastName = application['lastName']?.toString() ?? '';
    final fullName = '$firstName $lastName'.trim();

    final name = fullName.isEmpty
        ? application['studentName']?.toString() ?? 'Unnamed Student'
        : fullName;

    final applicationNo = application['applicationNo']?.toString() ??
        application['applicationNumber']?.toString() ??
        'Application';

    final applyingClass = application['applyingClass']?.toString() ?? '';
    final status = application['status']?.toString() ?? 'PENDING';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          child: Text(
            name.isNotEmpty ? name[0].toUpperCase() : 'S',
          ),
        ),
        title: Text(
          name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '$applicationNo${applyingClass.isNotEmpty ? ' • Class $applyingClass' : ''}',
        ),
        trailing: _StatusBadge(status: status),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final normalized = status.toUpperCase();

    final Color color;

    switch (normalized) {
      case 'APPROVED':
        color = Colors.green;
        break;
      case 'ADMITTED':
        color = Colors.teal;
        break;
      case 'REJECTED':
        color = Colors.red;
        break;
      case 'UNDER_REVIEW':
        color = Colors.purple;
        break;
      default:
        color = Colors.orange;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        normalized.replaceAll('_', ' '),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _EmptyApplications extends StatelessWidget {
  const _EmptyApplications();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 35),
      child: Column(
        children: [
          Icon(Icons.school_outlined, size: 45, color: Colors.grey),
          SizedBox(height: 10),
          Text(
            'No admission applications yet',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 42),
            const SizedBox(height: 12),
            const Text(
              'Unable to load admission dashboard',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
