
class AdmissionRoutes {
  AdmissionRoutes._();

  // Admin
  static const adminDashboard = '/admin/admissions';
  static const adminEnquiries = '/admin/admissions/enquiries';
  static const adminApplications = '/admin/admissions/applications';
  static const adminPayments = '/admin/admissions/payments';
  static const adminSettings = '/admin/admissions/settings';
  static const adminSeats = '/admin/admissions/seats';
  static const adminReports = '/admin/admissions/reports';

  // Teacher
  static const teacherAssignments = '/teacher/admissions/assignments';
  static const teacherEvaluations = '/teacher/admissions/evaluations';
  static const teacherExams = '/teacher/admissions/exams';

  // Student
  static const studentApplications = '/student/admissions/applications';
  static const studentSchedule = '/student/admissions/schedule';
  static const studentPayments = '/student/admissions/payments';
}
