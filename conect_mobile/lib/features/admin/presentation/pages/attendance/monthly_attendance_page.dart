import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/attendance_provider.dart';
import '../../providers/students_provider.dart' show classesProvider;
import '../../../data/models/class_room_model.dart';

class MonthlyAttendancePage extends ConsumerStatefulWidget {
  const MonthlyAttendancePage({super.key});

  @override
  ConsumerState<MonthlyAttendancePage> createState() =>
      _MonthlyAttendancePageState();
}

class _MonthlyAttendancePageState extends ConsumerState<MonthlyAttendancePage> {
  String? _classRoomId;
  String _month = _currentMonth();

  static String _currentMonth() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  Future<void> _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _month = '${picked.year}-${picked.month.toString().padLeft(2, '0')}';
      });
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
                    onChanged: (v) => setState(() => _classRoomId = v),
                  ),
                ),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _pickMonth,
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
                        Icon(Icons.calendar_month,
                            size: 16, color: t.textMuted),
                        const SizedBox(width: 8),
                        Text(_month,
                            style: TextStyle(
                                color: t.textPrimary,
                                fontWeight: FontWeight.w700)),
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
              ],
            ),
          ),
          Expanded(
            child: _classRoomId == null
                ? Center(
                    child: Text('Select a class',
                        style: TextStyle(color: t.textMuted)))
                : ref
                    .watch(monthlyAttendanceProvider(MonthlyParams(
                        classRoomId: _classRoomId!, month: _month)))
                    .when(
                      loading: () => Center(
                          child: CircularProgressIndicator(color: t.primary)),
                      error: (e, _) => Center(
                          child: Text('$e', style: TextStyle(color: t.danger))),
                      data: (m) {
                        if (m.rows.isEmpty) {
                          return Center(
                              child: Text('No students in class',
                                  style: TextStyle(color: t.textMuted)));
                        }
                        return ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: m.rows.length + 1,
                          itemBuilder: (_, i) {
                            if (i == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text('Student',
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: t.textMuted)),
                                    ),
                                    SizedBox(
                                      width: 80,
                                      child: Text('Present',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: t.textMuted)),
                                    ),
                                    SizedBox(
                                      width: 80,
                                      child: Text('Percent',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w800,
                                              color: t.textMuted)),
                                    ),
                                  ],
                                ),
                              );
                            }
                            final r = m.rows[i - 1];
                            final color = r.percent >= 75
                                ? t.success
                                : r.percent >= 50
                                    ? t.warning
                                    : t.danger;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: t.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: t.border, width: 1.2),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(r.name,
                                            style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13,
                                                color: t.textPrimary)),
                                        Text(
                                          'Adm ${r.admissionNo}'
                                          '${r.rollNo != null ? ' Â· Roll ${r.rollNo}' : ''}',
                                          style: TextStyle(
                                              fontSize: 10.5,
                                              color: t.textMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: 80,
                                    child: Text('${r.present}/${r.total}',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: t.textPrimary)),
                                  ),
                                  SizedBox(
                                    width: 80,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 4),
                                      decoration: BoxDecoration(
                                        color: color.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text('${r.percent}%',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                              color: color,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 11.5)),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
          ),
        ],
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
