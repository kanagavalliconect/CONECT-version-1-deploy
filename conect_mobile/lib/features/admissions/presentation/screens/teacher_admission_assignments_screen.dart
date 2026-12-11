import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_assignment_provider.dart';

class TeacherAdmissionAssignmentsScreen extends ConsumerWidget {
  final ValueChanged<String>? onOpenApplication;

  const TeacherAdmissionAssignmentsScreen({
    super.key,
    this.onOpenApplication,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assignmentsAsync = ref.watch(
      myAdmissionAssignmentsProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Admission Assignments'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myAdmissionAssignmentsProvider);
          await ref.read(myAdmissionAssignmentsProvider.future);
        },
        child: assignmentsAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(),
          ),
          error: (error, stack) => ListView(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text('Unable to load assignments: $error'),
              ),
            ],
          ),
          data: (assignments) {
            if (assignments.isEmpty) {
              return ListView(
                children: const [
                  SizedBox(height: 120),
                  Icon(
                    Icons.assignment_outlined,
                    size: 60,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 16),
                  Center(
                    child: Text('No admission applications assigned to you'),
                  ),
                ],
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: assignments.length,
              itemBuilder: (context, index) {
                final assignment = assignments[index];

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.assignment_ind_outlined),
                    ),
                    title: Text(
                      'Application ${assignment.applicationId}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      assignment.remarks?.isNotEmpty == true
                          ? assignment.remarks!
                          : 'Review assigned application',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      if (onOpenApplication != null) {
                        onOpenApplication!(assignment.applicationId);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Connect your admission application details route here.',
                            ),
                          ),
                        );
                      }
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}