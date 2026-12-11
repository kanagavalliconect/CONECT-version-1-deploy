import 'package:flutter/material.dart';

class AdmissionDashboardData {
  final int totalApplications;
  final int submitted;
  final int underReview;
  final int documentsPending;
  final int approved;
  final int rejected;
  final int admitted;
  final int totalEnquiries;
  final int pendingEvaluations;
  final int upcomingInterviews;
  final List<AdmissionRecentApplication> recentApplications;

  const AdmissionDashboardData({
    this.totalApplications = 0,
    this.submitted = 0,
    this.underReview = 0,
    this.documentsPending = 0,
    this.approved = 0,
    this.rejected = 0,
    this.admitted = 0,
    this.totalEnquiries = 0,
    this.pendingEvaluations = 0,
    this.upcomingInterviews = 0,
    this.recentApplications = const [],
  });
}

class AdmissionRecentApplication {
  final String id;
  final String applicantName;
  final String applicationNumber;
  final String applyingFor;
  final String status;
  final DateTime? submittedAt;

  const AdmissionRecentApplication({
    required this.id,
    required this.applicantName,
    required this.applicationNumber,
    required this.applyingFor,
    required this.status,
    this.submittedAt,
  });
}

class AdmissionDashboardScreen extends StatefulWidget {
  final Future<AdmissionDashboardData> Function() loadDashboard;
  final String role;

  final VoidCallback? onEnquiriesTap;
  final VoidCallback? onApplicationsTap;
  final VoidCallback? onDocumentsTap;
  final VoidCallback? onAssignmentsTap;
  final VoidCallback? onEvaluationsTap;
  final VoidCallback? onInterviewsTap;
  final VoidCallback? onSettingsTap;
  final VoidCallback? onSeatsTap;
  final VoidCallback? onReportsTap;

  final ValueChanged<String>? onApplicationTap;

  const AdmissionDashboardScreen({
    super.key,
    required this.loadDashboard,
    required this.role,
    this.onEnquiriesTap,
    this.onApplicationsTap,
    this.onDocumentsTap,
    this.onAssignmentsTap,
    this.onEvaluationsTap,
    this.onInterviewsTap,
    this.onSettingsTap,
    this.onSeatsTap,
    this.onReportsTap,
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
    _dashboardFuture = widget.loadDashboard();
  }

  @override
  void didUpdateWidget(covariant AdmissionDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.loadDashboard != widget.loadDashboard) {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    final future = widget.loadDashboard();

    setState(() {
      _dashboardFuture = future;
    });

    try {
      await future;
    } catch (_) {
      // The FutureBuilder displays the error and retry option.
    }
  }

  bool get _isAdmin {
    final value = widget.role.toUpperCase();

    return value == 'ADMIN' ||
        value == 'SUPER_ADMIN' ||
        value == 'COLLEGE_ADMIN';
  }

  bool get _isTeacher {
    final value = widget.role.toUpperCase();

    return value == 'TEACHER' || value == 'COLLEGE_FACULTY';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: FutureBuilder<AdmissionDashboardData>(
            future: _dashboardFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              if (snapshot.hasError && !snapshot.hasData) {
                return _ErrorView(onRetry: _refresh);
              }

              if (!snapshot.hasData) {
                return _ErrorView(onRetry: _refresh);
              }

              final data = snapshot.data!;

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildHeader(),
                  const SizedBox(height: 22),
                  _buildStatistics(data),
                  const SizedBox(height: 24),
                  _buildStatusOverview(data),
                  const SizedBox(height: 24),
                  _buildQuickActions(),
                  const SizedBox(height: 24),
                  _buildRecentApplications(data),
                  const SizedBox(height: 24),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Admission Management',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF172033),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                _isAdmin
                    ? 'Manage admission activities'
                    : _isTeacher
                        ? 'Review your assigned applications'
                        : 'Track your admission application',
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _refresh,
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh),
        ),
      ],
    );
  }

  Widget _buildStatistics(AdmissionDashboardData data) {
    final cards = <_StatItem>[
      _StatItem(
        title: 'Applications',
        value: data.totalApplications,
        icon: Icons.assignment_outlined,
        color: const Color(0xFF4263EB),
      ),
      _StatItem(
        title: 'Enquiries',
        value: data.totalEnquiries,
        icon: Icons.question_answer_outlined,
        color: const Color(0xFF0C9B78),
      ),
      _StatItem(
        title: 'Pending Review',
        value: data.underReview,
        icon: Icons.pending_actions_outlined,
        color: const Color(0xFFE39B24),
      ),
      _StatItem(
        title: 'Admitted',
        value: data.admitted,
        icon: Icons.verified_outlined,
        color: const Color(0xFF159957),
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cards.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.65,
      ),
      itemBuilder: (context, index) {
        final item = cards[index];

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE9ECF2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(item.icon, color: item.color, size: 23),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.value.toString(),
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatusOverview(AdmissionDashboardData data) {
    final statuses = [
      _StatusItem('Submitted', data.submitted, const Color(0xFF4263EB)),
      _StatusItem('Under Review', data.underReview, const Color(0xFFE39B24)),
      _StatusItem(
        'Documents Pending',
        data.documentsPending,
        const Color(0xFF8B5CF6),
      ),
      _StatusItem('Approved', data.approved, const Color(0xFF159957)),
      _StatusItem('Rejected', data.rejected, const Color(0xFFE05252)),
      _StatusItem('Admitted', data.admitted, const Color(0xFF0C9B78)),
    ];

    return _SectionCard(
      title: 'Application Status',
      child: Column(
        children: statuses.map((item) {
          final total = data.totalApplications;
          final progress = total == 0
              ? 0.0
              : (item.value / total).clamp(0.0, 1.0).toDouble();

          return Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    Text(
                      item.value.toString(),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: const Color(0xFFEDF0F5),
                    valueColor: AlwaysStoppedAnimation<Color>(item.color),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildQuickActions() {
    final actions = <_ActionItem>[
      if (_isAdmin)
        _ActionItem(
          'Enquiries',
          Icons.question_answer_outlined,
          widget.onEnquiriesTap,
        ),
      _ActionItem(
        'Applications',
        Icons.assignment_outlined,
        widget.onApplicationsTap,
      ),
      _ActionItem(
        'Documents',
        Icons.folder_open_outlined,
        widget.onDocumentsTap,
      ),
      if (_isAdmin || _isTeacher)
        _ActionItem(
          'Assignments',
          Icons.person_add_alt_1_outlined,
          widget.onAssignmentsTap,
        ),
      if (_isAdmin || _isTeacher)
        _ActionItem(
          'Evaluations',
          Icons.fact_check_outlined,
          widget.onEvaluationsTap,
        ),
      _ActionItem(
        'Interviews',
        Icons.calendar_month_outlined,
        widget.onInterviewsTap,
      ),
      if (_isAdmin)
        _ActionItem(
          'Seat Capacity',
          Icons.event_seat_outlined,
          widget.onSeatsTap,
        ),
      if (_isAdmin)
        _ActionItem(
          'Admission Settings',
          Icons.settings_outlined,
          widget.onSettingsTap,
        ),
      if (_isAdmin)
        _ActionItem(
          'Reports',
          Icons.bar_chart_outlined,
          widget.onReportsTap,
        ),
    ];

    return _SectionCard(
      title: 'Admission Modules',
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: actions.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 14,
          crossAxisSpacing: 10,
          childAspectRatio: 0.95,
        ),
        itemBuilder: (context, index) {
          final item = actions[index];

          return InkWell(
            onTap: item.onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F8FC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFEDF0F5)),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    item.icon,
                    size: 25,
                    color: const Color(0xFF4263EB),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    item.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRecentApplications(AdmissionDashboardData data) {
    return _SectionCard(
      title: 'Recent Applications',
      trailing: TextButton(
        onPressed: widget.onApplicationsTap,
        child: const Text('View All'),
      ),
      child: data.recentApplications.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 25),
              child: Center(
                child: Text(
                  'No recent applications available',
                  style: TextStyle(color: Colors.black54),
                ),
              ),
            )
          : Column(
              children: data.recentApplications.map((application) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: widget.onApplicationTap == null
                      ? null
                      : () => widget.onApplicationTap!(application.id),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFE9EDFF),
                    child: Text(
                      application.applicantName.isEmpty
                          ? '?'
                          : application.applicantName[0].toUpperCase(),
                      style: const TextStyle(
                        color: Color(0xFF4263EB),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    application.applicantName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  subtitle: Text(
                    '${application.applicationNumber} • ${application.applyingFor}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: _StatusBadge(status: application.status),
                );
              }).toList(),
            ),
    );
  }
}

class _StatItem {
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
}

class _StatusItem {
  final String title;
  final int value;
  final Color color;

  const _StatusItem(this.title, this.value, this.color);
}

class _ActionItem {
  final String title;
  final IconData icon;
  final VoidCallback? onTap;

  const _ActionItem(this.title, this.icon, this.onTap);
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? trailing;

  const _SectionCard({
    required this.title,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE9ECF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  Color get _color {
    switch (status.toUpperCase()) {
      case 'APPROVED':
      case 'SELECTED':
      case 'ADMITTED':
        return const Color(0xFF159957);
      case 'REJECTED':
        return const Color(0xFFE05252);
      case 'SUBMITTED':
      case 'UNDER_REVIEW':
        return const Color(0xFF4263EB);
      case 'DOCUMENTS_PENDING':
      case 'FEE_PENDING':
        return const Color(0xFFE39B24);
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayStatus = status
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .map((word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: _color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        displayStatus,
        style: TextStyle(
          color: _color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorView({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 150),
        const Icon(
          Icons.cloud_off_outlined,
          size: 55,
          color: Colors.grey,
        ),
        const SizedBox(height: 15),
        const Center(
          child: Text(
            'Unable to load admission dashboard',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Try Again'),
          ),
        ),
      ],
    );
  }
}