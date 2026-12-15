import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/class_room_model.dart';
import '../../../data/models/teacher_model.dart';
import '../../providers/students_provider.dart';
import '../../providers/teachers_provider.dart';

class ClassesManagementPage extends ConsumerStatefulWidget {
  const ClassesManagementPage({super.key});

  @override
  ConsumerState<ClassesManagementPage> createState() =>
      _ClassesManagementPageState();
}

class _ClassesManagementPageState extends ConsumerState<ClassesManagementPage> {
  final TextEditingController _searchController = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(classesProvider);
    ref.invalidate(studentsListProvider);
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  Future<void> _openClassForm({
    ClassRoomModel? classroom,
    required List<TeacherModel> teachers,
  }) async {
    final nameController = TextEditingController(text: classroom?.name ?? '');
    final sectionController =
        TextEditingController(text: classroom?.section ?? '');
    final yearController =
        TextEditingController(text: classroom?.academicYear ?? '2026-2027');
    final capacityController = TextEditingController(
      text: classroom?.capacity?.toString() ?? '',
    );

    final activeTeachers = teachers
        .where(
          (t) =>
              t.status.trim().toUpperCase() == 'ACTIVE' && t.userId.isNotEmpty,
        )
        .toList();

    final activeTeacherIds = activeTeachers.map((t) => t.userId).toSet();

    String? selectedTeacherId =
        activeTeacherIds.contains(classroom?.classTeacherId)
            ? classroom!.classTeacherId
            : null;

    bool saving = false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                classroom == null ? 'Create Class' : 'Edit Class',
              ),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Class name',
                          hintText: 'Example: Grade 10',
                          prefixIcon: Icon(Icons.school_outlined),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: sectionController,
                        decoration: const InputDecoration(
                          labelText: 'Section',
                          hintText: 'Example: A',
                          prefixIcon: Icon(Icons.groups_outlined),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: yearController,
                        decoration: const InputDecoration(
                          labelText: 'Academic year',
                          hintText: '2026-2027',
                          prefixIcon: Icon(Icons.calendar_month_outlined),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: capacityController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Student capacity (optional)',
                          hintText: 'Example: 40',
                          prefixIcon: Icon(Icons.people_outline),
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String?>(
                        value: selectedTeacherId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Class teacher (optional)',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Not assigned'),
                          ),
                          ...activeTeachers.map(
                            (teacher) => DropdownMenuItem<String?>(
                              value: teacher.userId,
                              child: Text(
                                '${teacher.name} (${teacher.employeeNo})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setDialogState(() {
                            selectedTeacherId = value;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      saving ? null : () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: saving
                      ? null
                      : () async {
                          final name = nameController.text.trim();
                          final section = sectionController.text.trim();
                          final year = yearController.text.trim();
                          final capacityText = capacityController.text.trim();

                          if (name.isEmpty || section.isEmpty || year.isEmpty) {
                            _showMessage(
                              'Please enter class, section and academic year.',
                              error: true,
                            );
                            return;
                          }

                          final capacity = capacityText.isEmpty
                              ? null
                              : int.tryParse(capacityText);

                          if (capacityText.isNotEmpty &&
                              (capacity == null || capacity <= 0)) {
                            _showMessage(
                              'Enter a valid positive capacity.',
                              error: true,
                            );
                            return;
                          }

                          setDialogState(() => saving = true);

                          try {
                            final repo = ref.read(studentsRepositoryProvider);

                            if (classroom == null) {
                              await repo.createClass(
                                name: name,
                                section: section,
                                academicYear: year,
                                capacity: capacity,
                                classTeacherId: selectedTeacherId,
                              );
                            } else {
                              await repo.updateClass(
                                classroom.id,
                                name: name,
                                section: section,
                                academicYear: year,
                                capacity: capacity,
                                classTeacherId: selectedTeacherId,
                              );
                            }

                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext, true);
                            }
                          } catch (e) {
                            setDialogState(() => saving = false);
                            _showMessage(
                              'Unable to save class: $e',
                              error: true,
                            );
                          }
                        },
                  icon: saving
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(saving ? 'Saving...' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    sectionController.dispose();
    yearController.dispose();
    capacityController.dispose();

    if (result == true && mounted) {
      _refresh();
      _showMessage(
        classroom == null
            ? 'Class created successfully.'
            : 'Class updated successfully.',
      );
    }
  }

  Future<void> _deleteClass(ClassRoomModel classroom) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete class?'),
        content: Text(
          'Are you sure you want to delete ${classroom.label}?\n\n'
          'This action cannot be undone. Classes with assigned students '
          'cannot be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ref.read(studentsRepositoryProvider).deleteClass(classroom.id);

      if (!mounted) return;
      _refresh();
      _showMessage('Class deleted successfully.');
    } catch (e) {
      _showMessage('Unable to delete class: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final classesAsync = ref.watch(classesProvider);
    final teachersAsync = ref.watch(teachersListProvider);
    final theme = Theme.of(context);

    return classesAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(),
      ),
      error: (error, stack) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 48,
                color: Colors.red,
              ),
              const SizedBox(height: 12),
              const Text(
                'Unable to load classes',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                error.toString(),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
      data: (classes) {
        final filtered = classes.where((c) {
          final query = _search.toLowerCase();
          return c.name.toLowerCase().contains(query) ||
              c.section.toLowerCase().contains(query) ||
              c.academicYear.toLowerCase().contains(query);
        }).toList();

        final totalStudents = classes.fold<int>(
          0,
          (sum, c) => sum + c.studentCount,
        );

        final totalCapacity = classes.fold<int>(
          0,
          (sum, c) => sum + (c.capacity ?? 0),
        );

        return RefreshIndicator(
          onRefresh: () async => _refresh(),
          child: Scrollbar(
            thumbVisibility: true,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Manage your institution classes',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: teachersAsync.when(
                      data: (teachers) => () => _openClassForm(
                            teachers: teachers,
                          ),
                      loading: () => null,
                      error: (_, __) => () => _showMessage(
                            'Unable to load teachers. Please refresh and try again.',
                            error: true,
                          ),
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Class'),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Summary cards
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 900
                      ? 4
                      : constraints.maxWidth >= 550
                          ? 2
                          : 1;

                  final cardWidth =
                      (constraints.maxWidth - (columns - 1) * 12) / columns;

                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _SummaryCard(
                        width: cardWidth,
                        title: 'Total classes',
                        value: '${classes.length}',
                        icon: Icons.meeting_room_outlined,
                        color: Colors.blue,
                      ),
                      _SummaryCard(
                        width: cardWidth,
                        title: 'Total students',
                        value: '$totalStudents',
                        icon: Icons.people_outline,
                        color: Colors.green,
                      ),
                      _SummaryCard(
                        width: cardWidth,
                        title: 'Total sections',
                        value: '${classes.length}',
                        icon: Icons.grid_view_outlined,
                        color: Colors.orange,
                      ),
                      _SummaryCard(
                        width: cardWidth,
                        title: 'Total capacity',
                        value:
                            totalCapacity == 0 ? 'Not set' : '$totalCapacity',
                        icon: Icons.groups_2_outlined,
                        color: Colors.purple,
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),

              TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() => _search = value.trim());
                },
                decoration: InputDecoration(
                  hintText: 'Search class, section or academic year...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _search = '');
                          },
                          icon: const Icon(Icons.close),
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Text(
                    'Class list',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${filtered.length} records',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (filtered.isEmpty)
                _EmptyClasses(
                  hasSearch: _search.isNotEmpty,
                  onAdd: teachersAsync.when(
                    data: (teachers) => () => _openClassForm(
                          teachers: teachers,
                        ),
                    loading: () => null,
                    error: (_, __) => null,
                  ),
                )
              else
                teachersAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (error, stack) => Text(
                    'Unable to load teachers: $error',
                  ),
                  data: (teachers) => Column(
                    children: filtered.map((classroom) {
                      final teacher = teachers
                          .where(
                            (t) => t.userId == classroom.classTeacherId,
                          )
                          .firstOrNull;

                      return _ClassCard(
                        classroom: classroom,
                        teacherName: teacher?.name,
                        onEdit: () => _openClassForm(
                          classroom: classroom,
                          teachers: teachers,
                        ),
                        onDelete: () => _deleteClass(classroom),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final double width;
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryCard({
    required this.width,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        elevation: 1,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      value,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClassCard extends StatelessWidget {
  final ClassRoomModel classroom;
  final String? teacherName;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ClassCard({
    required this.classroom,
    required this.teacherName,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final capacity = classroom.capacity;
    final hasCapacity = capacity != null && capacity > 0;
    final percentage =
        hasCapacity ? (classroom.studentCount / capacity).clamp(0.0, 1.0) : 0.0;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor:
                      theme.colorScheme.primary.withValues(alpha: 0.1),
                  child: Icon(
                    Icons.school_outlined,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        classroom.label,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Academic year: ${classroom.academicYear}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') onEdit();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'edit',
                      child: ListTile(
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Edit'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                        ),
                        title: Text('Delete'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 24),
            Wrap(
              spacing: 24,
              runSpacing: 12,
              children: [
                _InfoItem(
                  icon: Icons.people_outline,
                  label: 'Students',
                  value: '${classroom.studentCount}',
                ),
                _InfoItem(
                  icon: Icons.event_seat_outlined,
                  label: 'Capacity',
                  value: hasCapacity ? '$capacity' : 'Not set',
                ),
                _InfoItem(
                  icon: Icons.person_outline,
                  label: 'Class teacher',
                  value: teacherName ?? 'Not assigned',
                ),
              ],
            ),
            if (hasCapacity) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text('Class occupancy'),
                  const Spacer(),
                  Text(
                    '${classroom.studentCount} / $capacity',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: percentage,
                minHeight: 7,
                borderRadius: BorderRadius.circular(10),
                color: percentage >= 1 ? Colors.red : theme.colorScheme.primary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: Colors.grey),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}

class _EmptyClasses extends StatelessWidget {
  final bool hasSearch;
  final VoidCallback? onAdd;

  const _EmptyClasses({
    required this.hasSearch,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(
            hasSearch ? Icons.search_off : Icons.school_outlined,
            size: 56,
            color: Colors.grey,
          ),
          const SizedBox(height: 12),
          Text(
            hasSearch ? 'No matching classes found' : 'No classes created yet',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            hasSearch
                ? 'Try another class name or section.'
                : 'Create your first class to get started.',
          ),
          if (!hasSearch && onAdd != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Create Class'),
            ),
          ],
        ],
      ),
    );
  }
}
