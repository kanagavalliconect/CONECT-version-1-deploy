
import 'package:flutter/material.dart';

class AdmissionDashboardData {
  final int totalApplications;
  final int pendingApplications;
  final int admittedStudents;
  final int totalEnquiries;
  final int selectedApplications;
  final int rejectedApplications;
  final int waitlistedApplications;
  final int documentsPending;
  final int interviewsScheduled;
  final int availableSeats;
  final int totalSeats;
  final List<AdmissionRecentApplication> recentApplications;

  const AdmissionDashboardData({
    this.totalApplications = 0,
    this.pendingApplications = 0,
    this.admittedStudents = 0,
    this.totalEnquiries = 0,
    this.selectedApplications = 0,
    this.rejectedApplications = 0,
    this.waitlistedApplications = 0,
    this.documentsPending = 0,
    this.interviewsScheduled = 0,
    this.availableSeats = 0,
    this.totalSeats = 0,
    this.recentApplications = const [],
  });

  factory AdmissionDashboardData.fromJson(Map<String, dynamic> json) {
    final recent = json['recentApplications'];

    return AdmissionDashboardData(
      totalApplications: _toInt(json['totalApplications']),
      pendingApplications: _toInt(json['pendingApplications']),
      admittedStudents: _toInt(json['admittedStudents']),
      totalEnquiries: _toInt(json['totalEnquiries']),
      selectedApplications: _toInt(json['selectedApplications']),
      rejectedApplications: _toInt(json['rejectedApplications']),
      waitlistedApplications: _toInt(json['waitlistedApplications']),
      documentsPending: _toInt(json['documentsPending']),
      interviewsScheduled: _toInt(json['interviewsScheduled']),
      availableSeats: _toInt(json['availableSeats']),
      totalSeats: _toInt(json['totalSeats']),
      recentApplications: recent is List
          ? recent
              .whereType<Map>()
              .map((e) => AdmissionRecentApplication.fromJson(
                    Map<String, dynamic>.from(e),
                  ))
              .toList()
          : const [],
    );
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class AdmissionRecentApplication {
  final String id;
  final String applicationNo;
  final String studentName;
  final String course;
  final String status;
  final String date;

  const AdmissionRecentApplication({
    required this.id,
    required this.applicationNo,
    required this.studentName,
    required this.course,
    required this.status,
    required this.date,
  });

  factory AdmissionRecentApplication.fromJson(Map<String, dynamic> json) {
    return AdmissionRecentApplication(
      id: json['id']?.toString() ?? '',
      applicationNo: json['applicationNo']?.toString() ?? '-',
      studentName: [
        json['firstName'],
        json['lastName'],
      ].where((e) => e != null && e.toString().trim().isNotEmpty).join(' '),
      course: json['courseName']?.toString() ??
          json['applyingClass']?.toString() ??
          '-',
      status: json['status']?.toString() ?? 'SUBMITTED',
      date: json['createdAt']?.toString() ?? '',
    );
  }
}

class AdmissionDashboardScreen extends StatefulWidget {
  final Future<AdmissionDashboardData> Function() loadDashboard;
  final ValueChanged<String>? onNavigate;
  final ValueChanged<String>? onApplicationTap;

  const AdmissionDashboardScreen({
    super.key,
    required this.loadDashboard,
    this.onNavigate,
    this.onApplicationTap,
  });

  @override
  State<AdmissionDashboardScreen> createState() =>
      _AdmissionDashboardScreenState();
}

class _AdmissionDashboardScreenState
    extends State<AdmissionDashboardScreen> {
  late Future<AdmissionDashboardData> _dashboardFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _dashboardFuture = widget.loadDashboard();
  }

  Future<void> _refresh() async {
    setState(_load);
    await _dashboardFuture;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: FutureBuilder<AdmissionDashboardData>(
            future: _dashboardFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              if (snapshot.hasError) {
                return _ErrorView(
                  message: snapshot.error.toString(),
                  onRetry: () => setState(_load),
                );
              }

              final data = snapshot.data ??
                  const AdmissionDashboardData();

              return _DashboardContent(
                data: data,
                onNavigate: widget.onNavigate,
                onApplicationTap: widget.onApplicationTap,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  final AdmissionDashboardData data;
  final ValueChanged<String>? onNavigate;
  final ValueChanged<String>? onApplicationTap;

  const _DashboardContent({
    required this.data,
    this.onNavigate,
    this.onApplicationTap,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 850;

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _Header(onRefresh: () {}),
            const SizedBox(height: 22),
            _WelcomeCard(data: data),
            const SizedBox(height: 24),
            const _SectionTitle(
              title: 'Admission Overview',
              subtitle: 'Track your institution admission activity',
            ),
            const SizedBox(height: 14),
            _StatsGrid(data: data, wide: wide),
            const SizedBox(height: 26),
            const _SectionTitle(
              title: 'Application Status',
              subtitle: 'Current application progress',
            ),
            const SizedBox(height: 14),
            _StatusCard(data: data),
            const SizedBox(height: 26),
            const _SectionTitle(
              title: 'Admission Management',
              subtitle: 'Manage all admission activities',
            ),
            const SizedBox(height: 14),
            _ManagementGrid(
              wide: wide,
              onNavigate: onNavigate,
            ),
            const SizedBox(height: 26),
            const _SectionTitle(
              title: 'Recent Applications',
              subtitle: 'Latest submitted applications',
            ),
            const SizedBox(height: 14),
            _RecentApplications(
              applications: data.recentApplications,
              onTap: onApplicationTap,
            ),
            const SizedBox(height: 26),
            _SeatCapacityCard(data: data),
            const SizedBox(height: 30),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  final VoidCallback onRefresh;

  const _Header({required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Admission Management',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 5),
              Text(
                'Manage applications, students and admissions',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.grey.shade600,
                    ),
              ),
            ],
          ),
        ),
        IconButton.filledTonal(
          onPressed: onRefresh,
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh',
        ),
      ],
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  final AdmissionDashboardData data;

  const _WelcomeCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF283593), Color(0xFF3949AB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Admission Dashboard',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 9),
                Text(
                  'Monitor enquiries, applications, document verification '
                  'and student enrolments from one place.',
                  style: TextStyle(
                    color: Colors.white70,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const Icon(
            Icons.school_rounded,
            color: Colors.white,
            size: 58,
          ),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  final AdmissionDashboardData data;
  final bool wide;

  const _StatsGrid({
    required this.data,
    required this.wide,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      _StatItem(
        title: 'Total Applications',
        value: data.totalApplications,
        icon: Icons.description_outlined,
        color: const Color(0xFF3949AB),
      ),
      _StatItem(
        title: 'Pending Applications',
        value: data.pendingApplications,
        icon: Icons.pending_actions,
        color: const Color(0xFFEF8C22),
      ),
      _StatItem(
        title: 'Admitted Students',
        value: data.admittedStudents,
        icon: Icons.school_outlined,
        color: const Color(0xFF21966B),
      ),
      _StatItem(
        title: 'Total Enquiries',
        value: data.totalEnquiries,
        icon: Icons.contact_phone_outlined,
        color: const Color(0xFF8E55B7),
      ),
      _StatItem(
        title: 'Documents Pending',
        value: data.documentsPending,
        icon: Icons.folder_open_outlined,
        color: const Color(0xFFCF5361),
      ),
      _StatItem(
        title: 'Interviews Scheduled',
        value: data.interviewsScheduled,
        icon: Icons.event_available_outlined,
        color: const Color(0xFF008C9E),
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: wide ? 3 : 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 118,
      ),
      itemBuilder: (context, index) => items[index],
    );
  }
}

class _StatItem extends StatelessWidget {
  final String title;
  final int value;
  final IconData icon;
  final Color color;

  const _StatItem({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              height: 43,
              width: 43,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value.toString(),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey.shade600,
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
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionTitle({
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey.shade600,
              ),
        ),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  final AdmissionDashboardData data;

  const _StatusCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final statuses = [
      ('Selected', data.selectedApplications, const Color(0xFF21966B)),
      ('Waitlisted', data.waitlistedApplications, const Color(0xFFEF8C22)),
      ('Rejected', data.rejectedApplications, const Color(0xFFCF5361)),
      ('Pending', data.pendingApplications, const Color(0xFF3949AB)),
    ];

    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: statuses.map((status) {
            final fraction = data.totalApplications == 0
                ? 0.0
                : (status.$2 / data.totalApplications).clamp(0.0, 1.0);

            return Padding(
              padding: const EdgeInsets.only(bottom: 17),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(status.$1)),
                      Text(
                        status.$2.toString(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: fraction,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(10),
                    color: status.$3,
                    backgroundColor: status.$3.withValues(alpha: 0.12),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _ManagementGrid extends StatelessWidget {
  final bool wide;
  final ValueChanged<String>? onNavigate;

  const _ManagementGrid({
    required this.wide,
    this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final actions = [
      _ManagementItem(
        'Admission Enquiries',
        Icons.contact_mail_outlined,
        'enquiries',
        const Color(0xFF3949AB),
      ),
      _ManagementItem(
        'Applications',
        Icons.assignment_outlined,
        'applications',
        const Color(0xFF008C9E),
      ),
      _ManagementItem(
        'Application Documents',
        Icons.folder_copy_outlined,
        'documents',
        const Color(0xFF8E55B7),
      ),
      _ManagementItem(
        'Teacher Assignments',
        Icons.assignment_ind_outlined,
        'assignments',
        const Color(0xFF21966B),
      ),
      _ManagementItem(
        'Evaluations',
        Icons.fact_check_outlined,
        'evaluations',
        const Color(0xFFEF8C22),
      ),
      _ManagementItem(
        'Interview Schedule',
        Icons.calendar_month_outlined,
        'interviews',
        const Color(0xFFCF5361),
      ),
      _ManagementItem(
        'Admission Settings',
        Icons.settings_outlined,
        'settings',
        const Color(0xFF607D8B),
      ),
      _ManagementItem(
        'Seat Capacity',
        Icons.event_seat_outlined,
        'seats',
        const Color(0xFF795548),
      ),
      _ManagementItem(
        'Admission Reports',
        Icons.analytics_outlined,
        'reports',
        const Color(0xFF5C6BC0),
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: actions.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: wide ? 3 : 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 112,
      ),
      itemBuilder: (context, index) {
        final item = actions[index];

        return InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () => onNavigate?.call(item.route),
          child: Card(
            elevation: 0,
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            child: Padding(
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(item.icon, color: item.color, size: 27),
                  const Spacer(),
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ManagementItem {
  final String title;
  final IconData icon;
  final String route;
  final Color color;

  const _ManagementItem(
    this.title,
    this.icon,
    this.route,
    this.color,
  );
}

class _RecentApplications extends StatelessWidget {
  final List<AdmissionRecentApplication> applications;
  final ValueChanged<String>? onTap;

  const _RecentApplications({
    required this.applications,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (applications.isEmpty) {
      return const Card(
        elevation: 0,
        child: Padding(
          padding: EdgeInsets.all(25),
          child: Center(
            child: Text('No recent applications available'),
          ),
        ),
      );
    }

    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        children: applications.take(8).map((application) {
          return ListTile(
            onTap: () => onTap?.call(application.id),
            leading: CircleAvatar(
              child: Text(
                application.studentName.isEmpty
                    ? '?'
                    : application.studentName[0].toUpperCase(),
              ),
            ),
            title: Text(
              application.studentName.isEmpty
                  ? 'Applicant'
                  : application.studentName,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              '${application.applicationNo} • ${application.course}',
            ),
            trailing: _StatusChip(status: application.status),
          );
        }).toList(),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final normalized = status.toUpperCase();

    Color color;
    switch (normalized) {
      case 'ADMITTED':
      case 'APPROVED':
      case 'SELECTED':
        color = const Color(0xFF21966B);
        break;
      case 'REJECTED':
        color = const Color(0xFFCF5361);
        break;
      case 'WAITLISTED':
        color = const Color(0xFFEF8C22);
        break;
      default:
        color = const Color(0xFF3949AB);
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

class _SeatCapacityCard extends StatelessWidget {
  final AdmissionDashboardData data;

  const _SeatCapacityCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final occupied = (data.totalSeats - data.availableSeats)
        .clamp(0, data.totalSeats);
    final fraction = data.totalSeats == 0
        ? 0.0
        : (occupied / data.totalSeats).clamp(0.0, 1.0);

    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Seat Capacity Overview',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _SeatValue(
                  label: 'Total Seats',
                  value: data.totalSeats,
                ),
                _SeatValue(
                  label: 'Occupied',
                  value: occupied,
                ),
                _SeatValue(
                  label: 'Available',
                  value: data.availableSeats,
                ),
              ],
            ),
            const SizedBox(height: 17),
            LinearProgressIndicator(
              value: fraction,
              minHeight: 10,
              borderRadius: BorderRadius.circular(10),
              color: const Color(0xFF21966B),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeatValue extends StatelessWidget {
  final String label;
  final int value;

  const _SeatValue({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value.toString(),
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey.shade600,
            fontSize: 12,
          ),
        ),
      ],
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
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load admission dashboard',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
