
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_reports_provider.dart';
import '../../data/models/admission_report_model.dart';

class AdmissionReportsScreen extends ConsumerStatefulWidget {
  const AdmissionReportsScreen({super.key});

  @override
  ConsumerState<AdmissionReportsScreen> createState() =>
      _AdmissionReportsScreenState();
}

class _AdmissionReportsScreenState
    extends ConsumerState<AdmissionReportsScreen> {
  late final TextEditingController _yearController;

  @override
  void initState() {
    super.initState();
    _yearController = TextEditingController(
      text: _currentAcademicYear(),
    );
  }

  String _currentAcademicYear() {
    final now = DateTime.now();
    final startYear =
        now.month >= 6 ? now.year : now.year - 1;
    return '$startYear-${startYear + 1}';
  }

  void _refresh() {
    final year = _yearController.text.trim();
    if (year.isEmpty) return;

    ref.invalidate(admissionReportsProvider(year));
  }

  @override
  void dispose() {
    _yearController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final year = _yearController.text.trim();
    final report = ref.watch(admissionReportsProvider(year));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admission Reports'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _yearController,
                    decoration: const InputDecoration(
                      labelText: 'Academic Year',
                      hintText: '2026-2027',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.calendar_month),
                    ),
                    onSubmitted: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: () {
                    if (_yearController.text.trim().isEmpty) return;
                    setState(() {});
                  },
                  child: const Text('View'),
                ),
              ],
            ),
          ),
          Expanded(
            child: report.when(
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (error, stack) => _ErrorView(
                message: error.toString(),
                onRetry: _refresh,
              ),
              data: (data) => _ReportContent(data: data),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportContent extends StatelessWidget {
  final AdmissionReportsData data;

  const _ReportContent({required this.data});

  @override
  Widget build(BuildContext context) {
    final summary = data.summary;

    return RefreshIndicator(
      onRefresh: () async {
        // Refresh is handled by the parent screen's app-bar action.
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          _SectionTitle(
            title: 'Application Overview',
            subtitle: 'Overall admission activity',
          ),
          _MetricGrid(
            items: [
              _MetricItem(
                'Total Applications',
                summary.totalApplications.toString(),
                Icons.description_outlined,
              ),
              _MetricItem(
                'Submitted',
                summary.submittedApplications.toString(),
                Icons.send_outlined,
              ),
              _MetricItem(
                'Under Review',
                summary.underReviewApplications.toString(),
                Icons.rate_review_outlined,
              ),
              _MetricItem(
                'Admitted',
                summary.admittedApplications.toString(),
                Icons.verified_outlined,
              ),
              _MetricItem(
                'Selected',
                summary.selectedApplications.toString(),
                Icons.check_circle_outline,
              ),
              _MetricItem(
                'Rejected',
                summary.rejectedApplications.toString(),
                Icons.cancel_outlined,
              ),
              _MetricItem(
                'Waitlisted',
                summary.waitlistedApplications.toString(),
                Icons.hourglass_empty,
              ),
              _MetricItem(
                'Drafts',
                summary.draftApplications.toString(),
                Icons.edit_note,
              ),
            ],
          ),
          const SizedBox(height: 24),
          _SectionTitle(
            title: 'Application Status',
            subtitle: 'Applications grouped by current status',
          ),
          _StatusReportCard(statuses: data.statuses),
          const SizedBox(height: 24),
          _SectionTitle(
            title: 'Class-wise Report',
            subtitle: 'Applications compared with seat capacity',
          ),
          _ClassReportCard(classes: data.classes),
          const SizedBox(height: 24),
          _SectionTitle(
            title: 'Enquiry Conversion',
            subtitle: 'Enquiry follow-up performance',
          ),
          _EnquiryReportCard(report: data.enquiries),
          const SizedBox(height: 24),
          _SectionTitle(
            title: 'Document Verification',
            subtitle: 'Uploaded admission document status',
          ),
          _DocumentReportCard(report: data.documents),
          const SizedBox(height: 24),
          _SectionTitle(
            title: 'Admission Fee Summary',
            subtitle: 'Aggregated payment figures',
          ),
          _FeeReportCard(report: data.fees),
        ],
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _MetricItem {
  final String title;
  final String value;
  final IconData icon;

  const _MetricItem(this.title, this.value, this.icon);
}

class _MetricGrid extends StatelessWidget {
  final List<_MetricItem> items;

  const _MetricGrid({required this.items});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.65,
      ),
      itemBuilder: (context, index) {
        final item = items[index];

        return Card(
          elevation: 1,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(item.icon, size: 22),
                Text(
                  item.value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatusReportCard extends StatelessWidget {
  final List<AdmissionStatusReport> statuses;

  const _StatusReportCard({required this.statuses});

  @override
  Widget build(BuildContext context) {
    if (statuses.isEmpty) {
      return const _EmptyReport();
    }

    final total = statuses.fold<int>(
      0,
      (sum, item) => sum + item.count,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: statuses.map((item) {
            final percentage =
                total == 0 ? 0.0 : item.count / total;

            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.status.replaceAll('_', ' '),
                        ),
                      ),
                      Text(
                        '${item.count} (${(percentage * 100).toStringAsFixed(1)}%)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  LinearProgressIndicator(
                    value: percentage.clamp(0.0, 1.0),
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(10),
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

class _ClassReportCard extends StatelessWidget {
  final List<AdmissionClassReport> classes;

  const _ClassReportCard({required this.classes});

  @override
  Widget build(BuildContext context) {
    if (classes.isEmpty) return const _EmptyReport();

    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Class')),
            DataColumn(label: Text('Applications')),
            DataColumn(label: Text('Selected')),
            DataColumn(label: Text('Admitted')),
            DataColumn(label: Text('Capacity')),
          ],
          rows: classes.map((item) {
            return DataRow(
              cells: [
                DataCell(Text(item.className)),
                DataCell(Text(item.applications.toString())),
                DataCell(Text(item.selected.toString())),
                DataCell(Text(item.admitted.toString())),
                DataCell(Text(item.capacity.toString())),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _EnquiryReportCard extends StatelessWidget {
  final AdmissionEnquiryReport report;

  const _EnquiryReportCard({required this.report});

  @override
  Widget build(BuildContext context) {
    return _SimpleCountCard(
      items: {
        'Total Enquiries': report.total,
        'New': report.newEnquiries,
        'Contacted': report.contacted,
        'Follow-up': report.followUp,
        'Converted': report.converted,
        'Closed': report.closed,
      },
    );
  }
}

class _DocumentReportCard extends StatelessWidget {
  final AdmissionDocumentReport report;

  const _DocumentReportCard({required this.report});

  @override
  Widget build(BuildContext context) {
    return _SimpleCountCard(
      items: {
        'Total Documents': report.total,
        'Pending': report.pending,
        'Verified': report.verified,
        'Rejected': report.rejected,
        'Re-upload Required': report.reuploadRequired,
      },
    );
  }
}

class _SimpleCountCard extends StatelessWidget {
  final Map<String, int> items;

  const _SimpleCountCard({required this.items});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: items.entries.map((entry) {
          return ListTile(
            dense: true,
            title: Text(entry.key),
            trailing: Text(
              entry.value.toString(),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _FeeReportCard extends StatelessWidget {
  final AdmissionFeeReport report;

  const _FeeReportCard({required this.report});

  String _currency(double value) {
    return '₹${value.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          ListTile(
            title: const Text('Total Amount'),
            trailing: Text(_currency(report.totalAmount)),
          ),
          ListTile(
            title: const Text('Collected Amount'),
            trailing: Text(
              _currency(report.collectedAmount),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          ListTile(
            title: const Text('Pending Amount'),
            trailing: Text(_currency(report.pendingAmount)),
          ),
          ListTile(
            title: const Text('Failed Amount'),
            trailing: Text(_currency(report.failedAmount)),
          ),
          const Divider(height: 1),
          ListTile(
            title: const Text('Successful Payments'),
            trailing: Text(report.successfulPayments.toString()),
          ),
          ListTile(
            title: const Text('Pending Payments'),
            trailing: Text(report.pendingPayments.toString()),
          ),
        ],
      ),
    );
  }
}

class _EmptyReport extends StatelessWidget {
  const _EmptyReport();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Text('No report data available.'),
        ),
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
            const Icon(
              Icons.error_outline,
              size: 42,
              color: Colors.red,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load admission reports',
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
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
