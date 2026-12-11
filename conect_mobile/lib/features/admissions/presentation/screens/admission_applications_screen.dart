import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/admission_application_model.dart';
import '../providers/admission_application_provider.dart';
import 'admission_application_details_screen.dart';
import 'admission_application_form_screen.dart';

class AdmissionApplicationsScreen extends ConsumerStatefulWidget {
  final bool canCreate;
  final bool canEdit;

  const AdmissionApplicationsScreen({
    super.key,
    this.canCreate = false,
    this.canEdit = false,
  });

  @override
  ConsumerState<AdmissionApplicationsScreen> createState() =>
      _AdmissionApplicationsScreenState();
}

class _AdmissionApplicationsScreenState
    extends ConsumerState<AdmissionApplicationsScreen> {
  final _searchController = TextEditingController();

  static const statuses = [
    'ALL',
    'DRAFT',
    'SUBMITTED',
    'UNDER_REVIEW',
    'DOCUMENTS_PENDING',
    'DOCUMENTS_VERIFIED',
    'INTERVIEW_SCHEDULED',
    'SELECTED',
    'WAITLISTED',
    'REJECTED',
    'APPROVED',
    'FEE_PENDING',
    'ADMITTED',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _setSearch(String value) {
    final current = ref.read(admissionApplicationFilterProvider);

    ref.read(admissionApplicationFilterProvider.notifier).state =
        current.copyWith(search: value);
  }

  void _setStatus(String status) {
    final current = ref.read(admissionApplicationFilterProvider);

    ref.read(admissionApplicationFilterProvider.notifier).state =
        current.copyWith(status: status);
  }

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

  Widget _statusBadge(String status) {
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.replaceAll('_', ' '),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _applicationCard(AdmissionApplicationModel app) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: const BorderSide(
          color: Color(0xFFE9ECF2),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AdmissionApplicationDetailsScreen(
                applicationId: app.id,
                canEdit: widget.canEdit,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      app.fullName.isEmpty ? 'Applicant' : app.fullName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  _statusBadge(app.status),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Application: ${app.applicationNo ?? app.id}',
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                app.email,
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                app.applyingClass ?? 'Class / course not specified',
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 12,
                ),
              ),
              if (widget.canEdit && app.status == 'DRAFT')
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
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
                        ref.invalidate(admissionApplicationsProvider);
                      }
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit Draft'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(admissionApplicationFilterProvider);
    final applications = ref.watch(admissionApplicationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admission Applications'),
        actions: [
          IconButton(
            onPressed: () {
              ref.invalidate(admissionApplicationsProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: widget.canCreate
          ? FloatingActionButton.extended(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const AdmissionApplicationFormScreen(),
                  ),
                );

                if (result != null) {
                  ref.invalidate(admissionApplicationsProvider);
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('New Application'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              onChanged: _setSearch,
              decoration: InputDecoration(
                hintText: 'Search application or applicant',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  onPressed: () {
                    _searchController.clear();
                    _setSearch('');
                  },
                  icon: const Icon(Icons.close),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          SizedBox(
            height: 45,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: statuses.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final status = statuses[index];

                return ChoiceChip(
                  label: Text(
                    status.replaceAll('_', ' '),
                    style: const TextStyle(fontSize: 11),
                  ),
                  selected: filter.status == status,
                  onSelected: (_) => _setStatus(status),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: applications.when(
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (error, stackTrace) => Center(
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
                      const SizedBox(height: 10),
                      Text(
                        error.toString(),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () {
                          ref.invalidate(admissionApplicationsProvider);
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const Center(
                    child: Text('No applications found'),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(admissionApplicationsProvider);
                    await ref.read(admissionApplicationsProvider.future);
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      return _applicationCard(items[index]);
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