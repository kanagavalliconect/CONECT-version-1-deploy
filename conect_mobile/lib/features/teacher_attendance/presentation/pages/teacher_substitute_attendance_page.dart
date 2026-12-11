import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../shell/presentation/shell_page.dart';
import '../../data/repositories/substitute_attendance_repository.dart';

class TeacherSubstituteAttendancePage extends ConsumerStatefulWidget {
  const TeacherSubstituteAttendancePage({super.key});

  @override
  ConsumerState<TeacherSubstituteAttendancePage> createState() =>
      _TeacherSubstituteAttendancePageState();
}

class _TeacherSubstituteAttendancePageState
    extends ConsumerState<TeacherSubstituteAttendancePage> {
  final _repository = SubstituteAttendanceRepository();
  late Future<List<Map<String, dynamic>>> _assignments;
  String get _today => DateTime.now().toIso8601String().substring(0, 10);

  @override
  void initState() {
    super.initState();
    _assignments = _repository.teacherAssignments(_today);
  }

  Future<void> _reload() async {
    final future = _repository.teacherAssignments(_today);
    setState(() {
      _assignments = future;
    });
    await future;
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          tooltip: 'Open navigation menu',
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () {
            final shell = ShellPage.shellScaffoldKey.currentState;
            if (shell?.hasDrawer ?? false) shell!.openDrawer();
          },
        ),
        title: const Text(
          'Substitute attendance',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _assignments,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return _MessageState(
                message: 'Could not load substitute classes: ${snapshot.error}',
                onRetry: _reload,
              );
            }
            final items = snapshot.data ?? [];
            if (items.isEmpty) {
              return const _MessageState(
                message: 'No substitute classes assigned to you today.',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = items[index];
                final room = item['classRoom'] as Map? ?? {};
                final original = item['originalTeacher'] as Map? ?? {};
                final done = item['status'] == 'COMPLETED';
                return Card(
                  color: t.surface,
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: CircleAvatar(
                      backgroundColor: t.primary.withValues(alpha: .1),
                      child: Icon(Icons.groups_rounded, color: t.primary),
                    ),
                    title: Text(
                        '${room['name'] ?? ''} - ${room['section'] ?? ''}',
                        style: TextStyle(
                            color: t.textPrimary, fontWeight: FontWeight.w800)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Covering for ${original['name'] ?? 'class teacher'}\n${item['markedStudents'] ?? 0} of ${item['totalStudents'] ?? 0} students marked',
                        style: TextStyle(color: t.textMuted),
                      ),
                    ),
                    isThreeLine: true,
                    trailing: Icon(
                      done ? Icons.check_circle : Icons.chevron_right,
                      color: done ? Colors.green : t.primary,
                    ),
                    onTap: () => context.push(
                      '/teacher/substitute-attendance/${item['id']}',
                    ),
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

class TeacherSubstituteClassAttendancePage extends ConsumerStatefulWidget {
  final String assignmentId;
  const TeacherSubstituteClassAttendancePage(
      {super.key, required this.assignmentId});

  @override
  ConsumerState<TeacherSubstituteClassAttendancePage> createState() =>
      _TeacherSubstituteClassAttendancePageState();
}

class _TeacherSubstituteClassAttendancePageState
    extends ConsumerState<TeacherSubstituteClassAttendancePage> {
  final _repository = SubstituteAttendanceRepository();
  late Future<Map<String, dynamic>> _roster;
  final Map<String, String> _selected = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _roster = _repository.roster(widget.assignmentId);
  }

  Future<void> _reload() async {
    final future = _repository.roster(widget.assignmentId);
    setState(() {
      _roster = future;
    });
    await future;
  }

  Future<void> _save() async {
    final records = _selected.entries
        .map((entry) => {'studentId': entry.key, 'status': entry.value})
        .toList();
    if (records.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Select attendance for students first')));
      return;
    }
    setState(() => _saving = true);
    try {
      final result = await _repository.mark(
        assignmentId: widget.assignmentId,
        records: records,
      );
      _selected.clear();
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(result['message']?.toString() ?? 'Attendance saved'),
        ));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        leading: IconButton(
          tooltip: 'Open navigation menu',
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () {
            final shell = ShellPage.shellScaffoldKey.currentState;
            if (shell?.hasDrawer ?? false) shell!.openDrawer();
          },
        ),
        title: const Text(
          'Class attendance',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _roster,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _MessageState(
              message: 'Could not load class students: ${snapshot.error}',
              onRetry: _reload,
            );
          }
          final data = snapshot.data ?? {};
          final assignment = data['assignment'] as Map? ?? {};
          final room = assignment['classRoom'] as Map? ?? {};
          final students = (data['students'] as List? ?? [])
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
          final isComplete = assignment['status'] == 'COMPLETED';
          return Column(
            children: [
              Container(
                width: double.infinity,
                color: t.surface,
                padding: const EdgeInsets.all(16),
                child: Text(
                  '${room['name'] ?? ''} - ${room['section'] ?? ''}  ·  ${assignment['date'] ?? ''}',
                  style: TextStyle(
                      color: t.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800),
                ),
              ),
              Expanded(
                child: students.isEmpty
                    ? Center(
                        child: Text('No active students in this class',
                            style: TextStyle(color: t.textMuted)))
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: students.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final student = students[index];
                          final id = student['studentId'].toString();
                          final existing = student['status']?.toString();
                          final status = existing ?? _selected[id];
                          return Card(
                            color: t.surface,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor:
                                          t.primary.withValues(alpha: .1),
                                      child: Text(
                                        (student['name']
                                                    ?.toString()
                                                    .isNotEmpty ??
                                                false)
                                            ? student['name']
                                                .toString()[0]
                                                .toUpperCase()
                                            : '?',
                                        style: TextStyle(color: t.primary),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                              student['name']?.toString() ??
                                                  'Student',
                                              style: TextStyle(
                                                  color: t.textPrimary,
                                                  fontWeight: FontWeight.w700)),
                                          Text(
                                              'Roll no. ${student['rollNo'] ?? '—'}',
                                              style: TextStyle(
                                                  color: t.textMuted,
                                                  fontSize: 12)),
                                        ],
                                      ),
                                    ),
                                    if (existing != null)
                                      Chip(
                                        label: Text(existing),
                                        backgroundColor:
                                            t.primary.withValues(alpha: .1),
                                      ),
                                  ]),
                                  if (existing == null && !isComplete) ...[
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        for (final option in const [
                                          'PRESENT',
                                          'ABSENT',
                                          'LATE'
                                        ])
                                          ChoiceChip(
                                            label: Text(_label(option)),
                                            selected: status == option,
                                            onSelected: (_) => setState(
                                                () => _selected[id] = option),
                                            selectedColor: t.primary
                                                .withValues(alpha: .16),
                                          ),
                                      ],
                                    ),
                                  ] else if (existing != null &&
                                      student['markedById'] != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                          'Recorded by substitute · ${student['markedAt'] ?? ''}',
                                          style: TextStyle(
                                              color: t.textMuted,
                                              fontSize: 11)),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (!isComplete && students.any((item) => item['status'] == null))
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox.square(
                                dimension: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.save_outlined),
                        label: const Text('Save attendance'),
                        style: FilledButton.styleFrom(
                            backgroundColor: t.primary,
                            foregroundColor: t.textOnPrimary,
                            padding: const EdgeInsets.symmetric(vertical: 14)),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  String _label(String status) => status[0] + status.substring(1).toLowerCase();
}

class _MessageState extends StatelessWidget {
  final String message;
  final Future<void> Function()? onRetry;
  const _MessageState({required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 180),
          Center(
              child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(message, textAlign: TextAlign.center),
          )),
          if (onRetry != null)
            Center(
                child: TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            )),
        ],
      );
}
