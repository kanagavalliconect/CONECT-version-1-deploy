
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../homework/presentation/providers/homework_providers.dart';
import '../providers/teacher_attendance_providers.dart';

class TeacherAttendanceHistoryPage extends ConsumerStatefulWidget {
  const TeacherAttendanceHistoryPage({super.key});

  @override
  ConsumerState<TeacherAttendanceHistoryPage> createState() =>
      _TeacherAttendanceHistoryPageState();
}

class _TeacherAttendanceHistoryPageState
    extends ConsumerState<TeacherAttendanceHistoryPage> {
  String? _classRoomId;
  DateTime _month = DateTime.now();

  String get _monthKey =>
      '${_month.year.toString().padLeft(4, '0')}-'
      '${_month.month.toString().padLeft(2, '0')}';

  Future<void> _chooseMonth() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _month,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Select a date in the required month',
    );

    if (selected != null) {
      setState(() => _month = selected);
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
          icon: const Icon(
            Icons.arrow_back,
            color: Colors.white,
          ),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Attendance History',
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
            tooltip: 'Refresh attendance history',
            onPressed: () {
              if (_classRoomId != null) {
                ref.invalidate(
                  teacherAttendanceHistoryProvider(
                    '$_classRoomId::$_monthKey',
                  ),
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
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<String>(
                  value: selectedId,
                  decoration: const InputDecoration(
                    labelText: 'Select Class',
                    border: OutlineInputBorder(),
                  ),
                  items: validClasses.map((item) {
                    final name =
                        item['name'] ?? item['className'] ?? 'Class';
                    final section =
                        item['section'] ?? item['sectionName'];

                    final label = section == null ||
                            section.toString().isEmpty
                        ? name.toString()
                        : '${name.toString()} - ${section.toString()}';

                    return DropdownMenuItem<String>(
                      value: item['id'].toString(),
                      child: Text(label),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() => _classRoomId = value);
                  },
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _chooseMonth,
                  icon: const Icon(Icons.calendar_month),
                  label: Text('Month: $_monthKey'),
                ),
                const SizedBox(height: 18),
                if (selectedId == null)
                  const Center(
                    child: Text('Select a class to view history.'),
                  )
                else
                  _historyContent(selectedId),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _historyContent(String classRoomId) {
    final key = '$classRoomId::$_monthKey';
    final historyAsync = ref.watch(
      teacherAttendanceHistoryProvider(key),
    );

    return historyAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(),
      ),
      error: (e, _) => Column(
        children: [
          Text('Unable to load attendance history: $e'),
          TextButton(
            onPressed: () => ref.invalidate(
              teacherAttendanceHistoryProvider(key),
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

        final totalPresent = students.fold<int>(
          0,
          (sum, s) => sum + ((s['present'] as num?)?.toInt() ?? 0),
        );

        final totalAbsent = students.fold<int>(
          0,
          (sum, s) => sum + ((s['absent'] as num?)?.toInt() ?? 0),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${data['classRoom']?['name'] ?? 'Class'}'
              ' • ${data['month'] ?? _monthKey}',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SummaryTile(
                    title: 'Present',
                    value: totalPresent,
                    color: Colors.green,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SummaryTile(
                    title: 'Absent',
                    value: totalAbsent,
                    color: Colors.red,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SummaryTile(
                    title: 'Students',
                    value: students.length,
                    color: Colors.blue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (students.isEmpty)
              const Center(
                child: Text('No students found.'),
              ),
            ...students.map((student) {
              final records = (student['records'] as List? ?? [])
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList();

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ExpansionTile(
                  title: Text(
                    student['name']?.toString() ?? 'Student',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Roll No: ${student['rollNo'] ?? '-'}'
                    '  •  Records: ${student['totalRecords'] ?? 0}',
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    16,
                  ),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _CountChip(
                          'Present',
                          student['present'],
                          Colors.green,
                        ),
                        _CountChip(
                          'Absent',
                          student['absent'],
                          Colors.red,
                        ),
                        _CountChip(
                          'Late',
                          student['late'],
                          Colors.orange,
                        ),
                        _CountChip(
                          'Half Day',
                          student['halfDay'],
                          Colors.deepPurple,
                        ),
                        _CountChip(
                          'Leave',
                          student['leave'],
                          Colors.blue,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (records.isEmpty)
                      const Text(
                        'No attendance records for this month.',
                      )
                    else
                      ...records.map((record) {
                        final date =
                            record['date']?.toString() ?? '';
                        final status =
                            record['status']?.toString() ?? '-';

                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.event_note),
                          title: Text(
                            date.length >= 10
                                ? date.substring(0, 10)
                                : date,
                          ),
                          subtitle: Text(
                            record['session']?.toString() == 'EVENING'
                                ? 'Evening session'
                                : 'Morning session',
                          ),
                          trailing: Text(
                            status.replaceAll('_', ' '),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _statusColor(status),
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'PRESENT':
        return Colors.green;
      case 'ABSENT':
        return Colors.red;
      case 'LATE':
        return Colors.orange;
      case 'HALF_DAY':
        return Colors.deepPurple;
      case 'LEAVE':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }
}

class _SummaryTile extends StatelessWidget {
  final String title;
  final int value;
  final Color color;

  const _SummaryTile({
    required this.title,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value.toString(),
            style: TextStyle(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            title,
            style: const TextStyle(fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  final String label;
  final dynamic count;
  final Color color;

  const _CountChip(this.label, this.count, this.color);

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text('$label: ${count ?? 0}'),
      side: BorderSide(
        color: color.withOpacity(0.35),
      ),
      backgroundColor: color.withOpacity(0.08),
      labelStyle: TextStyle(
        color: color,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
