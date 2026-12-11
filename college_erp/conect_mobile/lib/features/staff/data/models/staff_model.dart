class StaffModel {
  final String id;
  final String employeeId;
  final String name;
  final String? email;
  final String? phone;
  final String role;
  final String? department;
  final String? departmentId;
  final String? departmentName;
  final String? designation;
  final String employmentType;
  final String status;
  final String? dateOfJoining;
  final String? dateOfLeaving;
  final int? salary;
  final String? address;
  final String? qualifications;
  final int? experienceYears;
  final String? profileUrl;
  final String? emergencyContact;
  final bool hasUserAccount;
  final String? createdAt;
  final String? updatedAt;

  StaffModel({
    required this.id,
    required this.employeeId,
    required this.name,
    this.email,
    this.phone,
    required this.role,
    this.department,
    this.departmentId,
    this.departmentName,
    this.designation,
    required this.employmentType,
    required this.status,
    this.dateOfJoining,
    this.dateOfLeaving,
    this.salary,
    this.address,
    this.qualifications,
    this.experienceYears,
    this.profileUrl,
    this.emergencyContact,
    required this.hasUserAccount,
    this.createdAt,
    this.updatedAt,
  });

  factory StaffModel.fromJson(Map<String, dynamic> json) => StaffModel(
        id: json['id']?.toString() ?? '',
        employeeId: json['employeeId']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        email: json['email'],
        phone: json['phone'],
        role: json['role']?.toString() ?? '',
        department: json['department'],
        departmentId: json['departmentId']?.toString(),
        departmentName: (json['departmentRef'] as Map<String, dynamic>?)?['name']?.toString(),
        designation: json['designation'],
        employmentType: json['employmentType']?.toString() ?? 'PERMANENT',
        status: json['status']?.toString() ?? 'ACTIVE',
        dateOfJoining: json['dateOfJoining'],
        dateOfLeaving: json['dateOfLeaving'],
        salary: (json['salary'] as num?)?.toInt(),
        address: json['address'],
        qualifications: json['qualifications'],
        experienceYears: (json['experienceYears'] as num?)?.toInt(),
        profileUrl: json['profileUrl'],
        emergencyContact: json['emergencyContact'],
        hasUserAccount: json['hasUserAccount'] == true,
        createdAt: json['createdAt'],
        updatedAt: json['updatedAt'],
      );
}

class StaffLeaveModel {
  final String id;
  final String staffId;
  final String employeeId;
  final String staffName;
  final String leaveType;
  final String startDate;
  final String endDate;
  final int days;
  final String? reason;
  final String status;
  final String? createdAt;

  StaffLeaveModel({
    required this.id,
    required this.staffId,
    required this.employeeId,
    required this.staffName,
    required this.leaveType,
    required this.startDate,
    required this.endDate,
    required this.days,
    this.reason,
    required this.status,
    this.createdAt,
  });

  factory StaffLeaveModel.fromJson(Map<String, dynamic> json) =>
      StaffLeaveModel(
        id: json['id']?.toString() ?? '',
        staffId: json['staffId']?.toString() ?? '',
        employeeId: json['employeeId']?.toString() ?? '',
        staffName: json['staffName']?.toString() ?? '',
        leaveType: json['leaveType']?.toString() ?? '',
        startDate: json['startDate']?.toString() ?? '',
        endDate: json['endDate']?.toString() ?? '',
        days: (json['days'] as num?)?.toInt() ?? 0,
        reason: json['reason'],
        status: json['status']?.toString() ?? 'PENDING',
        createdAt: json['createdAt'],
      );
}

class StaffPayrollModel {
  final String id;
  final String staffId;
  final String employeeId;
  final String staffName;
  final int month;
  final int year;
  final int basic;
  final int allowances;
  final int deductions;
  final int netPay;
  final String status;
  final String? paidAt;
  final String? paymentRef;
  final String? createdAt;

  StaffPayrollModel({
    required this.id,
    required this.staffId,
    required this.employeeId,
    required this.staffName,
    required this.month,
    required this.year,
    required this.basic,
    required this.allowances,
    required this.deductions,
    required this.netPay,
    required this.status,
    this.paidAt,
    this.paymentRef,
    this.createdAt,
  });

  factory StaffPayrollModel.fromJson(Map<String, dynamic> json) =>
      StaffPayrollModel(
        id: json['id']?.toString() ?? '',
        staffId: json['staffId']?.toString() ?? '',
        employeeId: json['employeeId']?.toString() ?? '',
        staffName: json['staffName']?.toString() ?? '',
        month: (json['month'] as num?)?.toInt() ?? 0,
        year: (json['year'] as num?)?.toInt() ?? 0,
        basic: (json['basic'] as num?)?.toInt() ?? 0,
        allowances: (json['allowances'] as num?)?.toInt() ?? 0,
        deductions: (json['deductions'] as num?)?.toInt() ?? 0,
        netPay: (json['netPay'] as num?)?.toInt() ?? 0,
        status: json['status']?.toString() ?? 'PENDING',
        paidAt: json['paidAt'],
        paymentRef: json['paymentRef'],
        createdAt: json['createdAt'],
      );
}

class StaffAttendanceModel {
  final String id;
  final String staffId;
  final String employeeId;
  final String staffName;
  final String date;
  final String status;
  final String? checkIn;
  final String? checkOut;

  StaffAttendanceModel({
    required this.id,
    required this.staffId,
    required this.employeeId,
    required this.staffName,
    required this.date,
    required this.status,
    this.checkIn,
    this.checkOut,
  });

  factory StaffAttendanceModel.fromJson(Map<String, dynamic> json) =>
      StaffAttendanceModel(
        id: json['id']?.toString() ?? '',
        staffId: json['staffId']?.toString() ?? '',
        employeeId: json['employeeId']?.toString() ?? '',
        staffName: json['staffName']?.toString() ?? '',
        date: json['date']?.toString() ?? '',
        status: json['status']?.toString() ?? '',
        checkIn: json['checkIn'],
        checkOut: json['checkOut'],
      );
}

class StaffStatsModel {
  final int total;
  final int active;
  final int onLeave;
  final int suspended;
  final int resigned;
  final int terminated;
  final int pendingLeaves;
  final int pendingPayroll;

  StaffStatsModel({
    required this.total,
    required this.active,
    required this.onLeave,
    required this.suspended,
    required this.resigned,
    required this.terminated,
    required this.pendingLeaves,
    required this.pendingPayroll,
  });

  factory StaffStatsModel.fromJson(Map<String, dynamic> json) => StaffStatsModel(
        total: (json['total'] as num?)?.toInt() ?? 0,
        active: (json['active'] as num?)?.toInt() ?? 0,
        onLeave: (json['onLeave'] as num?)?.toInt() ?? 0,
        suspended: (json['suspended'] as num?)?.toInt() ?? 0,
        resigned: (json['resigned'] as num?)?.toInt() ?? 0,
        terminated: (json['terminated'] as num?)?.toInt() ?? 0,
        pendingLeaves: (json['pendingLeaves'] as num?)?.toInt() ?? 0,
        pendingPayroll: (json['pendingPayroll'] as num?)?.toInt() ?? 0,
      );
}

class TeachingAssignmentModel {
  final String id;
  final String staffId;
  final String employeeId;
  final String staffName;
  final String subjectId;
  final String subjectName;
  final String subjectCode;
  final String courseOfferingId;
  final int yearOfStudy;
  final String semesterId;
  final String semesterName;
  final int semesterNumber;
  final bool isPrimary;
  final String? createdAt;

  TeachingAssignmentModel({
    required this.id,
    required this.staffId,
    required this.employeeId,
    required this.staffName,
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.courseOfferingId,
    required this.yearOfStudy,
    required this.semesterId,
    required this.semesterName,
    required this.semesterNumber,
    required this.isPrimary,
    this.createdAt,
  });

  factory TeachingAssignmentModel.fromJson(Map<String, dynamic> json) =>
      TeachingAssignmentModel(
        id: json['id']?.toString() ?? '',
        staffId: json['staffId']?.toString() ?? '',
        employeeId: json['employeeId']?.toString() ?? '',
        staffName: json['staffName']?.toString() ?? '',
        subjectId: json['subjectId']?.toString() ?? '',
        subjectName: json['subjectName']?.toString() ?? '',
        subjectCode: json['subjectCode']?.toString() ?? '',
        courseOfferingId: json['courseOfferingId']?.toString() ?? '',
        yearOfStudy: (json['yearOfStudy'] as num?)?.toInt() ?? 1,
        semesterId: json['semesterId']?.toString() ?? '',
        semesterName: json['semesterName']?.toString() ?? '',
        semesterNumber: (json['semesterNumber'] as num?)?.toInt() ?? 1,
        isPrimary: json['isPrimary'] == true,
        createdAt: json['createdAt']?.toString(),
      );
}
