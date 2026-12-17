import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../features/auth/presentation/providers/auth_provider.dart';
import '../../data/repositories/college_academic_repository.dart';
import '../../data/models/academic_models.dart';

/// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
///  UI STATE CLASSES
/// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

abstract class _AcademicState {}

class _AcademicInitial extends _AcademicState {}

class _AcademicLoading<T> extends _AcademicState {
  final T? data;
  _AcademicLoading([this.data]);
}

class _AcademicLoaded<T> extends _AcademicState {
  final T data;
  _AcademicLoaded(this.data);
}

class _AcademicError extends _AcademicState {
  final String message;
  _AcademicError(this.message);
}

/// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
///  COLLEGE ACADEMIC NOTIFIER
/// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

class CollegeAcademicNotifier extends StateNotifier<_AcademicState> {
  final CollegeAcademicRepository _repo;
  bool _disposed = false;

  CollegeAcademicNotifier(this._repo) : super(_AcademicInitial());

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  String? get lastError => state is _AcademicError ? (state as _AcademicError).message : null;

  String _handleError(dynamic e) {
    if (e is DioException) {
      return DioClient.handleError(e).toString();
    }
    return e.toString();
  }

  void _setStateIfAlive(_AcademicState newState) {
    if (_disposed) return;
    state = newState;
  }

  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  //  DEPARTMENTS
  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  List<Department> _departments = [];
  List<Department> get departments => _departments;

  Future<void> loadDepartments(String collegeId) async {
    try {
      _departments = await _repo.getDepartments(collegeId);
      _setStateIfAlive(_AcademicLoaded(List.from(_departments)));
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
    }
  }

  Future<Department?> createDepartment({
    required String collegeId,
    required String name,
    required String code,
    String? description,
  }) async {
    try {
      final dept = await _repo.addDepartment(
        collegeId: collegeId,
        name: name,
        code: code,
        description: description,
      );
      _departments.add(dept);
      _setStateIfAlive(_AcademicLoaded(List.from(_departments)));
      return dept;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return null;
    }
  }

  Future<bool> updateDepartment({
    required String collegeId,
    required String deptId,
    String? name,
    String? code,
    String? description,
    bool? isActive,
  }) async {
    try {
      final updated = await _repo.editDepartment(
        collegeId: collegeId,
        deptId: deptId,
        name: name,
        code: code,
        description: description,
        isActive: isActive,
      );
      _departments = _departments.map((d) => d.id == deptId ? updated : d).toList();
      _setStateIfAlive(_AcademicLoaded(List.from(_departments)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  Future<bool> deleteDepartment(String collegeId, String deptId) async {
    try {
      await _repo.removeDepartment(collegeId, deptId);
      _departments.removeWhere((d) => d.id == deptId);
      _setStateIfAlive(_AcademicLoaded(List.from(_departments)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  //  COURSES
  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  List<Course> _courses = [];
  List<Course> get courses => _courses;

  Future<void> loadCourses(String collegeId, {String? departmentId}) async {
    try {
      _courses = await _repo.getCourses(collegeId, departmentId: departmentId);
      _setStateIfAlive(_AcademicLoaded(List.from(_courses)));
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
    }
  }

  Future<Course?> createCourse({
    required String collegeId,
    required String departmentId,
    required String name,
    required String code,
    required String category,
    required int durationYears,
    required int totalSemesters,
  }) async {
    try {
      final course = await _repo.addCourse(
        collegeId: collegeId,
        departmentId: departmentId,
        name: name,
        code: code,
        category: category,
        durationYears: durationYears,
        totalSemesters: totalSemesters,
      );
      _courses.add(course);
      _setStateIfAlive(_AcademicLoaded(List.from(_courses)));
      return course;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return null;
    }
  }

  Future<bool> updateCourse({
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
      final updated = await _repo.editCourse(
        collegeId: collegeId,
        courseId: courseId,
        name: name,
        code: code,
        category: category,
        durationYears: durationYears,
        totalSemesters: totalSemesters,
        isActive: isActive,
      );
      _courses = _courses.map((c) => c.id == courseId ? updated : c).toList();
      _setStateIfAlive(_AcademicLoaded(List.from(_courses)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  Future<bool> deleteCourse(String collegeId, String courseId) async {
    try {
      await _repo.removeCourse(collegeId, courseId);
      _courses.removeWhere((c) => c.id == courseId);
      _setStateIfAlive(_AcademicLoaded(List.from(_courses)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  //  COURSE OFFERINGS
  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  List<CourseOffering> _offerings = [];
  List<CourseOffering> get offerings => _offerings;

  Future<void> loadOfferings(String collegeId) async {
    try {
      _offerings = await _repo.getCourseOfferings(collegeId);
      _setStateIfAlive(_AcademicLoaded(List.from(_offerings)));
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
    }
  }

  Future<CourseOffering?> createOffering({
    required String collegeId,
    required String courseId,
    required String academicYearId,
    required int yearOfStudy,
  }) async {
    try {
      final offering = await _repo.addCourseOffering(
        collegeId: collegeId,
        courseId: courseId,
        academicYearId: academicYearId,
        yearOfStudy: yearOfStudy,
      );
      _offerings.add(offering);
      _setStateIfAlive(_AcademicLoaded(List.from(_offerings)));
      return offering;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return null;
    }
  }

  Future<bool> updateOffering({
    required String collegeId,
    required String offeringId,
    int? yearOfStudy,
    bool? isActive,
  }) async {
    try {
      final updated = await _repo.editCourseOffering(
        collegeId: collegeId,
        offeringId: offeringId,
        yearOfStudy: yearOfStudy,
        isActive: isActive,
      );
      _offerings = _offerings.map((o) => o.id == offeringId ? updated : o).toList();
      _setStateIfAlive(_AcademicLoaded(List.from(_offerings)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  Future<bool> deleteOffering(String collegeId, String offeringId) async {
    try {
      await _repo.removeCourseOffering(collegeId, offeringId);
      _offerings.removeWhere((o) => o.id == offeringId);
      _setStateIfAlive(_AcademicLoaded(List.from(_offerings)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  //  SEMESTERS
  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  List<Semester> _semesters = [];
  List<Semester> get semesters => _semesters;

  Future<void> loadSemesters(String collegeId,
      {String? courseOfferingId}) async {
    try {
      _semesters = await _repo.getSemesters(collegeId,
          courseOfferingId: courseOfferingId);
      _setStateIfAlive(_AcademicLoaded(List.from(_semesters)));
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
    }
  }

  Future<Semester?> createSemester({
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
      final sem = await _repo.addSemester(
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
      _semesters.add(sem);
      _setStateIfAlive(_AcademicLoaded(List.from(_semesters)));
      return sem;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return null;
    }
  }

  Future<bool> updateSemester({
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
      final updated = await _repo.editSemester(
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
      _semesters = _semesters.map((s) => s.id == semesterId ? updated : s).toList();
      _setStateIfAlive(_AcademicLoaded(List.from(_semesters)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  Future<bool> deleteSemester(String collegeId, String semesterId) async {
    try {
      await _repo.removeSemester(collegeId, semesterId);
      _semesters.removeWhere((s) => s.id == semesterId);
      _setStateIfAlive(_AcademicLoaded(List.from(_semesters)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  //  SUBJECTS
  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  List<Subject> _subjects = [];
  List<Subject> get subjects => _subjects;

  Future<void> loadSubjects(String collegeId) async {
    try {
      _subjects = await _repo.getSubjects(collegeId);
      _setStateIfAlive(_AcademicLoaded(List.from(_subjects)));
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
    }
  }

  Future<Subject?> createSubject({
    required String collegeId,
    required String name,
    required String code,
    required String type,
    int credits = 3,
  }) async {
    try {
      final subj = await _repo.addSubject(
        collegeId: collegeId,
        name: name,
        code: code,
        type: type,
        credits: credits,
      );
      _subjects.add(subj);
      _setStateIfAlive(_AcademicLoaded(List.from(_subjects)));
      return subj;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return null;
    }
  }

  Future<bool> updateSubject({
    required String collegeId,
    required String subjectId,
    String? name,
    String? code,
    String? type,
    int? credits,
    bool? isActive,
  }) async {
    try {
      final updated = await _repo.editSubject(
        collegeId: collegeId,
        subjectId: subjectId,
        name: name,
        code: code,
        type: type,
        credits: credits,
        isActive: isActive,
      );
      _subjects = _subjects.map((s) => s.id == subjectId ? updated : s).toList();
      _setStateIfAlive(_AcademicLoaded(List.from(_subjects)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  Future<bool> deleteSubject(String collegeId, String subjectId) async {
    try {
      await _repo.removeSubject(collegeId, subjectId);
      _subjects.removeWhere((s) => s.id == subjectId);
      _setStateIfAlive(_AcademicLoaded(List.from(_subjects)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  //  ACADEMIC YEARS
  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  List<AcademicYearItem> _academicYears = [];
  List<AcademicYearItem> get years => _academicYears;

  Future<void> loadAcademicYears(String collegeId) async {
    try {
      _academicYears = await _repo.getAcademicYears(collegeId);
      _setStateIfAlive(_AcademicLoaded(List.from(_academicYears)));
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
    }
  }

  Future<AcademicYearItem?> createAcademicYear({
    required String collegeId,
    required String name,
    required String startDate,
    required String endDate,
    bool? isCurrent,
    String? status,
  }) async {
    try {
      final year = await _repo.addAcademicYear(
        collegeId: collegeId,
        name: name,
        startDate: startDate,
        endDate: endDate,
        isCurrent: isCurrent,
        status: status,
      );
      _academicYears.add(year);
      _setStateIfAlive(_AcademicLoaded(List.from(_academicYears)));
      return year;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return null;
    }
  }

  Future<bool> updateAcademicYear({
    required String collegeId,
    required String yearId,
    String? name,
    String? startDate,
    String? endDate,
    bool? isCurrent,
    String? status,
  }) async {
    try {
      final updated = await _repo.updateAcademicYear(
        collegeId: collegeId,
        yearId: yearId,
        name: name,
        startDate: startDate,
        endDate: endDate,
        isCurrent: isCurrent,
        status: status,
      );
      if (updated.isCurrent == true) {
        _academicYears = _academicYears.map((y) => y.id == yearId ? updated : y.copyWith(isCurrent: false)).toList();
      } else {
        _academicYears = _academicYears.map((y) => y.id == yearId ? updated : y).toList();
      }
      _setStateIfAlive(_AcademicLoaded(List.from(_academicYears)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  //  COURSE SUBJECTS (assign subject to semester)
  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  List<CourseSubject> _courseSubjects = [];
  List<CourseSubject> get courseSubjects => _courseSubjects;

  Future<void> loadCourseSubjects({
    required String collegeId,
    String? courseOfferingId,
    String? semesterId,
  }) async {
    try {
      _courseSubjects = await _repo.getCourseSubjects(
        collegeId: collegeId,
        courseOfferingId: courseOfferingId,
        semesterId: semesterId,
      );
      _setStateIfAlive(_AcademicLoaded(List.from(_courseSubjects)));
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
    }
  }

  Future<CourseSubject?> assignSubject({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
    required String subjectId,
    bool isCompulsory = true,
  }) async {
    try {
      final cs = await _repo.addCourseSubject(
        collegeId: collegeId,
        courseOfferingId: courseOfferingId,
        semesterId: semesterId,
        subjectId: subjectId,
        isCompulsory: isCompulsory,
      );
      _courseSubjects.add(cs);
      _setStateIfAlive(_AcademicLoaded(List.from(_courseSubjects)));
      return cs;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return null;
    }
  }

  Future<bool> unassignCourseSubject(String collegeId, String csId) async {
    try {
      await _repo.removeCourseSubject(collegeId, csId);
      _courseSubjects.removeWhere((cs) => cs.id == csId);
      _setStateIfAlive(_AcademicLoaded(List.from(_courseSubjects)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  //  CURRICULUM
  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  List<CurriculumItem> _curriculums = [];
  List<CurriculumItem> get curriculums => _curriculums;

  List<CurriculumVersionItem> _curriculumVersions = [];
  List<CurriculumVersionItem> get curriculumVersions => _curriculumVersions;

  Future<void> loadCurriculums(String collegeId) async {
    try {
      _curriculums = await _repo.getCurriculums(collegeId);
      _setStateIfAlive(_AcademicLoaded(List.from(_curriculums)));
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
    }
  }

  Future<CurriculumItem?> loadCurriculumDetail({
    required String collegeId,
    required String curriculumId,
  }) async {
    try {
      final c = await _repo.getCurriculum(
        collegeId: collegeId,
        curriculumId: curriculumId,
      );
      return c;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return null;
    }
  }

  Future<CurriculumItem?> createCurriculum({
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
      final c = await _repo.addCurriculum(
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
      _curriculums.add(c);
      _setStateIfAlive(_AcademicLoaded(List.from(_curriculums)));
      return c;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return null;
    }
  }

  Future<void> loadCurriculumVersions({
    required String collegeId,
    required String curriculumId,
  }) async {
    try {
      _curriculumVersions = await _repo.getCurriculumVersions(
        collegeId: collegeId,
        curriculumId: curriculumId,
      );
      _setStateIfAlive(_AcademicLoaded(List.from(_curriculumVersions)));
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
    }
  }

  Future<CurriculumVersionItem?> addCurriculumVersion({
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
      final cv = await _repo.addCurriculumVersion(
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
      _curriculumVersions.add(cv);
      _setStateIfAlive(_AcademicLoaded(List.from(_curriculumVersions)));
      return cv;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return null;
    }
  }

  Future<bool> updateCurriculumVersion(
    String collegeId,
    String curriculumId,
    String versionId, {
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
      final updated = await _repo.updateCurriculumVersion(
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
      _curriculumVersions = _curriculumVersions.map<CurriculumVersionItem>((cv) => cv.id == versionId ? updated : cv).toList();
      _setStateIfAlive(_AcademicLoaded(List.from(_curriculumVersions)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  Future<bool> deleteCurriculum(String collegeId, String curriculumId) async {
    try {
      await _repo.deleteCurriculum(collegeId, curriculumId);
      _curriculums.removeWhere((c) => c.id == curriculumId);
      _setStateIfAlive(_AcademicLoaded(List.from(_curriculums)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  Future<bool> deleteCurriculumVersion(String collegeId, String curriculumId, String versionId) async {
    try {
      await _repo.deleteCurriculumVersion(collegeId, curriculumId, versionId);
      _curriculumVersions.removeWhere((cv) => cv.id == versionId);
      _setStateIfAlive(_AcademicLoaded(List.from(_curriculumVersions)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  Future<bool> updateCurriculum(
    String collegeId,
    String curriculumId, {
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
      final c = await _repo.updateCurriculum(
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
      _curriculums = _curriculums.map((cur) => cur.id == curriculumId ? c : cur).toList();
      _setStateIfAlive(_AcademicLoaded(List.from(_curriculums)));
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  //  ROLLOVER
  // â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
  Future<Map<String, dynamic>?> getCurrentYearAndTerm(String collegeId) async {
    try {
      return await _repo.getCurrentYearAndTerm(collegeId);
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return null;
    }
  }

  Future<bool> rolloverYear(String collegeId, String yearId) async {
    try {
      await _repo.rolloverYear(collegeId, yearId);
      // Refresh all affected academic data after rollover
      await Future.wait([
        loadAcademicYears(collegeId),
        loadOfferings(collegeId),
        loadCurriculums(collegeId),
      ]);
      // Also refresh semesters for each offering
      for (final offering in _offerings) {
        await loadSemesters(collegeId, courseOfferingId: offering.id);
      }
      return true;
    } catch (e) {
      _setStateIfAlive(_AcademicError(_handleError(e)));
      return false;
    }
  }

  void clearError() {
    if (state is _AcademicError) {
      _setStateIfAlive(_AcademicInitial());
    }
  }
}

/// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
///  PROVIDERS
/// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

final collegeAcademicRepositoryProvider =
    Provider<CollegeAcademicRepository>((ref) =>
        CollegeAcademicRepository.instance);

/// Internal family provider keyed by collegeId â€” each college gets its own notifier instance
final collegeAcademicProviderFamily =
    StateNotifierProvider.family<CollegeAcademicNotifier, _AcademicState, String>(
        (ref, collegeId) {
  final repo = ref.read(collegeAcademicRepositoryProvider);
  return CollegeAcademicNotifier(repo);
});

/// Convenience provider that auto-resolves collegeId from auth and provides the notifier
final collegeAcademicNotifierProvider = Provider<CollegeAcademicNotifier?>((ref) {
  final collegeId = ref.watch(authProvider).user?.collegeId;
  if (collegeId == null || collegeId.isEmpty) return null;
  return ref.read(collegeAcademicProviderFamily(collegeId).notifier);
});

/// Provider for the current college's academic years list (auto-invalidates on college change)
final currentCollegeAcademicYearsProvider = FutureProvider<List<AcademicYearItem>>((ref) async {
  final notifier = ref.watch(collegeAcademicNotifierProvider);
  if (notifier == null) return [];
  final collegeId = ref.watch(authProvider).user?.collegeId ?? '';
  if (collegeId.isEmpty) return [];
  await notifier.loadAcademicYears(collegeId);
  return notifier.years;
});

/// Backward-compatible provider that auto-resolves collegeId from auth.
/// Use this for pages that don't have explicit collegeId in widget.
/// For explicit scoping, prefer collegeAcademicProviderFamily(collegeId).
final collegeAcademicProvider = StateNotifierProvider<CollegeAcademicNotifier, _AcademicState>((ref) {
  final collegeId = ref.watch(authProvider).user?.collegeId;
  if (collegeId == null || collegeId.isEmpty) {
    // Return a dummy notifier that will fail gracefully
    return CollegeAcademicNotifier(CollegeAcademicRepository.instance);
  }
  return ref.read(collegeAcademicProviderFamily(collegeId).notifier);
});

/// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
///  SELECTED ACADEMIC YEAR (central, per-college)
/// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

/// State for selected academic year
class _SelectedAcademicYearState {
  final AcademicYearItem? selectedYear;
  final bool isLoading;
  final String? error;

  _SelectedAcademicYearState({
    this.selectedYear,
    this.isLoading = false,
    this.error,
  });

  _SelectedAcademicYearState copyWith({
    AcademicYearItem? selectedYear,
    bool? isLoading,
    String? error,
    bool clearError = false,
    bool clearSelection = false,
  }) {
    return _SelectedAcademicYearState(
      selectedYear: clearSelection ? null : (selectedYear ?? this.selectedYear),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Notifier for selected academic year, scoped by collegeId
class SelectedAcademicYearNotifier extends StateNotifier<_SelectedAcademicYearState> {
  final CollegeAcademicRepository _repo;

  SelectedAcademicYearNotifier(this._repo) : super(_SelectedAcademicYearState());

  Future<void> initialize(String collegeId) async {
    if (state.isLoading) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      // Try to get current year from backend
      final current = await _repo.getCurrentYearAndTerm(collegeId);
      if (current != null && current['academicYear'] != null) {
        final year = AcademicYearItem.fromJson(current['academicYear'] as Map<String, dynamic>);
        state = state.copyWith(selectedYear: year, isLoading: false);
      } else {
      // Fallback: load years and find isCurrent=true
      final years = await _repo.getAcademicYears(collegeId);
      AcademicYearItem? currentYear;
      if (years.isNotEmpty) {
        currentYear = years.firstWhere(
          (y) => y.isCurrent,
          orElse: () => years.first,
        );
      }
      state = state.copyWith(selectedYear: currentYear, isLoading: false);
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> selectYear(String collegeId, String yearId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final years = await _repo.getAcademicYears(collegeId);
      final year = years.firstWhere((y) => y.id == yearId);
      state = state.copyWith(selectedYear: year, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void clearSelection() {
    state = state.copyWith(clearSelection: true, clearError: true);
  }

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

/// Family provider for selected academic year - each college gets its own selection
final selectedAcademicYearProvider =
    StateNotifierProvider.family<SelectedAcademicYearNotifier, _SelectedAcademicYearState, String>(
        (ref, collegeId) {
  final repo = ref.read(collegeAcademicRepositoryProvider);
  final notifier = SelectedAcademicYearNotifier(repo);
  // Auto-initialize when provider is first read
  notifier.initialize(collegeId);
  return notifier;
});

/// Convenience provider that auto-resolves collegeId from auth
final currentSelectedAcademicYearProvider = Provider<SelectedAcademicYearNotifier?>((ref) {
  final collegeId = ref.watch(authProvider).user?.collegeId;
  if (collegeId == null || collegeId.isEmpty) return null;
  return ref.read(selectedAcademicYearProvider(collegeId).notifier);
});

/// Provider for the currently selected academic year item (read-only for consumers)
final selectedAcademicYearItemProvider = Provider<AcademicYearItem?>((ref) {
  final collegeId = ref.watch(authProvider).user?.collegeId;
  if (collegeId == null || collegeId.isEmpty) return null;
  return ref.watch(selectedAcademicYearProvider(collegeId)).selectedYear;
});

/// Provider for selected academic year ID (for API calls)
final selectedAcademicYearIdProvider = Provider<String?>((ref) {
  final year = ref.watch(selectedAcademicYearItemProvider);
  return year?.id;
});

