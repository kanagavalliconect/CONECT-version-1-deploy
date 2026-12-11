import 'package:dio/dio.dart' show Dio;
import '../../../../core/network/dio_client.dart';
import 'models/academic_models.dart';

/// ──────────────────────────────────────────────────────────────
///  COLLEGE ACADEMIC API
///  Wraps the NestJS /colleges/:id/academic-* endpoints
/// ──────────────────────────────────────────────────────────────
class CollegeAcademicApi {
  CollegeAcademicApi._();
  static final CollegeAcademicApi instance = CollegeAcademicApi._();

  Dio get _dio => DioClient.instance.client;

  // ══════════════════════════════════════════════════════════════
  //  DEPARTMENTS
  // ══════════════════════════════════════════════════════════════
  Future<List<Department>> listDepartments(String collegeId) async {
    final res = await _dio.get('/colleges/$collegeId/departments');
    return (res.data as List)
        .cast<Map<String, dynamic>>()
        .map(Department.fromJson)
        .toList();
  }

  Future<Department> createDepartment({
    required String collegeId,
    required String name,
    required String code,
    String? description,
  }) async {
    final res = await _dio.post('/colleges/$collegeId/departments', data: {
      'name': name,
      'code': code,
      if (description != null) 'description': description,
    });
    return Department.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Department> updateDepartment({
    required String collegeId,
    required String deptId,
    String? name,
    String? code,
    String? description,
    bool? isActive,
  }) async {
    final res = await _dio.patch('/colleges/$collegeId/departments/$deptId', data: {
      if (name != null) 'name': name,
      if (code != null) 'code': code,
      if (description != null) 'description': description,
      if (isActive != null) 'isActive': isActive,
    });
    return Department.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteDepartment(String collegeId, String deptId) async {
    await _dio.delete('/colleges/$collegeId/departments/$deptId');
  }

  Future<Map<String, dynamic>> bulkImportDepartments({
    required String collegeId,
    required List<Map<String, dynamic>> rows,
  }) async {
    final res = await _dio.post(
      '/colleges/$collegeId/departments/bulk',
      data: {'rows': rows},
    );
    return (res.data as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> bulkImportCourses({
    required String collegeId,
    required List<Map<String, dynamic>> rows,
  }) async {
    final res = await _dio.post(
      '/colleges/$collegeId/courses/bulk',
      data: {'rows': rows},
    );
    return (res.data as Map).cast<String, dynamic>();
  }

  // ══════════════════════════════════════════════════════════════
  //  COURSES
  // ══════════════════════════════════════════════════════════════
  Future<List<Course>> listCourses(String collegeId,
      {String? departmentId}) async {
    final res = await _dio.get('/colleges/$collegeId/courses',
        queryParameters: departmentId != null ? {'departmentId': departmentId} : null);
    return (res.data as List)
        .cast<Map<String, dynamic>>()
        .map(Course.fromJson)
        .toList();
  }

  Future<Course> createCourse({
    required String collegeId,
    required String departmentId,
    required String name,
    required String code,
    required String category,
    required int durationYears,
    required int totalSemesters,
  }) async {
    final res = await _dio.post('/colleges/$collegeId/courses', data: {
      'departmentId': departmentId,
      'name': name,
      'code': code,
      'category': category,
      'durationYears': durationYears,
      'totalSemesters': totalSemesters,
    });
    return Course.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Course> updateCourse({
    required String collegeId,
    required String courseId,
    String? name,
    String? code,
    String? category,
    int? durationYears,
    int? totalSemesters,
    bool? isActive,
  }) async {
    final res = await _dio.patch('/colleges/$collegeId/courses/$courseId', data: {
      if (name != null) 'name': name,
      if (code != null) 'code': code,
      if (category != null) 'category': category,
      if (durationYears != null) 'durationYears': durationYears,
      if (totalSemesters != null) 'totalSemesters': totalSemesters,
      if (isActive != null) 'isActive': isActive,
    });
    return Course.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteCourse(String collegeId, String courseId) async {
    await _dio.delete('/colleges/$collegeId/courses/$courseId');
  }

  // ══════════════════════════════════════════════════════════════
  //  COURSE OFFERINGS
  // ══════════════════════════════════════════════════════════════
  Future<List<CourseOffering>> listCourseOfferings(String collegeId) async {
    final res = await _dio.get('/colleges/$collegeId/course-offerings');
    return (res.data as List)
        .cast<Map<String, dynamic>>()
        .map(CourseOffering.fromJson)
        .toList();
  }

  Future<CourseOffering> createCourseOffering({
    required String collegeId,
    required String courseId,
    required String academicYearId,
    required int yearOfStudy,
  }) async {
    final res = await _dio.post('/colleges/$collegeId/course-offerings', data: {
      'courseId': courseId,
      'academicYearId': academicYearId,
      'yearOfStudy': yearOfStudy,
    });
    return CourseOffering.fromJson(res.data as Map<String, dynamic>);
  }

  Future<CourseOffering> updateCourseOffering({
    required String collegeId,
    required String offeringId,
    int? yearOfStudy,
    bool? isActive,
  }) async {
    final res = await _dio.patch(
        '/colleges/$collegeId/course-offerings/$offeringId',
        data: {
          if (yearOfStudy != null) 'yearOfStudy': yearOfStudy,
          if (isActive != null) 'isActive': isActive,
        });
    return CourseOffering.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteCourseOffering(String collegeId, String offeringId) async {
    await _dio.delete('/colleges/$collegeId/course-offerings/$offeringId');
  }

  // ══════════════════════════════════════════════════════════════
  //  SEMESTERS
  // ══════════════════════════════════════════════════════════════
  Future<List<Semester>> listSemesters(String collegeId,
      {String? courseOfferingId}) async {
    final res = await _dio.get('/colleges/$collegeId/semesters',
        queryParameters: courseOfferingId != null
            ? {'courseOfferingId': courseOfferingId}
            : null);
    return (res.data as List)
        .cast<Map<String, dynamic>>()
        .map(Semester.fromJson)
        .toList();
  }

  Future<Semester> createSemester({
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
    final res = await _dio.post('/colleges/$collegeId/semesters', data: {
      'courseOfferingId': courseOfferingId,
      'academicYearId': academicYearId,
      'semesterNumber': semesterNumber,
      'name': name,
      if (startDate != null) 'startDate': startDate,
      if (endDate != null) 'endDate': endDate,
      if (registrationStartDate != null)
        'registrationStartDate': registrationStartDate,
      if (registrationEndDate != null)
        'registrationEndDate': registrationEndDate,
    });
    return Semester.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Semester> updateSemester({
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
    final res = await _dio.patch('/colleges/$collegeId/semesters/$semesterId', data: {
      if (name != null) 'name': name,
      if (startDate != null) 'startDate': startDate,
      if (endDate != null) 'endDate': endDate,
      if (registrationStartDate != null)
        'registrationStartDate': registrationStartDate,
      if (registrationEndDate != null)
        'registrationEndDate': registrationEndDate,
      if (isCurrent != null) 'isCurrent': isCurrent,
      if (status != null) 'status': status,
    });
    return Semester.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteSemester(String collegeId, String semesterId) async {
    await _dio.delete('/colleges/$collegeId/semesters/$semesterId');
  }

  // ══════════════════════════════════════════════════════════════
  //  SUBJECTS
  // ══════════════════════════════════════════════════════════════
  Future<List<Subject>> listSubjects(String collegeId) async {
    final res = await _dio.get('/colleges/$collegeId/subjects');
    return (res.data as List)
        .cast<Map<String, dynamic>>()
        .map(Subject.fromJson)
        .toList();
  }

  Future<Subject> createSubject({
    required String collegeId,
    required String name,
    required String code,
    required String type,
    int credits = 3,
  }) async {
    final res = await _dio.post('/colleges/$collegeId/subjects', data: {
      'name': name,
      'code': code,
      'type': type,
      'credits': credits,
    });
    return Subject.fromJson(res.data as Map<String, dynamic>);
  }

  Future<Subject> updateSubject({
    required String collegeId,
    required String subjectId,
    String? name,
    String? code,
    String? type,
    int? credits,
    bool? isActive,
  }) async {
    final res = await _dio.patch('/colleges/$collegeId/subjects/$subjectId', data: {
      if (name != null) 'name': name,
      if (code != null) 'code': code,
      if (type != null) 'type': type,
      if (credits != null) 'credits': credits,
      if (isActive != null) 'isActive': isActive,
    });
    return Subject.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteSubject(String collegeId, String subjectId) async {
    await _dio.delete('/colleges/$collegeId/subjects/$subjectId');
  }

  // ══════════════════════════════════════════════════════════════
  //  COURSE SUBJECTS (assign subject to semester)
  // ══════════════════════════════════════════════════════════════
  Future<List<CourseSubject>> listCourseSubjects({
    required String collegeId,
    String? courseOfferingId,
    String? semesterId,
  }) async {
    final res = await _dio.get('/colleges/$collegeId/course-subjects',
        queryParameters: {
          if (courseOfferingId != null) 'courseOfferingId': courseOfferingId,
          if (semesterId != null) 'semesterId': semesterId,
        });
    return (res.data as List)
        .cast<Map<String, dynamic>>()
        .map(CourseSubject.fromJson)
        .toList();
  }

  Future<CourseSubject> createCourseSubject({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
    required String subjectId,
    bool isCompulsory = true,
  }) async {
    final res = await _dio.post('/colleges/$collegeId/course-subjects', data: {
      'courseOfferingId': courseOfferingId,
      'semesterId': semesterId,
      'subjectId': subjectId,
      'isCompulsory': isCompulsory,
    });
    return CourseSubject.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteCourseSubject(String collegeId, String csId) async {
    await _dio.delete('/colleges/$collegeId/course-subjects/$csId');
  }

  // ══════════════════════════════════════════════════════════════
  //  ACADEMIC YEARS
  // ══════════════════════════════════════════════════════════════
  Future<List<AcademicYearItem>> listAcademicYears(String collegeId) async {
    final res = await _dio.get('/colleges/$collegeId/academic-years');
    return (res.data as List)
        .cast<Map<String, dynamic>>()
        .map(AcademicYearItem.fromJson)
        .toList();
  }

  Future<AcademicYearItem> createAcademicYear({
    required String collegeId,
    required String name,
    required String startDate,
    required String endDate,
    bool? isCurrent,
    String? status,
  }) async {
    final res = await _dio.post('/colleges/$collegeId/academic-years', data: {
      'name': name,
      'startDate': startDate,
      'endDate': endDate,
      if (isCurrent != null) 'isCurrent': isCurrent,
      if (status != null) 'status': status,
    });
    return AcademicYearItem.fromJson(res.data as Map<String, dynamic>);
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
    final res = await _dio.patch('/colleges/$collegeId/academic-years/$yearId', data: {
      if (name != null) 'name': name,
      if (startDate != null) 'startDate': startDate,
      if (endDate != null) 'endDate': endDate,
      if (isCurrent != null) 'isCurrent': isCurrent,
      if (status != null) 'status': status,
    });
    return AcademicYearItem.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteAcademicYear(String collegeId, String yearId) async {
    await _dio.delete('/colleges/$collegeId/academic-years/$yearId');
  }

  // ════════════════════════════════════════════════════════════════
  //  ROLLOVER
  // ════════════════════════════════════════════════════════════════
  Future<void> rolloverYear(String collegeId, String yearId) async {
    await _dio.post('/colleges/$collegeId/academic-years/$yearId/rollover');
  }

  // ════════════════════════════════════════════════════════════════
  //  TERM MANAGEMENT
  // ════════════════════════════════════════════════════════════════
  Future<List<TermItem>> listTerms(String collegeId, String academicYearId) async {
    final res = await _dio.get('/colleges/$collegeId/academic-years/$academicYearId/terms');
    return (res.data as List)
        .cast<Map<String, dynamic>>()
        .map(TermItem.fromJson)
        .toList();
  }

  Future<TermItem> createTerm({
    required String collegeId,
    required String academicYearId,
    required String name,
    required String startDate,
    required String endDate,
    bool? isCurrent,
    String? status,
  }) async {
    final res = await _dio.post(
      '/colleges/$collegeId/academic-years/$academicYearId/terms',
      data: {
        'name': name,
        'startDate': startDate,
        'endDate': endDate,
        if (isCurrent != null) 'isCurrent': isCurrent,
        if (status != null) 'status': status,
      },
    );
    return TermItem.fromJson(res.data as Map<String, dynamic>);
  }

  Future<TermItem> updateTerm({
    required String collegeId,
    required String academicYearId,
    required String termId,
    String? name,
    String? startDate,
    String? endDate,
    bool? isCurrent,
    String? status,
  }) async {
    final res = await _dio.patch(
      '/colleges/$collegeId/academic-years/$academicYearId/terms/$termId',
      data: {
        if (name != null) 'name': name,
        if (startDate != null) 'startDate': startDate,
        if (endDate != null) 'endDate': endDate,
        if (isCurrent != null) 'isCurrent': isCurrent,
        if (status != null) 'status': status,
      },
    );
    return TermItem.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteTerm(String collegeId, String termId) async {
    await _dio.delete('/colleges/$collegeId/academic-years/$termId');
  }

  // ════════════════════════════════════════════════════════════════
  //  CURRENT YEAR / TERM
  // ═══════════════════════════════════════════════════════════════
  Future<Map<String, dynamic>> getCurrentYearAndTerm(String collegeId) async {
    final res = await _dio.get('/colleges/$collegeId/current-year-term');
    return res.data as Map<String, dynamic>;
  }

  // ══════════════════════════════════════════════════════════════
  //  CURRICULUM
  // ══════════════════════════════════════════════════════════════
  Future<List<CurriculumItem>> listCurriculums(String collegeId) async {
    final res = await _dio.get('/colleges/$collegeId/curriculums');
    return (res.data as List)
        .cast<Map<String, dynamic>>()
        .map(CurriculumItem.fromJson)
        .toList();
  }

  Future<CurriculumItem> getCurriculum({
    required String collegeId,
    required String curriculumId,
  }) async {
    final res = await _dio.get(
        '/colleges/$collegeId/curriculums/$curriculumId');
    return CurriculumItem.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<CurriculumVersionItem>> listCurriculumVersions({
    required String collegeId,
    required String curriculumId,
  }) async {
    final res = await _dio.get(
        '/colleges/$collegeId/curriculums/$curriculumId/versions');
    return (res.data as List)
        .cast<Map<String, dynamic>>()
        .map(CurriculumVersionItem.fromJson)
        .toList();
  }

  Future<CurriculumItem> createCurriculum({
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
    final res = await _dio.post('/colleges/$collegeId/curriculums', data: {
      'courseId': courseId,
      'name': name,
      'curriculumCode': curriculumCode,
      'regulation': regulation,
      'effectiveFromBatch': effectiveFromBatch,
      if (effectiveToBatch != null) 'effectiveToBatch': effectiveToBatch,
      'numberOfYears': numberOfYears,
      'totalSemesters': totalSemesters,
      'version': version,
      if (status != null) 'status': status,
    });
    return CurriculumItem.fromJson(res.data as Map<String, dynamic>);
  }

  Future<CurriculumVersionItem> createCurriculumVersion({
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
    final res = await _dio.post(
        '/colleges/$collegeId/curriculums/$curriculumId/versions', data: {
      'version': version,
      'yearOfStudy': yearOfStudy,
      'semesterNumber': semesterNumber,
      'subjectId': subjectId,
      if (theoryHours != null) 'theoryHours': theoryHours,
      if (practicalHours != null) 'practicalHours': practicalHours,
      if (electiveGroup != null) 'electiveGroup': electiveGroup,
      if (displayOrder != null) 'displayOrder': displayOrder,
      'isCompulsory': isCompulsory,
    });
    return CurriculumVersionItem.fromJson(res.data as Map<String, dynamic>);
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
    final res = await _dio.patch(
        '/colleges/$collegeId/curriculums/$curriculumId/versions/$versionId',
        data: {
          if (yearOfStudy != null) 'yearOfStudy': yearOfStudy,
          if (semesterNumber != null) 'semesterNumber': semesterNumber,
          if (subjectId != null) 'subjectId': subjectId,
          if (theoryHours != null) 'theoryHours': theoryHours,
          if (practicalHours != null) 'practicalHours': practicalHours,
          if (electiveGroup != null) 'electiveGroup': electiveGroup,
          if (displayOrder != null) 'displayOrder': displayOrder,
          if (isCompulsory != null) 'isCompulsory': isCompulsory,
        });
    return CurriculumVersionItem.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteCurriculumVersion(String collegeId, String curriculumId, String versionId) async {
    await _dio.delete('/colleges/$collegeId/curriculums/$curriculumId/versions/$versionId');
  }

  Future<void> deleteCurriculum(String collegeId, String curriculumId) async {
    await _dio.delete('/colleges/$collegeId/curriculums/$curriculumId');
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
    final res = await _dio.patch('/colleges/$collegeId/curriculums/$curriculumId', data: {
      if (name != null) 'name': name,
      if (curriculumCode != null) 'curriculumCode': curriculumCode,
      if (regulation != null) 'regulation': regulation,
      if (effectiveFromBatch != null) 'effectiveFromBatch': effectiveFromBatch,
      if (effectiveToBatch != null) 'effectiveToBatch': effectiveToBatch,
      if (numberOfYears != null) 'numberOfYears': numberOfYears,
      if (totalSemesters != null) 'totalSemesters': totalSemesters,
      if (version != null) 'version': version,
      if (isActive != null) 'isActive': isActive,
      if (status != null) 'status': status,
    });
    return CurriculumItem.fromJson(res.data as Map<String, dynamic>);
  }
}

