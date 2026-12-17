/// Models for the student self-service dashboard (`GET /me/dashboard`).
/// All data is scoped to the logged-in student by the backend.

class StudentProfile {
  final String id;
  final String studentId;
  final String? admissionNo;
  final String name;
  final String? email;
  final String? phone;
  final String? photoUrl;
  final String? department;
  final String? course;
  final int? semester;
  final String? rollNumber;
  final String? status;
  final String? academicYear;
  final StudentCollege? college;

  const StudentProfile({
    required this.id,
    required this.studentId,
    this.admissionNo,
    required this.name,
    this.email,
    this.phone,
    this.photoUrl,
    this.department,
    this.course,
    this.semester,
    this.rollNumber,
    this.status,
    this.academicYear,
    this.college,
  });

  factory StudentProfile.fromJson(Map<String, dynamic> j) => StudentProfile(
        id: j['id']?.toString() ?? '',
        studentId: j['studentId']?.toString() ?? '',
        admissionNo: j['admissionNo']?.toString(),
        name: j['name']?.toString() ?? 'Student',
        email: j['email']?.toString(),
        phone: j['phone']?.toString(),
        photoUrl: j['photoUrl']?.toString(),
        department: j['department']?.toString(),
        course: j['course']?.toString(),
        semester: (j['semester'] as num?)?.toInt(),
        rollNumber: j['rollNumber']?.toString(),
        status: j['status']?.toString(),
        academicYear: j['academicYear']?.toString(),
        college: j['college'] is Map
            ? StudentCollege.fromJson(j['college'] as Map<String, dynamic>)
            : null,
      );
}

class StudentCollege {
  final String id;
  final String name;
  final String? logoUrl;
  const StudentCollege({required this.id, required this.name, this.logoUrl});

  factory StudentCollege.fromJson(Map<String, dynamic> j) => StudentCollege(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        logoUrl: j['logoUrl']?.toString(),
      );
}

class StudentAttendanceSummary {
  final int total;
  final int present;
  final int percent;
  final int? minPercent;
  final List<StudentAttendanceDay> recent;
  final List<StudentSubjectAttendance> subjects;

  const StudentAttendanceSummary({
    this.total = 0,
    this.present = 0,
    this.percent = 0,
    this.minPercent,
    this.recent = const [],
    this.subjects = const [],
  });

  factory StudentAttendanceSummary.fromJson(Map<String, dynamic> j) =>
      StudentAttendanceSummary(
        total: (j['total'] as num?)?.toInt() ?? 0,
        present: (j['present'] as num?)?.toInt() ?? 0,
        percent: (j['percent'] as num?)?.toInt() ?? 0,
        minPercent: j['minPercent'] != null
            ? (j['minPercent'] as num).toInt()
            : (j['minPercentage'] != null
                ? (j['minPercentage'] as num).toInt()
                : null),
        recent: (j['recent'] as List?)
                ?.map((e) =>
                    StudentAttendanceDay.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
        subjects: (j['subjects'] as List?)
                ?.map((e) => StudentSubjectAttendance.fromJson(
                    e as Map<String, dynamic>))
                .toList() ??
            const [],
      );

  int get absent => (total - present) > 0 ? total - present : 0;
}

class StudentSubjectAttendance {
  final String subjectId;
  final String name;
  final String code;
  final int total;
  final int present;
  final int percent;
  const StudentSubjectAttendance({
    required this.subjectId,
    required this.name,
    required this.code,
    required this.total,
    required this.present,
    required this.percent,
  });

  int get absent => (total - present) > 0 ? total - present : 0;

  factory StudentSubjectAttendance.fromJson(Map<String, dynamic> j) =>
      StudentSubjectAttendance(
        subjectId: j['subjectId']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Subject',
        code: j['code']?.toString() ?? '',
        total: (j['total'] as num?)?.toInt() ?? 0,
        present: (j['present'] as num?)?.toInt() ?? 0,
        percent: (j['percent'] as num?)?.toInt() ?? 0,
      );
}

class StudentAttendanceDay {
  final String id;
  final String date;
  final String status;
  const StudentAttendanceDay(
      {required this.id, required this.date, required this.status});

  factory StudentAttendanceDay.fromJson(Map<String, dynamic> j) =>
      StudentAttendanceDay(
        id: j['id']?.toString() ?? '',
        date: j['date']?.toString() ?? '',
        status: j['status']?.toString() ?? '',
      );
}

class StudentFeesSummary {
  final int totalAmount;
  final int totalPaid;
  final int totalDue;
  final int pendingCount;
  final List<StudentFeeItem> recent;

  const StudentFeesSummary({
    this.totalAmount = 0,
    this.totalPaid = 0,
    this.totalDue = 0,
    this.pendingCount = 0,
    this.recent = const [],
  });

  factory StudentFeesSummary.fromJson(Map<String, dynamic> j) =>
      StudentFeesSummary(
        totalAmount: (j['totalAmount'] as num?)?.toInt() ?? 0,
        totalPaid: (j['totalPaid'] as num?)?.toInt() ?? 0,
        totalDue: (j['totalDue'] as num?)?.toInt() ?? 0,
        pendingCount: (j['pendingCount'] as num?)?.toInt() ?? 0,
        recent: (j['recent'] as List?)
                ?.map(
                    (e) => StudentFeeItem.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

class StudentFeeItem {
  final String id;
  final String feeType;
  final String academicYear;
  final int semester;
  final int amount;
  final int paidAmount;
  final String dueDate;
  final String status;
  const StudentFeeItem({
    required this.id,
    required this.feeType,
    required this.academicYear,
    required this.semester,
    required this.amount,
    required this.paidAmount,
    required this.dueDate,
    required this.status,
  });

  int get due => (amount - paidAmount) > 0 ? amount - paidAmount : 0;

  factory StudentFeeItem.fromJson(Map<String, dynamic> j) => StudentFeeItem(
        id: j['id']?.toString() ?? '',
        feeType: j['feeType']?.toString() ?? '',
        academicYear: j['academicYear']?.toString() ?? '',
        semester: (j['semester'] as num?)?.toInt() ?? 0,
        amount: (j['amount'] as num?)?.toInt() ?? 0,
        paidAmount: (j['paidAmount'] as num?)?.toInt() ?? 0,
        dueDate: j['dueDate']?.toString() ?? '',
        status: j['status']?.toString() ?? '',
      );
}

class StudentClassSlot {
  final String id;
  final int period;
  final String subjectName;
  final String subjectCode;
  final String? room;
  final String time;
  const StudentClassSlot({
    required this.id,
    required this.period,
    required this.subjectName,
    required this.subjectCode,
    this.room,
    required this.time,
  });

  factory StudentClassSlot.fromJson(Map<String, dynamic> j) => StudentClassSlot(
        id: j['id']?.toString() ?? '',
        period: (j['period'] as num?)?.toInt() ?? 0,
        subjectName: j['subjectName']?.toString() ?? 'Subject',
        subjectCode: j['subjectCode']?.toString() ?? '',
        room: j['room']?.toString(),
        time: j['time']?.toString() ?? '',
      );
}

/// Timetable configuration for the student's active enrollment.
class TimetableConfigInfo {
  final String startTime;
  final int periodDuration;
  final List<String> workingDays;
  const TimetableConfigInfo({
    required this.startTime,
    required this.periodDuration,
    required this.workingDays,
  });

  factory TimetableConfigInfo.fromJson(Map<String, dynamic> j) =>
      TimetableConfigInfo(
        startTime: j['startTime']?.toString() ?? '09:00',
        periodDuration: (j['periodDuration'] as num?)?.toInt() ?? 50,
        workingDays: (j['workingDays'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'],
      );

  bool isWorkingDay(String short) => workingDays.contains(short);
}

/// A single scheduled period in the student's weekly timetable.
class TimetableSlot {
  final String id;
  final String dayOfWeek;
  final int period;
  final String subjectId;
  final String subjectName;
  final String subjectCode;
  final String? staffName;
  final String? room;
  final String startTime;
  final String endTime;
  final bool cancelled;
  const TimetableSlot({
    required this.id,
    required this.dayOfWeek,
    required this.period,
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    this.staffName,
    this.room,
    required this.startTime,
    required this.endTime,
    this.cancelled = false,
  });

  factory TimetableSlot.fromJson(Map<String, dynamic> j) => TimetableSlot(
        id: j['id']?.toString() ?? '',
        dayOfWeek: j['dayOfWeek']?.toString() ?? '',
        period: (j['period'] as num?)?.toInt() ?? 0,
        subjectId: j['subjectId']?.toString() ?? '',
        subjectName: j['subjectName']?.toString() ?? 'Subject',
        subjectCode: j['subjectCode']?.toString() ?? '',
        staffName: j['staffName']?.toString(),
        room: j['room']?.toString(),
        startTime: j['startTime']?.toString() ?? '',
        endTime: j['endTime']?.toString() ?? '',
        cancelled: j['cancelled'] == true,
      );
}

/// The logged-in student's full weekly timetable (`GET /me/timetable`).
class StudentTimetableData {
  final bool available;
  final StudentCollege? college;
  final String? academicYear;
  final int? semester;
  final String? semesterName;
  final TimetableConfigInfo? config;
  final List<TimetableSlot> entries;

  const StudentTimetableData({
    this.available = false,
    this.college,
    this.academicYear,
    this.semester,
    this.semesterName,
    this.config,
    this.entries = const [],
  });

  factory StudentTimetableData.fromJson(Map<String, dynamic> j) =>
      StudentTimetableData(
        available: j['available'] == true,
        college: j['college'] is Map
            ? StudentCollege.fromJson(j['college'] as Map<String, dynamic>)
            : null,
        academicYear: j['academicYear']?.toString(),
        semester: (j['semester'] as num?)?.toInt(),
        semesterName: j['semesterName']?.toString(),
        config: j['config'] is Map
            ? TimetableConfigInfo.fromJson(j['config'] as Map<String, dynamic>)
            : null,
        entries: (j['entries'] as List?)
                ?.map((e) => TimetableSlot.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );

  List<TimetableSlot> forDay(String short) =>
      entries.where((e) => e.dayOfWeek == short).toList();
}

class StudentSubject {
  final String subjectId;
  final String name;
  final String code;
  const StudentSubject(
      {required this.subjectId, required this.name, required this.code});

  factory StudentSubject.fromJson(Map<String, dynamic> j) => StudentSubject(
        subjectId: j['subjectId']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Subject',
        code: j['code']?.toString() ?? '',
      );
}

/// A teacher assigned to the student's enrolled class(es).
class TeacherInfo {
  final String id;
  final String employeeId;
  final String name;
  final String? email;
  final String? phone;
  final String? designation;
  final String department;
  final String? photoUrl;

  const TeacherInfo({
    required this.id,
    required this.employeeId,
    required this.name,
    this.email,
    this.phone,
    this.designation,
    required this.department,
    this.photoUrl,
  });

  factory TeacherInfo.fromJson(Map<String, dynamic> j) => TeacherInfo(
        id: j['id']?.toString() ?? '',
        employeeId: j['employeeId']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Teacher',
        email: j['email']?.toString(),
        phone: j['phone']?.toString(),
        designation: j['designation']?.toString(),
        department: j['department']?.toString() ?? 'General',
        photoUrl: j['photoUrl']?.toString(),
      );
}

class StudentDashboardData {
  final bool isStudent;
  final StudentProfile? profile;
  final StudentAttendanceSummary attendance;
  final StudentFeesSummary fees;
  final List<StudentClassSlot> todayClasses;
  final List<StudentSubject> subjects;

  const StudentDashboardData({
    this.isStudent = false,
    this.profile,
    this.attendance = const StudentAttendanceSummary(),
    this.fees = const StudentFeesSummary(),
    this.todayClasses = const [],
    this.subjects = const [],
  });

  factory StudentDashboardData.fromJson(Map<String, dynamic> j) =>
      StudentDashboardData(
        isStudent: j['isStudent'] == true,
        profile: j['profile'] is Map
            ? StudentProfile.fromJson(j['profile'] as Map<String, dynamic>)
            : null,
        attendance: j['attendance'] is Map
            ? StudentAttendanceSummary.fromJson(
                j['attendance'] as Map<String, dynamic>)
            : const StudentAttendanceSummary(),
        fees: j['fees'] is Map
            ? StudentFeesSummary.fromJson(j['fees'] as Map<String, dynamic>)
            : const StudentFeesSummary(),
        todayClasses: (j['todayClasses'] as List?)
                ?.map((e) =>
                    StudentClassSlot.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
        subjects: (j['subjects'] as List?)
                ?.map((e) =>
                    StudentSubject.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}