import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/students_provider.dart' show classesProvider;
import '../../../data/models/attendance_models.dart';

class DailyAttendancePage extends ConsumerStatefulWidget {
  final String? initialClassRoomId;

  const DailyAttendancePage({super.key, this.initialClassRoomId});

  @override
  ConsumerState<DailyAttendancePage> createState() =>
      _DailyAttendancePageState();
}

class _DailyAttendancePageState extends ConsumerState<DailyAttendancePage> {
  String? _classRoomId;
  DateTime _date = DateTime.now();
  String _session = 'MORNING';
  // local overrides: studentUserId -> status
  final Map<String, String> _overrides = {};
  bool _saving = false;

  DailyAttendanceParams get _attendanceParams => DailyAttendanceParams(
        classRoomId: _classRoomId!,
        date: _date,
        session: _session,
      );

  @override
  void initState() {
    super.initState();
    _classRoomId = widget.initialClassRoomId;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() {
        _date = picked;
        _overrides.clear();
      });
    }
  }

  Future<void> _save(DailyAttendanceModel m) async {
    if (_overrides.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No changes to save')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final records = _overrides.entries
          .map((e) => {'studentUserId': e.key, 'status': e.value})
          .toList();
      await ref.read(attendanceRepositoryProvider).markDaily(
            classRoomId: m.classRoomId,
            date: m.date,
            session: _session,
            records: records,
          );
      _overrides.clear();
      ref.invalidate(dailyAttendanceProvider(
        _attendanceParams,
      ));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Attendance saved')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final classesAsync = ref.watch(classesProvider);

    return Scaffold(
      backgroundColor: t.background,
      body: Column(
        children: [
          Container(
            color: t.surface,
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                classesAsync.when(
                  loading: () => const SizedBox(height: 42),
                  error: (_, __) => const SizedBox(height: 42),
                  data: (classes) => DropdownButtonFormField<String?>(
                    value: _classRoomId,
                    dropdownColor: t.surface,
                    style: TextStyle(color: t.textPrimary),
                    decoration: _dropDecoration(t, 'Class'),
                    items: [
                      const DropdownMenuItem(
                          value: null, child: Text('Select class')),
                      ...classes.map((c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.label),
                          )),
                    ],
                    onChanged: (v) {
                      setState(() {
                        _classRoomId = v;
                        _overrides.clear();
                      });
                    },
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 12),
                    decoration: BoxDecoration(
                      color: t.background,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.calendar_today,
                            size: 16, color: t.textMuted),
                        const SizedBox(width: 8),
                        Text(
                          '${_date.day}/${_date.month}/${_date.year}',
                          style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        Text('Change',
                            style: TextStyle(
                                fontSize: 12,
                                color: t.primary,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _session,
                  decoration: _dropDecoration(t, 'Attendance session'),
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
                        _overrides.clear();
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          if (_overrides.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: t.primary.withOpacity(0.08),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 14, color: t.primary),
                  const SizedBox(width: 6),
                  Text('${_overrides.length} pending change(s)',
                      style: TextStyle(
                          fontSize: 11.5,
                          color: t.primary,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          Expanded(
            child: _classRoomId == null
                ? Center(
                    child: Text('Select a class to mark attendance',
                        style: TextStyle(color: t.textMuted)))
                : ref
                    .watch(dailyAttendanceProvider(_attendanceParams))
                    .when(
                      loading: () => Center(
                          child: CircularProgressIndicator(color: t.primary)),
                      error: (e, _) => Center(
                          child: Text('$e', style: TextStyle(color: t.danger))),
                      data: (m) => ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: m.students.length,
                        itemBuilder: (_, i) => _studentRow(t, m, m.students[i]),
                      ),
                    ),
          ),
          if (_classRoomId != null && _overrides.isNotEmpty)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  height: 48,
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _saving
                        ? null
                        : () async {
                            final m = await ref.read(
                              dailyAttendanceProvider(_attendanceParams)
                                  .future,
                            );
                            _save(m);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: t.primary,
                      foregroundColor: t.textOnPrimary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _saving
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: t.textOnPrimary),
                          )
                        : const Text('Save Attendance',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _studentRow(
      ThemeTokens t, DailyAttendanceModel m, DailyAttendanceRow s) {
    final current = _overrides[s.studentUserId] ?? s.status;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border, width: 1.2),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: t.primary.withOpacity(0.1),
            child: Text(
              s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
              style: TextStyle(
                  color: t.primary, fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.name,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: t.textPrimary)),
                Text(
                  'Adm ${s.admissionNo}'
                  '${s.rollNo != null ? ' Â· Roll ${s.rollNo}' : ''}',
                  style: TextStyle(fontSize: 11, color: t.textMuted),
                ),
              ],
            ),
          ),
          _statusPill(t, 'P', 'PRESENT', current, s.studentUserId),
          const SizedBox(width: 4),
          _statusPill(t, 'A', 'ABSENT', current, s.studentUserId),
          const SizedBox(width: 4),
          _statusPill(t, 'L', 'LATE', current, s.studentUserId),
        ],
      ),
    );
  }

  Widget _statusPill(ThemeTokens t, String label, String statusValue,
      String? current, String userId) {
    final selected = current == statusValue;
    final color = statusValue == 'PRESENT'
        ? t.success
        : statusValue == 'ABSENT'
            ? t.danger
            : t.warning;
    return GestureDetector(
      onTap: () => setState(() => _overrides[userId] = statusValue),
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? color : t.background,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: selected ? color : t.border, width: selected ? 0 : 1.2),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : t.textMuted,
            fontWeight: FontWeight.w900,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  InputDecoration _dropDecoration(ThemeTokens t, String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: t.textMuted, fontSize: 12),
      filled: true,
      fillColor: t.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    );
  }
}
