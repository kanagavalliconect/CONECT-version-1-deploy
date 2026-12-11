import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../providers/homework_providers.dart';
import '../../data/repositories/homework_repository.dart';

class TeacherHomeworkPage extends ConsumerStatefulWidget {
  const TeacherHomeworkPage({super.key});

  @override
  ConsumerState<TeacherHomeworkPage> createState() =>
      _TeacherHomeworkPageState();
}

class _TeacherHomeworkPageState extends ConsumerState<TeacherHomeworkPage> {
  Future<void> _openCreateHomework() async {
    final repository = ref.read(homeworkRepositoryProvider);

    try {
      final results = await Future.wait([
        repository.getTeacherClasses(),
        repository.getTeacherSubjects(),
      ]);

      if (!mounted) return;

      final classes = results[0] as List<Map<String, dynamic>>;
      final subjects = results[1] as List<String>;

      if (classes.isEmpty || subjects.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No assigned classes or subjects found.'),
          ),
        );
        return;
      }

      await _showHomeworkForm(
        repository: repository,
        classes: classes,
        subjects: subjects,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to load classes or subjects: $error'),
        ),
      );
    }
  }

  Future<void> _showHomeworkForm({
    required HomeworkRepository repository,
    required List<Map<String, dynamic>> classes,
    required List<String> subjects,
  }) async {
    final tokens = ref.read(themeTokensProvider);
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();

    String? selectedClassId;
    String? selectedSubject;
    DateTime? dueDate;
    bool saving = false;
    String? dateError;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: tokens.surface,
              title: Text(
                'Create Homework',
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SizedBox(
                width: 450,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<String>(
                          value: selectedClassId,
                          decoration: const InputDecoration(
                            labelText: 'Select Class',
                            border: OutlineInputBorder(),
                          ),
                          items: classes.map((item) {
                            final id = item['id'].toString();
                            final name = item['name'] ?? '';
                            final section = item['section'] ?? '';

                            return DropdownMenuItem<String>(
                              value: id,
                              child: Text('$name - $section'),
                            );
                          }).toList(),
                          onChanged: saving
                              ? null
                              : (value) {
                                  setDialogState(() {
                                    selectedClassId = value;
                                  });
                                },
                          validator: (value) =>
                              value == null ? 'Select a class' : null,
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          value: selectedSubject,
                          decoration: const InputDecoration(
                            labelText: 'Select Subject',
                            border: OutlineInputBorder(),
                          ),
                          items: subjects.map((subject) {
                            return DropdownMenuItem<String>(
                              value: subject,
                              child: Text(subject),
                            );
                          }).toList(),
                          onChanged: saving
                              ? null
                              : (value) {
                                  setDialogState(() {
                                    selectedSubject = value;
                                  });
                                },
                          validator: (value) =>
                              value == null ? 'Select a subject' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: titleController,
                          enabled: !saving,
                          decoration: const InputDecoration(
                            labelText: 'Homework Title',
                            hintText: 'Example: Chapter 1 Exercises',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                                  ? 'Enter homework title'
                                  : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: descriptionController,
                          enabled: !saving,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Description / Instructions',
                            hintText: 'Enter homework instructions',
                            border: OutlineInputBorder(),
                            alignLabelWithHint: true,
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                                  ? 'Enter description'
                                  : null,
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: tokens.primary,
                            side: BorderSide(color: tokens.border),
                          ),
                          onPressed: saving
                              ? null
                              : () async {
                                  final now = DateTime.now();
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: now.add(
                                      const Duration(days: 1),
                                    ),
                                    firstDate: DateTime(
                                      now.year,
                                      now.month,
                                      now.day,
                                    ),
                                    lastDate: now.add(
                                      const Duration(days: 365 * 3),
                                    ),
                                    builder: (context, child) {
                                      final currentTheme = Theme.of(context);
                                      return Theme(
                                        data: currentTheme.copyWith(
                                          colorScheme:
                                              currentTheme.colorScheme.copyWith(
                                            primary: tokens.primary,
                                          ),
                                        ),
                                        child: child!,
                                      );
                                    },
                                  );

                                  if (picked != null) {
                                    setDialogState(() {
                                      dueDate = picked;
                                      dateError = null;
                                    });
                                  }
                                },
                          icon: const Icon(Icons.calendar_month),
                          label: Text(
                            dueDate == null
                                ? 'Select Due Date'
                                : 'Due: ${dueDate!.day}/${dueDate!.month}/${dueDate!.year}',
                          ),
                        ),
                        if (dateError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              dateError!,
                              style: TextStyle(
                                color: tokens.danger,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: tokens.primary,
                    foregroundColor: tokens.surface,
                  ),
                  onPressed: saving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) return;

                          if (dueDate == null) {
                            setDialogState(() {
                              dateError = 'Please select a due date';
                            });
                            return;
                          }

                          setDialogState(() {
                            saving = true;
                          });

                          try {
                            await repository.createAssignment({
                              'classRoomId': selectedClassId,
                              'subject': selectedSubject,
                              'title': titleController.text.trim(),
                              'description': descriptionController.text.trim(),
                              'dueDate': DateTime(
                                dueDate!.year,
                                dueDate!.month,
                                dueDate!.day,
                                23,
                                59,
                              ).toIso8601String(),
                              'attachmentUrl': null,
                              'attachmentName': null,
                            });

                            if (!mounted) return;

                            Navigator.pop(dialogContext);
                            ref.invalidate(homeworkAssignmentsProvider);

                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Homework assigned successfully!',
                                ),
                              ),
                            );
                          } catch (error) {
                            setDialogState(() {
                              saving = false;
                            });

                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Failed to create homework: $error',
                                ),
                              ),
                            );
                          }
                        },
                  icon: saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send),
                  label: Text(
                    saving ? 'Assigning...' : 'Assign Homework',
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    titleController.dispose();
    descriptionController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final homeworkAsync = ref.watch(homeworkAssignmentsProvider);
    final tokens = ref.watch(themeTokensProvider);

    return ColoredBox(
      color: tokens.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'My Homework',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: () => ref.invalidate(homeworkAssignmentsProvider),
                  icon: Icon(Icons.refresh, color: tokens.primary),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: tokens.primary,
                    foregroundColor: tokens.surface,
                  ),
                  onPressed: _openCreateHomework,
                  icon: const Icon(Icons.add),
                  label: const Text('Create'),
                ),
              ],
            ),
          ),
          Expanded(
            child: homeworkAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(color: tokens.primary),
              ),
              error: (error, stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: tokens.danger,
                        size: 45,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Unable to load homework: $error',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: tokens.textPrimary),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: tokens.primary,
                          foregroundColor: tokens.surface,
                        ),
                        onPressed: () =>
                            ref.invalidate(homeworkAssignmentsProvider),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (assignments) {
                if (assignments.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.assignment_outlined,
                          size: 65,
                          color: tokens.textMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No homework assignments found.',
                          style: TextStyle(
                            fontSize: 16,
                            color: tokens.textMuted,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: tokens.primary,
                            foregroundColor: tokens.surface,
                          ),
                          onPressed: _openCreateHomework,
                          icon: const Icon(Icons.add),
                          label: const Text('Create First Homework'),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  color: tokens.primary,
                  onRefresh: () async {
                    ref.invalidate(homeworkAssignmentsProvider);
                    await ref.read(homeworkAssignmentsProvider.future);
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: assignments.length,
                    itemBuilder: (context, index) {
                      final homework = assignments[index];

                      return Card(
                        color: tokens.surface,
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 1,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: tokens.border),
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(16),
                          leading: CircleAvatar(
                            backgroundColor: tokens.primary.withOpacity(0.1),
                            child: Icon(
                              Icons.assignment,
                              color: tokens.primary,
                            ),
                          ),
                          title: Text(
                            homework.title,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: tokens.textPrimary,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              '${homework.subject}\n${homework.description}',
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: tokens.textMuted),
                            ),
                          ),
                          trailing: Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                            color: tokens.primary,
                          ),
                          onTap: () {
                            context.push('/teacher/homework/reviews');
                          },
                        ),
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
