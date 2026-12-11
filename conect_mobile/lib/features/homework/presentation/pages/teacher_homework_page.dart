import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shell/presentation/shell_page.dart';

import '../../data/models/homework_models.dart';
import '../../data/repositories/homework_repository.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../providers/homework_providers.dart';

class TeacherHomeworkPage extends ConsumerStatefulWidget {
  const TeacherHomeworkPage({super.key});

  @override
  ConsumerState<TeacherHomeworkPage> createState() =>
      _TeacherHomeworkPageState();
}

class _TeacherHomeworkPageState extends ConsumerState<TeacherHomeworkPage> {
  Color get _primary => ref.read(themeTokensProvider).primary;
  Color get _background => ref.read(themeTokensProvider).background;
  Color get _surface => ref.read(themeTokensProvider).surface;
  Color get _text => ref.read(themeTokensProvider).textPrimary;
  Color get _muted => ref.read(themeTokensProvider).textSecondary;
  Color get _border => ref.read(themeTokensProvider).border;
  Color get _lightMaroon => Color.alphaBlend(
      ref.read(themeTokensProvider).primary.withOpacity(0.06),
      ref.read(themeTokensProvider).surface);

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(homeworkAssignmentsProvider);
    await ref.read(homeworkAssignmentsProvider.future);
  }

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
            content: const Text('No assigned classes or subjects found.'),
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

  Future<void> _openEditHomework(
    HomeworkAssignment homework,
  ) async {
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
            content: const Text('Unable to load assigned classes or subjects.'),
          ),
        );
        return;
      }

      await _showHomeworkForm(
        repository: repository,
        classes: classes,
        subjects: subjects,
        existing: homework,
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to open homework editor: $error'),
        ),
      );
    }
  }

  Future<void> _deleteHomework(
    HomeworkAssignment homework,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            'Delete Homework?',
            style: TextStyle(
              color: _text,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            'Are you sure you want to delete "${homework.title}"? '
            'This action cannot be undone.',
            style: TextStyle(color: _muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                'Cancel',
                style: TextStyle(color: _muted),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      final repository = ref.read(homeworkRepositoryProvider);
      await repository.deleteAssignment(homework.id);

      if (!mounted) return;

      ref.invalidate(homeworkAssignmentsProvider);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: const Text('Homework deleted successfully.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete homework: $error'),
        ),
      );
    }
  }

  Future<void> _showHomeworkForm({
    required HomeworkRepository repository,
    required List<Map<String, dynamic>> classes,
    required List<String> subjects,
    HomeworkAssignment? existing,
  }) async {
    final formKey = GlobalKey<FormState>();

    final titleController = TextEditingController(
      text: existing?.title ?? '',
    );
    final descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );

    String? selectedClassId = existing?.classRoomId;
    String? selectedSubject = existing?.subject;
    DateTime? dueDate = existing?.dueDate;
    bool saving = false;
    String? dateError;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final isEditing = existing != null;

            return AlertDialog(
              backgroundColor: _surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
              contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: _lightMaroon,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.assignment_outlined,
                      color: _primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isEditing ? 'Edit Homework' : 'Create Homework',
                      style: TextStyle(
                        color: _text,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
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
                        _fieldLabel('Class'),
                        DropdownButtonFormField<String>(
                          value: selectedClassId,
                          isExpanded: true,
                          decoration: _inputDecoration(
                            'Select Class',
                            Icons.class_outlined,
                          ),
                          items: classes.map((item) {
                            final id = item['id'].toString();
                            final name = item['name'] ?? '';
                            final section = item['section'] ?? '';

                            return DropdownMenuItem<String>(
                              value: id,
                              child: Text(
                                '$name - $section',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: saving || isEditing
                              ? null
                              : (value) {
                                  setDialogState(() {
                                    selectedClassId = value;
                                  });
                                },
                          validator: (value) =>
                              value == null ? 'Select a class' : null,
                        ),
                        const SizedBox(height: 18),
                        _fieldLabel('Subject'),
                        DropdownButtonFormField<String>(
                          value: selectedSubject,
                          isExpanded: true,
                          decoration: _inputDecoration(
                            'Select Subject',
                            Icons.menu_book_outlined,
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
                        const SizedBox(height: 18),
                        _fieldLabel('Homework Title'),
                        TextFormField(
                          controller: titleController,
                          enabled: !saving,
                          decoration: _inputDecoration(
                            'Enter homework title',
                            Icons.title_rounded,
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                                  ? 'Enter homework title'
                                  : null,
                        ),
                        const SizedBox(height: 18),
                        _fieldLabel('Description / Instructions'),
                        TextFormField(
                          controller: descriptionController,
                          enabled: !saving,
                          maxLines: 4,
                          decoration: _inputDecoration(
                            'Enter instructions for students',
                            Icons.description_outlined,
                          ).copyWith(alignLabelWithHint: true),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                                  ? 'Enter description'
                                  : null,
                        ),
                        const SizedBox(height: 18),
                        _fieldLabel('Due Date'),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _primary,
                            side: BorderSide(color: _border),
                            minimumSize: const Size(double.infinity, 48),
                            alignment: Alignment.centerLeft,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: saving
                              ? null
                              : () async {
                                  final now = DateTime.now();
                                  final picked = await showDatePicker(
                                    context: dialogContext,
                                    initialDate: dueDate ?? now,
                                    firstDate: DateTime(2000),
                                    lastDate: now.add(
                                      const Duration(days: 365 * 3),
                                    ),
                                    builder: (context, child) {
                                      final currentTheme = Theme.of(context);
                                      return Theme(
                                        data: currentTheme.copyWith(
                                          colorScheme:
                                              currentTheme.colorScheme.copyWith(
                                            primary: _primary,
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
                          icon: const Icon(Icons.calendar_month_outlined),
                          label: Text(
                            dueDate == null
                                ? 'Select Due Date'
                                : 'Due: ${dueDate!.day}/${dueDate!.month}/${dueDate!.year}',
                          ),
                        ),
                        if (dateError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Text(
                              dateError!,
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: Text(
                    'Cancel',
                    style: TextStyle(color: _muted),
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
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

                          final data = <String, dynamic>{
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
                          };

                          if (!isEditing) {
                            data['classRoomId'] = selectedClassId;
                            data['attachmentUrl'] = null;
                            data['attachmentName'] = null;
                          }

                          try {
                            if (isEditing) {
                              await repository.updateAssignment(
                                existing.id,
                                data,
                              );
                            } else {
                              await repository.createAssignment(data);
                            }

                            if (!mounted) return;

                            Navigator.pop(dialogContext);
                            ref.invalidate(homeworkAssignmentsProvider);

                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isEditing
                                      ? 'Homework updated successfully!'
                                      : 'Homework assigned successfully!',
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
                                  'Failed to ${isEditing ? 'update' : 'create'} homework: $error',
                                ),
                              ),
                            );
                          }
                        },
                  icon: saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          isEditing ? Icons.save_outlined : Icons.send_rounded,
                        ),
                  label: Text(
                    saving
                        ? (isEditing ? 'Saving...' : 'Assigning...')
                        : (isEditing ? 'Save Changes' : 'Assign Homework'),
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

  Widget _fieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: TextStyle(
          color: _text,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(
    String hint,
    IconData icon,
  ) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: _muted, size: 20),
      filled: true,
      fillColor: _background,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: _primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red),
      ),
    );
  }

  Widget _summaryCard(int count) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: _primary,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.assignment_rounded,
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total Assignments',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.menu_book_rounded,
            color: Colors.white24,
            size: 43,
          ),
        ],
      ),
    );
  }

  Widget _infoItem(
    IconData icon,
    String text,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: _muted),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              color: _muted,
              fontSize: 12,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _homeworkCard(HomeworkAssignment homework) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          context.push('/teacher/homework/reviews');
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: _lightMaroon,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.assignment_outlined,
                      color: _primary,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homework.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _text,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _lightMaroon,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            homework.subject,
                            style: TextStyle(
                              color: _primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Homework actions',
                    onSelected: (value) {
                      if (value == 'edit') {
                        _openEditHomework(homework);
                      } else if (value == 'delete') {
                        _deleteHomework(homework);
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem<String>(
                        value: 'edit',
                        child: const Row(
                          children: [
                            const Icon(Icons.edit_outlined, size: 19),
                            const SizedBox(width: 10),
                            const Text('Edit'),
                          ],
                        ),
                      ),
                      const PopupMenuItem<String>(
                        value: 'delete',
                        child: const Row(
                          children: [
                            const Icon(
                              Icons.delete_outline,
                              size: 19,
                              color: Colors.red,
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'Delete',
                              style: const TextStyle(color: Colors.red),
                            ),
                          ],
                        ),
                      ),
                    ],
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: _muted,
                    ),
                  ),
                ],
              ),
              if (homework.description.trim().isNotEmpty) ...[
                const SizedBox(height: 13),
                Text(
                  homework.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Divider(height: 1, color: _border),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _infoItem(
                      Icons.calendar_today_outlined,
                      'Due ${homework.dueDate.day}/${homework.dueDate.month}/${homework.dueDate.year}',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'View reviews',
                    style: TextStyle(
                      color: _primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: _primary,
                    size: 12,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(23),
              decoration: BoxDecoration(
                color: _lightMaroon,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.assignment_outlined,
                size: 48,
                color: _primary,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'No Homework Assignments',
              style: TextStyle(
                color: _text,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Create your first homework assignment for your students.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _muted,
                fontSize: 13,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 13,
                ),
              ),
              onPressed: _openCreateHomework,
              icon: const Icon(Icons.add),
              label: const Text('Create First Homework'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final homeworkAsync = ref.watch(homeworkAssignmentsProvider);
    final t = ref.watch(themeTokensProvider);

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: t.header,
        foregroundColor: t.appBarText,
        elevation: 0,
        leading: Builder(
          builder: (headerContext) {
            final shell = ShellPage.shellScaffoldKey.currentState;
            final isPageRoot =
                GoRouterState.of(headerContext).uri.path == '/teacher/homework';
            final showDrawer = isPageRoot && (shell?.hasDrawer ?? false);
            return IconButton(
              tooltip: showDrawer ? 'Open navigation menu' : 'Back',
              icon: Icon(
                showDrawer ? Icons.menu_rounded : Icons.arrow_back_rounded,
                color: Colors.white,
              ),
              onPressed: () {
                final currentShell = ShellPage.shellScaffoldKey.currentState;
                final isPageRoot = GoRouterState.of(headerContext).uri.path ==
                    '/teacher/homework';
                if (isPageRoot && (currentShell?.hasDrawer ?? false)) {
                  currentShell!.openDrawer();
                } else if (GoRouter.of(headerContext).canPop()) {
                  GoRouter.of(headerContext).pop();
                } else {
                  GoRouter.of(headerContext).go('/teacher/dashboard');
                }
              },
            );
          },
        ),
        title: Text(
          'My Homework',
          style: TextStyle(
            color: t.appBarText,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 5),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 3,
        onPressed: _openCreateHomework,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Create Homework',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 17, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Assignment Management',
                    style: TextStyle(
                      color: _text,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Create, organize and manage student assignments.',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  homeworkAsync.when(
                    loading: () => _summaryCard(0),
                    error: (error, stack) => _summaryCard(0),
                    data: (assignments) => _summaryCard(assignments.length),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _searchQuery = value),
                    decoration: InputDecoration(
                      hintText: 'Search homework, subject or class',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchQuery.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: t.border)),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: t.border)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['All', 'Needs review', 'Overdue', 'Reviewed']
                          .map((status) => Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(status),
                                  selected: _statusFilter == status,
                                  onSelected: (_) =>
                                      setState(() => _statusFilter = status),
                                ),
                              ))
                          .toList(),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: homeworkAsync.when(
                loading: () => Center(
                  child: CircularProgressIndicator(color: _primary),
                ),
                error: (error, stack) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.cloud_off_outlined,
                          color: Colors.redAccent,
                          size: 48,
                        ),
                        const SizedBox(height: 13),
                        Text(
                          'Unable to load homework',
                          style: TextStyle(
                            color: _text,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          '$error',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _muted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _primary,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _refresh,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (assignments) {
                  final query = _searchQuery.trim().toLowerCase();
                  final filteredAssignments = assignments.where((item) {
                    final matchesSearch = query.isEmpty ||
                        [item.title, item.subject, item.className, item.section]
                            .join(' ')
                            .toLowerCase()
                            .contains(query);
                    final overdue = item.dueDate.isBefore(DateTime.now()) &&
                        item.submittedCount < item.totalStudents;
                    final matchesStatus = switch (_statusFilter) {
                      'Needs review' =>
                        item.reviewedCount < item.submittedCount,
                      'Overdue' => overdue,
                      'Reviewed' => item.submittedCount > 0 &&
                          item.reviewedCount >= item.submittedCount,
                      _ => true,
                    };
                    return matchesSearch && matchesStatus;
                  }).toList();
                  if (assignments.isEmpty) return _emptyState();
                  if (filteredAssignments.isEmpty) {
                    return Center(
                        child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text('No homework matches these filters.',
                                style: TextStyle(color: t.textSecondary))));
                  }

                  return RefreshIndicator(
                    color: _primary,
                    onRefresh: _refresh,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 5, 16, 90),
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: filteredAssignments.length,
                      itemBuilder: (context, index) {
                        return _homeworkCard(filteredAssignments[index]);
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
