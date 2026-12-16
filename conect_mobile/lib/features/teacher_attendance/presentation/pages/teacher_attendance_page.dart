import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../homework/presentation/providers/homework_providers.dart';
import '../../../shell/presentation/shell_page.dart';
import '../providers/teacher_attendance_providers.dart';

class TeacherAttendancePage extends ConsumerStatefulWidget {
  const TeacherAttendancePage({super.key});

  @override
  ConsumerState<TeacherAttendancePage> createState() =>
      _TeacherAttendancePageState();
}

class _TeacherAttendancePageState extends ConsumerState<TeacherAttendancePage> {
  String? _classRoomId;
  DateTime _date = DateTime.now();
  String _session = 'MORNING';
  final Map<String, String> _statuses = {};
  bool _saving = false;

  String get _dateKey => '${_date.year.toString().padLeft(4, '0')}-'
      '${_date.month.toString().padLeft(2, '0')}-'
      '${_date.day.toString().padLeft(2, '0')}';
  String get _attendanceKey => '$_classRoomId::$_dateKey::$_session';

  String _className(Map<String, dynamic> item) {
    final name = item['name'] ?? item['className'] ?? 'Class';
    final section = item['section'] ?? item['sectionName'];

    return section == null || section.toString().isEmpty
        ? name.toString()
        : '${name.toString()} - ${section.toString()}';
  }

  Future<void> _chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );

    if (selected != null) {
      setState(() {
        _date = selected;
        _statuses.clear();
      });
    }
  }

  Future<void> _save(Map<String, dynamic> attendance) async {
    final students = (attendance['students'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final records = <Map<String, dynamic>>[];

    for (final student in students) {
      final id = student['studentId']?.toString() ?? '';
      final status = _statuses[id] ?? student['status']?.toString();

      if (id.isNotEmpty && status != null && status.isNotEmpty) {
        records.add({
          'studentId': id,
          'status': status,
        });
      }
    }

    if (records.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Select attendance status for at least one student.',
          ),
        ),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      await ref.read(teacherAttendanceRepositoryProvider).saveAttendance(
            classRoomId: _classRoomId!,
            date: _dateKey,
            session: _session,
            records: records,
          );

      ref.invalidate(
        teacherAttendanceProvider(_attendanceKey),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${records.length} attendance records saved.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to save attendance: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final classesAsync = ref.watch(teacherClassesProvider);
    final t = ref.watch(themeTokensProvider);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Open navigation menu',
          color: Colors.white,
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () {
            final shell = ShellPage.shellScaffoldKey.currentState;
            shell?.openDrawer();
          },
        ),
        title: const Text(
          'Student Attendance',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.refresh,
              color: Colors.white,
            ),
            tooltip: 'Refresh attendance',
            onPressed: () {
              if (_classRoomId != null) {
                ref.invalidate(
                    teacherAttendanceProvider(_attendanceKey),
                );
              } else {
                ref.invalidate(teacherClassesProvider);
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: classesAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(),
          ),
          error: (e, _) => Center(
            child: Text('Unable to load classes: $e'),
          ),
          data: (classes) {
            final validClasses = classes
                .where((e) => (e['id']?.toString() ?? '').isNotEmpty)
                .toList();

            final selectedId = validClasses.any(
              (e) => e['id'].toString() == _classRoomId,
            )
                ? _classRoomId
                : null;

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedId,
                  hint: Text(
                    validClasses.isEmpty
                        ? 'No classes assigned'
                        : 'Select a class',
                  ),
                  decoration: InputDecoration(
                    labelText: 'Class',
                    filled: true,
                    fillColor: t.surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: t.primary, width: 1.6),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: t.primary, width: 2),
                    ),
                  ),
                  items: validClasses.map((item) {
                    return DropdownMenuItem<String>(
                      value: item['id'].toString(),
                      child: Text(_className(item)),
                    );
                  }).toList(),
                  onChanged: validClasses.isEmpty
                      ? null
                      : (value) {
                          setState(() {
                            _classRoomId = value;
                            _statuses.clear();
                          });
                        },
                ),
                if (validClasses.isEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Ask your admin to assign you to a class, then refresh.',
                    style: TextStyle(color: t.textMuted, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 10),
                Material(
                  color: t.surfaceAlt,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _chooseDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 15,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.calendar_today_outlined,
                              size: 20, color: t.textPrimary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '${_date.day}/${_date.month}/${_date.year}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _chooseDate,
                            child: Text('Change',
                                style: TextStyle(color: t.primary)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _session,
                  decoration: InputDecoration(
                    labelText: 'Attendance session',
                    prefixIcon: const Icon(Icons.wb_sunny_outlined),
                    filled: true,
                    fillColor: t.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: 'MORNING', child: Text('Morning')),
                    DropdownMenuItem(
                        value: 'EVENING', child: Text('Evening')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _session = value;
                        _statuses.clear();
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),
                if (selectedId == null)
                  const Center(
                    child: Text('Select a class to view students.'),
                  )
                else
                  _attendanceContent(selectedId),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _attendanceContent(String classRoomId) {
    final t = ref.watch(themeTokensProvider);
    const statusOptions = <({String value, String label, String short})>[
      (value: 'PRESENT', label: 'Present', short: 'P'),
      (value: 'ABSENT', label: 'Absent', short: 'A'),
      (value: 'LATE', label: 'Late', short: 'L'),
    ];
    final key = '$classRoomId::$_dateKey::$_session';
    final attendanceAsync = ref.watch(teacherAttendanceProvider(key));

    return attendanceAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(35),
        child: Center(
          child: CircularProgressIndicator(),
        ),
      ),
      error: (e, _) => Column(
        children: [
          Text('Unable to load attendance: $e'),
          TextButton(
            onPressed: () => ref.invalidate(
              teacherAttendanceProvider(key),
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
      data: (data) {
        final students = (data['students'] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${data['classRoom']?['name'] ?? 'Class'}'
              '  •  ${students.length} Students',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            if (students.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: Text('No active students in this class.'),
                ),
              ),
            ...students.map((student) {
              final id = student['studentId']?.toString() ?? '';
              final savedStatus = student['status']?.toString();
              final currentStatus = _statuses[id] ?? savedStatus;

              final name = '${student['name'] ?? 'Student'}';
              final admission = student['admissionNo'] ??
                  student['admissionNumber'] ??
                  student['rollNo'];

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: t.textPrimary, width: 1.1),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: t.surfaceAlt,
                      child: Text(
                        name.trim().isEmpty
                            ? 'S'
                            : name.trim()[0].toUpperCase(),
                        style: TextStyle(
                          color: t.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              )),
                          if (admission != null)
                            Text('Adm ${admission.toString()}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.textSecondary,
                                  fontSize: 12,
                                )),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    for (final option in statusOptions) ...[
                      if (option != statusOptions.first)
                        const SizedBox(width: 6),
                      Tooltip(
                        message: option.label,
                        child: Semantics(
                          button: true,
                          selected: currentStatus == option.value,
                          label: option.label,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: id.isEmpty
                                ? null
                                : () => setState(
                                    () => _statuses[id] = option.value),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 38,
                              height: 38,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: currentStatus == option.value
                                    ? t.primary
                                    : t.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: currentStatus == option.value
                                      ? t.primary
                                      : t.textPrimary,
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                option.short,
                                style: TextStyle(
                                  color: currentStatus == option.value
                                      ? Colors.white
                                      : t.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed:
                    _saving || students.isEmpty ? null : () => _save(data),
                icon: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save),
                label: Text(
                  _saving ? 'Saving...' : 'Save Attendance',
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
