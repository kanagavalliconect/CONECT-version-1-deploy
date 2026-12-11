
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/admission_enquiry_model.dart';
import '../providers/admission_enquiry_provider.dart';
import 'admission_enquiry_details_screen.dart';
import 'admission_enquiry_form_screen.dart';

class AdmissionEnquiriesScreen extends ConsumerStatefulWidget {
  final String academicYear;

  const AdmissionEnquiriesScreen({
    super.key,
    required this.academicYear,
  });

  @override
  ConsumerState<AdmissionEnquiriesScreen> createState() =>
      _AdmissionEnquiriesScreenState();
}

class _AdmissionEnquiriesScreenState
    extends ConsumerState<AdmissionEnquiriesScreen> {
  final _searchController = TextEditingController();

  String _status = 'ALL';

  static const _statuses = [
    'ALL',
    'NEW',
    'CONTACTED',
    'FOLLOW_UP',
    'CONVERTED',
    'CLOSED',
  ];

  AdmissionEnquiryFilter get _filter => AdmissionEnquiryFilter(
        status: _status,
        search: _searchController.text.trim(),
        academicYear: widget.academicYear,
      );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreate() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const AdmissionEnquiryFormScreen(),
      ),
    );

    if (result == true && mounted) {
      ref.invalidate(admissionEnquiriesProvider(_filter));
    }
  }

  Future<void> _openDetails(AdmissionEnquiryModel enquiry) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdmissionEnquiryDetailsScreen(
          enquiry: enquiry,
        ),
      ),
    );

    if (result == true && mounted) {
      ref.invalidate(admissionEnquiriesProvider(_filter));
    }
  }

  void _changeStatus(String? value) {
    if (value == null) return;
    setState(() => _status = value);
  }

  @override
  Widget build(BuildContext context) {
    final enquiries = ref.watch(admissionEnquiriesProvider(_filter));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admission Enquiries'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () {
              ref.invalidate(admissionEnquiriesProvider(_filter));
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreate,
        icon: const Icon(Icons.add),
        label: const Text('New Enquiry'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search student, phone or email',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                  icon: const Icon(Icons.clear),
                ),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: DropdownButtonFormField<String>(
              value: _status,
              decoration: const InputDecoration(
                labelText: 'Filter by status',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: _statuses.map((status) {
                return DropdownMenuItem(
                  value: status,
                  child: Text(
                    status == 'ALL' ? 'All Enquiries' : status.replaceAll('_', ' '),
                  ),
                );
              }).toList(),
              onChanged: _changeStatus,
            ),
          ),
          Expanded(
            child: enquiries.when(
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (error, stack) => _ErrorPanel(
                error: error.toString(),
                onRetry: () {
                  ref.invalidate(admissionEnquiriesProvider(_filter));
                },
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const Center(
                    child: Text('No admission enquiries found.'),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(admissionEnquiriesProvider(_filter));
                    await ref.read(
                      admissionEnquiriesProvider(_filter).future,
                    );
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                    itemCount: items.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final enquiry = items[index];

                      return _EnquiryCard(
                        enquiry: enquiry,
                        onTap: () => _openDetails(enquiry),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EnquiryCard extends StatelessWidget {
  final AdmissionEnquiryModel enquiry;
  final VoidCallback onTap;

  const _EnquiryCard({
    required this.enquiry,
    required this.onTap,
  });

  Color _statusColor(String status) {
    switch (status) {
      case 'CONVERTED':
        return Colors.green;
      case 'CLOSED':
        return Colors.grey;
      case 'FOLLOW_UP':
        return Colors.orange;
      case 'CONTACTED':
        return Colors.blue;
      default:
        return Colors.deepPurple;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(enquiry.status);

    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          child: Text(
            enquiry.studentName.isEmpty
                ? '?'
                : enquiry.studentName[0].toUpperCase(),
          ),
        ),
        title: Text(
          enquiry.studentName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Phone: ${enquiry.phone}'),
              if (enquiry.interestedClass != null)
                Text('Interested: ${enquiry.interestedClass}'),
              if (enquiry.assignedToName != null)
                Text('Assigned: ${enquiry.assignedToName}'),
              const SizedBox(height: 7),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  Chip(
                    label: Text(
                      enquiry.status.replaceAll('_', ' '),
                      style: TextStyle(
                        color: color,
                        fontSize: 11,
                      ),
                    ),
                    backgroundColor: color.withOpacity(0.10),
                    side: BorderSide.none,
                    visualDensity: VisualDensity.compact,
                  ),
                  if (enquiry.isConverted)
                    const Chip(
                      label: Text('Application Created'),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _ErrorPanel extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;

  const _ErrorPanel({
    required this.error,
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
            const Icon(Icons.error_outline, size: 42),
            const SizedBox(height: 10),
            const Text('Unable to load enquiries'),
            const SizedBox(height: 6),
            Text(
              error,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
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
