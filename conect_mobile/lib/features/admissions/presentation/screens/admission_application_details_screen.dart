import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_application_provider.dart';
import 'admission_application_form_screen.dart';

class AdmissionApplicationDetailsScreen extends ConsumerWidget {
  final String applicationId;
  final bool canEdit;

  const AdmissionApplicationDetailsScreen({
    super.key,
    required this.applicationId,
    this.canEdit = false,
  });

  Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'APPROVED':
      case 'SELECTED':
      case 'ADMITTED':
        return Colors.green;
      case 'REJECTED':
        return Colors.red;
      case 'DRAFT':
        return Colors.grey;
      case 'FEE_PENDING':
      case 'DOCUMENTS_PENDING':
      case 'WAITLISTED':
        return Colors.orange;
      default:
        return Colors.blue;
    }
  }

  Widget _detail(String label, String? value) {
    if (value == null || value.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final application =
        ref.watch(admissionApplicationDetailsProvider(applicationId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Application Details'),
        actions: [
          IconButton(
            onPressed: () {
              ref.invalidate(
                admissionApplicationDetailsProvider(applicationId),
              );
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: application.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stackTrace) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error.toString()),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  ref.invalidate(
                    admissionApplicationDetailsProvider(applicationId),
                  );
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (app) {
          final statusColor = _statusColor(app.status);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(
                    color: Color(0xFFE9ECF2),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Application Number',
                        style: TextStyle(
                          color: Colors.black54,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        app.applicationNo ?? 'Not assigned',
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          app.status.replaceAll('_', ' '),
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _section(
                'Student Information',
                [
                  _detail('First Name', app.firstName),
                  _detail('Last Name', app.lastName),
                  _detail('Email', app.email),
                  _detail('Phone', app.phone),
                  _detail('Date of Birth', app.dateOfBirth),
                  _detail('Gender', app.gender),
                  _detail('Address', app.address),
                ],
              ),
              const SizedBox(height: 15),
              _section(
                'Admission Information',
                [
                  _detail('Class / Course', app.applyingClass),
                  _detail('Academic Year', app.academicYear),
                  _detail('Submitted', app.submittedAt?.toLocal().toString()),
                ],
              ),
              const SizedBox(height: 15),
              _section(
                'Parent / Guardian',
                [
                  _detail('Parent Name', app.parentName),
                  _detail('Parent Phone', app.parentPhone),
                ],
              ),
              if (canEdit && app.status == 'DRAFT') ...[
                const SizedBox(height: 20),
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              AdmissionApplicationFormScreen(
                            application: app,
                          ),
                        ),
                      );

                      if (result != null) {
                        ref.invalidate(
                          admissionApplicationDetailsProvider(
                            applicationId,
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.edit),
                    label: const Text('Edit Draft'),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: const Color(0xFFE9ECF2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          const Divider(height: 22),
          ...children,
        ],
      ),
    );
  }
}