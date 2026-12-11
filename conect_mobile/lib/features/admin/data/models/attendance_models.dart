class AttendanceDashboardModel {
  final int presentStudents;
  final int absentStudents;
  final int lateStudents;
  final int presentTeachers;
  final int absentTeachers;
  final int lateTeachers;
  final int totalTeachers;
  final int totalClasses;
  final List<ClassAttendanceStat> classStats;

  AttendanceDashboardModel({
    required this.presentStudents,
    required this.absentStudents,
    required this.lateStudents,
    required this.presentTeachers,
    required this.absentTeachers,
    required this.lateTeachers,
    required this.totalTeachers,
    required this.totalClasses,
    required this.classStats,
  });

  factory AttendanceDashboardModel.fromJson(Map<String, dynamic> j) {
    final s = j['stats'] as Map<String, dynamic>? ?? {};
    return AttendanceDashboardModel(
      presentStudents: (s['presentStudents'] as num?)?.toInt() ?? 0,
      absentStudents: (s['absentStudents'] as num?)?.toInt() ?? 0,
      lateStudents: (s['lateStudents'] as num?)?.toInt() ?? 0,
      presentTeachers: (s['presentTeachers'] as num?)?.toInt() ?? 0,
      absentTeachers: (s['absentTeachers'] as num?)?.toInt() ?? 0,
      lateTeachers: (s['lateTeachers'] as num?)?.toInt() ?? 0,
      totalTeachers: (s['totalTeachers'] as num?)?.toInt() ??
          ((s['presentTeachers'] as num?)?.toInt() ?? 0) +
              ((s['absentTeachers'] as num?)?.toInt() ?? 0) +
              ((s['lateTeachers'] as num?)?.toInt() ?? 0),
      totalClasses: (s['totalClasses'] as num?)?.toInt() ?? 0,
      classStats: ((j['classStats'] as List?) ?? [])
          .map((e) => ClassAttendanceStat.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ClassAttendanceStat {
  final String id;
  final String label;
  final int present;
  final int absent;
  final int total;
  final int percent;

  ClassAttendanceStat({
    required this.id,
    required this.label,
    required this.present,
    required this.absent,
    required this.total,
    required this.percent,
  });

  factory ClassAttendanceStat.fromJson(Map<String, dynamic> j) =>
      ClassAttendanceStat(
        id: j['id'].toString(),
        label: j['label'].toString(),
        present: (j['present'] as num?)?.toInt() ?? 0,
        absent: (j['absent'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toInt() ?? 0,
        percent: (j['percent'] as num?)?.toInt() ?? 0,
      );
}

class DailyAttendanceModel {
  final DateTime date;
  final String classRoomId;
  final String classRoomLabel;
  final List<DailyAttendanceRow> students;

  DailyAttendanceModel({
    required this.date,
    required this.classRoomId,
    required this.classRoomLabel,
    required this.students,
  });

  factory DailyAttendanceModel.fromJson(Map<String, dynamic> j) {
    final cr = j['classRoom'] as Map<String, dynamic>? ?? {};
    return DailyAttendanceModel(
      date: DateTime.parse(j['date'].toString()),
      classRoomId: cr['id']?.toString() ?? '',
      classRoomLabel: cr['label']?.toString() ?? '',
      students: ((j['students'] as List?) ?? [])
          .map((e) => DailyAttendanceRow.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class DailyAttendanceRow {
  final String studentProfileId;
  final String studentUserId;
  final String name;
  final String admissionNo;
  final String? rollNo;
  final String? status;
  final String? attendanceId;

  DailyAttendanceRow({
    required this.studentProfileId,
    required this.studentUserId,
    required this.name,
    required this.admissionNo,
    this.rollNo,
    this.status,
    this.attendanceId,
  });

  factory DailyAttendanceRow.fromJson(Map<String, dynamic> j) =>
      DailyAttendanceRow(
        studentProfileId: j['studentProfileId']?.toString() ?? '',
        studentUserId: j['studentUserId']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        admissionNo: j['admissionNo']?.toString() ?? '',
        rollNo: j['rollNo']?.toString(),
        status: j['status']?.toString(),
        attendanceId: j['attendanceId']?.toString(),
      );
}

class MonthlyAttendanceModel {
  final String month;
  final String classRoomLabel;
  final List<MonthlyAttendanceRow> rows;

  MonthlyAttendanceModel({
    required this.month,
    required this.classRoomLabel,
    required this.rows,
  });

  factory MonthlyAttendanceModel.fromJson(Map<String, dynamic> j) {
    final cr = j['classRoom'] as Map<String, dynamic>? ?? {};
    return MonthlyAttendanceModel(
      month: j['month'].toString(),
      classRoomLabel: cr['label']?.toString() ?? '',
      rows: ((j['rows'] as List?) ?? [])
          .map((e) => MonthlyAttendanceRow.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class MonthlyAttendanceRow {
  final String studentProfileId;
  final String name;
  final String? rollNo;
  final String admissionNo;
  final int present;
  final int absent;
  final int late;
  final int total;
  final int percent;

  MonthlyAttendanceRow({
    required this.studentProfileId,
    required this.name,
    this.rollNo,
    required this.admissionNo,
    required this.present,
    required this.absent,
    required this.late,
    required this.total,
    required this.percent,
  });

  factory MonthlyAttendanceRow.fromJson(Map<String, dynamic> j) =>
      MonthlyAttendanceRow(
        studentProfileId: j['studentProfileId']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        rollNo: j['rollNo']?.toString(),
        admissionNo: j['admissionNo']?.toString() ?? '',
        present: (j['present'] as num?)?.toInt() ?? 0,
        absent: (j['absent'] as num?)?.toInt() ?? 0,
        late: (j['late'] as num?)?.toInt() ?? 0,
        total: (j['total'] as num?)?.toInt() ?? 0,
        percent: (j['percent'] as num?)?.toInt() ?? 0,
      );
}

class CorrectionLogModel {
  final String id;
  final String action;
  final Map<String, dynamic>? metadata;
  final DateTime createdAt;

  CorrectionLogModel({
    required this.id,
    required this.action,
    this.metadata,
    required this.createdAt,
  });

  factory CorrectionLogModel.fromJson(Map<String, dynamic> j) =>
      CorrectionLogModel(
        id: j['id'].toString(),
        action: j['action'].toString(),
        metadata: j['metadata'] as Map<String, dynamic>?,
        createdAt: DateTime.parse(j['createdAt'].toString()),
      );
}
