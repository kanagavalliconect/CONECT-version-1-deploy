
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'student_admission_provider.dart';

class StudentAdmissionPage extends ConsumerWidget {
  const StudentAdmissionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final admissionAsync = ref.watch(studentAdmissionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admission Tracking'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(studentAdmissionProvider),
          ),
        ],
      ),
      body: admissionAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => _ErrorView(
          message: error.toString(),
          onRetry: () => ref.invalidate(studentAdmissionProvider),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () async {
            await ref.refresh(studentAdmissionProvider.future);
          },
          child: _AdmissionContent(data: data),
        ),
      ),
    );
  }
}

class _AdmissionContent extends StatelessWidget {
  final Map<String, dynamic> data;

  const _AdmissionContent({required this.data});

  Map<String, dynamic> get application {
    final value = data['application'];
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  @override
  Widget build(BuildContext context) {
    final app = application;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        _ApplicationHeader(application: app),
        const SizedBox(height: 16),

        _StatusCard(status: app['status']?.toString() ?? 'UNKNOWN'),
        const SizedBox(height: 16),

        _SectionCard(
          title: 'Application Details',
          icon: Icons.assignment_outlined,
          child: Column(
            children: [
              _DetailRow('Application Number',
                  app['applicationNo']),
              _DetailRow('Applicant Name', app['applicantName']),
              _DetailRow('Academic Year', app['academicYear']),
              _DetailRow('Applying Class', app['applyingClass']),
              _DetailRow('Section', app['applyingSection']),
              _DetailRow('Course', app['courseName']),
              _DetailRow('Department', app['department']),
              _DetailRow('Submitted On', _formatDate(app['submittedAt'])),
              _DetailRow('Reviewed On', _formatDate(app['reviewedAt'])),
              _DetailRow('Admitted On', _formatDate(app['admittedAt'])),
            ],
          ),
        ),

        const SizedBox(height: 16),

        _SectionCard(
          title: 'Application Documents',
          icon: Icons.folder_outlined,
          child: _DataList(
            items: data['documents'],
            emptyMessage: 'No documents available.',
            builder: (item) => _ListTileCard(
              icon: Icons.description_outlined,
              title: _firstValue(item, [
                'documentName',
                'documentType',
                'name',
                'type',
              ], 'Document'),
              subtitle: _firstValue(item, [
                'status',
                'verificationStatus',
                'remarks',
              ], 'Status not available'),
            ),
          ),
        ),

        const SizedBox(height: 16),

        _SectionCard(
          title: 'Interviews',
          icon: Icons.people_outline,
          child: _DataList(
            items: data['interviews'],
            emptyMessage: 'No interviews scheduled.',
            builder: (item) => _ListTileCard(
              icon: Icons.event_outlined,
              title: _firstValue(item, [
                'title',
                'interviewType',
                'type',
              ], 'Interview'),
              subtitle: [
                _firstValue(item, [
                  'scheduledAt',
                  'interviewDate',
                  'date',
                ], ''),
                _firstValue(item, [
                  'status',
                  'result',
                ], ''),
              ].where((value) => value.isNotEmpty).join(' • '),
            ),
          ),
        ),

        const SizedBox(height: 16),

        _SectionCard(
          title: 'Evaluations',
          icon: Icons.fact_check_outlined,
          child: _DataList(
            items: data['evaluations'],
            emptyMessage: 'No evaluations available.',
            builder: (item) => _ListTileCard(
              icon: Icons.grade_outlined,
              title: _firstValue(item, [
                'type',
                'evaluationType',
                'title',
              ], 'Evaluation'),
              subtitle: [
                _firstValue(item, ['decision', 'result'], ''),
                _firstValue(item, ['remarks', 'comments'], ''),
              ].where((value) => value.isNotEmpty).join(' • '),
            ),
          ),
        ),

        const SizedBox(height: 16),

        _SectionCard(
          title: 'Admission Fee',
          icon: Icons.payments_outlined,
          child: _AdmissionFeeCard(
            fee: data['admissionFee'],
          ),
        ),

        const SizedBox(height: 16),

        _SectionCard(
          title: 'Admission History',
          icon: Icons.history,
          child: _DataList(
            items: data['history'],
            emptyMessage: 'No admission history available.',
            builder: (item) => _ListTileCard(
              icon: Icons.timeline,
              title: _firstValue(item, [
                'action',
                'toStatus',
              ], 'Status update'),
              subtitle: [
                _firstValue(item, ['remarks'], ''),
                _formatDate(item['createdAt']),
              ].where((value) => value.isNotEmpty).join(' • '),
            ),
          ),
        ),

        const SizedBox(height: 24),
        const Center(
          child: Text(
            'Admission information is updated by your institution.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

// ======================================================
// APPLICATION HEADER
// ======================================================

class _ApplicationHeader extends StatelessWidget {
  final Map<String, dynamic> application;

  const _ApplicationHeader({required this.application});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Theme.of(context).colorScheme.primary,
            Theme.of(context).colorScheme.primary.withOpacity(0.75),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.school_rounded,
            color: Colors.white,
            size: 32,
          ),
          const SizedBox(height: 12),
          const Text(
            'My Admission',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            application['applicantName']?.toString() ??
                'Admission Applicant',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Application No: ${application['applicationNo'] ?? '-'}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// STATUS CARD
// ======================================================

class _StatusCard extends StatelessWidget {
  final String status;

  const _StatusCard({required this.status});

  Color _statusColor() {
    switch (status.toUpperCase()) {
      case 'ADMITTED':
      case 'APPROVED':
      case 'DOCUMENTS_VERIFIED':
        return Colors.green;
      case 'REJECTED':
        return Colors.red;
      case 'WAITLISTED':
      case 'DOCUMENTS_PENDING':
      case 'FEE_PENDING':
        return Colors.orange;
      default:
        return Colors.blue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _statusColor();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: color, size: 28),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Current Admission Status',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  status.replaceAll('_', ' '),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// ADMISSION FEE
// ======================================================

class _AdmissionFeeCard extends StatelessWidget {
  final dynamic fee;

  const _AdmissionFeeCard({required this.fee});

  @override
  Widget build(BuildContext context) {
    if (fee is! Map) {
      return const Text('Admission fee has not been generated yet.');
    }

    final value = Map<String, dynamic>.from(fee as Map);

    return Column(
      children: [
        _DetailRow('Fee Title', value['title']),
        _DetailRow('Total Amount', _money(value['amount'])),
        _DetailRow('Paid Amount', _money(value['paidAmount'])),
        _DetailRow('Remaining Amount', _money(value['remainingAmount'])),
        _DetailRow('Payment Status', value['status']),
        _DetailRow('Due Date', _formatDate(value['dueDate'])),
        const Divider(height: 24),
        const Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Successful Payments',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 8),
        _DataList(
          items: value['payments'],
          emptyMessage: 'No successful payments recorded.',
          builder: (payment) => _ListTileCard(
            icon: Icons.receipt_long_outlined,
            title: _money(payment['amount']),
            subtitle: [
              payment['method']?.toString() ?? '',
              payment['reference']?.toString() ?? '',
              _formatDate(payment['paidAt']),
            ].where((text) => text.isNotEmpty).join(' • '),
          ),
        ),
      ],
    );
  }
}

// ======================================================
// REUSABLE SECTION
// ======================================================

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).dividerColor.withOpacity(0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

// ======================================================
// DETAIL ROW
// ======================================================

class _DetailRow extends StatelessWidget {
  final String label;
  final dynamic value;

  const _DetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final displayValue =
        value == null || value.toString().isEmpty
            ? '-'
            : value.toString();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(context).textTheme.bodySmall?.color,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 5,
            child: Text(
              displayValue,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// DATA LIST
// ======================================================

class _DataList extends StatelessWidget {
  final dynamic items;
  final String emptyMessage;
  final Widget Function(Map<String, dynamic>) builder;

  const _DataList({
    required this.items,
    required this.emptyMessage,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    if (items is! List || (items as List).isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          emptyMessage,
          style: const TextStyle(
            color: Colors.grey,
            fontSize: 13,
          ),
        ),
      );
    }

    return Column(
      children: (items as List).map<Widget>((item) {
        if (item is! Map) {
          return const SizedBox.shrink();
        }

        return builder(Map<String, dynamic>.from(item));
      }).toList(),
    );
  }
}

// ======================================================
// LIST TILE
// ======================================================

class _ListTileCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _ListTileCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: Theme.of(context).colorScheme.primary,
            size: 21,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// ERROR VIEW
// ======================================================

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
              Icons.cloud_off_outlined,
              size: 55,
              color: Colors.grey,
            ),
            const SizedBox(height: 15),
            const Text(
              'Unable to load admission details',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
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

// ======================================================
// HELPERS
// ======================================================

String _formatDate(dynamic value) {
  if (value == null || value.toString().isEmpty) return '-';

  final date = DateTime.tryParse(value.toString());
  if (date == null) return value.toString();

  final local = date.toLocal();

  return '${local.day.toString().padLeft(2, '0')}/'
      '${local.month.toString().padLeft(2, '0')}/'
      '${local.year}';
}

String _money(dynamic value) {
  if (value == null) return '-';

  final amount = double.tryParse(value.toString());
  if (amount == null) return value.toString();

  return '₹${amount.toStringAsFixed(2)}';
}

String _firstValue(
  Map<String, dynamic> item,
  List<String> keys,
  String fallback,
) {
  for (final key in keys) {
    final value = item[key];

    if (value != null && value.toString().trim().isNotEmpty) {
      return value.toString();
    }
  }

  return fallback;
}
