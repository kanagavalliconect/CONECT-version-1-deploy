
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/admission_enquiry_model.dart';
import '../providers/admission_enquiry_provider.dart';

class AdmissionEnquiryDetailsScreen extends ConsumerStatefulWidget {
  final AdmissionEnquiryModel enquiry;

  const AdmissionEnquiryDetailsScreen({
    super.key,
    required this.enquiry,
  });

  @override
  ConsumerState<AdmissionEnquiryDetailsScreen> createState() =>
      _AdmissionEnquiryDetailsScreenState();
}

class _AdmissionEnquiryDetailsScreenState
    extends ConsumerState<AdmissionEnquiryDetailsScreen> {
  late String _status;
  late final TextEditingController _remarksController;

  bool _saving = false;
  bool _completed = false;

  // CONVERTED is deliberately excluded.
  // An enquiry must be converted using the conversion operation.
  static const List<String> statuses = [
    'NEW',
    'CONTACTED',
    'FOLLOW_UP',
    'CLOSED',
  ];

  @override
  void initState() {
    super.initState();

    _status = statuses.contains(widget.enquiry.status)
        ? widget.enquiry.status
        : 'NEW';

    _remarksController = TextEditingController(
      text: widget.enquiry.remarks ?? '',
    );
  }

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  // Prevent duplicate requests.
  Future<bool> _startSaving() async {
    if (!mounted || _saving || _completed) {
      return false;
    }

    setState(() {
      _saving = true;
    });

    return true;
  }

  // Safely close the screen after a successful operation.
  void _finishScreen() {
    if (!mounted || _completed) return;

    _completed = true;

    Navigator.of(context).pop(true);
  }

  void _showMessage(String message) {
    if (!mounted || _completed) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _handleError(String title, Object error) {
    debugPrint('$title: $error');

    if (!mounted || _completed) return;

    _showMessage('$title: $error');
  }

  // Update enquiry status and remarks.
  Future<void> _updateStatus() async {
    if (widget.enquiry.isConverted) {
      _showMessage('Converted enquiries cannot be modified.');
      return;
    }

    if (!await _startSaving()) return;

    try {
      await ref.read(admissionEnquiryApiProvider).updateStatus(
            id: widget.enquiry.id,
            status: _status,
            remarks: _remarksController.text.trim(),
          );

      if (!mounted) return;

      debugPrint('Admission enquiry status updated successfully.');

      _finishScreen();
    } catch (error, stackTrace) {
      debugPrint('UPDATE ENQUIRY ERROR: $error');
      debugPrint('$stackTrace');

      _handleError('Unable to update enquiry', error);
    } finally {
      if (mounted && !_completed) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  // Schedule a future follow-up.
  Future<void> _scheduleFollowUp() async {
    if (widget.enquiry.isConverted) {
      _showMessage('Converted enquiries cannot be modified.');
      return;
    }

    if (_saving || _completed) return;

    final now = DateTime.now();

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );

    if (selectedDate == null || !mounted) return;

    final selectedTime = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );

    if (selectedTime == null || !mounted) return;

    final followUpAt = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      selectedTime.hour,
      selectedTime.minute,
    );

    if (!followUpAt.isAfter(DateTime.now())) {
      _showMessage('Please select a future follow-up date and time.');
      return;
    }

    if (!await _startSaving()) return;

    try {
      await ref.read(admissionEnquiryApiProvider).scheduleFollowUp(
            id: widget.enquiry.id,
            followUpAt: followUpAt,
            remarks: _remarksController.text.trim(),
          );

      if (!mounted) return;

      debugPrint('Admission follow-up scheduled successfully.');

      _finishScreen();
    } catch (error, stackTrace) {
      debugPrint('SCHEDULE FOLLOW-UP ERROR: $error');
      debugPrint('$stackTrace');

      _handleError('Unable to schedule follow-up', error);
    } finally {
      if (mounted && !_completed) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  // Load staff and assign the enquiry.
  Future<void> _assignStaff() async {
    if (widget.enquiry.isConverted) {
      _showMessage('Converted enquiries cannot be reassigned.');
      return;
    }

    if (_saving || _completed) return;

    List<AdmissionEnquiryStaff> staffList;

    try {
      // Wait for the actual provider result.
      staffList = await ref.read(admissionEnquiryStaffProvider.future);
    } catch (error, stackTrace) {
      debugPrint('LOAD ADMISSION STAFF ERROR: $error');
      debugPrint('$stackTrace');

      if (!mounted) return;

      _showMessage('Unable to load staff. Please try again.');
      return;
    }

    if (!mounted) return;

    if (staffList.isEmpty) {
      _showMessage('No assignable staff found.');
      return;
    }

    final selectedId = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return SimpleDialog(
          title: const Text('Assign Enquiry'),
          children: staffList.map((staff) {
            return SimpleDialogOption(
              onPressed: () {
                Navigator.of(dialogContext).pop(staff.id);
              },
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 17,
                    child: Icon(Icons.person_outline, size: 19),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          staff.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (staff.email?.isNotEmpty == true)
                          Text(
                            staff.email ?? 'No email available',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );
      },
    );

    if (selectedId == null || !mounted) return;

    if (!await _startSaving()) return;

    try {
      await ref.read(admissionEnquiryApiProvider).assignStaff(
            id: widget.enquiry.id,
            staffId: selectedId,
          );

      if (!mounted) return;

      debugPrint('Admission enquiry assigned successfully.');

      _finishScreen();
    } catch (error, stackTrace) {
      debugPrint('ASSIGN STAFF ERROR: $error');
      debugPrint('$stackTrace');

      _handleError('Unable to assign enquiry', error);
    } finally {
      if (mounted && !_completed) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  // Convert enquiry into an admission application.
  Future<void> _convertEnquiry() async {
    if (widget.enquiry.isConverted) {
      _showMessage('This enquiry is already converted.');
      return;
    }

    if (_saving || _completed) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Convert Enquiry'),
          content: const Text(
            'Create an admission application from this enquiry? '
            'This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Convert'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    if (!await _startSaving()) return;

    try {
      final result = await ref
          .read(admissionEnquiryApiProvider)
          .convertToApplication(widget.enquiry.id);

      if (!mounted) return;

      final applicationId =
          result['id']?.toString() ??
          result['applicationId']?.toString() ??
          '';

      debugPrint('ENQUIRY CONVERSION SUCCESS');
      debugPrint('Application ID: $applicationId');

      _finishScreen();
    } catch (error, stackTrace) {
      debugPrint('CONVERT ENQUIRY ERROR: $error');
      debugPrint('$stackTrace');

      _handleError('Unable to convert enquiry', error);
    } finally {
      if (mounted && !_completed) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Widget _buildInfoCard() {
    final enquiry = widget.enquiry;

    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              enquiry.studentName,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),

            _InfoRow(
              icon: Icons.phone_outlined,
              label: 'Phone',
              value: enquiry.phone,
            ),

            _InfoRow(
              icon: Icons.person_outline,
              label: 'Parent',
              value: enquiry.parentName ?? 'Not provided',
            ),

            _InfoRow(
              icon: Icons.email_outlined,
              label: 'Email',
              value: enquiry.email ?? 'Not provided',
            ),

            _InfoRow(
              icon: Icons.school_outlined,
              label: 'Interested Class',
              value: enquiry.interestedClass ?? 'Not specified',
            ),

            _InfoRow(
              icon: Icons.calendar_today_outlined,
              label: 'Academic Year',
              value: enquiry.academicYear,
            ),

            _InfoRow(
              icon: Icons.source_outlined,
              label: 'Source',
              value: enquiry.source ?? 'Not specified',
            ),

            _InfoRow(
              icon: Icons.person_add_alt_1_outlined,
              label: 'Assigned To',
              value: enquiry.assignedToName ?? 'Not assigned',
            ),

            _InfoRow(
              icon: Icons.event_outlined,
              label: 'Follow-up',
              value: enquiry.followUpAt == null
                  ? 'Not scheduled'
                  : enquiry.followUpAt!.toLocal().toString(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusSection() {
    final enquiry = widget.enquiry;

    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enquiry Management',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),

            const SizedBox(height: 16),

            DropdownButtonFormField<String>(
              value: _status,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Enquiry Status',
                border: OutlineInputBorder(),
              ),
              items: statuses.map((status) {
                return DropdownMenuItem<String>(
                  value: status,
                  child: Text(status.replaceAll('_', ' ')),
                );
              }).toList(),
              onChanged: _saving || enquiry.isConverted
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() {
                          _status = value;
                        });
                      }
                    },
            ),

            const SizedBox(height: 16),

            TextField(
              controller: _remarksController,
              enabled: !_saving && !enquiry.isConverted,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Remarks',
                hintText: 'Enter enquiry remarks...',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),

            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving || enquiry.isConverted
                    ? null
                    : _updateStatus,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save Status and Remarks'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionSection() {
    final enquiry = widget.enquiry;

    if (enquiry.isConverted) {
      return Card(
        child: ListTile(
          leading: const Icon(
            Icons.verified,
            color: Colors.green,
          ),
          title: const Text('Already Converted'),
          subtitle: Text(
            'Application ID: '
            '${enquiry.convertedApplicationId ?? 'Not available'}',
          ),
        ),
      );
    }

    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enquiry Actions',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),

            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _saving ? null : _scheduleFollowUp,
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('Schedule Follow-up'),
              ),
            ),

            const SizedBox(height: 10),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _saving ? null : _assignStaff,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Assign Staff'),
              ),
            ),

            const SizedBox(height: 10),

            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: _saving ? null : _convertEnquiry,
                icon: const Icon(Icons.transform),
                label: const Text('Convert to Application'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final enquiry = widget.enquiry;

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Enquiry Details'),
        ),
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildInfoCard(),
                const SizedBox(height: 16),
                _buildStatusSection(),
                const SizedBox(height: 16),
                _buildActionSection(),
                const SizedBox(height: 24),
              ],
            ),

            if (_saving)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black12,
                  child: Center(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(),
                            const SizedBox(height: 16),
                            Text(
                              'Please wait...',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 19,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 115,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }
}
