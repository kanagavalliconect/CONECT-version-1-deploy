class ReportResult {
  final String title;
  final List<Map<String, dynamic>> rows;
  final Map<String, dynamic>? summary;
  ReportResult({required this.title, required this.rows, this.summary});

  factory ReportResult.fromJson(Map<String, dynamic> j) => ReportResult(
        title: j['title']?.toString() ?? 'Report',
        summary: j['summary'] is Map
            ? Map<String, dynamic>.from(j['summary'] as Map)
            : null,
        rows: ((j['rows'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
      );
}

class ReportDefinition {
  final String key;
  final String title;
  final String category;
  final String icon;
  const ReportDefinition({
    required this.key,
    required this.title,
    required this.category,
    required this.icon,
  });
}

const kReportDefinitions = <ReportDefinition>[
  // Attendance
  ReportDefinition(
      key: 'daily-attendance',
      title: 'Daily Student Attendance',
      category: 'Attendance',
      icon: 'calendar_today'),
  ReportDefinition(
      key: 'monthly-attendance',
      title: 'Monthly Student Attendance',
      category: 'Attendance',
      icon: 'calendar_month'),
  ReportDefinition(
      key: 'class-attendance',
      title: 'Class-wise Attendance',
      category: 'Attendance',
      icon: 'groups'),
  ReportDefinition(
      key: 'teacher-attendance',
      title: 'Teacher Attendance',
      category: 'Attendance',
      icon: 'co_present'),
  ReportDefinition(
      key: 'absentee',
      title: 'Absentee Report',
      category: 'Attendance',
      icon: 'person_off'),
  ReportDefinition(
      key: 'late-arrival',
      title: 'Late Arrival Report',
      category: 'Attendance',
      icon: 'schedule'),
  // Fees
  ReportDefinition(
      key: 'fee-collection',
      title: 'Fee Collection Report',
      category: 'Fees',
      icon: 'receipt_long'),
  ReportDefinition(
      key: 'pending-fees',
      title: 'Pending Fees Report',
      category: 'Fees',
      icon: 'hourglass_bottom'),
  ReportDefinition(
      key: 'student-wise-fees',
      title: 'Student-wise Fee Report',
      category: 'Fees',
      icon: 'people'),
  ReportDefinition(
      key: 'class-fee',
      title: 'Class-wise Fee Collection',
      category: 'Fees',
      icon: 'analytics'),
  ReportDefinition(
      key: 'paid-students',
      title: 'Paid Students',
      category: 'Fees',
      icon: 'check_circle'),
  ReportDefinition(
      key: 'partially-paid-students',
      title: 'Partially Paid Students',
      category: 'Fees',
      icon: 'hourglass_bottom'),
  ReportDefinition(
      key: 'unpaid-students',
      title: 'Unpaid Students',
      category: 'Fees',
      icon: 'cancel'),
  ReportDefinition(
      key: 'overdue-fees',
      title: 'Overdue Fees',
      category: 'Fees',
      icon: 'error_outline'),
  ReportDefinition(
      key: 'advance-payments',
      title: 'Advance Payment Report',
      category: 'Fees',
      icon: 'payments'),
  ReportDefinition(
      key: 'refunds',
      title: 'Refund Report',
      category: 'Fees',
      icon: 'currency_exchange'),
  // Academic
  ReportDefinition(
      key: 'exam-results',
      title: 'Examination Results',
      category: 'Academics',
      icon: 'assignment'),
  ReportDefinition(
      key: 'class-performance',
      title: 'Class Performance',
      category: 'Academics',
      icon: 'trending_up'),
  ReportDefinition(
      key: 'subject-performance',
      title: 'Subject Performance',
      category: 'Academics',
      icon: 'bar_chart'),
  // Institution
  ReportDefinition(
      key: 'student-strength',
      title: 'Student Strength',
      category: 'Institution',
      icon: 'people'),
  ReportDefinition(
      key: 'gender-distribution',
      title: 'Gender Distribution',
      category: 'Institution',
      icon: 'pie_chart'),
  ReportDefinition(
      key: 'admission-statistics',
      title: 'Admission Statistics',
      category: 'Institution',
      icon: 'person_add'),
];
