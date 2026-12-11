// ─────────────────────────────────────────────────────────────
// Typed models for /admin/analytics/v3/*
// All values parsed from the real backend response.
// ─────────────────────────────────────────────────────────────

class DashboardV3 {
  final DashboardMeta meta;
  final DashboardWelcome welcome;
  final StudentStrength students;
  final TeacherStrength teachers;
  final AttendanceSummary attendance;
  final FeeSummary fees;
  final AlertCounts alerts;
  final List<UpcomingExam> upcomingExams;

  DashboardV3({
    required this.meta,
    required this.welcome,
    required this.students,
    required this.teachers,
    required this.attendance,
    required this.fees,
    required this.alerts,
    required this.upcomingExams,
  });

  factory DashboardV3.fromJson(Map<String, dynamic> j) => DashboardV3(
        meta: DashboardMeta.fromJson(_m(j['meta'])),
        welcome: DashboardWelcome.fromJson(_m(j['welcome'])),
        students: StudentStrength.fromJson(_m(j['students'])),
        teachers: TeacherStrength.fromJson(_m(j['teachers'])),
        attendance: AttendanceSummary.fromJson(_m(j['attendance'])),
        fees: FeeSummary.fromJson(_m(j['fees'])),
        alerts: AlertCounts.fromJson(_m(j['alerts'])),
        upcomingExams: ((j['upcomingExams'] as List?) ?? [])
            .map((e) => UpcomingExam.fromJson(_m(e)))
            .toList(),
      );
}

Map<String, dynamic> _m(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
int _i(dynamic v, [int d = 0]) => (v as num?)?.toInt() ?? d;

class DashboardMeta {
  final String range;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime generatedAt;
  final bool isHoliday;
  final String? academicYear;
  DashboardMeta({
    required this.range,
    required this.startDate,
    required this.endDate,
    required this.generatedAt,
    required this.isHoliday,
    this.academicYear,
  });
  factory DashboardMeta.fromJson(Map<String, dynamic> j) => DashboardMeta(
        range: j['range']?.toString() ?? 'today',
        startDate: DateTime.parse(j['startDate'] as String),
        endDate: DateTime.parse(j['endDate'] as String),
        generatedAt: DateTime.parse(j['generatedAt'] as String),
        isHoliday: j['isHoliday'] == true,
        academicYear: j['academicYear']?.toString(),
      );
}

class DashboardWelcome {
  final String adminName;
  final String? adminAvatarUrl;
  final String institutionName;
  final String? institutionLogoUrl;
  final String academicYear;
  final String todayLabel;
  DashboardWelcome({
    required this.adminName,
    this.adminAvatarUrl,
    required this.institutionName,
    this.institutionLogoUrl,
    required this.academicYear,
    required this.todayLabel,
  });
  factory DashboardWelcome.fromJson(Map<String, dynamic> j) => DashboardWelcome(
        adminName: j['adminName']?.toString() ?? 'Admin',
        adminAvatarUrl: j['adminAvatarUrl']?.toString(),
        institutionName: j['institutionName']?.toString() ?? 'Institution',
        institutionLogoUrl: j['institutionLogoUrl']?.toString(),
        academicYear: j['academicYear']?.toString() ?? '—',
        todayLabel: j['todayLabel']?.toString() ?? '',
      );
}

class StudentStrength {
  final int total, boys, girls, inactive, newAdmissions;
  StudentStrength({
    required this.total,
    required this.boys,
    required this.girls,
    required this.inactive,
    required this.newAdmissions,
  });
  factory StudentStrength.fromJson(Map<String, dynamic> j) => StudentStrength(
        total: _i(j['total']),
        boys: _i(j['boys']),
        girls: _i(j['girls']),
        inactive: _i(j['inactive']),
        newAdmissions: _i(j['newAdmissions']),
      );
}

class TeacherStrength {
  final int total, active, inactive;
  TeacherStrength(
      {required this.total, required this.active, required this.inactive});
  factory TeacherStrength.fromJson(Map<String, dynamic> j) => TeacherStrength(
        total: _i(j['total']),
        active: _i(j['active']),
        inactive: _i(j['inactive']),
      );
}

class StudentAttendance {
  final int present, absent, late, halfDay, onLeave, unmarked;
  final int markedPercent;
  final int presentPercentOfMarked;
  final int previousPresentPercent;
  final int trend;
  final bool isHoliday;
  StudentAttendance({
    required this.present,
    required this.absent,
    required this.late,
    required this.halfDay,
    required this.onLeave,
    required this.unmarked,
    required this.markedPercent,
    required this.presentPercentOfMarked,
    required this.previousPresentPercent,
    required this.trend,
    required this.isHoliday,
  });
  factory StudentAttendance.fromJson(Map<String, dynamic> j) =>
      StudentAttendance(
        present: _i(j['present']),
        absent: _i(j['absent']),
        late: _i(j['late']),
        halfDay: _i(j['halfDay']),
        onLeave: _i(j['onLeave']),
        unmarked: _i(j['unmarked']),
        markedPercent: _i(j['markedPercent']),
        presentPercentOfMarked: _i(j['presentPercentOfMarked']),
        previousPresentPercent: _i(j['previousPresentPercent']),
        trend: _i(j['trend']),
        isHoliday: j['isHoliday'] == true,
      );
}

class TeacherAttendance {
  final int present, absent, late, onLeave, unmarked, presentPercent;
  TeacherAttendance({
    required this.present,
    required this.absent,
    required this.late,
    required this.onLeave,
    required this.unmarked,
    required this.presentPercent,
  });
  factory TeacherAttendance.fromJson(Map<String, dynamic> j) =>
      TeacherAttendance(
        present: _i(j['present']),
        absent: _i(j['absent']),
        late: _i(j['late']),
        onLeave: _i(j['onLeave']),
        unmarked: _i(j['unmarked']),
        presentPercent: _i(j['presentPercent']),
      );
}

class AttendanceSummary {
  final StudentAttendance students;
  final TeacherAttendance teachers;
  AttendanceSummary({required this.students, required this.teachers});
  factory AttendanceSummary.fromJson(Map<String, dynamic> j) =>
      AttendanceSummary(
        students: StudentAttendance.fromJson(_m(j['students'])),
        teachers: TeacherAttendance.fromJson(_m(j['teachers'])),
      );
}

class FeeSummary {
  final int expected, collected, pending, overdue;
  final int paidCount, pendingCount, overdueCount;
  final int collectionPercent;
  FeeSummary({
    required this.expected,
    required this.collected,
    required this.pending,
    required this.overdue,
    required this.paidCount,
    required this.pendingCount,
    required this.overdueCount,
    required this.collectionPercent,
  });
  factory FeeSummary.fromJson(Map<String, dynamic> j) => FeeSummary(
        expected: _i(j['expected']),
        collected: _i(j['collected']),
        pending: _i(j['pending']),
        overdue: _i(j['overdue']),
        paidCount: _i(j['paidCount']),
        pendingCount: _i(j['pendingCount']),
        overdueCount: _i(j['overdueCount']),
        collectionPercent: _i(j['collectionPercent']),
      );
}

class AlertCounts {
  final int pendingReports,
      unmarkedTeacherAttendance,
      unmarkedStudentAttendance,
      overdueFeesCount;
  AlertCounts({
    required this.pendingReports,
    required this.unmarkedTeacherAttendance,
    required this.unmarkedStudentAttendance,
    required this.overdueFeesCount,
  });
  factory AlertCounts.fromJson(Map<String, dynamic> j) => AlertCounts(
        pendingReports: _i(j['pendingReports']),
        unmarkedTeacherAttendance: _i(j['unmarkedTeacherAttendance']),
        unmarkedStudentAttendance: _i(j['unmarkedStudentAttendance']),
        overdueFeesCount: _i(j['overdueFeesCount']),
      );
}

class UpcomingExam {
  final String id, name, classLabel;
  final DateTime startDate;
  UpcomingExam({
    required this.id,
    required this.name,
    required this.classLabel,
    required this.startDate,
  });
  factory UpcomingExam.fromJson(Map<String, dynamic> j) => UpcomingExam(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        classLabel: j['classLabel']?.toString() ?? '',
        startDate: DateTime.parse(j['startDate'] as String),
      );
}

class ClassWiseRow {
  final String classRoomId, className, section;
  final String? classTeacherName;
  final int total, boys, girls;
  final int present, absent, late, leave, halfDay, unmarked;
  final int attendancePercent, previousPercent;
  ClassWiseRow({
    required this.classRoomId,
    required this.className,
    required this.section,
    this.classTeacherName,
    required this.total,
    required this.boys,
    required this.girls,
    required this.present,
    required this.absent,
    required this.late,
    required this.leave,
    required this.halfDay,
    required this.unmarked,
    required this.attendancePercent,
    required this.previousPercent,
  });
  factory ClassWiseRow.fromJson(Map<String, dynamic> j) => ClassWiseRow(
        classRoomId: j['classRoomId']?.toString() ?? '',
        className: j['className']?.toString() ?? '',
        section: j['section']?.toString() ?? '',
        classTeacherName: j['classTeacherName']?.toString(),
        total: _i(j['total']),
        boys: _i(j['boys']),
        girls: _i(j['girls']),
        present: _i(j['present']),
        absent: _i(j['absent']),
        late: _i(j['late']),
        leave: _i(j['leave']),
        halfDay: _i(j['halfDay']),
        unmarked: _i(j['unmarked']),
        attendancePercent: _i(j['attendancePercent']),
        previousPercent: _i(j['previousPercent']),
      );
}

class FeeClassRow {
  final String classRoomId, className, section;
  final int totalStudents, fullyPaid, partiallyPaid, notPaid, noFees;
  final int expected, collected, pending, overdue, collectionPercent;
  FeeClassRow({
    required this.classRoomId,
    required this.className,
    required this.section,
    required this.totalStudents,
    required this.fullyPaid,
    required this.partiallyPaid,
    required this.notPaid,
    required this.noFees,
    required this.expected,
    required this.collected,
    required this.pending,
    required this.overdue,
    required this.collectionPercent,
  });
  factory FeeClassRow.fromJson(Map<String, dynamic> j) => FeeClassRow(
        classRoomId: j['classRoomId']?.toString() ?? '',
        className: j['className']?.toString() ?? '',
        section: j['section']?.toString() ?? '',
        totalStudents: _i(j['totalStudents']),
        fullyPaid: _i(j['fullyPaid']),
        partiallyPaid: _i(j['partiallyPaid']),
        notPaid: _i(j['notPaid']),
        noFees: _i(j['noFees']),
        expected: _i(j['expected']),
        collected: _i(j['collected']),
        pending: _i(j['pending']),
        overdue: _i(j['overdue']),
        collectionPercent: _i(j['collectionPercent']),
      );
}

class TeachersSummary {
  final int total, active, inactive, classTeachers, subjectTeachers;
  final int present, absent, late, onLeave, unmarked, presentPercent;
  TeachersSummary({
    required this.total,
    required this.active,
    required this.inactive,
    required this.classTeachers,
    required this.subjectTeachers,
    required this.present,
    required this.absent,
    required this.late,
    required this.onLeave,
    required this.unmarked,
    required this.presentPercent,
  });
  factory TeachersSummary.fromJson(Map<String, dynamic> j) => TeachersSummary(
        total: _i(j['total']),
        active: _i(j['active']),
        inactive: _i(j['inactive']),
        classTeachers: _i(j['classTeachers']),
        subjectTeachers: _i(j['subjectTeachers']),
        present: _i(j['present']),
        absent: _i(j['absent']),
        late: _i(j['late']),
        onLeave: _i(j['onLeave']),
        unmarked: _i(j['unmarked']),
        presentPercent: _i(j['presentPercent']),
      );
}

class AcademicOverview {
  final int completedExams, appeared, passed, failed, passPercent;
  final List<UpcomingExam> upcomingExams;
  final List<Map<String, dynamic>> classWise;
  final List<Map<String, dynamic>> subjectWise;
  AcademicOverview({
    required this.completedExams,
    required this.appeared,
    required this.passed,
    required this.failed,
    required this.passPercent,
    required this.upcomingExams,
    required this.classWise,
    required this.subjectWise,
  });
  factory AcademicOverview.fromJson(Map<String, dynamic> j) => AcademicOverview(
        completedExams: _i(j['completedExams']),
        appeared: _i(j['appeared']),
        passed: _i(j['passed']),
        failed: _i(j['failed']),
        passPercent: _i(j['passPercent']),
        upcomingExams: ((j['upcomingExams'] as List?) ?? [])
            .map((e) => UpcomingExam.fromJson(_m(e)))
            .toList(),
        classWise: ((j['classWise'] as List?) ?? []).map((e) => _m(e)).toList(),
        subjectWise:
            ((j['subjectWise'] as List?) ?? []).map((e) => _m(e)).toList(),
      );
}

class AdmissionsOverview {
  final int totalThisYear,
      newThisMonth,
      pending,
      approved,
      rejected,
      transferredOut;
  final List<Map<String, dynamic>> classWise;
  AdmissionsOverview({
    required this.totalThisYear,
    required this.newThisMonth,
    required this.pending,
    required this.approved,
    required this.rejected,
    required this.transferredOut,
    required this.classWise,
  });
  factory AdmissionsOverview.fromJson(Map<String, dynamic> j) =>
      AdmissionsOverview(
        totalThisYear: _i(j['totalThisYear']),
        newThisMonth: _i(j['newThisMonth']),
        pending: _i(j['pending']),
        approved: _i(j['approved']),
        rejected: _i(j['rejected']),
        transferredOut: _i(j['transferredOut']),
        classWise: ((j['classWise'] as List?) ?? []).map((e) => _m(e)).toList(),
      );
}
