class AttendanceRosterEntry {
  final String studentId;
  final String name;
  final String? rollNumber;
  final String? status;
  final String? checkIn;
  final String? checkOut;

  AttendanceRosterEntry({
    required this.studentId,
    required this.name,
    this.rollNumber,
    this.status,
    this.checkIn,
    this.checkOut,
  });

  factory AttendanceRosterEntry.fromJson(Map<String, dynamic> json) =>
      AttendanceRosterEntry(
        studentId: json['studentId']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        rollNumber: json['rollNumber']?.toString(),
        status: json['status']?.toString(),
        checkIn: json['checkIn']?.toString(),
        checkOut: json['checkOut']?.toString(),
      );

  bool get marked => status != null && status!.isNotEmpty;
}

class AttendanceStatsModel {
  final int total;
  final int present;
  final int absent;
  final int late;
  final int leave;
  final int unmarked;
  final double percent;

  AttendanceStatsModel({
    required this.total,
    required this.present,
    required this.absent,
    required this.late,
    required this.leave,
    required this.unmarked,
    required this.percent,
  });

  factory AttendanceStatsModel.fromJson(Map<String, dynamic> json) =>
      AttendanceStatsModel(
        total: (json['total'] as num?)?.toInt() ?? 0,
        present: (json['present'] as num?)?.toInt() ?? 0,
        absent: (json['absent'] as num?)?.toInt() ?? 0,
        late: (json['late'] as num?)?.toInt() ?? 0,
        leave: (json['leave'] as num?)?.toInt() ?? 0,
        unmarked: (json['unmarked'] as num?)?.toInt() ?? 0,
        percent: (json['percent'] as num?)?.toDouble() ?? 0,
      );

  int get attended => present + late;
}

class ShortageItem {
  final String studentId;
  final String name;
  final String? rollNumber;
  final int totalDays;
  final int presentDays;
  final double percent;
  final String level; // CRITICAL | WARNING

  ShortageItem({
    required this.studentId,
    required this.name,
    this.rollNumber,
    required this.totalDays,
    required this.presentDays,
    required this.percent,
    required this.level,
  });

  factory ShortageItem.fromJson(Map<String, dynamic> json) => ShortageItem(
        studentId: json['studentId']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        rollNumber: json['rollNumber']?.toString(),
        totalDays: (json['totalDays'] as num?)?.toInt() ?? 0,
        presentDays: (json['presentDays'] as num?)?.toInt() ?? 0,
        percent: (json['percent'] as num?)?.toDouble() ?? 0,
        level: json['level']?.toString() ?? 'WARNING',
      );
}

class ShortageResult {
  final int minEligibility;
  final int earlyWarning;
  final int critical;
  final int warning;
  final List<ShortageItem> students;

  ShortageResult({
    required this.minEligibility,
    required this.earlyWarning,
    required this.critical,
    required this.warning,
    required this.students,
  });

  factory ShortageResult.fromJson(Map<String, dynamic> json) => ShortageResult(
        minEligibility: (json['minEligibility'] as num?)?.toInt() ?? 75,
        earlyWarning: (json['earlyWarning'] as num?)?.toInt() ?? 80,
        critical: (json['critical'] as num?)?.toInt() ?? 0,
        warning: (json['warning'] as num?)?.toInt() ?? 0,
        students: ((json['students'] as List?) ?? [])
            .map((e) => ShortageItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class AttendanceSettingsModel {
  final String mode; // DAILY | PERIOD | HYBRID
  final int periodsPerDay;
  final int minEligibility;
  final int earlyWarning;
  final int graceMins;
  final String lateRule;
  final bool odAsPresent;
  final bool autoSmsAbsence;
  final String smsTiming; // immediate | endOfDay | nextMorning

  AttendanceSettingsModel({
    required this.mode,
    required this.periodsPerDay,
    required this.minEligibility,
    required this.earlyWarning,
    required this.graceMins,
    required this.lateRule,
    required this.odAsPresent,
    required this.autoSmsAbsence,
    this.smsTiming = 'immediate',
  });

  factory AttendanceSettingsModel.fromJson(Map<String, dynamic> json) =>
      AttendanceSettingsModel(
        mode: json['mode']?.toString() ?? 'DAILY',
        periodsPerDay: (json['periodsPerDay'] as num?)?.toInt() ?? 7,
        minEligibility: (json['minEligibility'] as num?)?.toInt() ?? 75,
        earlyWarning: (json['earlyWarning'] as num?)?.toInt() ?? 80,
        graceMins: (json['graceMins'] as num?)?.toInt() ?? 10,
        lateRule: json['lateRule']?.toString() ?? '3 Lates = 1 Period Absent',
        odAsPresent: json['odAsPresent'] != false,
        autoSmsAbsence: json['autoSmsAbsence'] != false,
        smsTiming: json['smsTiming']?.toString() ?? 'immediate',
      );

  Map<String, dynamic> toJson() => {
        'mode': mode,
        'periodsPerDay': periodsPerDay,
        'minEligibility': minEligibility,
        'earlyWarning': earlyWarning,
        'graceMins': graceMins,
        'lateRule': lateRule,
        'odAsPresent': odAsPresent,
        'autoSmsAbsence': autoSmsAbsence,
        'smsTiming': smsTiming,
      };
}

class StudentHistoryDay {
  final String date;
  final String status;
  final String? checkIn;
  final String? checkOut;

  StudentHistoryDay({
    required this.date,
    required this.status,
    this.checkIn,
    this.checkOut,
  });

  factory StudentHistoryDay.fromJson(Map<String, dynamic> json) =>
      StudentHistoryDay(
        date: json['date']?.toString() ?? '',
        status: json['status']?.toString() ?? 'ABSENT',
        checkIn: json['checkIn']?.toString(),
        checkOut: json['checkOut']?.toString(),
      );
}

class StudentHistoryPeriod {
  final String date;
  final int period;
  final String? subjectName;
  final String status;

  StudentHistoryPeriod({
    required this.date,
    required this.period,
    this.subjectName,
    required this.status,
  });

  factory StudentHistoryPeriod.fromJson(Map<String, dynamic> json) =>
      StudentHistoryPeriod(
        date: json['date']?.toString() ?? '',
        period: (json['period'] as num?)?.toInt() ?? 0,
        subjectName: json['subjectName']?.toString(),
        status: json['status']?.toString() ?? 'ABSENT',
      );
}

class StudentHistoryModel {
  final int totalDays;
  final int presentDays;
  final double percent;
  final List<StudentHistoryDay> daily;
  final List<StudentHistoryPeriod> period;

  StudentHistoryModel({
    required this.totalDays,
    required this.presentDays,
    required this.percent,
    required this.daily,
    required this.period,
  });

  factory StudentHistoryModel.fromJson(Map<String, dynamic> json) {
    final summary = (json['summary'] as Map<String, dynamic>?) ?? {};
    return StudentHistoryModel(
      totalDays: (summary['totalDays'] as num?)?.toInt() ?? 0,
      presentDays: (summary['presentDays'] as num?)?.toInt() ?? 0,
      percent: (summary['percent'] as num?)?.toDouble() ?? 0,
      daily: ((json['daily'] as List?) ?? [])
          .map((e) => StudentHistoryDay.fromJson(e as Map<String, dynamic>))
          .toList(),
      period: ((json['period'] as List?) ?? [])
          .map((e) => StudentHistoryPeriod.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}