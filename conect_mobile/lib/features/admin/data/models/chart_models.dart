class NamedValue {
  final String key;
  final String label;
  final int value;
  NamedValue({required this.key, required this.label, required this.value});
  factory NamedValue.fromJson(Map<String, dynamic> j) => NamedValue(
        key: (j['key'] ?? j['label'] ?? '').toString(),
        label: (j['label'] ?? j['key'] ?? '').toString(),
        value: (j['value'] ?? j['count'] ?? 0) as int,
      );
}

class ClassStrengthRow {
  final String label;
  final int boys, girls, total;
  ClassStrengthRow(
      {required this.label,
      required this.boys,
      required this.girls,
      required this.total});
  factory ClassStrengthRow.fromJson(Map<String, dynamic> j) => ClassStrengthRow(
        label: j['label']?.toString() ?? '',
        boys: (j['boys'] as num?)?.toInt() ?? 0,
        girls: (j['girls'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toInt() ?? 0,
      );
}

class ClassAttendanceRow {
  final String label;
  final int present, absent, leave, unmarked;
  ClassAttendanceRow(
      {required this.label,
      required this.present,
      required this.absent,
      required this.leave,
      required this.unmarked});
  factory ClassAttendanceRow.fromJson(Map<String, dynamic> j) =>
      ClassAttendanceRow(
        label: j['label']?.toString() ?? '',
        present: (j['present'] as num?)?.toInt() ?? 0,
        absent: (j['absent'] as num?)?.toInt() ?? 0,
        leave: (j['leave'] as num?)?.toInt() ?? 0,
        unmarked: (j['unmarked'] as num?)?.toInt() ?? 0,
      );
}

class FeeProgress {
  final int expected, collected, percent;
  FeeProgress(
      {required this.expected, required this.collected, required this.percent});
  factory FeeProgress.fromJson(Map<String, dynamic> j) => FeeProgress(
        expected: (j['expected'] as num?)?.toInt() ?? 0,
        collected: (j['collected'] as num?)?.toInt() ?? 0,
        percent: (j['percent'] as num?)?.toInt() ?? 0,
      );
}

class TrendPoint {
  final String date;
  final int percent;
  TrendPoint({required this.date, required this.percent});
  factory TrendPoint.fromJson(Map<String, dynamic> j) => TrendPoint(
        date: j['date']?.toString() ?? '',
        percent: (j['percent'] as num?)?.toInt() ?? 0,
      );
}

class MonthlyPoint {
  final String month;
  final int collected;
  MonthlyPoint({required this.month, required this.collected});
  factory MonthlyPoint.fromJson(Map<String, dynamic> j) => MonthlyPoint(
        month: j['month']?.toString() ?? '',
        collected: (j['collected'] as num?)?.toInt() ?? 0,
      );
}

class AcademicBar {
  final String label;
  final int averagePercent;
  AcademicBar({required this.label, required this.averagePercent});
  factory AcademicBar.fromJson(Map<String, dynamic> j) => AcademicBar(
        label: j['label']?.toString() ?? '',
        averagePercent: (j['averagePercent'] as num?)?.toInt() ?? 0,
      );
}

class FunnelStage {
  final String stage;
  final int count;
  FunnelStage({required this.stage, required this.count});
  factory FunnelStage.fromJson(Map<String, dynamic> j) => FunnelStage(
        stage: j['stage']?.toString() ?? '',
        count: (j['count'] as num?)?.toInt() ?? 0,
      );
}

class HeatmapData {
  final List<Map<String, dynamic>> classes;
  final List<String> days;
  final List<Map<String, dynamic>> cells;
  HeatmapData({required this.classes, required this.days, required this.cells});
  factory HeatmapData.fromJson(Map<String, dynamic> j) => HeatmapData(
        classes: ((j['classes'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        days: ((j['days'] as List?) ?? []).map((e) => e.toString()).toList(),
        cells: ((j['cells'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
      );
}

class ClassComparisonRow {
  final String classId, label;
  final int total,
      boys,
      girls,
      present,
      absent,
      attendancePercent,
      expected,
      paid,
      feePercent;
  ClassComparisonRow({
    required this.classId,
    required this.label,
    required this.total,
    required this.boys,
    required this.girls,
    required this.present,
    required this.absent,
    required this.attendancePercent,
    required this.expected,
    required this.paid,
    required this.feePercent,
  });
  factory ClassComparisonRow.fromJson(Map<String, dynamic> j) =>
      ClassComparisonRow(
        classId: j['classId']?.toString() ?? '',
        label: j['label']?.toString() ?? '',
        total: (j['total'] as num?)?.toInt() ?? 0,
        boys: (j['boys'] as num?)?.toInt() ?? 0,
        girls: (j['girls'] as num?)?.toInt() ?? 0,
        present: (j['present'] as num?)?.toInt() ?? 0,
        absent: (j['absent'] as num?)?.toInt() ?? 0,
        attendancePercent: (j['attendancePercent'] as num?)?.toInt() ?? 0,
        expected: (j['expected'] as num?)?.toInt() ?? 0,
        paid: (j['paid'] as num?)?.toInt() ?? 0,
        feePercent: (j['feePercent'] as num?)?.toInt() ?? 0,
      );
}

class TimetableRow {
  final String id, classLabel, subject, startTime, endTime;
  final int period;
  final String? teacherName;
  final bool inProgress, unassigned;
  TimetableRow({
    required this.id,
    required this.classLabel,
    required this.subject,
    required this.startTime,
    required this.endTime,
    required this.period,
    this.teacherName,
    required this.inProgress,
    required this.unassigned,
  });
  factory TimetableRow.fromJson(Map<String, dynamic> j) => TimetableRow(
        id: j['id']?.toString() ?? '',
        classLabel: j['classLabel']?.toString() ?? '',
        subject: j['subject']?.toString() ?? '',
        startTime: j['startTime']?.toString() ?? '',
        endTime: j['endTime']?.toString() ?? '',
        period: (j['period'] as num?)?.toInt() ?? 0,
        teacherName: j['teacherName']?.toString(),
        inProgress: j['inProgress'] == true,
        unassigned: j['unassigned'] == true,
      );
}

class OperationsPanel {
  final List<TimetableRow> timetable;
  final int unassignedPeriods;
  final List<Map<String, dynamic>> classesWithoutTeacher;
  final List<Map<String, dynamic>> upcomingEvents;
  final Map<String, dynamic> pendingHomework;
  final DateTime generatedAt;
  OperationsPanel({
    required this.timetable,
    required this.unassignedPeriods,
    required this.classesWithoutTeacher,
    required this.upcomingEvents,
    required this.pendingHomework,
    required this.generatedAt,
  });
  factory OperationsPanel.fromJson(Map<String, dynamic> j) => OperationsPanel(
        timetable: ((j['timetable'] as List?) ?? [])
            .map((e) =>
                TimetableRow.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        unassignedPeriods: (j['unassignedPeriods'] as num?)?.toInt() ?? 0,
        classesWithoutTeacher: ((j['classesWithoutTeacher'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        upcomingEvents: ((j['upcomingEvents'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        pendingHomework:
            Map<String, dynamic>.from((j['pendingHomework'] as Map?) ?? {}),
        generatedAt: DateTime.tryParse(j['generatedAt']?.toString() ?? '') ??
            DateTime.now(),
      );
}
