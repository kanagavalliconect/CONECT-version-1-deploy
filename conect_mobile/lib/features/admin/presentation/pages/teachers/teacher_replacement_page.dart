import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../../../../shared/widgets/admin/admin_ui.dart';
import '../../providers/teachers_provider.dart';
import '../../../data/models/teacher_model.dart';

class TeacherReplacementPage extends ConsumerStatefulWidget {
  const TeacherReplacementPage({super.key});

  @override
  ConsumerState<TeacherReplacementPage> createState() =>
      _TeacherReplacementPageState();
}

class _TeacherReplacementPageState
    extends ConsumerState<TeacherReplacementPage> {
  String? _oldTeacherId;
  String? _newTeacherId;
  bool _saving = false;

  Future<void> _replace(
      TeacherModel oldTeacher, TeacherModel newTeacher) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm teacher replacement'),
        content: Text(
          '${oldTeacher.name} will be unassigned and their account blocked. '
          '${newTeacher.name} will receive the active classes, subjects, '
          'timetables, pending homework, and unreviewed submissions. '
          'Student marks, attendance, reviewed work, and completed exam history '
          'will remain unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Transfer and deactivate'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    try {
      final result = await ref
          .read(teachersRepositoryProvider)
          .replaceTeacher(oldTeacher.id, newTeacher.id);
      ref.invalidate(teachersListProvider);
      ref.invalidate(teacherReplacementDirectoryProvider);
      ref.invalidate(teacherTransferHistoryProvider);
      if (!mounted) return;
      final transferred = result['transferred'] as Map? ?? const {};
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Transfer complete: ${transferred['classes'] ?? 0} classes, '
            '${transferred['pendingReviews'] ?? 0} pending reviews moved.',
          ),
        ),
      );
      setState(() {
        _oldTeacherId = null;
        _newTeacherId = null;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Teacher transfer failed: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final teachersAsync = ref.watch(teacherReplacementDirectoryProvider);
    final historyAsync = ref.watch(teacherTransferHistoryProvider);

    return AdminPage(
      onRefresh: () async {
        ref.invalidate(teacherReplacementDirectoryProvider);
        ref.invalidate(teacherTransferHistoryProvider);
      },
      header: const AdminPageHeader(
        title: 'Teacher Replacement',
        subtitle:
            'Transfer active school responsibilities with an audit trail.',
        breadcrumbs: [
          AdminCrumb('Teachers', route: '/admin/teachers'),
          AdminCrumb('Replacement')
        ],
      ),
      children: [
        AdminSectionCard(
          title: 'Transfer responsibilities',
          subtitle:
              'The former teacher is deactivated. Student and academic history is retained.',
          child: teachersAsync.when(
            loading: () => const AdminSkeletonList(),
            error: (error, _) => AdminErrorState(
              message: error.toString(),
              onRetry: () =>
                  ref.invalidate(teacherReplacementDirectoryProvider),
            ),
            data: (allTeachers) {
              final activeTeachers = allTeachers
                  .where((teacher) => teacher.status == 'ACTIVE')
                  .toList();
              final oldValue = activeTeachers.any((t) => t.id == _oldTeacherId)
                  ? _oldTeacherId
                  : null;
              final newValue = activeTeachers.any((t) => t.id == _newTeacherId)
                  ? _newTeacherId
                  : null;
              TeacherModel? findTeacher(String? id) {
                for (final teacher in activeTeachers) {
                  if (teacher.id == id) return teacher;
                }
                return null;
              }

              final oldTeacher = findTeacher(oldValue);
              final newTeacher = findTeacher(newValue);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: oldValue,
                    decoration: const InputDecoration(
                      labelText: 'Teacher leaving / being replaced',
                      border: OutlineInputBorder(),
                    ),
                    items: activeTeachers
                        .map((teacher) => DropdownMenuItem(
                              value: teacher.id,
                              child: Text(
                                '${teacher.name} · ${teacher.employeeNo}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _oldTeacherId = value),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: newValue,
                    decoration: const InputDecoration(
                      labelText: 'Replacement teacher',
                      border: OutlineInputBorder(),
                    ),
                    items: activeTeachers
                        .where((teacher) => teacher.id != oldValue)
                        .map((teacher) => DropdownMenuItem(
                              value: teacher.id,
                              child: Text(
                                '${teacher.name} · ${teacher.employeeNo}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: _saving
                        ? null
                        : (value) => setState(() => _newTeacherId = value),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed:
                        _saving || oldTeacher == null || newTeacher == null
                            ? null
                            : () => _replace(oldTeacher, newTeacher),
                    icon: _saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.swap_horiz),
                    label: Text(
                        _saving ? 'Transferring…' : 'Transfer and deactivate'),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Attendance, marks, reviewed submissions, exam results, and student history are not reassigned or deleted.',
                    style: TextStyle(color: t.textMuted, fontSize: 13),
                  ),
                ],
              );
            },
          ),
        ),
        AdminSectionCard(
          title: 'Transfer history',
          subtitle:
              'Shows who was replaced, who received the work, and the admin who completed it.',
          child: historyAsync.when(
            loading: () => const AdminSkeletonList(),
            error: (error, _) => AdminErrorState(
              message: error.toString(),
              onRetry: () => ref.invalidate(teacherTransferHistoryProvider),
            ),
            data: (history) {
              if (history.isEmpty) {
                return Text(
                  'No teacher transfers have been recorded yet.',
                  style: TextStyle(color: t.textMuted),
                );
              }
              return Column(
                children: history.map((entry) {
                  final metadata = _map(entry['metadata']);
                  final oldTeacher = _map(metadata['oldTeacher']);
                  final newTeacher = _map(metadata['newTeacher']);
                  final admin = _map(metadata['admin']);
                  final transferred = _map(metadata['transferred']);
                  final date =
                      DateTime.tryParse(entry['createdAt']?.toString() ?? '');
                  final classes =
                      (transferred['classRoomIds'] as List?)?.length ?? 0;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: t.primary.withValues(alpha: 0.1),
                      child: Icon(Icons.swap_horiz, color: t.primary),
                    ),
                    title: Text(
                      '${oldTeacher['name'] ?? 'Former teacher'} → ${newTeacher['name'] ?? 'Replacement teacher'}',
                      style: TextStyle(
                          color: t.textPrimary, fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${date?.toLocal().toString().split('.').first ?? 'Date unavailable'}\n'
                      'Admin: ${admin['name'] ?? entry['actorId'] ?? 'Unknown'} · '
                      '$classes classes · '
                      '${(transferred['pendingHomeworkAssignmentIds'] as List?)?.length ?? 0} pending assignments · '
                      '${(transferred['pendingHomeworkSubmissionIds'] as List?)?.length ?? 0} pending reviews',
                    ),
                    isThreeLine: true,
                  );
                }).toList(),
              );
            },
          ),
        ),
      ],
    );
  }

  Map<String, dynamic> _map(Object? value) => value is Map
      ? Map<String, dynamic>.from(value)
      : const <String, dynamic>{};
}
