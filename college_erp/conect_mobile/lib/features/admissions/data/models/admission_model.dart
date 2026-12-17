class AdmissionModel {
  final String id;
  final String collegeId;
  final String applicationNo;
  final String admissionDate;
  final String academicYearId;
  final String admissionType;
  final String? admissionCategory;

  final String studentName;
  final String? dateOfBirth;
  final String? gender;
  final String? bloodGroup;
  final String? studentPhotoUrl;

  final String? fatherName;
  final String? fatherMobile;
  final String? motherName;
  final String? motherMobile;
  final String? guardianName;

  final String? studentMobile;
  final String? studentEmail;
  final String? permanentAddress;
  final String? state;
  final String? district;
  final String? pincode;

  final String? departmentId;
  final String courseId;
  final String? admissionBatch;
  final int yearOfStudy;
  final String? semesterId;
  final String? previousQualification;
  final String? previousInstitution;
  final String? previousMarks;

  final String? tenthMarksheetUrl;
  final String? twelfthMarksheetUrl;
  final String? transferCertificateUrl;

  final String status;
  final String? notes;
  final String? createdAt;
  final String? updatedAt;

  AdmissionModel({
    required this.id,
    required this.collegeId,
    required this.applicationNo,
    required this.admissionDate,
    required this.academicYearId,
    required this.admissionType,
    this.admissionCategory,
    required this.studentName,
    this.dateOfBirth,
    this.gender,
    this.bloodGroup,
    this.studentPhotoUrl,
    this.fatherName,
    this.fatherMobile,
    this.motherName,
    this.motherMobile,
    this.guardianName,
    this.studentMobile,
    this.studentEmail,
    this.permanentAddress,
    this.state,
    this.district,
    this.pincode,
    this.departmentId,
    required this.courseId,
    this.admissionBatch,
    required this.yearOfStudy,
    this.semesterId,
    this.previousQualification,
    this.previousInstitution,
    this.previousMarks,
    this.tenthMarksheetUrl,
    this.twelfthMarksheetUrl,
    this.transferCertificateUrl,
    required this.status,
    this.notes,
    this.createdAt,
    this.updatedAt,
  });

  factory AdmissionModel.fromJson(Map<String, dynamic> j) {
    String s(String k) => j[k]?.toString() ?? '';
    String? opt(String k) => j[k]?.toString();
    return AdmissionModel(
      id: s('id'),
      collegeId: s('collegeId'),
      applicationNo: s('applicationNo'),
      admissionDate: s('admissionDate'),
      academicYearId: s('academicYearId'),
      admissionType: s('admissionType'),
      admissionCategory: opt('admissionCategory'),
      studentName: s('studentName'),
      dateOfBirth: opt('dateOfBirth'),
      gender: opt('gender'),
      bloodGroup: opt('bloodGroup'),
      studentPhotoUrl: opt('studentPhotoUrl'),
      fatherName: opt('fatherName'),
      fatherMobile: opt('fatherMobile'),
      motherName: opt('motherName'),
      motherMobile: opt('motherMobile'),
      guardianName: opt('guardianName'),
      studentMobile: opt('studentMobile'),
      studentEmail: opt('studentEmail'),
      permanentAddress: opt('permanentAddress'),
      state: opt('state'),
      district: opt('district'),
      pincode: opt('pincode'),
      departmentId: opt('departmentId'),
      courseId: s('courseId'),
      admissionBatch: opt('admissionBatch'),
      yearOfStudy: (j['yearOfStudy'] as num?)?.toInt() ?? 1,
      semesterId: opt('semesterId'),
      previousQualification: opt('previousQualification'),
      previousInstitution: opt('previousInstitution'),
      previousMarks: opt('previousMarks'),
      tenthMarksheetUrl: opt('tenthMarksheetUrl'),
      twelfthMarksheetUrl: opt('twelfthMarksheetUrl'),
      transferCertificateUrl: opt('transferCertificateUrl'),
      status: s('status'),
      notes: opt('notes'),
      createdAt: opt('createdAt'),
      updatedAt: opt('updatedAt'),
    );
  }

  bool get isPending => status == 'NEW' || status == 'CONTACTED';
}

class AdmissionStats {
  final int total;
  final int newCount;
  final int contacted;
  final int shortlisted;
  final int admitted;
  final int rejected;
  final int withdrawn;

  AdmissionStats({
    required this.total,
    required this.newCount,
    required this.contacted,
    required this.shortlisted,
    required this.admitted,
    required this.rejected,
    required this.withdrawn,
  });

  factory AdmissionStats.fromJson(Map<String, dynamic> j) => AdmissionStats(
        total: (j['total'] as num?)?.toInt() ?? 0,
        newCount: (j['NEW'] as num?)?.toInt() ?? 0,
        contacted: (j['CONTACTED'] as num?)?.toInt() ?? 0,
        shortlisted: (j['SHORTLISTED'] as num?)?.toInt() ?? 0,
        admitted: (j['ADMITTED'] as num?)?.toInt() ?? 0,
        rejected: (j['REJECTED'] as num?)?.toInt() ?? 0,
        withdrawn: (j['WITHDRAWN'] as num?)?.toInt() ?? 0,
      );

  static const List<String> statuses = [
    'NEW',
    'CONTACTED',
    'SHORTLISTED',
    'ADMITTED',
    'REJECTED',
    'WITHDRAWN',
  ];

  static const List<String> types = ['NEW', 'TRANSFER', 'LATERAL_ENTRY'];
}

class AdmissionGenderStats {
  final String academicYear;
  final String? academicYearId;
  final int total;
  final int male;
  final int female;
  final int other;

  AdmissionGenderStats({
    required this.academicYear,
    this.academicYearId,
    required this.total,
    required this.male,
    required this.female,
    required this.other,
  });

  factory AdmissionGenderStats.fromJson(Map<String, dynamic> j) {
    String s(String k) => j[k]?.toString() ?? '';
    return AdmissionGenderStats(
      academicYear: s('academicYear'),
      academicYearId: j['academicYearId']?.toString(),
      total: (j['total'] as num?)?.toInt() ?? 0,
      male: (j['male'] as num?)?.toInt() ?? 0,
      female: (j['female'] as num?)?.toInt() ?? 0,
      other: (j['other'] as num?)?.toInt() ?? 0,
    );
  }
}

class AdmissionReportRow {
  final String applicationNo;
  final String studentName;
  final String gender;
  final String admissionDate;
  final String courseName;
  final String status;

  AdmissionReportRow({
    required this.applicationNo,
    required this.studentName,
    required this.gender,
    required this.admissionDate,
    required this.courseName,
    required this.status,
  });

  factory AdmissionReportRow.fromJson(Map<String, dynamic> j) {
    String s(String k) => j[k]?.toString() ?? '';
    return AdmissionReportRow(
      applicationNo: s('applicationNo'),
      studentName: s('studentName'),
      gender: s('gender'),
      admissionDate: s('admissionDate'),
      courseName: s('courseName'),
      status: s('status'),
    );
  }
}

class AdmissionReport {
  final String collegeId;
  final List<AdmissionReportRow> rows;

  AdmissionReport({
    required this.collegeId,
    required this.rows,
  });

  factory AdmissionReport.fromJson(Map<String, dynamic> j) {
    String s(String k) => j[k]?.toString() ?? '';
    return AdmissionReport(
      collegeId: s('collegeId'),
      rows: ((j['rows'] as List?) ?? [])
          .map((e) => AdmissionReportRow.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
    );
  }
}