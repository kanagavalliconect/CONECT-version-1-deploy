import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_assignment_provider.dart';

class AdmissionAssignTeacherScreen extends ConsumerStatefulWidget {
  final String applicationId;

  const AdmissionAssignTeacherScreen({
    super.key,
    required this.applicationId,
  });

  @override
  ConsumerState<AdmissionAssignTeacherScreen> createState() =>
      _AdmissionAssignTeacherScreenState();
}

class _AdmissionAssignTeacherScreenState
    extends ConsumerState<AdmissionAssignTeacherScreen> {
  final _remarksController = TextEditingController();

  String? _selectedTeacherId;
  bool _saving = false;

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _assignTeacher() async {
    if (_selectedTeacherId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a teacher'),
        ),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      await ref.read(admissionAssignmentApiProvider).assignTeacher(
            applicationId: widget.applicationId,
            teacherId: _selectedTeacherId!,
            remarks: _remarksController.text,
          );

      ref.invalidate(
        applicationAssignmentsProvider(widget.applicationId),
      );

      ref.invalidate(myAdmissionAssignmentsProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Teacher assigned successfully'),
        ),
      );

      _remarksController.clear();
      setState(() => _selectedTeacherId = null);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to assign teacher: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _removeAssignment(String assignmentId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Assignment'),
        content: const Text(
          'Are you sure you want to remove this teacher assignment?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ref
          .read(admissionAssignmentApiProvider)
          .removeAssignment(assignmentId);

      ref.invalidate(
        applicationAssignmentsProvider(widget.applicationId),
      );

      ref.invalidate(myAdmissionAssignmentsProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Assignment removed'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to remove assignment: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final teachersAsync = ref.watch(admissionTeachersProvider);

    final assignmentsAsync = ref.watch(
      applicationAssignmentsProvider(widget.applicationId),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Teacher Assignments'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(admissionTeachersProvider);
          ref.invalidate(
            applicationAssignmentsProvider(widget.applicationId),
          );

          await Future.wait([
            ref.read(admissionTeachersProvider.future),
            ref.read(
              applicationAssignmentsProvider(widget.applicationId).future,
            ),
          ]);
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
                    Text(
                      'Assign a Teacher',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 16),
                    teachersAsync.when(
                      loading: () => const LinearProgressIndicator(),
                      error: (error, stack) => Text(
                        'Unable to load teachers: $error',
                      ),
                      data: (teachers) {
                        if (teachers.isEmpty) {
                          return const Text(
                            'No teachers are available.',
                          );
                        }

                        return DropdownButtonFormField<String>(
                          value: _selectedTeacherId,
                          decoration: const InputDecoration(
                            labelText: 'Select Teacher',
                            border: OutlineInputBorder(),
                          ),
                          items: teachers.map((teacher) {
                            return DropdownMenuItem(
                              value: teacher.id,
                              child: Text(teacher.name),
                            );
                          }).toList(),
                          onChanged: _saving
                              ? null
                              : (value) {
                                  setState(
                                    () => _selectedTeacherId = value,
                                  );
                                },
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _remarksController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Assignment Remarks',
                        hintText: 'Optional instructions for the teacher',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _assignTeacher,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.person_add_alt_1),
                        label: Text(
                          _saving ? 'Assigning...' : 'Assign Teacher',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Assigned Teachers',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            assignmentsAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (error, stack) => Text(
                'Unable to load assignments: $error',
              ),
              data: (assignments) {
                if (assignments.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'No teachers have been assigned yet.',
                      ),
                    ),
                  );
                }

                return Column(
                  children: assignments.map((assignment) {
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.person),
                        ),
                        title: Text(
                          assignment.teacherName ??
                              assignment.teacherId,
                        ),
                        subtitle: Text(
                          assignment.remarks?.isNotEmpty == true
                              ? assignment.remarks!
                              : 'Assigned teacher',
                        ),
                        trailing: IconButton(
                          tooltip: 'Remove assignment',
                          icon: const Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                          ),
                          onPressed: () =>
                              _removeAssignment(assignment.id),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}