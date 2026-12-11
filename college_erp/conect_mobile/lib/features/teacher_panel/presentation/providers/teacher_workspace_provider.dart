import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/teacher_workspace.dart';

/// Shared [TeacherWorkspace] facade for the teacher-facing pages.
final teacherWorkspaceProvider = Provider<TeacherWorkspace>((ref) {
  return TeacherWorkspace();
});