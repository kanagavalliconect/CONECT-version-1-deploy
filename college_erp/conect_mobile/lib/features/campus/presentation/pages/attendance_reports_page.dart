import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart' as pdf;

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../attendance/data/attendance_report_models.dart';
import '../../../attendance/presentation/attendance_providers.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../../reports/data/attendance_report_export.dart';

class AttendanceReportsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const AttendanceReportsPage({super.key, this.collegeId});

  @override
  ConsumerState<AttendanceReportsPage> createState() =>
      _AttendanceReportsPageState();
}

class _AttendanceReportsPageState extends ConsumerState<AttendanceReportsPage> {
  static const _maroon = Color(0xFF6B1E2E);
  static const _muted = Color(0xFF9C8A90);

  String? _collegeId;
  bool _loading = true;
  bool _busy = false;

  List<CourseOffering> _offerings = [];
  CourseOffering? _offering;
  Semester? _semester;

  List<AcademicYearItem> _years = [];
  AcademicYearItem? _year;

  List<Department> _departments = [];
  Department? _department;

  List<Course> _courses = [];
  Course? _course;

  List<Subject> _subjects = [];
  Subject? _subject;

  int? _yearOfStudy;
  int? _semesterNumber;

  DateTime _from = DateTime.now();
  DateTime _to = DateTime.now();

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  String _fmt(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  String _fmtDisplay(DateTime d) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  Future<void> _bootstrap() async {
    _collegeId = _college;
    if (_collegeId == null || _collegeId!.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    final academic = ref.read(collegeAcademicProvider.notifier);
    await Future.wait([
      academic.loadOfferings(_collegeId!),
      academic.loadAcademicYears(_collegeId!),
      academic.loadDepartments(_collegeId!),
      academic.loadCourses(_collegeId!),
      academic.loadSubjects(_collegeId!),
    ]);
    if (!mounted) return;

    final years = List<AcademicYearItem>.from(academic.years);
    final departments = List<Department>.from(academic.departments);
    final courses = List<Course>.from(academic.courses);
    final subjects = List<Subject>.from(academic.subjects);
    final offerings = List<CourseOffering>.from(academic.offerings);

    final year = years.where((y) => y.isCurrent).isNotEmpty
        ? years.firstWhere((y) => y.isCurrent)
        : (years.isNotEmpty ? years.first : null);

    setState(() {
      _years = years;
      _departments = departments;
      _courses = courses;
      _subjects = subjects;
      _offerings = offerings;
      _year = year;
      _from = DateTime.now();
      _to = year?.endDate ?? DateTime.now();
    });

    await _applyOffering();
    if (mounted) setState(() => _loading = false);
  }

  Course? _courseById(String? id) {
    for (final c in _courses) {
      if (c.id == id) return c;
    }
    return null;
  }

  CourseOffering? _pickOffering() {
    for (final o in _offerings) {
      if (_year != null && o.academicYearId != _year!.id) continue;
      if (_course != null && o.courseId != _course!.id) continue;
      if (_yearOfStudy != null && o.yearOfStudy != _yearOfStudy) continue;
      if (_department != null) {
        final c = _courseById(o.courseId);
        if (c == null || c.departmentId != _department!.id) continue;
      }
      return o;
    }
    return null;
  }

  Future<void> _applyOffering() async {
    final offering = _pickOffering();
    if (!mounted) return;
    setState(() {
      _offering = offering;
      _semester = null;
    });
    if (offering == null) return;

    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadSemesters(_collegeId!, courseOfferingId: offering.id);
    if (!mounted) return;
    final semesters = List<Semester>.from(academic.semesters);
    final semester = _semesterNumber == null
        ? (semesters.isNotEmpty ? semesters.first : null)
        : _findSemester(semesters, _semesterNumber!);
    setState(() {
      _semester = semester;
    });
  }

  Semester? _findSemester(List<Semester> semesters, int number) {
    for (final s in semesters) {
      if (s.semesterNumber == number) return s;
    }
    return null;
  }

  Future<void> _refresh() async {
    final academic = ref.read(collegeAcademicProvider.notifier);
    await Future.wait([
      academic.loadOfferings(_collegeId!),
      academic.loadAcademicYears(_collegeId!),
      academic.loadDepartments(_collegeId!),
      academic.loadCourses(_collegeId!),
      academic.loadSubjects(_collegeId!),
    ]);
    if (!mounted) return;
    setState(() {
      _years = List<AcademicYearItem>.from(academic.years);
      _departments = List<Department>.from(academic.departments);
      _courses = List<Course>.from(academic.courses);
      _subjects = List<Subject>.from(academic.subjects);
      _offerings = List<CourseOffering>.from(academic.offerings);
    });
    await _applyOffering();
  }

  Map<String, String> _filtersFor(String report) {
    final filters = <String, String>{};
    if (report == 'daily') {
      filters['date'] = _fmt(_from);
    } else {
      filters['from'] = _fmt(_from);
      filters['to'] = _fmt(_to);
    }
    if (_offering != null) filters['courseOfferingId'] = _offering!.id;
    if (_semester != null) filters['semesterId'] = _semester!.id;
    if (_department != null) filters['departmentId'] = _department!.id;
    if (_subject != null) filters['subjectId'] = _subject!.id;
    if (report == 'course-semester-wise' && _year != null) {
      filters['academicYearId'] = _year!.id;
    }
    return filters;
  }

  bool _needsClass(String report) =>
      report == 'daily' ||
      report == 'monthly' ||
      report == 'student-wise' ||
      report == 'subject-wise' ||
      report == 'shortage' ||
      report == 'absent';

  Future<void> _run(String report, _ExportFormat format) async {
    if (_busy) return;
    if (_needsClass(report) && (_offering == null || _semester == null)) {
      _toast('Select a course and semester for this report', Colors.orange);
      return;
    }
    final repo = ref.read(attendanceRepositoryProvider);
    final collegeId = _collegeId;
    if (collegeId == null || collegeId.isEmpty) return;

    setState(() => _busy = true);
    try {
      final data = await repo.fetchReport(
        collegeId: collegeId,
        report: report,
        filters: _filtersFor(report),
      );
      if (!mounted) return;
      final headers = _columnsFor(report).map((c) => c.header).toList();
      final rows = _rowsFor(report, data);
      final summary = _summaryFor(report, data);
      final subtitle = _subtitleFor(report);
      final collegeName =
          ref.read(authProvider).user?.collegeName ?? 'College';
      final academicYear = _year?.name ?? 'Current';

      switch (format) {
        case _ExportFormat.pdf:
          final savedPdf = await downloadAttendanceReportPdf(
            filename: 'attendance_${report}_${_yyyymmdd()}',
            collegeName: collegeName,
            academicYear: academicYear,
            title: _titleFor(report),
            subtitle: subtitle,
            summary: summary,
            headers: headers,
            rows: rows,
          );
          _toast(
            savedPdf ? 'PDF saved' : 'Save cancelled',
            savedPdf ? Colors.green : Colors.orange,
          );
          break;
        case _ExportFormat.excel:
          final savedExcel = await downloadAttendanceReportExcel(
            filename: 'attendance_${report}_${_yyyymmdd()}',
            headers: headers,
            rows: rows,
          );
          _toast(
            savedExcel ? 'Excel saved' : 'Save cancelled',
            savedExcel ? Colors.green : Colors.orange,
          );
          break;
        case _ExportFormat.print:
          await printAttendanceReport(
            collegeName: collegeName,
            academicYear: academicYear,
            title: _titleFor(report),
            subtitle: subtitle,
            summary: summary,
            headers: headers,
            rows: rows,
          );
          _toast('Export started', Colors.green);
          break;
      }
    } catch (e) {
      _toast('Failed: $e', Colors.red);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _titleFor(String report) {
    switch (report) {
      case 'daily':
        return 'Daily Attendance Report';
      case 'monthly':
        return 'Monthly Attendance Report';
      case 'student-wise':
        return 'Student-wise Attendance Report';
      case 'department-wise':
        return 'Department-wise Attendance Report';
      case 'course-semester-wise':
        return 'Course & Semester-wise Attendance Report';
      case 'subject-wise':
        return 'Subject-wise Attendance Report';
      case 'shortage':
        return 'Attendance Shortage Report';
      case 'absent':
        return 'Absent Students Report';
      case 'staff':
        return 'Staff Attendance Report';
      case 'leave-od':
        return 'Leave & OD Report';
      default:
        return 'Attendance Report';
    }
  }

  String _subtitleFor(String report) {
    final bits = <String>[
      if (_offering != null)
        '${_offering!.courseName} - ${_offering!.yearLabel}'
      else
        'All courses',
      if (_semester != null) _semester!.semesterLabel else 'All semesters',
      if (_department != null) _department!.name,
      if (_subject != null) _subject!.name,
      if (report == 'daily') _fmt(_from) else '${_fmt(_from)} - ${_fmt(_to)}',
    ];
    return bits.where((b) => b.isNotEmpty).join(' - ');
  }

  String _yyyymmdd() {
    final d = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}${two(d.month)}${two(d.day)}';
  }

  List<_Column> _columnsFor(String report) {
    switch (report) {
      case 'daily':
        return const [
          _Column('Roll Number', 'rollNumber'),
          _Column('Student Code', 'studentCode'),
          _Column('Name', 'name'),
          _Column('Department', 'department'),
          _Column('Working Days', 'workingDays'),
          _Column('Present', 'present'),
          _Column('Absent', 'absent'),
          _Column('Late', 'late'),
          _Column('Leave', 'leave'),
          _Column('Recorded', 'recordedDays'),
          _Column('Attendance %', 'percent'),
        ];
      case 'monthly':
        return const [
          _Column('Roll Number', 'rollNumber'),
          _Column('Name', 'name'),
          _Column('Department', 'department'),
          _Column('Month', 'month'),
          _Column('Working Days', 'workingDays'),
          _Column('Present', 'present'),
          _Column('Absent', 'absent'),
          _Column('Late', 'late'),
          _Column('Leave', 'leave'),
          _Column('Attendance %', 'percent'),
        ];
      case 'student-wise':
        return const [
          _Column('Roll Number', 'rollNumber'),
          _Column('Name', 'name'),
          _Column('Department', 'department'),
          _Column('Working Days', 'workingDays'),
          _Column('Present', 'present'),
          _Column('Absent', 'absent'),
          _Column('Late', 'late'),
          _Column('Leave', 'leave'),
          _Column('Recorded', 'recordedDays'),
          _Column('Attendance %', 'percent'),
          _Column('Absent Days', 'absent'),
          _Column('Leave Days', 'leave'),
        ];
      case 'department-wise':
        return const [
          _Column('Department', 'department'),
          _Column('Students', 'students'),
          _Column('Working Days', 'workingDays'),
          _Column('Present', 'present'),
          _Column('Absent', 'absent'),
          _Column('Late', 'late'),
          _Column('Leave', 'leave'),
          _Column('Recorded', 'recordedDays'),
          _Column('Attendance %', 'percentage'),
        ];
      case 'course-semester-wise':
        return const [
          _Column('Course', 'course'),
          _Column('Course Code', 'courseCode'),
          _Column('Semester', 'semesterNumber'),
          _Column('Semester Name', 'semesterName'),
          _Column('Academic Year', 'academicYear'),
          _Column('Students', 'students'),
          _Column('Working Days', 'workingDays'),
          _Column('Present', 'present'),
          _Column('Absent', 'absent'),
          _Column('Late', 'late'),
          _Column('Leave', 'leave'),
          _Column('Recorded', 'recordedDays'),
          _Column('Attendance %', 'percentage'),
        ];
      case 'subject-wise':
        return const [
          _Column('Subject', 'name'),
          _Column('Subject Code', 'code'),
          _Column('Total Periods', 'totalPeriods'),
          _Column('Students', 'students'),
          _Column('Present', 'present'),
          _Column('Absent', 'absent'),
          _Column('Late', 'late'),
          _Column('Leave', 'leave'),
          _Column('Marked', 'marked'),
          _Column('Attendance %', 'percentage'),
        ];
      case 'shortage':
        return const [
          _Column('Roll Number', 'rollNumber'),
          _Column('Name', 'name'),
          _Column('Department', 'department'),
          _Column('Working Days', 'workingDays'),
          _Column('Present', 'present'),
          _Column('Absent', 'absent'),
          _Column('Late', 'late'),
          _Column('Leave', 'leave'),
          _Column('Recorded', 'recordedDays'),
          _Column('Attendance %', 'percent'),
          _Column('Level', 'level'),
        ];
      case 'absent':
        return const [
          _Column('Roll Number', 'rollNumber'),
          _Column('Name', 'name'),
          _Column('Department', 'department'),
          _Column('Working Days', 'workingDays'),
          _Column('Present', 'present'),
          _Column('Absent', 'absent'),
          _Column('Late', 'late'),
          _Column('Leave', 'leave'),
          _Column('Recorded', 'recordedDays'),
          _Column('Attendance %', 'percent'),
          _Column('Absent Dates', 'absentDates'),
        ];
      case 'staff':
        return const [
          _Column('Employee ID', 'employeeId'),
          _Column('Name', 'name'),
          _Column('Role', 'role'),
          _Column('Department', 'department'),
          _Column('Working Days', 'workingDays'),
          _Column('Present', 'present'),
          _Column('Absent', 'absent'),
          _Column('Late', 'late'),
          _Column('Leave', 'leave'),
          _Column('OD', 'od'),
          _Column('Recorded', 'recordedDays'),
          _Column('Attendance %', 'percentage'),
        ];
      case 'leave-od':
        return const [
          _Column('Type', 'type'),
          _Column('Leave Type', 'leaveType'),
          _Column('Status', 'status'),
          _Column('Name', 'name'),
          _Column('Employee ID', 'employeeId'),
          _Column('Roll Number', 'rollNumber'),
          _Column('Student Code', 'studentCode'),
          _Column('Role', 'role'),
          _Column('Department', 'department'),
          _Column('Start Date', 'startDate'),
          _Column('End Date', 'endDate'),
          _Column('Days', 'days'),
          _Column('Reason', 'reason'),
        ];
      default:
        return const [
          _Column('Field', 'key'),
          _Column('Value', 'value'),
        ];
    }
  }

  List<List<String>> _rowsFor(String report, AttendanceReport data) {
    if (report == 'monthly') {
      final rows = <List<String>>[];
      for (final student in data.rows) {
        final months = student['months'];
        if (months is List) {
          for (final m in months) {
            if (m is! Map) continue;
            final mm = m.cast<String, dynamic>();
            rows.add([
              _cell(student, 'rollNumber'),
              _cell(student, 'name'),
              _cell(student, 'department'),
              _cell(mm, 'month'),
              _cell(mm, 'workingDays'),
              _cell(mm, 'present'),
              _cell(mm, 'absent'),
              _cell(mm, 'late'),
              _cell(mm, 'leave'),
              _cell(mm, 'percent'),
            ]);
          }
        } else {
          rows.add([
            _cell(student, 'rollNumber'),
            _cell(student, 'name'),
            _cell(student, 'department'),
            _cell(student, 'workingDays'),
            _cell(student, 'present'),
            _cell(student, 'absent'),
            _cell(student, 'late'),
            _cell(student, 'leave'),
            _cell(student, 'recordedDays'),
            _cell(student, 'percent'),
          ]);
        }
      }
      return rows;
    }
    final cols = _columnsFor(report);
    return data.rows.map((row) => [for (final c in cols) _cell(row, c.key)]).toList();
  }

  String _cell(Map<String, dynamic> row, String key) {
    final v = row[key];
    if (v == null) return '';
    if (v is List) return v.map((e) => e.toString()).join(', ');
    if (v is double) {
      final formatted =
          v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
      return key.toLowerCase().contains('percent') ? '$formatted%' : formatted;
    }
    if (v is int) return v.toString();
    if (v is bool) return v ? 'Yes' : 'No';
    return v.toString();
  }

  List<ReportSummaryEntry> _summaryFor(String report, AttendanceReport data) {
    final s = data.summary;
    int count(String key) => (s[key] is num) ? (s[key] as num).toInt() : 0;
    double pct(String key) => (s[key] is num) ? (s[key] as num).toDouble() : 0;

    ReportSummaryEntry card(String label, String value, pdf.PdfColor color) =>
        (label: label, value: value, color: color);

    switch (report) {
      case 'daily':
        return [
          card('Students', '${count('students')}', pdf.PdfColors.black),
          card('Present', '${count('present')}', pdf.PdfColors.black),
          card('Absent', '${count('absent')}', pdf.PdfColors.black),
          card('Late', '${count('late')}', pdf.PdfColors.black),
          card('Leave', '${count('leave')}', pdf.PdfColors.black),
          card('Unmarked', '${count('unmarked')}', pdf.PdfColors.black),
        ];
      case 'subject-wise':
        return [
          card('Total Periods', '${count('totalPeriods')}', pdf.PdfColors.black),
          card('Present', '${count('present')}', pdf.PdfColors.black),
          card('Absent', '${count('absent')}', pdf.PdfColors.black),
          card('Late', '${count('late')}', pdf.PdfColors.black),
          card('Leave', '${count('leave')}', pdf.PdfColors.black),
          card('Attendance %', '${pct('percentage').toStringAsFixed(1)}%',
              pdf.PdfColors.black),
        ];
      case 'staff':
        return [
          card('Staff', '${count('students')}', pdf.PdfColors.black),
          card('Present', '${count('present')}', pdf.PdfColors.black),
          card('Absent', '${count('absent')}', pdf.PdfColors.black),
          card('Late', '${count('late')}', pdf.PdfColors.black),
          card('Leave', '${count('leave')}', pdf.PdfColors.black),
          card('OD', '${count('od')}', pdf.PdfColors.black),
        ];
      case 'leave-od':
        return [
          card('Staff Leaves', '${count('staffLeaves')}', pdf.PdfColors.black),
          card('OD Records', '${count('odRecords')}', pdf.PdfColors.black),
          card('Student Leaves', '${count('studentLeaves')}',
              pdf.PdfColors.black),
          card('Total Entries', '${count('total')}', pdf.PdfColors.black),
          card('Below Threshold', '${count('belowThreshold')}',
              pdf.PdfColors.black),
          card('Critical', '${count('critical')}', pdf.PdfColors.black),
        ];
      default:
        return [
          card('Students', '${count('students')}', pdf.PdfColors.black),
          card('Present', '${count('present')}', pdf.PdfColors.black),
          card('Absent', '${count('absent')}', pdf.PdfColors.black),
          card('Late', '${count('late')}', pdf.PdfColors.black),
          card('Leave', '${count('leave')}', pdf.PdfColors.black),
          card('Attendance %',
              '${pct('percentage').toStringAsFixed(1)}%', pdf.PdfColors.black),
        ];
    }
  }

  void _toast(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openFilters() async {
    final selection = await showModalBottomSheet<_FilterSelection>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReportsFilterSheet(
        years: _years,
        departments: _departments,
        courses: _courses,
        offerings: _offerings,
        subjects: _subjects,
        selection: _currentSelection(),
        onApply: (s) => _applySelection(s),
      ),
    );
    if (selection != null) await _applySelection(selection);
  }

  _FilterSelection _currentSelection() => _FilterSelection(
        year: _year,
        department: _department,
        course: _course,
        yearOfStudy: _yearOfStudy,
        semesterNumber: _semesterNumber,
        subject: _subject,
        from: _from,
        to: _to,
      );

  Future<void> _applySelection(_FilterSelection s) async {
    setState(() {
      _year = s.year;
      _department = s.department;
      _course = s.course;
      _yearOfStudy = s.yearOfStudy;
      _semesterNumber = s.semesterNumber;
      _subject = s.subject;
      _from = s.from;
      _to = s.to;
    });
    await _applyOffering();
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initial = isFrom ? _from : _to;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _from = picked;
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = picked;
        if (_from.isAfter(_to)) _from = _to;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        foregroundColor: Colors.white,
        backgroundColor: _maroon,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Attendance Reports',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 19,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    16,
                    16,
                    16 + MediaQuery.of(context).padding.bottom,
                  ),
                  children: [
                    _filterCard(),
                    const SizedBox(height: 14),
                    _sectionTitle('Reports', 'Choose a report, then download or print'),
                    const SizedBox(height: 10),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      children: _reports.map(_reportCard).toList(),
                    ),
                    const SizedBox(height: 14),
                    _infoCard(),
                  ],
                ),
              ),
      ),
    );
  }

  List<_ReportDef> get _reports => const [
        _ReportDef('daily', 'Daily Attendance', 'Attendance for a single date',
            needsClass: true),
        _ReportDef('monthly', 'Monthly Attendance',
            'Month-wise per-student summary', needsClass: true),
        _ReportDef('student-wise', 'Student-wise Attendance',
            'Per-student totals over the range', needsClass: true),
        _ReportDef('department-wise', 'Department-wise Attendance',
            'Aggregate by department', needsClass: false),
        _ReportDef('course-semester-wise', 'Course & Semester-wise',
            'Aggregate by course, semester and year', needsClass: false),
        _ReportDef('subject-wise', 'Subject-wise Attendance',
            'Period-wise per-subject summary', needsClass: true),
        _ReportDef('shortage', 'Attendance Shortage (<75%)',
            'Students below eligibility threshold', needsClass: true),
        _ReportDef('absent', 'Absent Students',
            'Students with absence days', needsClass: true),
        _ReportDef('staff', 'Staff Attendance',
            'Per-staff attendance over the range', needsClass: false),
        _ReportDef('leave-od', 'Leave & OD',
            'Staff leaves, OD and student leave', needsClass: false),
      ];

  Widget _reportCard(_ReportDef def) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: _maroon.withOpacity(0.06), blurRadius: 14, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _maroon.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.assessment_rounded, color: _maroon, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  def.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: Color(0xFF1F2937),
                  ),
                ),
              ),
              if (def.needsClass)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF4E5),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'CLASS',
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFB45309),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            def.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: Color(0xFF6B7280)),
          ),
          const Spacer(),
          Row(
            children: [
              _exportChip(
                icon: Icons.picture_as_pdf_rounded,
                label: 'PDF',
                color: const Color(0xFFEF4444),
                onTap: () => _run(def.id, _ExportFormat.pdf),
              ),
              const SizedBox(width: 6),
              _exportChip(
                icon: Icons.table_chart_rounded,
                label: 'Excel',
                color: const Color(0xFF10B981),
                onTap: () => _run(def.id, _ExportFormat.excel),
              ),
              const SizedBox(width: 6),
              _exportChip(
                icon: Icons.print_rounded,
                label: 'Print',
                color: _maroon,
                onTap: () => _run(def.id, _ExportFormat.print),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _exportChip({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 14),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 10)),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w900,
            color: Color(0xFF1F2937),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 11.5, color: _muted, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _filterCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: _maroon.withOpacity(0.06), blurRadius: 14, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.filter_list_rounded, color: _maroon, size: 18),
              const SizedBox(width: 6),
              const Text(
                'Filters',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: Color(0xFF1F2937)),
              ),
              const Spacer(),
              TextButton(
                onPressed: _busy ? null : _openFilters,
                child: const Text('Edit', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _filterSummaryText(),
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF374151), height: 1.35),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.date_range_rounded, size: 14, color: _muted),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${_fmtDisplay(_from)}  -  ${_fmtDisplay(_to)}',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF4B5563), fontWeight: FontWeight.w600),
                ),
              ),
              TextButton(
                onPressed: _busy ? null : () => _pickDate(isFrom: true),
                child: const Text('From', style: TextStyle(fontSize: 11)),
              ),
              TextButton(
                onPressed: _busy ? null : () => _pickDate(isFrom: false),
                child: const Text('To', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _filterSummaryText() {
    final bits = <String>[
      _year?.name ?? 'All years',
      if (_department != null) _department!.name,
      if (_course != null) _course!.name,
      if (_yearOfStudy != null) 'Year $_yearOfStudy',
      if (_semesterNumber != null) 'Semester $_semesterNumber',
      if (_subject != null) _subject!.name,
      if (_offering != null)
        '${_offering!.courseName} - ${_offering!.yearLabel}'
      else
        'All courses',
      if (_semester != null) _semester!.semesterLabel,
    ];
    return bits.where((b) => b.isNotEmpty).join(' - ');
  }

  Widget _infoCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: Color(0xFFB45309), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Class-based reports use the selected course, year and semester. '
              'Leave & OD includes staff leaves, OD records and student leave entries.',
              style: TextStyle(fontSize: 11, color: Color(0xFF7C2D12), height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

enum _ExportFormat { pdf, excel, print }

class _ReportDef {
  const _ReportDef(this.id, this.title, this.description, {required this.needsClass});
  final String id;
  final String title;
  final String description;
  final bool needsClass;
}

class _Column {
  const _Column(this.header, this.key);
  final String header;
  final String key;
}

class _FilterSelection {
  const _FilterSelection({
    required this.year,
    required this.department,
    required this.course,
    required this.yearOfStudy,
    required this.semesterNumber,
    required this.subject,
    required this.from,
    required this.to,
  });

  final AcademicYearItem? year;
  final Department? department;
  final Course? course;
  final int? yearOfStudy;
  final int? semesterNumber;
  final Subject? subject;
  final DateTime from;
  final DateTime to;
}

class _ReportsFilterSheet extends StatefulWidget {
  const _ReportsFilterSheet({
    required this.years,
    required this.departments,
    required this.courses,
    required this.offerings,
    required this.subjects,
    required this.selection,
    required this.onApply,
  });

  final List<AcademicYearItem> years;
  final List<Department> departments;
  final List<Course> courses;
  final List<CourseOffering> offerings;
  final List<Subject> subjects;
  final _FilterSelection selection;
  final ValueChanged<_FilterSelection> onApply;

  @override
  State<_ReportsFilterSheet> createState() => _ReportsFilterSheetState();
}

class _ReportsFilterSheetState extends State<_ReportsFilterSheet> {
  late AcademicYearItem? _year;
  late Department? _department;
  late Course? _course;
  late int? _yearOfStudy;
  late int? _semesterNumber;
  late Subject? _subject;
  late DateTime _from;
  late DateTime _to;

  @override
  void initState() {
    super.initState();
    _year = widget.selection.year;
    _department = widget.selection.department;
    _course = widget.selection.course;
    _yearOfStudy = widget.selection.yearOfStudy;
    _semesterNumber = widget.selection.semesterNumber;
    _subject = widget.selection.subject;
    _from = widget.selection.from;
    _to = widget.selection.to;
  }

  List<Course> get _filteredCourses {
    if (_department == null) return widget.courses;
    return widget.courses.where((c) => c.departmentId == _department!.id).toList();
  }

  List<CourseOffering> get _filteredOfferings {
    return widget.offerings.where((o) {
      if (_year != null && o.academicYearId != _year!.id) return false;
      if (_course != null && o.courseId != _course!.id) return false;
      if (_yearOfStudy != null && o.yearOfStudy != _yearOfStudy) return false;
      if (_department != null) {
        final c = _courseFor(o.courseId);
        if (c == null || c.departmentId != _department!.id) return false;
      }
      return true;
    }).toList();
  }

  Course? _courseFor(String id) {
    for (final c in widget.courses) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<int> get _yearOfStudyOptions {
    final set = _filteredOfferings.map((o) => o.yearOfStudy).toSet();
    final list = set.toList()..sort();
    return list;
  }

  List<int> get _semesterOptions {
    return List<int>.generate(8, (i) => i + 1);
  }

  void _onDepartmentChanged(Department? value) {
    setState(() {
      _department = value;
      _course = null;
      _yearOfStudy = null;
      _semesterNumber = null;
    });
  }

  void _onCourseChanged(Course? value) {
    setState(() {
      _course = value;
      _yearOfStudy = null;
      _semesterNumber = null;
    });
  }

  void _onYearChanged(AcademicYearItem? value) {
    setState(() {
      _year = value;
      _course = null;
      _yearOfStudy = null;
      _semesterNumber = null;
    });
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isFrom ? _from : _to,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() {
      if (isFrom) {
        _from = picked;
        if (_to.isBefore(_from)) _to = _from;
      } else {
        _to = picked;
        if (_from.isAfter(_to)) _from = _to;
      }
    });
  }

  String _fmt(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  @override
  Widget build(BuildContext context) {
    final initial = widget.selection;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Text(
                  'Filters',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF1F2937)),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.pop(context, initial),
                  child: const Text('Reset'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _dropdown<AcademicYearItem>(
              label: 'Academic Year',
              value: _year,
              hint: 'Select year',
              items: [
                const DropdownMenuItem<AcademicYearItem>(
                  value: null,
                  child: Text('Select year'),
                ),
                ...widget.years.map(
                  (y) => DropdownMenuItem<AcademicYearItem>(
                    value: y,
                    child: Text(y.name, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
              onChanged: (value) => _onYearChanged(value),
            ),
            _dropdown<Department>(
              label: 'Department',
              value: _department,
              hint: 'All departments',
              items: [
                const DropdownMenuItem<Department>(
                  value: null,
                  child: Text('All departments'),
                ),
                ...widget.departments.map(
                  (d) => DropdownMenuItem<Department>(
                    value: d,
                    child: Text(d.name, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
              onChanged: (value) => _onDepartmentChanged(value),
            ),
            _dropdown<Course>(
              label: 'Course',
              value: _course,
              hint: 'All courses',
              items: [
                const DropdownMenuItem<Course>(
                  value: null,
                  child: Text('All courses'),
                ),
                ..._filteredCourses.map(
                  (c) => DropdownMenuItem<Course>(
                    value: c,
                    child: Text(c.name, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
              onChanged: (value) => _onCourseChanged(value),
            ),
            _dropdown<int>(
              label: 'Year of Study',
              value: _yearOfStudy,
              hint: 'Any year',
              items: [
                const DropdownMenuItem<int>(value: null, child: Text('Any year')),
                ..._yearOfStudyOptions.map(
                  (y) => DropdownMenuItem<int>(value: y, child: Text('Year $y')),
                ),
              ],
              onChanged: (value) => setState(() {
                _yearOfStudy = value;
                _semesterNumber = null;
              }),
            ),
            _dropdown<int>(
              label: 'Semester',
              value: _semesterNumber,
              hint: 'Any semester',
              items: [
                const DropdownMenuItem<int>(
                  value: null,
                  child: Text('Any semester'),
                ),
                ..._semesterOptions.map(
                  (s) => DropdownMenuItem<int>(
                    value: s,
                    child: Text('Semester $s'),
                  ),
                ),
              ],
              onChanged: (value) => setState(() => _semesterNumber = value),
            ),
            _dropdown<Subject>(
              label: 'Subject',
              value: _subject,
              hint: 'All subjects',
              items: [
                const DropdownMenuItem<Subject>(
                  value: null,
                  child: Text('All subjects'),
                ),
                ...widget.subjects.map(
                  (s) => DropdownMenuItem<Subject>(
                    value: s,
                    child: Text(
                      '${s.name}${s.code.isEmpty ? '' : ' (${s.code})'}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: (value) => setState(() => _subject = value),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _dateBox('From', _fmt(_from), () => _pickDate(isFrom: true)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _dateBox('To', _fmt(_to), () => _pickDate(isFrom: false)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, initial),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      widget.onApply(_FilterSelection(
                        year: _year,
                        department: _department,
                        course: _course,
                        yearOfStudy: _yearOfStudy,
                        semesterNumber: _semesterNumber,
                        subject: _subject,
                        from: _from,
                        to: _to,
                      ));
                      Navigator.pop(context);
                    },
                    child: const Text('Apply'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dropdown<T>({
    required String label,
    required T? value,
    required String hint,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4, top: 8),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF9C8A90),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F7FA),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE3E7EE)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              isExpanded: true,
              value: value,
              hint: Text(hint, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _dateBox(String label, String value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F7FA),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE3E7EE)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Color(0xFF9C8A90),
              ),
            ),
            Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF1F2937)),
            ),
          ],
        ),
      ),
    );
  }
}

