import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../student/data/student_dashboard_repository.dart';

/// Shared [StudentDashboardRepository] facade for the student-facing pages.
/// The data layer is reused from the `student` feature; the `student_panel`
/// feature only provides the dedicated presentation (shell, nav, dashboard).
final studentWorkspaceProvider = Provider<StudentDashboardRepository>((ref) {
  return StudentDashboardRepository();
});