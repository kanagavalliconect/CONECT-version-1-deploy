class TeacherPerformanceDashboardModel {
  final int schoolAverageAttendance;
  final int totalTeachers;
  final int totalAttendanceDays;
  final List<TeacherPerformanceStat> stats;

  TeacherPerformanceDashboardModel({
    required this.schoolAverageAttendance,
    required this.totalTeachers,
    required this.totalAttendanceDays,
    required this.stats,
  });

  factory TeacherPerformanceDashboardModel.fromJson(Map<String, dynamic> j) {
    return TeacherPerformanceDashboardModel(
      schoolAverageAttendance:
          (j['schoolAverageAttendance'] as num?)?.toInt() ?? 0,
      totalTeachers: (j['totalTeachers'] as num?)?.toInt() ?? 0,
      totalAttendanceDays: (j['totalAttendanceDays'] as num?)?.toInt() ?? 0,
      stats: ((j['stats'] as List?) ?? [])
          .map(
              (e) => TeacherPerformanceStat.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class TeacherPerformanceStat {
  final String id;
  final String name;
  final String employeeNo;
  final String? specialization;
  final int attendancePercent;
  final int totalDays;
  final int classesCount;
  final int subjectsCount;
  final int timetablePeriods;

  TeacherPerformanceStat({
    required this.id,
    required this.name,
    required this.employeeNo,
    this.specialization,
    required this.attendancePercent,
    required this.totalDays,
    required this.classesCount,
    required this.subjectsCount,
    required this.timetablePeriods,
  });

  factory TeacherPerformanceStat.fromJson(Map<String, dynamic> j) =>
      TeacherPerformanceStat(
        id: j['id'].toString(),
        name: j['name'].toString(),
        employeeNo: j['employeeNo']?.toString() ?? '',
        specialization: j['specialization']?.toString(),
        attendancePercent: (j['attendancePercent'] as num?)?.toInt() ?? 0,
        totalDays: (j['totalDays'] as num?)?.toInt() ?? 0,
        classesCount: (j['classesCount'] as num?)?.toInt() ?? 0,
        subjectsCount: (j['subjectsCount'] as num?)?.toInt() ?? 0,
        timetablePeriods: (j['timetablePeriods'] as num?)?.toInt() ?? 0,
      );
}

class TeacherPerformanceDetailModel {
  final String id;
  final String name;
  final String employeeNo;
  final String? specialization;
  final int attendancePercent;
  final int totalDays;
  final int presentDays;
  final int lateDays;
  final List<String> subjects;
  final List<TpClass> classes;
  final TpWorkload workload;
  final List<TpExamResult> examResults;
  final List<TpMonthlyTrend> monthlyTrend;

  TeacherPerformanceDetailModel({
    required this.id,
    required this.name,
    required this.employeeNo,
    this.specialization,
    required this.attendancePercent,
    required this.totalDays,
    required this.presentDays,
    required this.lateDays,
    required this.subjects,
    required this.classes,
    required this.workload,
    required this.examResults,
    required this.monthlyTrend,
  });

  factory TeacherPerformanceDetailModel.fromJson(Map<String, dynamic> j) {
    final teacher = j['teacher'] as Map<String, dynamic>? ?? {};
    return TeacherPerformanceDetailModel(
      id: teacher['id']?.toString() ?? '',
      name: teacher['name']?.toString() ?? '',
      employeeNo: teacher['employeeNo']?.toString() ?? '',
      specialization: teacher['specialization']?.toString(),
      attendancePercent: (j['attendancePercent'] as num?)?.toInt() ?? 0,
      totalDays: (j['totalDays'] as num?)?.toInt() ?? 0,
      presentDays: (j['presentDays'] as num?)?.toInt() ?? 0,
      lateDays: (j['lateDays'] as num?)?.toInt() ?? 0,
      subjects:
          ((j['subjects'] as List?) ?? []).map((e) => e.toString()).toList(),
      classes: ((j['classes'] as List?) ?? [])
          .map((e) => TpClass.fromJson(e as Map<String, dynamic>))
          .toList(),
      workload:
          TpWorkload.fromJson(j['workload'] as Map<String, dynamic>? ?? {}),
      examResults: ((j['examResults'] as List?) ?? [])
          .map((e) => TpExamResult.fromJson(e as Map<String, dynamic>))
          .toList(),
      monthlyTrend: ((j['monthlyTrend'] as List?) ?? [])
          .map((e) => TpMonthlyTrend.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class TpClass {
  final String id;
  final String label;
  TpClass({required this.id, required this.label});
  factory TpClass.fromJson(Map<String, dynamic> j) =>
      TpClass(id: j['id'].toString(), label: j['label'].toString());
}

class TpWorkload {
  final int classesCount;
  final int timetablePeriods;
  final int subjectsCount;
  TpWorkload({
    required this.classesCount,
    required this.timetablePeriods,
    required this.subjectsCount,
  });
  factory TpWorkload.fromJson(Map<String, dynamic> j) => TpWorkload(
        classesCount: (j['classesCount'] as num?)?.toInt() ?? 0,
        timetablePeriods: (j['timetablePeriods'] as num?)?.toInt() ?? 0,
        subjectsCount: (j['subjectsCount'] as num?)?.toInt() ?? 0,
      );
}

class TpExamResult {
  final String examId;
  final String examName;
  final String classLabel;
  final int averagePercent;
  final int studentsEvaluated;
  TpExamResult({
    required this.examId,
    required this.examName,
    required this.classLabel,
    required this.averagePercent,
    required this.studentsEvaluated,
  });
  factory TpExamResult.fromJson(Map<String, dynamic> j) => TpExamResult(
        examId: j['examId'].toString(),
        examName: j['examName'].toString(),
        classLabel: j['classLabel']?.toString() ?? '',
        averagePercent: (j['averagePercent'] as num?)?.toInt() ?? 0,
        studentsEvaluated: (j['studentsEvaluated'] as num?)?.toInt() ?? 0,
      );
}

class TpMonthlyTrend {
  final String month;
  final int totalDays;
  final int attendancePercent;
  TpMonthlyTrend({
    required this.month,
    required this.totalDays,
    required this.attendancePercent,
  });
  factory TpMonthlyTrend.fromJson(Map<String, dynamic> j) => TpMonthlyTrend(
        month: j['month'].toString(),
        totalDays: (j['totalDays'] as num?)?.toInt() ?? 0,
        attendancePercent: (j['attendancePercent'] as num?)?.toInt() ?? 0,
      );
}

class ClassResultsModel {
  final List<ClassResultRow> classes;
  ClassResultsModel({required this.classes});
  factory ClassResultsModel.fromJson(Map<String, dynamic> j) =>
      ClassResultsModel(
        classes: ((j['classes'] as List?) ?? [])
            .map((e) => ClassResultRow.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class ClassResultRow {
  final String classId;
  final String classLabel;
  final int overallPercent;
  final List<ClassExamAverage> exams;
  ClassResultRow({
    required this.classId,
    required this.classLabel,
    required this.overallPercent,
    required this.exams,
  });
  factory ClassResultRow.fromJson(Map<String, dynamic> j) => ClassResultRow(
        classId: j['classId'].toString(),
        classLabel: j['classLabel'].toString(),
        overallPercent: (j['overallPercent'] as num?)?.toInt() ?? 0,
        exams: ((j['exams'] as List?) ?? [])
            .map((e) => ClassExamAverage.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class ClassExamAverage {
  final String examId;
  final String name;
  final int averagePercent;
  ClassExamAverage({
    required this.examId,
    required this.name,
    required this.averagePercent,
  });
  factory ClassExamAverage.fromJson(Map<String, dynamic> j) => ClassExamAverage(
        examId: j['examId'].toString(),
        name: j['name'].toString(),
        averagePercent: (j['averagePercent'] as num?)?.toInt() ?? 0,
      );
}

class MonthlyPerformanceModel {
  final String month;
  final List<MonthlyPerformanceRow> rows;
  MonthlyPerformanceModel({required this.month, required this.rows});
  factory MonthlyPerformanceModel.fromJson(Map<String, dynamic> j) =>
      MonthlyPerformanceModel(
        month: j['month'].toString(),
        rows: ((j['rows'] as List?) ?? [])
            .map((e) =>
                MonthlyPerformanceRow.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class MonthlyPerformanceRow {
  final String teacherId;
  final String name;
  final String employeeNo;
  final int totalDays;
  final int present;
  final int late;
  final int absent;
  final int percent;
  MonthlyPerformanceRow({
    required this.teacherId,
    required this.name,
    required this.employeeNo,
    required this.totalDays,
    required this.present,
    required this.late,
    required this.absent,
    required this.percent,
  });
  factory MonthlyPerformanceRow.fromJson(Map<String, dynamic> j) =>
      MonthlyPerformanceRow(
        teacherId: j['teacherId'].toString(),
        name: j['name'].toString(),
        employeeNo: j['employeeNo']?.toString() ?? '',
        totalDays: (j['totalDays'] as num?)?.toInt() ?? 0,
        present: (j['present'] as num?)?.toInt() ?? 0,
        late: (j['late'] as num?)?.toInt() ?? 0,
        absent: (j['absent'] as num?)?.toInt() ?? 0,
        percent: (j['percent'] as num?)?.toInt() ?? 0,
      );
}
