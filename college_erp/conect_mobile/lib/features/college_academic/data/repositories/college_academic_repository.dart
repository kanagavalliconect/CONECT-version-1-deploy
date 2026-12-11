import '../college_academic_api.dart';
import '../models/academic_models.dart';

/// ──────────────────────────────────────────────────────────────
///  COLLEGE ACADEMIC REPOSITORY
///  Single source of truth for academic data. All API calls
///  go through this layer — UI never calls DioClient directly.
/// ──────────────────────────────────────────────────────────────

class CollegeAcademicRepository {
  CollegeAcademicRepository._();
  static final CollegeAcademicRepository instance =
      CollegeAcademicRepository._();

  // ═══════════════════════════════════════════════════════════════
  //  DEPARTMENTS
  // ═══════════════════════════════════════════════════════════════
  Future<List<Department>> getDepartments(String collegeId) async {
    try {
      return await CollegeAcademicApi.instance.listDepartments(collegeId);
    } on Exception {
      rethrow;
    }
  }

  Future<Department> addDepartment({
    required String collegeId,
    required String name,
    required String code,
    String? description,
  }) async {
    try {
      return await CollegeAcademicApi.instance.createDepartment(
        collegeId: collegeId,
        name: name,
        code: code,
        description: description,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<Department> editDepartment({
    required String collegeId,
    required String deptId,
    String? name,
    String? code,
    String? description,
    bool? isActive,
  }) async {
    try {
      return await CollegeAcademicApi.instance.updateDepartment(
        collegeId: collegeId,
        deptId: deptId,
        name: name,
        code: code,
        description: description,
        isActive: isActive,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<void> removeDepartment(String collegeId, String deptId) async {
    try {
      await CollegeAcademicApi.instance.deleteDepartment(collegeId, deptId);
    } on Exception {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> bulkImportDepartments(
    String collegeId,
    List<Map<String, dynamic>> rows,
  ) async {
    return await CollegeAcademicApi.instance
        .bulkImportDepartments(collegeId: collegeId, rows: rows);
  }

  Future<Map<String, dynamic>> bulkImportCourses(
    String collegeId,
    List<Map<String, dynamic>> rows,
  ) async {
    return await CollegeAcademicApi.instance
        .bulkImportCourses(collegeId: collegeId, rows: rows);
  }

  // ═══════════════════════════════════════════════════════════════
  //  COURSES
  // ═══════════════════════════════════════════════════════════════
  Future<List<Course>> getCourses(String collegeId,
      {String? departmentId}) async {
    try {
      return await CollegeAcademicApi.instance.listCourses(collegeId,
          departmentId: departmentId);
    } on Exception {
      rethrow;
    }
  }

  Future<Course> addCourse({
    required String collegeId,
    required String departmentId,
    required String name,
    required String code,
    required String category,
    required int durationYears,
    required int totalSemesters,
  }) async {
    try {
      return await CollegeAcademicApi.instance.createCourse(
        collegeId: collegeId,
        departmentId: departmentId,
        name: name,
        code: code,
        category: category,
        durationYears: durationYears,
        totalSemesters: totalSemesters,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<Course> editCourse({
    required String collegeId,
    required String courseId,
    String? name,
    String? code,
    String? category,
    int? durationYears,
    int? totalSemesters,
    bool? isActive,
  }) async {
    try {
      return await CollegeAcademicApi.instance.updateCourse(
        collegeId: collegeId,
        courseId: courseId,
        name: name,
        code: code,
        category: category,
        durationYears: durationYears,
        totalSemesters: totalSemesters,
        isActive: isActive,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<void> removeCourse(String collegeId, String courseId) async {
    try {
      await CollegeAcademicApi.instance.deleteCourse(collegeId, courseId);
    } on Exception {
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //  COURSE OFFERINGS
  // ═══════════════════════════════════════════════════════════════
  Future<List<CourseOffering>> getCourseOfferings(String collegeId) async {
    try {
      return await CollegeAcademicApi.instance.listCourseOfferings(collegeId);
    } on Exception {
      rethrow;
    }
  }

  Future<CourseOffering> addCourseOffering({
    required String collegeId,
    required String courseId,
    required String academicYearId,
    required int yearOfStudy,
  }) async {
    try {
      return await CollegeAcademicApi.instance.createCourseOffering(
        collegeId: collegeId,
        courseId: courseId,
        academicYearId: academicYearId,
        yearOfStudy: yearOfStudy,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<CourseOffering> editCourseOffering({
    required String collegeId,
    required String offeringId,
    int? yearOfStudy,
    bool? isActive,
  }) async {
    try {
      return await CollegeAcademicApi.instance.updateCourseOffering(
        collegeId: collegeId,
        offeringId: offeringId,
        yearOfStudy: yearOfStudy,
        isActive: isActive,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<void> removeCourseOffering(
      String collegeId, String offeringId) async {
    try {
      await CollegeAcademicApi.instance.deleteCourseOffering(collegeId, offeringId);
    } on Exception {
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //  SEMESTERS
  // ═══════════════════════════════════════════════════════════════
  Future<List<Semester>> getSemesters(String collegeId,
      {String? courseOfferingId}) async {
    try {
      return await CollegeAcademicApi.instance.listSemesters(collegeId,
          courseOfferingId: courseOfferingId);
    } on Exception {
      rethrow;
    }
  }

  Future<Semester> addSemester({
    required String collegeId,
    required String courseOfferingId,
    required String academicYearId,
    required int semesterNumber,
    required String name,
    String? startDate,
    String? endDate,
    String? registrationStartDate,
    String? registrationEndDate,
  }) async {
    try {
      return await CollegeAcademicApi.instance.createSemester(
        collegeId: collegeId,
        courseOfferingId: courseOfferingId,
        academicYearId: academicYearId,
        semesterNumber: semesterNumber,
        name: name,
        startDate: startDate,
        endDate: endDate,
        registrationStartDate: registrationStartDate,
        registrationEndDate: registrationEndDate,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<Semester> editSemester({
    required String collegeId,
    required String semesterId,
    String? name,
    String? startDate,
    String? endDate,
    String? registrationStartDate,
    String? registrationEndDate,
    bool? isCurrent,
    String? status,
  }) async {
    try {
      return await CollegeAcademicApi.instance.updateSemester(
        collegeId: collegeId,
        semesterId: semesterId,
        name: name,
        startDate: startDate,
        endDate: endDate,
        registrationStartDate: registrationStartDate,
        registrationEndDate: registrationEndDate,
        isCurrent: isCurrent,
        status: status,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<void> removeSemester(String collegeId, String semesterId) async {
    try {
      await CollegeAcademicApi.instance.deleteSemester(collegeId, semesterId);
    } on Exception {
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //  SUBJECTS
  // ═══════════════════════════════════════════════════════════════
  Future<List<Subject>> getSubjects(String collegeId) async {
    try {
      return await CollegeAcademicApi.instance.listSubjects(collegeId);
    } on Exception {
      rethrow;
    }
  }

  Future<Subject> addSubject({
    required String collegeId,
    required String name,
    required String code,
    required String type,
    int credits = 3,
  }) async {
    try {
      return await CollegeAcademicApi.instance.createSubject(
        collegeId: collegeId,
        name: name,
        code: code,
        type: type,
        credits: credits,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<Subject> editSubject({
    required String collegeId,
    required String subjectId,
    String? name,
    String? code,
    String? type,
    int? credits,
    bool? isActive,
  }) async {
    try {
      return await CollegeAcademicApi.instance.updateSubject(
        collegeId: collegeId,
        subjectId: subjectId,
        name: name,
        code: code,
        type: type,
        credits: credits,
        isActive: isActive,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<void> removeSubject(String collegeId, String subjectId) async {
    try {
      await CollegeAcademicApi.instance.deleteSubject(collegeId, subjectId);
    } on Exception {
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //  COURSE SUBJECTS (assign subject to semester)
  // ═══════════════════════════════════════════════════════════════
  Future<List<CourseSubject>> getCourseSubjects({
    required String collegeId,
    String? courseOfferingId,
    String? semesterId,
  }) async {
    try {
      return await CollegeAcademicApi.instance.listCourseSubjects(
        collegeId: collegeId,
        courseOfferingId: courseOfferingId,
        semesterId: semesterId,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<CourseSubject> addCourseSubject({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
    required String subjectId,
    bool isCompulsory = true,
  }) async {
    try {
      return await CollegeAcademicApi.instance.createCourseSubject(
        collegeId: collegeId,
        courseOfferingId: courseOfferingId,
        semesterId: semesterId,
        subjectId: subjectId,
        isCompulsory: isCompulsory,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<void> removeCourseSubject(String collegeId, String csId) async {
    try {
      await CollegeAcademicApi.instance.deleteCourseSubject(collegeId, csId);
    } on Exception {
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //  CURRICULUM
  // ═══════════════════════════════════════════════════════════════
  Future<List<CurriculumItem>> getCurriculums(String collegeId) async {
    try {
      return await CollegeAcademicApi.instance.listCurriculums(collegeId);
    } on Exception {
      rethrow;
    }
  }

  Future<CurriculumItem> getCurriculum({
    required String collegeId,
    required String curriculumId,
  }) async {
    try {
      return await CollegeAcademicApi.instance.getCurriculum(
        collegeId: collegeId,
        curriculumId: curriculumId,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<CurriculumItem> addCurriculum({
    required String collegeId,
    required String courseId,
    required String name,
    required String curriculumCode,
    required String regulation,
    required String effectiveFromBatch,
    String? effectiveToBatch,
    required int numberOfYears,
    required int totalSemesters,
    required String version,
    String? status,
  }) async {
    try {
      return await CollegeAcademicApi.instance.createCurriculum(
        collegeId: collegeId,
        courseId: courseId,
        name: name,
        curriculumCode: curriculumCode,
        regulation: regulation,
        effectiveFromBatch: effectiveFromBatch,
        effectiveToBatch: effectiveToBatch,
        numberOfYears: numberOfYears,
        totalSemesters: totalSemesters,
        version: version,
        status: status,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<List<CurriculumVersionItem>> getCurriculumVersions({
    required String collegeId,
    required String curriculumId,
  }) async {
    try {
      return await CollegeAcademicApi.instance.listCurriculumVersions(
        collegeId: collegeId,
        curriculumId: curriculumId,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<CurriculumVersionItem> addCurriculumVersion({
    required String collegeId,
    required String curriculumId,
    required String version,
    required int yearOfStudy,
    required int semesterNumber,
    required String subjectId,
    int? theoryHours,
    int? practicalHours,
    String? electiveGroup,
    int? displayOrder,
    bool isCompulsory = true,
  }) async {
    try {
      return await CollegeAcademicApi.instance.createCurriculumVersion(
        collegeId: collegeId,
        curriculumId: curriculumId,
        version: version,
        yearOfStudy: yearOfStudy,
        semesterNumber: semesterNumber,
        subjectId: subjectId,
        theoryHours: theoryHours,
        practicalHours: practicalHours,
        electiveGroup: electiveGroup,
        displayOrder: displayOrder,
        isCompulsory: isCompulsory,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<CurriculumVersionItem> updateCurriculumVersion({
    required String collegeId,
    required String curriculumId,
    required String versionId,
    int? yearOfStudy,
    int? semesterNumber,
    String? subjectId,
    int? theoryHours,
    int? practicalHours,
    String? electiveGroup,
    int? displayOrder,
    bool? isCompulsory,
  }) async {
    try {
      return await CollegeAcademicApi.instance.updateCurriculumVersion(
        collegeId: collegeId,
        curriculumId: curriculumId,
        versionId: versionId,
        yearOfStudy: yearOfStudy,
        semesterNumber: semesterNumber,
        subjectId: subjectId,
        theoryHours: theoryHours,
        practicalHours: practicalHours,
        electiveGroup: electiveGroup,
        displayOrder: displayOrder,
        isCompulsory: isCompulsory,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<void> deleteCurriculum(String collegeId, String curriculumId) async {
    try {
      await CollegeAcademicApi.instance.deleteCurriculum(collegeId, curriculumId);
    } on Exception {
      rethrow;
    }
  }

  Future<void> deleteCurriculumVersion(String collegeId, String curriculumId, String versionId) async {
    try {
      await CollegeAcademicApi.instance.deleteCurriculumVersion(collegeId, curriculumId, versionId);
    } on Exception {
      rethrow;
    }
  }

  Future<CurriculumItem> updateCurriculum({
    required String collegeId,
    required String curriculumId,
    String? name,
    String? curriculumCode,
    String? regulation,
    String? effectiveFromBatch,
    String? effectiveToBatch,
    int? numberOfYears,
    int? totalSemesters,
    String? version,
    bool? isActive,
    String? status,
  }) async {
    try {
      return await CollegeAcademicApi.instance.updateCurriculum(
        collegeId: collegeId,
        curriculumId: curriculumId,
        name: name,
        curriculumCode: curriculumCode,
        regulation: regulation,
        effectiveFromBatch: effectiveFromBatch,
        effectiveToBatch: effectiveToBatch,
        numberOfYears: numberOfYears,
        totalSemesters: totalSemesters,
        version: version,
        isActive: isActive,
        status: status,
      );
    } on Exception {
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //  ACADEMIC YEARS
  // ═══════════════════════════════════════════════════════════════
  Future<List<AcademicYearItem>> getAcademicYears(String collegeId) async {
    try {
      return await CollegeAcademicApi.instance.listAcademicYears(collegeId);
    } on Exception {
      rethrow;
    }
  }

  Future<AcademicYearItem> addAcademicYear({
    required String collegeId,
    required String name,
    required String startDate,
    required String endDate,
    bool? isCurrent,
    String? status,
  }) async {
    try {
      return await CollegeAcademicApi.instance.createAcademicYear(
        collegeId: collegeId,
        name: name,
        startDate: startDate,
        endDate: endDate,
        isCurrent: isCurrent,
        status: status,
      );
    } on Exception {
      rethrow;
    }
  }

  Future<AcademicYearItem> updateAcademicYear({
    required String collegeId,
    required String yearId,
    String? name,
    String? startDate,
    String? endDate,
    bool? isCurrent,
    String? status,
  }) async {
    try {
      return await CollegeAcademicApi.instance.updateAcademicYear(
        collegeId: collegeId,
        yearId: yearId,
        name: name,
        startDate: startDate,
        endDate: endDate,
        isCurrent: isCurrent,
        status: status,
      );
    } on Exception {
      rethrow;
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //  CURRENT YEAR / TERM & ROLLOVER
  // ═══════════════════════════════════════════════════════════════
  Future<Map<String, dynamic>> getCurrentYearAndTerm(String collegeId) async {
    try {
      return await CollegeAcademicApi.instance.getCurrentYearAndTerm(collegeId);
    } on Exception {
      rethrow;
    }
  }

  Future<void> rolloverYear(String collegeId, String yearId) async {
    try {
      await CollegeAcademicApi.instance.rolloverYear(collegeId, yearId);
    } on Exception {
      rethrow;
    }
  }
}
