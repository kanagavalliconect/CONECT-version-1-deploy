import 'package:flutter/material.dart';

import '../../core/theme/theme_tokens.dart';

/// Print-like weekday grid used by the school weekly timetable screens.
/// Timetable entries keep their original period/day identifiers and actions;
/// this widget only changes their weekly presentation.
class WeeklyTimetableGrid extends StatelessWidget {
  const WeeklyTimetableGrid({
    required this.entries,
    required this.theme,
    this.className = '',
    this.name = '',
    super.key,
  });

  final List<Map<String, dynamic>> entries;
  final ThemeTokens theme;
  final String name;
  final String className;

  static const _dayNames = <int, String>{
    1: 'MON',
    2: 'TUE',
    3: 'WED',
    4: 'THU',
    5: 'FRI',
    6: 'SAT',
    7: 'SUN',
  };

  int _number(dynamic value, [int fallback = 0]) => value is num
      ? value.toInt()
      : int.tryParse(value?.toString() ?? '') ?? fallback;

  String _value(Map<String, dynamic> entry, String key) =>
      entry[key]?.toString().trim() ?? '';

  @override
  Widget build(BuildContext context) {
    final days = <int>{1, 2, 3, 4, 5};
    for (final entry in entries) {
      final day = _number(entry['dayOfWeek']);
      if (day >= 6 && day <= 7) days.add(day);
    }
    final orderedDays = days.toList()..sort();
    final periods = entries
        .map((entry) => _number(entry['period']))
        .where((period) => period > 0)
        .toSet()
        .toList()
      ..sort();
    final bySlot = <String, Map<String, dynamic>>{};
    for (final entry in entries) {
      bySlot['${_number(entry['dayOfWeek'])}:${_number(entry['period'])}'] =
          entry;
    }

    final timeWidth = 92.0;
    final dayWidth = 142.0;
    final noteWidth = 110.0;
    final totalWidth = timeWidth + dayWidth * orderedDays.length + noteWidth;
    final borderColor = theme.border;
    final headerFill = theme.surfaceAlt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  'Class Schedule',
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontFamily: 'serif',
                    fontSize: 32,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              SizedBox(
                width: 190,
                child: Column(
                  children: [
                    _identityLine('NAME', name, theme),
                    const SizedBox(height: 7),
                    _identityLine('CLASS', className, theme),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: theme.surface,
            border: Border.all(color: borderColor),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: totalWidth,
              child: Column(
                children: [
                  _gridRow(
                    width: totalWidth,
                    cells: [
                      _cell('TIME', timeWidth, headerFill, borderColor,
                          header: true),
                      ...orderedDays.map((day) => _cell(
                            _dayNames[day]!,
                            dayWidth,
                            headerFill,
                            borderColor,
                            header: true,
                          )),
                      _cell('NOTE', noteWidth, headerFill, borderColor,
                          header: true),
                    ],
                    height: 48,
                  ),
                  for (var index = 0; index < periods.length; index++)
                    _gridRow(
                      width: totalWidth,
                      cells: [
                        _cell(
                          _periodTime(periods[index], entries),
                          timeWidth,
                          index.isEven ? theme.surfaceAlt : theme.surface,
                          borderColor,
                          subtitle: 'Period ${periods[index]}',
                          header: true,
                        ),
                        ...orderedDays.map((day) {
                          final entry = bySlot['$day:${periods[index]}'];
                          return _cell(
                            entry == null ? '' : _entryText(entry),
                            dayWidth,
                            theme.surface,
                            borderColor,
                            detail: entry == null
                                ? null
                                : _value(entry, 'teacherName'),
                            alignStart: true,
                          );
                        }),
                        _cell('', noteWidth, theme.surface, borderColor,
                            alignStart: true),
                      ],
                      height: 76,
                    ),
                  if (periods.isEmpty)
                    SizedBox(
                      height: 76,
                      child: Center(
                        child: Text(
                          'No periods scheduled',
                          style: TextStyle(color: theme.textMuted),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _periodTime(int period, List<Map<String, dynamic>> source) {
    Map<String, dynamic>? entry;
    for (final item in source) {
      if (_number(item['period']) == period) {
        entry = item;
        break;
      }
    }
    final start = _value(entry ?? const {}, 'startTime');
    final end = _value(entry ?? const {}, 'endTime');
    if (start.isNotEmpty || end.isNotEmpty) {
      return [start, end].where((value) => value.isNotEmpty).join('–');
    }
    return 'Period $period';
  }

  String _entryText(Map<String, dynamic> entry) {
    final period = _value(entry, 'subject');
    return period.isEmpty ? '—' : period;
  }

  Widget _identityLine(String label, String value, ThemeTokens t) => Row(
        children: [
          Text(label,
              style: TextStyle(
                color: t.textMuted,
                fontFamily: 'serif',
                fontSize: 13,
                letterSpacing: 1.4,
              )),
          const SizedBox(width: 9),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 22),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: t.border)),
              ),
              child: Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.textPrimary, fontSize: 12)),
            ),
          ),
        ],
      );

  Widget _gridRow({
    required double width,
    required List<Widget> cells,
    required double height,
  }) =>
      SizedBox(
        width: width,
        height: height,
        child: Row(children: cells),
      );

  Widget _cell(
    String text,
    double width,
    Color background,
    Color border, {
    bool header = false,
    bool alignStart = false,
    String? subtitle,
    String? detail,
  }) =>
      Container(
        width: width,
        height: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: border, width: 0.7),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment:
              alignStart ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
            Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: alignStart ? TextAlign.start : TextAlign.center,
              style: TextStyle(
                color: theme.textPrimary,
                fontFamily: header ? 'serif' : null,
                fontSize: header ? 13 : 12,
                letterSpacing: header ? 1.1 : 0,
                fontWeight: header ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            if (subtitle != null && subtitle.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(subtitle,
                  style: TextStyle(color: theme.textMuted, fontSize: 9)),
            ],
            if (detail != null && detail.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: theme.textMuted, fontSize: 10)),
            ],
          ],
        ),
      );
}
