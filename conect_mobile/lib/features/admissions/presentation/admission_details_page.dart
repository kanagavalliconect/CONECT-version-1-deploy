
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admissions_provider.dart';

class AdmissionDetailsPage extends ConsumerWidget {
  final String admissionId;

  const AdmissionDetailsPage({
    super.key,
    required this.admissionId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final admissionAsync =
        ref.watch(admissionDetailsProvider(admissionId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admission Details'),
      ),
      body: admissionAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stackTrace) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error.toString()),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  ref.invalidate(admissionDetailsProvider(admissionId));
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (application) {
          return _AdmissionDetailsContent(
            application: application,
            admissionId: admissionId,
          );
        },
      ),
    );
  }
}

class _AdmissionDetailsContent extends ConsumerWidget {
  final Map<String, dynamic> application;
  final String admissionId;

  const _AdmissionDetailsContent({
    required this.application,
    required this.admissionId,
  });

  String _value(String key) {
    final value = application[key];
    if (value == null || value.toString().trim().isEmpty) {
      return 'Not provided';
    }
    if (value is Map || value is List) {
      return const JsonEncoder.withIndent('  ').convert(value);
    }
    return value.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = _value('status').toUpperCase();

    final firstName = application['firstName']?.toString() ?? '';
    final lastName = application['lastName']?.toString() ?? '';
    final fullName = '$firstName $lastName'.trim();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fullName.isEmpty ? 'Student Application' : fullName,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Application No: ${_value('applicationNo')}'),
                const SizedBox(height: 12),
                _StatusChip(status: status),
              ],
            ),
          ),
        ),

        _section('Student Information', [
          _detail('First Name', _value('firstName')),
          _detail('Last Name', _value('lastName')),
          _detail('Phone', _value('phone')),
          _detail('Alternate Phone', _value('alternatePhone')),
          _detail('Email', _value('email')),
          _detail('Date of Birth', _value('dateOfBirth')),
          _detail('Gender', _value('gender')),
          _detail('Blood Group', _value('bloodGroup')),
          _detail('Nationality', _value('nationality')),
        ]),

        _section('Parent / Guardian Information', [
          _detail('Father Name', _value('fatherName')),
          _detail('Father Occupation', _value('fatherOccupation')),
          _detail('Father Phone', _value('fatherPhone')),
          _detail('Mother Name', _value('motherName')),
          _detail('Mother Occupation', _value('motherOccupation')),
          _detail('Mother Phone', _value('motherPhone')),
          _detail('Guardian Name', _value('guardianName')),
          _detail('Guardian Relation', _value('guardianRelation')),
          _detail('Guardian Phone', _value('guardianPhone')),
          _detail('Guardian Email', _value('guardianEmail')),
        ]),

        _section('Address Information', [
          _detail('Address Line 1', _value('addressLine1')),
          _detail('Address Line 2', _value('addressLine2')),
          _detail('City', _value('city')),
          _detail('District', _value('district')),
          _detail('State', _value('state')),
          _detail('Country', _value('country')),
          _detail('PIN Code', _value('pincode')),
        ]),

        _section('Previous Education', [
          _detail('Previous School', _value('previousSchool')),
          _detail('Previous Class', _value('previousClass')),
          _detail('Previous Board', _value('previousBoard')),
          _detail('Previous Percentage', _value('previousPercentage')),
          _detail(
            'Transfer Certificate No.',
            _value('transferCertificateNo'),
          ),
        ]),

        _section('Admission Information', [
          _detail('Academic Year', _value('academicYear')),
          _detail('Applying Class', _value('applyingClass')),
          _detail('Applying Section', _value('applyingSection')),
          _detail('Admission Type', _value('admissionType')),
          _detail('Academic Group', _value('academicGroup')),
          _detail('Medical Information', _value('medicalInformation')),
          _detail('Remarks', _value('remarks')),
          _detail('Documents', _value('documents')),
        ]),

        _section('Application Record', [
          _detail('Application ID', _value('id')),
          _detail('Application No.', _value('applicationNo')),
          _detail('Reviewed At', _value('reviewedAt')),
          _detail('Admitted At', _value('admittedAt')),
          _detail('Rejection Reason', _value('rejectionReason')),
          _detail('Created At', _value('createdAt')),
          _detail('Updated At', _value('updatedAt')),
        ]),

        const SizedBox(height: 18),

        const Text(
          'Update Application Status',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),

        _StatusAction(
          status: status,
          applicationId: admissionId,
        ),
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(top: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(height: 22),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _detail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Text(
              value,
              textAlign: TextAlign.end,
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

class _StatusAction extends ConsumerStatefulWidget {
  final String status;
  final String applicationId;

  const _StatusAction({
    required this.status,
    required this.applicationId,
  });

  @override
  ConsumerState<_StatusAction> createState() => _StatusActionState();
}

class _StatusActionState extends ConsumerState<_StatusAction> {
  bool _updating = false;

  Future<void> _updateStatus(
    String status, {
    String? rejectionReason,
  }) async {
    setState(() => _updating = true);

    try {
      final update = ref.read(updateAdmissionStatusProvider);

      await update(
        id: widget.applicationId,
        status: status,
        rejectionReason: rejectionReason,
      );

      if (!mounted) return;

      ref.invalidate(admissionDetailsProvider(widget.applicationId));

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Application status updated to $status'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _updating = false);
      }
    }
  }

  Future<void> _rejectApplication() async {
    final controller = TextEditingController();

    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Reject Application'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason for rejection',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  controller.text.trim(),
                );
              },
              child: const Text('Reject'),
            ),
          ],
        );
      },
    );

    controller.dispose();

    if (reason == null) return;

    if (reason.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a rejection reason.'),
        ),
      );
      return;
    }

    await _updateStatus(
      'REJECTED',
      rejectionReason: reason,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_updating) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (widget.status == 'ADMITTED' || widget.status == 'REJECTED') {
      return Text(
        'This application is ${widget.status.toLowerCase()}.',
        style: const TextStyle(color: Colors.grey),
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        if (widget.status == 'PENDING')
          OutlinedButton(
            onPressed: () => _updateStatus('UNDER_REVIEW'),
            child: const Text('Mark Under Review'),
          ),
        if (widget.status == 'PENDING' ||
            widget.status == 'UNDER_REVIEW')
          FilledButton(
            onPressed: () => _updateStatus('APPROVED'),
            child: const Text('Approve'),
          ),
        if (widget.status == 'APPROVED')
          FilledButton(
            onPressed: () => _updateStatus('ADMITTED'),
            child: const Text('Mark Admitted'),
          ),
        OutlinedButton(
          onPressed: _rejectApplication,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red,
          ),
          child: const Text('Reject'),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;

  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    Color color;

    switch (status) {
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

    return Chip(
      label: Text(status.replaceAll('_', ' ')),
      backgroundColor: color.withValues(alpha: 0.12),
      labelStyle: TextStyle(
        color: color,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}
