import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/subject_model.dart';
import '../../providers/students_provider.dart';
import '../../providers/subjects_provider.dart';

class SubjectManagementPage extends ConsumerStatefulWidget {
  const SubjectManagementPage({super.key});

  @override
  ConsumerState<SubjectManagementPage> createState() =>
      _SubjectManagementPageState();
}

class _SubjectManagementPageState extends ConsumerState<SubjectManagementPage> {
  String? _selectedClassId;
  final Set<String> _selectedSubjectIds = {};
  bool _saving = false;

  static Color get _maroon => AppColors.primary;

  Future<void> _refresh() async {
    ref.invalidate(subjectsListProvider);

    if (_selectedClassId != null) {
      ref.invalidate(classSubjectsProvider(_selectedClassId!));
    }
  }

  Future<void> _createSubject() async {
    final nameController = TextEditingController();
    final codeController = TextEditingController();
    final descriptionController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Create Subject'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Subject name *',
                    hintText: 'Mathematics',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: codeController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Subject code',
                    hintText: 'MATH',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _maroon,
              ),
              onPressed: () {
                if (nameController.text.trim().length < 2) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Enter a valid subject name'),
                    ),
                  );
                  return;
                }

                Navigator.pop(dialogContext, true);
              },
              child: const Text('Create'),
            ),
          ],
        );
      },
    );

    if (result != true || !mounted) {
      nameController.dispose();
      codeController.dispose();
      descriptionController.dispose();
      return;
    }

    try {
      await ref.read(subjectsRepositoryProvider).create(
            name: nameController.text,
            code: codeController.text,
            description: descriptionController.text,
          );

      ref.invalidate(subjectsListProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Subject created successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      nameController.dispose();
      codeController.dispose();
      descriptionController.dispose();
    }
  }

  Future<void> _assignSubjects() async {
    final classId = _selectedClassId;

    if (classId == null || classId.isEmpty) {
      return;
    }

    if (_selectedSubjectIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one subject'),
        ),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      final subjects = _selectedSubjectIds
          .map((id) => {
                'subjectId': id,
                'teacherProfileId': null,
              })
          .toList();

      await ref.read(subjectsRepositoryProvider).assignClassSubjects(
            classRoomId: classId,
            subjects: subjects,
          );

      _selectedSubjectIds.clear();

      ref.invalidate(classSubjectsProvider(classId));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Subjects assigned to class successfully'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _assignTeacher({
    required String classId,
    required ClassSubjectModel subject,
    required String? teacherProfileId,
  }) async {
    try {
      await ref.read(subjectsRepositoryProvider).assignTeacher(
            classRoomId: classId,
            subjectId: subject.subjectId,
            teacherProfileId: teacherProfileId,
          );

      ref.invalidate(classSubjectsProvider(classId));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Teacher assignment updated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _toggleClassSubject(
    String classId,
    ClassSubjectModel subject,
  ) async {
    try {
      await ref.read(subjectsRepositoryProvider).updateClassSubjectStatus(
            classRoomId: classId,
            subjectId: subject.subjectId,
            isActive: !subject.isActive,
          );

      ref.invalidate(classSubjectsProvider(classId));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ],
    );
  }

  Widget _subjectMasterSection(List<SubjectModel> subjects) {
    if (subjects.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text('No subjects created yet'),
        ),
      );
    }

    return Column(
      children: subjects.map((subject) {
        return Container(
          margin: const EdgeInsets.only(top: 9),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _maroon.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.menu_book_rounded,
                  color: _maroon,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    if (subject.code?.isNotEmpty == true)
                      Text(
                        subject.code!,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    Text(
                      '${subject.classCount} class assignments',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                subject.isActive ? Icons.check_circle : Icons.pause_circle,
                color: subject.isActive ? Colors.green : Colors.grey,
                size: 20,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _availableSubjects(List<SubjectModel> subjects) {
    final activeSubjects =
        subjects.where((subject) => subject.isActive).toList();

    if (activeSubjects.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('Create active subjects before assigning them.'),
      );
    }

    return Column(
      children: activeSubjects.map((subject) {
        final selected = _selectedSubjectIds.contains(subject.id);

        return CheckboxListTile(
          value: selected,
          activeColor: _maroon,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(
            subject.name,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          subtitle: subject.code == null ? null : Text(subject.code!),
          onChanged: (value) {
            setState(() {
              if (value == true) {
                _selectedSubjectIds.add(subject.id);
              } else {
                _selectedSubjectIds.remove(subject.id);
              }
            });
          },
        );
      }).toList(),
    );
  }

  Widget _assignedSubjectCard(
    String classId,
    ClassSubjectModel subject,
  ) {
    final params = EligibleTeachersParams(
      classRoomId: classId,
      subjectId: subject.subjectId,
    );

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  subject.subjectName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'toggle') {
                    _toggleClassSubject(classId, subject);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'toggle',
                    child: Text(
                      subject.isActive ? 'Deactivate' : 'Activate',
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subject.isActive ? 'Active for this class' : 'Inactive',
            style: TextStyle(
              fontSize: 12,
              color: subject.isActive ? Colors.green : Colors.grey,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Assigned teacher',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Consumer(
            builder: (context, ref, child) {
              final teachersAsync = ref.watch(
                eligibleTeachersProvider(params),
              );

              return teachersAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (error, stack) => Text(
                  'Unable to load teachers: $error',
                  style: const TextStyle(color: Colors.red),
                ),
                data: (teachers) {
                  final currentId =
                      teachers.any((t) => t.id == subject.teacherProfileId)
                          ? subject.teacherProfileId
                          : '';

                  return DropdownButtonFormField<String>(
                    value: currentId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      isDense: true,
                      border: OutlineInputBorder(),
                      hintText: 'Select teacher',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Not assigned'),
                      ),
                      ...teachers.map(
                        (teacher) => DropdownMenuItem(
                          value: teacher.id,
                          child: Text(
                            teacher.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: subject.isActive
                        ? (value) => _assignTeacher(
                              classId: classId,
                              subject: subject,
                              teacherProfileId:
                                  value == null || value.isEmpty ? null : value,
                            )
                        : null,
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final subjectsAsync = ref.watch(subjectsListProvider);
    final classesAsync = ref.watch(classesProvider);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: Scrollbar(
        thumbVisibility: true,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _sectionTitle(
                        'Subject Master',
                        subtitle: 'Create subjects once and reuse them',
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _createSubject,
                      style: FilledButton.styleFrom(
                        backgroundColor: _maroon,
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                subjectsAsync.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(),
                  ),
                  error: (error, stack) => Text(
                    'Unable to load subjects: $error',
                    style: const TextStyle(color: Colors.red),
                  ),
                  data: _subjectMasterSection,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(
                  'Class Subject Assignment',
                  subtitle:
                      'Choose a class and assign its subjects and teachers',
                ),
                const SizedBox(height: 14),
                classesAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (error, stack) => Text(
                    'Unable to load classes: $error',
                    style: const TextStyle(color: Colors.red),
                  ),
                  data: (classes) {
                    if (classes.isEmpty) {
                      return const Text('No classes available.');
                    }

                    final selectedExists = classes.any(
                      (c) => c.id == _selectedClassId,
                    );

                    return DropdownButtonFormField<String>(
                      value: selectedExists ? _selectedClassId : null,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Select class / section',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.class_outlined),
                      ),
                      items: classes
                          .map(
                            (classRoom) => DropdownMenuItem(
                              value: classRoom.id,
                              child: Text(classRoom.label),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedClassId = value;
                          _selectedSubjectIds.clear();
                        });
                      },
                    );
                  },
                ),
                if (_selectedClassId != null) ...[
                  const SizedBox(height: 20),
                  _sectionTitle(
                    'Available Subjects',
                    subtitle: 'Select subjects to add to this class',
                  ),
                  const SizedBox(height: 8),
                  subjectsAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (error, stack) => Text(error.toString()),
                    data: _availableSubjects,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _assignSubjects,
                      style: FilledButton.styleFrom(
                        backgroundColor: _maroon,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: _saving
                          ? const SizedBox(
                              height: 17,
                              width: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.assignment_turned_in),
                      label: Text(
                        _saving ? 'Saving...' : 'Assign Selected Subjects',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_selectedClassId != null) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle(
                    'Assigned Subjects',
                    subtitle:
                        'Manage teachers and subject availability for this class',
                  ),
                  const SizedBox(height: 8),
                  ref
                      .watch(
                        classSubjectsProvider(_selectedClassId!),
                      )
                      .when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(20),
                          child: Center(
                            child: CircularProgressIndicator(),
                          ),
                        ),
                        error: (error, stack) => Text(
                          'Unable to load assigned subjects: $error',
                          style: const TextStyle(color: Colors.red),
                        ),
                        data: (classSubjects) {
                          if (classSubjects.isEmpty) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 18),
                              child: Text(
                                'No subjects assigned to this class yet.',
                              ),
                            );
                          }

                          return Column(
                            children: classSubjects
                                .map(
                                  (subject) => _assignedSubjectCard(
                                    _selectedClassId!,
                                    subject,
                                  ),
                                )
                                .toList(),
                          );
                        },
                      ),
                ],
              ),
            ),
          ],
          ],
        ),
      ),
    );
  }
}
