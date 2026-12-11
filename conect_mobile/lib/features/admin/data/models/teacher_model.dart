class TeacherModel {
  final String id;
  final String userId;
  final String name;
  final String email;
  final String? phone;
  final String? avatarUrl;
  final String employeeNo;
  final String? qualification;
  final String? specialization;
  final String? joiningDate;
  final List<String> subjects;
  final List<String> classRoomIds;
  final Map<String, dynamic>? workingHours;
  final String status; // ACTIVE | INACTIVE

  TeacherModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.email,
    this.phone,
    this.avatarUrl,
    required this.employeeNo,
    this.qualification,
    this.specialization,
    this.joiningDate,
    required this.subjects,
    required this.classRoomIds,
    this.workingHours,
    required this.status,
  });

  factory TeacherModel.fromJson(Map<String, dynamic> j) {
    final user = j['user'] as Map<String, dynamic>? ?? {};
    return TeacherModel(
      id: j['id']?.toString() ?? '',
      userId: j['userId']?.toString() ?? user['id']?.toString() ?? '',
      name: user['name']?.toString() ?? j['name']?.toString() ?? 'Unknown',
      email: user['email']?.toString() ?? j['email']?.toString() ?? '',
      phone: user['phone']?.toString() ?? j['phone']?.toString(),
      avatarUrl: user['avatarUrl']?.toString() ?? j['avatarUrl']?.toString(),
      employeeNo: j['employeeNo']?.toString() ?? '',
      qualification: j['qualification']?.toString(),
      specialization: j['specialization']?.toString(),
      joiningDate: j['joiningDate']?.toString(),
      subjects:
          ((j['subjects'] as List?) ?? []).map((e) => e.toString()).toList(),
      classRoomIds: ((j['classRoomIds'] as List?) ?? [])
          .map((e) => e.toString())
          .toList(),
      workingHours: j['workingHours'] is Map
          ? Map<String, dynamic>.from(j['workingHours'] as Map)
          : null,
      status: j['status']?.toString() ?? 'ACTIVE',
    );
  }
}

class TeacherPerformanceModel {
  final String teacherId;
  final String name;
  final String employeeNo;
  final int attendancePercent;
  final int totalDays;
  final int presentDays;
  final List<String> subjects;
  final List<String> classes;

  TeacherPerformanceModel({
    required this.teacherId,
    required this.name,
    required this.employeeNo,
    required this.attendancePercent,
    required this.totalDays,
    required this.presentDays,
    required this.subjects,
    required this.classes,
  });

  factory TeacherPerformanceModel.fromJson(Map<String, dynamic> j) {
    final teacher = j['teacher'] as Map<String, dynamic>? ?? {};
    return TeacherPerformanceModel(
      teacherId: teacher['id']?.toString() ?? '',
      name: teacher['name']?.toString() ?? 'Unknown',
      employeeNo: teacher['employeeNo']?.toString() ?? '',
      attendancePercent: (j['attendancePercent'] as num?)?.toInt() ?? 0,
      totalDays: (j['totalDays'] as num?)?.toInt() ?? 0,
      presentDays: (j['presentDays'] as num?)?.toInt() ?? 0,
      subjects:
          ((j['subjects'] as List?) ?? []).map((e) => e.toString()).toList(),
      classes:
          ((j['classes'] as List?) ?? []).map((e) => e.toString()).toList(),
    );
  }
}
