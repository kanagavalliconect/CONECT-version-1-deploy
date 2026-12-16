import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../../../../shared/widgets/admin/admin_ui.dart';
import '../../../data/models/student_model.dart';
import '../../providers/students_provider.dart';

class StudentsListPage extends ConsumerStatefulWidget {
  const StudentsListPage({super.key});

  @override
  ConsumerState<StudentsListPage> createState() => _StudentsListPageState();
}

class _StudentsListPageState extends ConsumerState<StudentsListPage> {
  String _search = '';
  String? _classRoomId;
  String? _status;

  void _applyFilter({
    String? search,
    String? classRoomId,
    String? status,
  }) {
    setState(() {
      _search = search ?? _search;
      _classRoomId = classRoomId;
      _status = status;
    });

    ref.read(studentsFilterProvider.notifier).state = StudentsFilter(
      search: _search,
      classRoomId: _classRoomId,
      status: _status,
      page: 1,
    );
  }

  void _clearFilters() {
    setState(() {
      _search = '';
      _classRoomId = null;
      _status = null;
    });

    ref.read(studentsFilterProvider.notifier).state =
        const StudentsFilter(page: 1);
  }

  int get _activeFilterCount {
    int count = 0;

    if (_classRoomId != null && _classRoomId!.isNotEmpty) {
      count++;
    }

    if (_status != null && _status!.isNotEmpty) {
      count++;
    }

    return count;
  }

  Future<void> _addStudent() async {
    final created = await context.push<bool>('/admin/students/create');
    if (created == true) _refresh();
  }

  void _openBulkImport() {
    context.push('/admin/students/bulk-import');
  }

  Future<void> _viewStudent(StudentModel student) async {
    final changed = await context.push<bool>('/admin/students/${student.id}');
    if (changed == true) _refresh();
  }

  Future<void> _editStudent(StudentModel student) async {
    final changed =
        await context.push<bool>('/admin/students/${student.id}/edit');
    if (changed == true) _refresh();
  }

  void _refresh() {
    ref.invalidate(studentsListProvider);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeTokensProvider);
    final studentsAsync = ref.watch(studentsListProvider);
    final classesAsync = ref.watch(classesProvider);

    return AdminPage(
      showScrollbar: true,
      onRefresh: () async => _refresh(),
      header: AdminPageHeader(
        title: 'Students',
        subtitle: 'Manage student records and admissions.',
        includeHome: false,
        breadcrumbs: const [AdminCrumb('Admin'), AdminCrumb('Students')],
        secondaryActions: [
          AdminAction(
            label: 'Bulk Import',
            icon: Icons.upload_file_outlined,
            onPressed: _openBulkImport,
          ),
        ],
        primaryAction: AdminAction(
          label: 'Add Student',
          icon: Icons.add,
          onPressed: _addStudent,
        ),
      ),
      children: [
        _StudentsToolbar(
          theme: theme,
          search: _search,
          activeFilterCount: _activeFilterCount,
          onSearchChanged: (value) {
            _applyFilter(search: value);
          },
          onFilterPressed: () {
            _showFilterDialog(
              context,
              theme,
              classesAsync,
            );
          },
          onRefresh: _refresh,
        ),
        studentsAsync.when(
          loading: () => const AdminSkeletonList(),
          error: (error, stack) => AdminErrorState(
            message: error.toString(),
            onRetry: _refresh,
          ),
          data: (pageResult) {
            final students = pageResult.items;
            if (students.isEmpty) {
              return _EmptyStudentsState(
                theme: theme,
                hasFilters: _search.isNotEmpty ||
                    _classRoomId != null ||
                    _status != null,
                onClearFilters: _clearFilters,
                onAddStudent: _addStudent,
              );
            }

            return Column(
              children: [
                _StudentsGrid(
                  students: students,
                  theme: theme,
                  onView: _viewStudent,
                  onEdit: _editStudent,
                ),
                const SizedBox(height: 14),
                _StudentPagination(
                  theme: theme,
                  result: pageResult,
                  onPageChanged: (page) {
                    ref.read(studentsFilterProvider.notifier).state =
                        ref.read(studentsFilterProvider).copyWith(
                              page: page,
                            );
                  },
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _showFilterDialog(
    BuildContext context,
    ThemeTokens theme,
    AsyncValue<dynamic> classesAsync,
  ) async {
    final result = await showDialog<_StudentFilterResult>(
      context: context,
      builder: (dialogContext) {
        return _StudentFilterDialog(
          theme: theme,
          initialClassRoomId: _classRoomId,
          initialStatus: _status,
          classesAsync: classesAsync,
        );
      },
    );

    if (result == null) return;

    if (result.clear) {
      _clearFilters();
      return;
    }

    _applyFilter(
      classRoomId: result.classRoomId,
      status: result.status,
    );
  }
}

class _StudentPagination extends StatelessWidget {
  const _StudentPagination({
    required this.theme,
    required this.result,
    required this.onPageChanged,
  });

  final ThemeTokens theme;
  final StudentListPageResult result;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    final pageCount = (result.total / result.limit).ceil().clamp(1, 1 << 30);
    final first = result.total == 0 ? 0 : (result.page - 1) * result.limit + 1;
    final last = (result.page * result.limit).clamp(0, result.total);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: theme.surface,
        border: Border.all(color: theme.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Showing $first–$last of ${result.total} students',
              style: TextStyle(color: theme.textMuted, fontSize: 12),
            ),
          ),
          IconButton(
            tooltip: 'Previous page',
            onPressed:
                result.page > 1 ? () => onPageChanged(result.page - 1) : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Text(
            '${result.page} / $pageCount',
            style: TextStyle(
                color: theme.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 12),
          ),
          IconButton(
            tooltip: 'Next page',
            onPressed: result.page < pageCount
                ? () => onPageChanged(result.page + 1)
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _StudentsToolbar extends StatelessWidget {
  const _StudentsToolbar({
    required this.theme,
    required this.search,
    required this.activeFilterCount,
    required this.onSearchChanged,
    required this.onFilterPressed,
    required this.onRefresh,
  });

  final ThemeTokens theme;
  final String search;
  final int activeFilterCount;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onFilterPressed;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 650;

        if (isMobile) {
          return Column(
            children: [
              _SearchField(
                theme: theme,
                value: search,
                onChanged: onSearchChanged,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _FilterButton(
                      theme: theme,
                      count: activeFilterCount,
                      onPressed: onFilterPressed,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _IconToolbarButton(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Refresh',
                    onPressed: onRefresh,
                  ),
                ],
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(
              child: _SearchField(
                theme: theme,
                value: search,
                onChanged: onSearchChanged,
              ),
            ),
            const SizedBox(width: 10),
            _FilterButton(
              theme: theme,
              count: activeFilterCount,
              onPressed: onFilterPressed,
            ),
            const SizedBox(width: 8),
            _IconToolbarButton(
              icon: Icons.refresh_rounded,
              tooltip: 'Refresh',
              onPressed: onRefresh,
            ),
          ],
        );
      },
    );
  }
}

class _SearchField extends StatefulWidget {
  const _SearchField({
    required this.theme,
    required this.value,
    required this.onChanged,
  });

  final ThemeTokens theme;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  late final TextEditingController _controller;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(covariant _SearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value && _controller.text != widget.value) {
      _debounce?.cancel();
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) widget.onChanged(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      onChanged: _onChanged,
      decoration: InputDecoration(
        hintText: 'Search by name or roll number...',
        hintStyle: TextStyle(
          color: widget.theme.textMuted,
          fontSize: 13,
        ),
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 20,
          color: widget.theme.textMuted,
        ),
        filled: true,
        fillColor: widget.theme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: widget.theme.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: widget.theme.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(
            color: widget.theme.primary,
            width: 1.3,
          ),
        ),
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.theme,
    required this.count,
    required this.onPressed,
  });

  final ThemeTokens theme;
  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(
        Icons.tune_rounded,
        size: 18,
      ),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Filters'),
          if (count > 0) ...[
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: theme.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: theme.textOnPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: theme.textPrimary,
        side: BorderSide(color: theme.border),
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }
}

class _IconToolbarButton extends StatelessWidget {
  const _IconToolbarButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon),
        style: IconButton.styleFrom(
          minimumSize: const Size(44, 44),
          side: BorderSide(
            color: Theme.of(context).dividerColor,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }
}

class _StudentsGrid extends StatelessWidget {
  const _StudentsGrid({
    required this.students,
    required this.theme,
    required this.onView,
    required this.onEdit,
  });

  final List<StudentModel> students;
  final ThemeTokens theme;
  final ValueChanged<StudentModel> onView;
  final ValueChanged<StudentModel> onEdit;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        int columns;

        if (constraints.maxWidth >= 1200) {
          columns = 3;
        } else if (constraints.maxWidth >= 700) {
          columns = 2;
        } else {
          columns = 1;
        }

        const spacing = 12.0;
        final cardWidth =
            (constraints.maxWidth - ((columns - 1) * spacing)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final student in students)
              SizedBox(
                width: cardWidth,
                child: _StudentCard(
                  student: student,
                  theme: theme,
                  onView: () => onView(student),
                  onEdit: () => onEdit(student),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({
    required this.student,
    required this.theme,
    required this.onView,
    required this.onEdit,
  });

  final StudentModel student;
  final ThemeTokens theme;
  final VoidCallback onView;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final status = student.status.toString();

    return Material(
      color: theme.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onView,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: theme.border,
            ),
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _StudentAvatar(
                    theme: theme,
                    name: student.name,
                    avatarUrl: student.avatarUrl,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          student.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Roll ${student.rollNo ?? '-'} · Adm ${student.admissionNo}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textMuted,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'More',
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      color: theme.textMuted,
                      size: 20,
                    ),
                    padding: EdgeInsets.zero,
                    onSelected: (value) {
                      if (value == 'view') {
                        onView();
                      } else if (value == 'edit') {
                        onEdit();
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: 'view',
                        child: Row(
                          children: [
                            Icon(Icons.visibility_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('View'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Edit'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                height: 1,
                color: theme.border,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _StudentInfo(
                      icon: Icons.school_outlined,
                      label: 'Class',
                      value: student.classLabel ?? '-',
                      theme: theme,
                    ),
                  ),
                  const SizedBox(width: 12),
                  _StatusBadge(
                    status: status,
                    theme: theme,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudentAvatar extends StatelessWidget {
  const _StudentAvatar({
    required this.theme,
    required this.name,
    required this.avatarUrl,
  });

  final ThemeTokens theme;
  final String name;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    final firstLetter =
        name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

    if (avatarUrl != null && avatarUrl!.trim().isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Image.network(
          avatarUrl!,
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return _AvatarFallback(
              theme: theme,
              letter: firstLetter,
            );
          },
        ),
      );
    }

    return _AvatarFallback(
      theme: theme,
      letter: firstLetter,
    );
  }
}

class _AvatarFallback extends StatelessWidget {
  const _AvatarFallback({
    required this.theme,
    required this.letter,
  });

  final ThemeTokens theme;
  final String letter;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: theme.primary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(9),
      ),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          color: theme.primary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StudentInfo extends StatelessWidget {
  const _StudentInfo({
    required this.icon,
    required this.label,
    required this.value,
    required this.theme,
  });

  final IconData icon;
  final String label;
  final String value;
  final ThemeTokens theme;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 17,
          color: theme.textMuted,
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: theme.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: theme.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.status,
    required this.theme,
  });

  final String status;
  final ThemeTokens theme;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase();

    final bool isActive = normalized == 'active' ||
        normalized == 'true' ||
        normalized == 'enabled';

    final Color color = isActive ? theme.success : theme.textMuted;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            status.isEmpty ? 'Unknown' : status,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyStudentsState extends StatelessWidget {
  const _EmptyStudentsState({
    required this.theme,
    required this.hasFilters,
    required this.onClearFilters,
    required this.onAddStudent,
  });

  final ThemeTokens theme;
  final bool hasFilters;
  final VoidCallback onClearFilters;
  final VoidCallback onAddStudent;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(
          maxWidth: 420,
        ),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: theme.border,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasFilters
                  ? Icons.search_off_rounded
                  : Icons.people_outline_rounded,
              size: 38,
              color: theme.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              hasFilters ? 'No students found' : 'No students yet',
              style: TextStyle(
                color: theme.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasFilters
                  ? 'Try changing your search or filters.'
                  : 'Add your first student to get started.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: theme.textMuted,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),
            if (hasFilters)
              OutlinedButton(
                onPressed: onClearFilters,
                child: const Text('Clear Filters'),
              )
            else
              ElevatedButton.icon(
                onPressed: onAddStudent,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Student'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primary,
                  foregroundColor: theme.textOnPrimary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StudentFilterResult {
  const _StudentFilterResult({
    this.classRoomId,
    this.status,
    this.clear = false,
  });

  final String? classRoomId;
  final String? status;
  final bool clear;
}

class _StudentFilterDialog extends StatefulWidget {
  const _StudentFilterDialog({
    required this.theme,
    required this.initialClassRoomId,
    required this.initialStatus,
    required this.classesAsync,
  });

  final ThemeTokens theme;
  final String? initialClassRoomId;
  final String? initialStatus;
  final AsyncValue<dynamic> classesAsync;

  @override
  State<_StudentFilterDialog> createState() => _StudentFilterDialogState();
}

class _StudentFilterDialogState extends State<_StudentFilterDialog> {
  String? _classRoomId;
  String? _status;

  @override
  void initState() {
    super.initState();

    _classRoomId = widget.initialClassRoomId;
    _status = widget.initialStatus;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: widget.theme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 430,
        ),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filter Students',
                      style: TextStyle(
                        color: widget.theme.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Class',
                style: TextStyle(
                  color: widget.theme.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 7),
              _buildClassDropdown(),
              const SizedBox(height: 16),
              Text(
                'Status',
                style: TextStyle(
                  color: widget.theme.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 7),
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: InputDecoration(
                  hintText: 'All statuses',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.theme.border,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide(
                      color: widget.theme.border,
                    ),
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'ACTIVE',
                    child: Text('Active'),
                  ),
                  DropdownMenuItem(
                    value: 'INACTIVE',
                    child: Text('Inactive'),
                  ),
                  DropdownMenuItem(
                    value: 'GRADUATED',
                    child: Text('Graduated'),
                  ),
                  DropdownMenuItem(
                    value: 'TRANSFERRED',
                    child: Text('Transferred'),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    _status = value;
                  });
                },
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(
                          context,
                          const _StudentFilterResult(
                            clear: true,
                          ),
                        );
                      },
                      child: const Text('Reset'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(
                          context,
                          _StudentFilterResult(
                            classRoomId: _classRoomId,
                            status: _status,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.theme.primary,
                        foregroundColor: widget.theme.textOnPrimary,
                      ),
                      child: const Text('Apply Filters'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClassDropdown() {
    return widget.classesAsync.when(
      loading: () => Container(
        height: 48,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(
            color: widget.theme.border,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Loading classes...',
          style: TextStyle(
            color: widget.theme.textMuted,
            fontSize: 13,
          ),
        ),
      ),
      error: (_, __) => Container(
        height: 48,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(
            color: widget.theme.border,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Unable to load classes',
          style: TextStyle(
            color: widget.theme.textMuted,
            fontSize: 13,
          ),
        ),
      ),
      data: (classes) {
        final List<AdminOption<String>> options = <AdminOption<String>>[
          for (final classroom in classes)
            AdminOption<String>(
              classroom.id,
              classroom.label,
            ),
        ];

        return DropdownButtonFormField<String>(
          initialValue: _classRoomId,
          decoration: InputDecoration(
            hintText: 'All classes',
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: widget.theme.border,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: widget.theme.border,
              ),
            ),
          ),
          items: [
            const DropdownMenuItem<String>(
              value: null,
              child: Text('All classes'),
            ),
            for (final option in options)
              DropdownMenuItem<String>(
                value: option.value,
                child: Text(option.label),
              ),
          ],
          onChanged: (value) {
            setState(() {
              _classRoomId = value;
            });
          },
        );
      },
    );
  }
}
