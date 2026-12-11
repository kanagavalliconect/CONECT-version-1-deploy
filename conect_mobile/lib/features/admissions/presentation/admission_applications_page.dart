import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/admissions_provider.dart';

class AdmissionApplicationsPage extends ConsumerStatefulWidget {
  const AdmissionApplicationsPage({super.key});

  @override
  ConsumerState<AdmissionApplicationsPage> createState() =>
      _AdmissionApplicationsPageState();
}

class _AdmissionApplicationsPageState
    extends ConsumerState<AdmissionApplicationsPage> {
  final _searchController = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _text(Map<String, dynamic> application, String key) =>
      application[key]?.toString().trim() ?? '';

  @override
  Widget build(BuildContext context) {
    final applicationsAsync = ref.watch(admissionsListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('All Admission Applications'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.invalidate(admissionsListProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: applicationsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Unable to load applications: $error'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref.invalidate(admissionsListProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (applications) {
          final query = _search.toLowerCase();
          final visibleApplications = applications.where((application) {
            if (query.isEmpty) return true;
            final searchable = [
              _text(application, 'firstName'),
              _text(application, 'lastName'),
              _text(application, 'applicationNo'),
              _text(application, 'phone'),
              _text(application, 'email'),
            ].join(' ').toLowerCase();
            return searchable.contains(query);
          }).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _search = value.trim()),
                  decoration: InputDecoration(
                    hintText: 'Search name, application, phone or email',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${visibleApplications.length} applications',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ),
              Expanded(
                child: visibleApplications.isEmpty
                    ? const Center(child: Text('No applications found.'))
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: visibleApplications.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final application = visibleApplications[index];
                          final id = _text(application, 'id');
                          final name = [
                            _text(application, 'firstName'),
                            _text(application, 'lastName'),
                          ].where((part) => part.isNotEmpty).join(' ');
                          final number = _text(application, 'applicationNo');
                          final status = _text(application, 'status');

                          return Card(
                            margin: EdgeInsets.zero,
                            child: ListTile(
                              title: Text(
                                name.isEmpty ? 'Applicant' : name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text([
                                if (number.isNotEmpty) 'Application $number',
                                if (_text(application, 'applyingClass')
                                    .isNotEmpty)
                                  'Class ${_text(application, 'applyingClass')}',
                                if (status.isNotEmpty)
                                  status.replaceAll('_', ' '),
                              ].join(' • ')),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: id.isEmpty
                                  ? null
                                  : () => context.pushNamed(
                                        'admission-details',
                                        pathParameters: {'id': id},
                                      ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
