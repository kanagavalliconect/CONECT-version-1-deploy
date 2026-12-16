import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/attendance_provider.dart';

class TeacherAttendanceDashboardPage extends ConsumerStatefulWidget {
  const TeacherAttendanceDashboardPage({super.key});

  @override
  ConsumerState<TeacherAttendanceDashboardPage> createState() =>
      _TeacherAttendanceDashboardPageState();
}

class _TeacherAttendanceDashboardPageState
    extends ConsumerState<TeacherAttendanceDashboardPage> {
  DateTime _date = DateTime.now();
  String _session = 'MORNING';
  String? _teacherId;
  String? _department;
  final TextEditingController _cutoffController = TextEditingController();
  bool _savingCutoff = false;
  final Set<String> _savingTeacherIds = <String>{};

  TeacherAttendanceFilter get _filter => TeacherAttendanceFilter(
        date: _date,
        session: _session,
        teacherId: _teacherId,
        department: _department,
      );

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _cutoffController.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (selected != null) {
      setState(() => _date = selected);
    }
  }

  Future<void> _saveCutoff() async {
    final value = _cutoffController.text.trim();
    if (!RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(value)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Enter the time in 24-hour HH:MM format.')),
      );
      return;
    }
    setState(() => _savingCutoff = true);
    try {
      await ref
          .read(attendanceRepositoryProvider)
          .updateTeacherLateCutoff(value);
      ref.invalidate(teacherRecordsProvider(_filter));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Late cutoff updated to $value.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update late cutoff: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingCutoff = false);
    }
  }

  Future<void> _markTeacherAttendance(
    Map<String, dynamic> item,
    String status,
  ) async {
    final teacher = item['teacher'] is Map
        ? Map<String, dynamic>.from(item['teacher'] as Map)
        : <String, dynamic>{};
    final teacherId = teacher['id']?.toString() ?? '';
    if (teacherId.isEmpty || _savingTeacherIds.contains(teacherId)) return;
    setState(() => _savingTeacherIds.add(teacherId));
    try {
      await ref.read(attendanceRepositoryProvider).markTeacherAttendance(
            teacherId: teacherId,
            date: _date,
            session: _session,
            status: status,
          );
      ref.invalidate(teacherRecordsProvider(_filter));
      await ref.read(teacherRecordsProvider(_filter).future);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('${teacher['name'] ?? 'Teacher'} marked $status.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Could not update teacher attendance: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingTeacherIds.remove(teacherId));
    }
  }

  String _dateLabel(DateTime date) => '${date.day}/${date.month}/${date.year}';
  String _sessionLabel(String session) =>
      session == 'EVENING' ? 'Evening session' : 'Morning session';

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final attendance = ref.watch(teacherRecordsProvider(_filter));

    return Scaffold(
      backgroundColor: t.background,
      body: RefreshIndicator(
        color: t.primary,
        onRefresh: () async => ref.invalidate(teacherRecordsProvider(_filter)),
        child: attendance.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(24),
            children: [
              const SizedBox(height: 100),
              const Icon(Icons.error_outline, color: Colors.red, size: 42),
              const SizedBox(height: 12),
              Text('Unable to load teacher attendance: $error',
                  textAlign: TextAlign.center),
              Center(
                child: TextButton(
                  onPressed: () =>
                      ref.invalidate(teacherRecordsProvider(_filter)),
                  child: const Text('Retry'),
                ),
              ),
            ],
          ),
          data: (data) {
            final teachers = (data['teachers'] as List? ?? [])
                .whereType<Map>()
                .map((row) => Map<String, dynamic>.from(row))
                .toList();
            final departments = (data['departments'] as List? ?? [])
                .map((value) => value.toString())
                .toList();
            final items = (data['items'] as List? ?? [])
                .whereType<Map>()
                .map((row) => Map<String, dynamic>.from(row))
                .toList();
            final stats = data['stats'] is Map
                ? Map<String, dynamic>.from(data['stats'] as Map)
                : <String, dynamic>{};
            final lateAfter = data['lateAfter']?.toString() ?? '09:00';
            if (!_cutoffController.text.isNotEmpty) {
              _cutoffController.text = lateAfter;
            }

            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: 8 + (items.isEmpty ? 1 : items.length),
              itemBuilder: (context, index) {
                if (index == 0) return _filterCard(t, teachers, departments);
                if (index == 1) return const SizedBox(height: 14);
                if (index == 2) return _cutoffCard(t, lateAfter);
                if (index == 3) return const SizedBox(height: 16);
                if (index == 4) return _stats(t, stats);
                if (index == 5) return const SizedBox(height: 18);
                if (index == 6) {
                  return Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Attendance · ${_dateLabel(_date)} · ${_sessionLabel(_session)}',
                          style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Text('Auto refresh 20s',
                          style:
                              TextStyle(color: t.textSecondary, fontSize: 11)),
                    ],
                  );
                }
                if (index == 7) {
                  return const SizedBox(height: 10);
                }
                if (index == 8 && items.isEmpty) {
                  return _empty(t, 'No teachers match these filters.');
                }
                return _teacherRow(t, items[index - 8]);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _filterCard(
    ThemeTokens t,
    List<Map<String, dynamic>> teachers,
    List<String> departments,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: _chooseDate,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Attendance date',
                prefixIcon: Icon(Icons.calendar_today_outlined),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              child: Row(
                children: [
                  Expanded(child: Text(_dateLabel(_date))),
                  Text('Change', style: TextStyle(color: t.primary)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _session,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Attendance session',
              prefixIcon: Icon(Icons.wb_sunny_outlined),
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: const [
              DropdownMenuItem(value: 'MORNING', child: Text('Morning')),
              DropdownMenuItem(value: 'EVENING', child: Text('Evening')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _session = value);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _teacherId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Teacher',
              prefixIcon: Icon(Icons.person_outline_rounded),
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<String>(
                  value: null, child: Text('All teachers')),
              ...teachers.map((teacher) => DropdownMenuItem<String>(
                    value: teacher['id']?.toString(),
                    child: Text(
                      '${teacher['name'] ?? 'Teacher'} · ${teacher['employeeNo'] ?? ''}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  )),
            ],
            onChanged: (value) => setState(() => _teacherId = value),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _department,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Department',
              prefixIcon: Icon(Icons.account_tree_outlined),
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<String>(
                  value: null, child: Text('All departments')),
              ...departments.map((department) => DropdownMenuItem<String>(
                    value: department,
                    child: Text(department, overflow: TextOverflow.ellipsis),
                  )),
            ],
            onChanged: (value) => setState(() => _department = value),
          ),
        ],
      ),
    );
  }

  Widget _cutoffCard(ThemeTokens t, String lateAfter) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _cutoffController,
              keyboardType: TextInputType.datetime,
              decoration: InputDecoration(
                labelText: 'Late after (24-hour time)',
                hintText: '09:00',
                helperText: 'Current cutoff: $lateAfter',
                prefixIcon: const Icon(Icons.schedule_rounded),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: _savingCutoff ? null : _saveCutoff,
            style: FilledButton.styleFrom(
              backgroundColor: t.primary,
              foregroundColor: Colors.white,
            ),
            child: _savingCutoff
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Save'),
          ),
        ],
      ),
    );
  }

  Widget _stats(ThemeTokens t, Map<String, dynamic> stats) {
    int value(String key) => (stats[key] as num?)?.toInt() ?? 0;
    final values = [
      ('Present', value('present'), t.success),
      ('Absent', value('absent'), t.danger),
      ('Late', value('late'), t.warning),
      ('Unmarked', value('unmarked'), t.textSecondary),
    ];
    return Row(
      children: values.map((stat) {
        return Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: t.border),
            ),
            child: Column(
              children: [
                Text('${stat.$2}',
                    style: TextStyle(
                        color: stat.$3,
                        fontWeight: FontWeight.w900,
                        fontSize: 19)),
                const SizedBox(height: 3),
                Text(stat.$1,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: t.textSecondary, fontSize: 10)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _teacherRow(ThemeTokens t, Map<String, dynamic> item) {
    final teacher = item['teacher'] is Map
        ? Map<String, dynamic>.from(item['teacher'] as Map)
        : <String, dynamic>{};
    final status = item['status']?.toString() ?? 'UNMARKED';
    final color = switch (status) {
      'PRESENT' => t.success,
      'ABSENT' => t.danger,
      'LATE' => t.warning,
      _ => t.textSecondary,
    };
    final isSaving = _savingTeacherIds.contains(teacher['id']?.toString());

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: .1),
            foregroundColor: color,
            child: Text(
              '${teacher['name'] ?? 'T'}'.trim().isEmpty
                  ? 'T'
                  : '${teacher['name']}'.trim()[0].toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${teacher['name'] ?? 'Teacher'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: t.textPrimary, fontWeight: FontWeight.w700)),
                Text(
                  '${teacher['employeeNo'] ?? 'No employee ID'} · ${teacher['department'] ?? 'Unassigned'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.textSecondary, fontSize: 11),
                ),
                Text(
                  status == 'UNMARKED'
                      ? 'Attendance has not been marked'
                      : 'Marked by school administration · ${_sessionLabel(_session)}',
                  style: TextStyle(color: t.textSecondary, fontSize: 11),
                ),
                const SizedBox(height: 7),
                if (isSaving)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _attendanceStatusButton(
                        t,
                        item,
                        'P',
                        'PRESENT',
                        t.success,
                        status == 'PRESENT',
                      ),
                      const SizedBox(width: 6),
                      _attendanceStatusButton(
                        t,
                        item,
                        'A',
                        'ABSENT',
                        t.danger,
                        status == 'ABSENT',
                      ),
                      const SizedBox(width: 6),
                      _attendanceStatusButton(
                        t,
                        item,
                        'L',
                        'LATE',
                        t.warning,
                        status == 'LATE',
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(status,
                style: TextStyle(
                    color: color, fontSize: 10, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _attendanceStatusButton(
    ThemeTokens t,
    Map<String, dynamic> item,
    String label,
    String status,
    Color color,
    bool selected,
  ) {
    return Tooltip(
      message: switch (status) {
        'PRESENT' => 'Mark Present',
        'ABSENT' => 'Mark Absent',
        _ => 'Mark Late',
      },
      child: SizedBox(
        width: 38,
        height: 32,
        child: OutlinedButton(
          onPressed: () => _markTeacherAttendance(item, status),
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            backgroundColor:
                selected ? color.withValues(alpha: .12) : t.surface,
            padding: EdgeInsets.zero,
            minimumSize: const Size(38, 32),
            side: BorderSide(
                color: selected ? color : color.withValues(alpha: .45)),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child:
              Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ),
    );
  }

  Widget _empty(ThemeTokens t, String message) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: t.border),
        ),
        child: Center(
          child: Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(color: t.textSecondary)),
        ),
      );
}
