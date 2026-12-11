
enum AdmissionRole {
  admin,
  teacher,
  student,
  unknown,
}

class AdmissionPermissions {
  AdmissionPermissions._();

  static bool canManageAdmissions(AdmissionRole role) {
    return role == AdmissionRole.admin;
  }

  static bool canReviewApplications(AdmissionRole role) {
    return role == AdmissionRole.admin;
  }

  static bool canAssignTeachers(AdmissionRole role) {
    return role == AdmissionRole.admin;
  }

  static bool canManageSettings(AdmissionRole role) {
    return role == AdmissionRole.admin;
  }

  static bool canManageSeats(AdmissionRole role) {
    return role == AdmissionRole.admin;
  }

  static bool canViewReports(AdmissionRole role) {
    return role == AdmissionRole.admin;
  }

  static bool canEvaluateApplications(AdmissionRole role) {
    return role == AdmissionRole.teacher;
  }

  static bool canViewTeacherAssignments(AdmissionRole role) {
    return role == AdmissionRole.teacher;
  }

  static bool canApply(AdmissionRole role) {
    return role == AdmissionRole.student;
  }

  static bool canUploadDocuments(AdmissionRole role) {
    return role == AdmissionRole.student;
  }

  static bool canPayAdmissionFees(AdmissionRole role) {
    return role == AdmissionRole.student;
  }
}
