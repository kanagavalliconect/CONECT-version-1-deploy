import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/admission_application_status_provider.dart';
import '../../widgets/admission_payment_actions.dart';

class AdmissionApplicationDetailsPage extends ConsumerWidget {
  final String applicationId;
  final String? feeId;

  const AdmissionApplicationDetailsPage({
    super.key,
    required this.applicationId,
    this.feeId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final applicationState = ref.watch(
      admissionApplicationStatusProvider(applicationId),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admission Details'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(
                admissionApplicationStatusProvider(applicationId),
              );
            },
          ),
        ],
      ),
      body: applicationState.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 45,
                  color: Colors.red,
                ),
                const SizedBox(height: 12),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () {
                    ref.invalidate(
                      admissionApplicationStatusProvider(
                        applicationId,
                      ),
                    );
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (application) {
          final data = application is Map ? application : <dynamic, dynamic>{};

          final status = data['status']?.toString() ?? 'UNKNOWN';

          final applicationNo =
              data['applicationNo']?.toString() ?? applicationId;

          final firstName = data['firstName']?.toString() ?? '';

          final lastName = data['lastName']?.toString() ?? '';

          final email = data['email']?.toString() ?? '';

          final phone = data['phone']?.toString() ?? '';

          final applyingClass = data['applyingClass']?.toString() ?? '';

          final studentName = '$firstName $lastName'.trim();

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(
                admissionApplicationStatusProvider(applicationId),
              );
              await ref.read(
                admissionApplicationStatusProvider(applicationId).future,
              );
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Application Information',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _detailRow(
                          'Application Number',
                          applicationNo,
                        ),
                        _detailRow(
                          'Applicant Name',
                          studentName.isEmpty ? 'Not available' : studentName,
                        ),
                        _detailRow(
                          'Email',
                          email.isEmpty ? 'Not available' : email,
                        ),
                        _detailRow(
                          'Phone',
                          phone.isEmpty ? 'Not available' : phone,
                        ),
                        _detailRow(
                          'Applying Class',
                          applyingClass.isEmpty
                              ? 'Not available'
                              : applyingClass,
                        ),
                        const Divider(height: 24),
                        const Text(
                          'Admission Status',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Chip(
                          label: Text(status.replaceAll('_', ' ')),
                          backgroundColor: status == 'ADMITTED'
                              ? Colors.green.shade100
                              : status == 'REJECTED'
                                  ? Colors.red.shade100
                                  : Colors.orange.shade100,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AdmissionPaymentActions(
                  applicationId: applicationId,
                  applicationStatus: status,
                  feeId: feeId,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
