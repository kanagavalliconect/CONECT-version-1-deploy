import '../../../attendance/data/attendance_models.dart';
import '../../../attendance/data/attendance_repository.dart';
import '../../../campus/data/timetable/timetable_models.dart';
import '../../../campus/data/timetable/timetable_repository.dart';
import '../../../staff/data/models/staff_model.dart';
import '../../../staff/data/repositories/staff_repository.dart';

/// A single scheduled class period that belongs to a teacher.
class TeacherClassSlot {
  final TeachingAssignmentModel assignment;
  final TimetableConfigModel config;
  final TimetableEntryModel entry;

  const TeacherClassSlot({
    required this.assignment,
    required this.config,
    required this.entry,
  });
}

/// Facade over the staff / timetable / attendance repositories so the teacher
/// pages (dashboard, timetable, take-attendance, my-attendance, leave) can load
/// everything they need without duplicating the assembly logic.
class TeacherWorkspace {
  final StaffRepository _staff;
  final TimetableRepository _timetable;
  final AttendanceRepository _attendance;

  TeacherWorkspace({
    StaffRepository? staff,
    TimetableRepository? timetable,
    AttendanceRepository? attendance,
  })  : _staff = staff ?? StaffRepository(),
        _timetable = timetable ?? TimetableRepository(),
        _attendance = attendance ?? AttendanceRepository();

  Future<List<TeachingAssignmentModel>> loadAssignments(String staffId) =>
      _staff.listTeachingAssignments(staffId: staffId);

  Future<StaffModel> loadProfile(String staffId) => _staff.getStaff(staffId);

  Future<TimetableConfigModel> loadConfig({
    required String collegeId,
    required String offeringId,
    required String semesterId,
  }) =>
      _timetable.getConfig(
        collegeId: collegeId,
        offeringId: offeringId,
        semesterId: semesterId,
      );

  /// Timetable entries (day/period/subject) for an offering + semester.
  Future<List<TimetableEntryModel>> loadTimetable({
    required String collegeId,
    required String offeringId,
    required String semesterId,
  }) =>
      _timetable.getTimetable(
        collegeId: collegeId,
        offeringId: offeringId,
        semesterId: semesterId,
      );

  Future<List<StaffAttendanceModel>> loadAttendance(String staffId) =>
      _staff.listAttendance(staffId: staffId);

  Future<List<StaffLeaveModel>> loadLeaves(String staffId) =>
      _staff.listLeaves(staffId: staffId);

  Future<StaffLeaveModel> applyLeave({
    required String staffId,
    required String leaveType,
    required String startDate,
    required String endDate,
    required int days,
    String? reason,
  }) =>
      _staff.applyLeave({
        'staffId': staffId,
        'leaveType': leaveType,
        'startDate': startDate,
        'endDate': endDate,
        'days': days,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      });

  /// Every timetable slot assigned to this teacher across all of their classes.
  /// An entry belongs to the teacher when its subject is one the teacher is
  /// assigned to (within the same offering/semester) or its staffId matches.
  Future<List<TeacherClassSlot>> loadWeeklyClasses({
    required String staffId,
    required String collegeId,
  }) async {
    final assignments = await _staff.listTeachingAssignments(staffId: staffId);
    final seen = <String>{};
    final slots = <TeacherClassSlot>[];

    for (final anchor in assignments) {
      final key = '${anchor.courseOfferingId}_${anchor.semesterId}';
      if (!seen.add(key)) continue;

      try {
        final cfg = await _timetable.getConfig(
          collegeId: collegeId,
          offeringId: anchor.courseOfferingId,
          semesterId: anchor.semesterId,
        );
        final entries = await _timetable.getTimetable(
          collegeId: collegeId,
          offeringId: anchor.courseOfferingId,
          semesterId: anchor.semesterId,
        );

        final subjectAssignments = assignments
            .where((a) =>
                a.courseOfferingId == anchor.courseOfferingId &&
                a.semesterId == anchor.semesterId)
            .fold<Map<String, TeachingAssignmentModel>>({}, (map, a) {
          map[a.subjectId] = a;
          return map;
        });

        for (final e in entries) {
          final matchesSubject = subjectAssignments.containsKey(e.subjectId);
          final matchesStaff = e.staffId == staffId;
          if (!matchesSubject && !matchesStaff) continue;
          final assignment = subjectAssignments[e.subjectId] ?? anchor;
          slots.add(TeacherClassSlot(
            assignment: assignment,
            config: cfg,
            entry: e,
          ));
        }
      } catch (_) {
        // Skip a class whose timetable cannot be loaded.
      }
    }
    return slots;
  }

  Future<List<AttendanceRosterEntry>> loadPeriodRoster({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
    required String subjectId,
    required String date,
    required int period,
  }) =>
      _attendance.getPeriod(
        collegeId: collegeId,
        courseOfferingId: courseOfferingId,
        semesterId: semesterId,
        subjectId: subjectId,
        date: date,
        period: period,
      );

  Future<void> savePeriod({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
    required String subjectId,
    required String date,
    required int period,
    required List<Map<String, dynamic>> records,
  }) =>
      _attendance.markPeriod(
        collegeId: collegeId,
        courseOfferingId: courseOfferingId,
        semesterId: semesterId,
        subjectId: subjectId,
        date: date,
        period: period,
        records: records,
      );
}

/// Day-of-week helpers shared across the teacher pages.
class DayNames {
  static const List<String> short = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static const Map<String, String> full = {
    'Mon': 'Monday',
    'Tue': 'Tuesday',
    'Wed': 'Wednesday',
    'Thu': 'Thursday',
    'Fri': 'Friday',
    'Sat': 'Saturday',
    'Sun': 'Sunday',
  };

  static String todayShort() {
    final weekday = DateTime.now().weekday; // 1 = Mon .. 7 = Sun
    return short[weekday - 1];
  }

  static String fullOf(String short) => full[short] ?? short;
}

/// Computes the start/end window (HH:mm) for a given period index.
String periodWindowLabel(TimetableConfigModel config, int period) {
  final parts = config.startTime.split(':');
  var hour = int.tryParse(parts.isNotEmpty ? parts[0] : '9') ?? 9;
  var minute = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
  final base = DateTime(2020, 1, 1, hour, minute);
  final start = base.add(Duration(minutes: (period - 1) * config.periodDuration));
  final end = start.add(Duration(minutes: config.periodDuration));
  return '${_hhmm(start)} – ${_hhmm(end)}';
}

String _hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';