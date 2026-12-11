class StudentModel {
  final String id;
  final String userId;
  final String name;
  final String email;
  final String? avatarUrl;
  final String admissionNo;
  final String? rollNo;
  final String? classLabel; // e.g. "10-A"
  final String? classRoomId;
  final String status; // ACTIVE | INACTIVE | GRADUATED | TRANSFERRED
  final String? dob;
  final String? gender;
  final String? bloodGroup;
  final String? address;
  final String? guardianName;
  final String? guardianPhone;
  final String? guardianEmail;

  StudentModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.email,
    this.avatarUrl,
    required this.admissionNo,
    this.rollNo,
    this.classLabel,
    this.classRoomId,
    required this.status,
    this.dob,
    this.gender,
    this.bloodGroup,
    this.address,
    this.guardianName,
    this.guardianPhone,
    this.guardianEmail,
  });

  factory StudentModel.fromJson(Map<String, dynamic> j) {
    final user = j['user'] as Map<String, dynamic>? ?? {};
    
    // ✅ FIX: Safely handle classRoom whether it's a Map or a String
    final rawCr = j['classRoom'];
    final Map<String, dynamic>? cr = rawCr is Map<String, dynamic> ? rawCr : null;

    return StudentModel(
      id: j['id']?.toString() ?? '',
      userId: j['userId']?.toString() ?? user['id']?.toString() ?? '',
      name: user['name']?.toString() ?? j['name']?.toString() ?? 'Unknown',
      email: user['email']?.toString() ?? j['email']?.toString() ?? '',
      avatarUrl: user['avatarUrl']?.toString() ?? j['avatarUrl']?.toString(),
      admissionNo: j['admissionNo']?.toString() ?? '',
      rollNo: j['rollNo']?.toString(),
      classLabel: cr != null
          ? '${cr['name']}-${cr['section']}'
          : rawCr?.toString(), // ✅ Safely falls back to String if cr is null
      classRoomId: j['classRoomId']?.toString(),
      status: j['status']?.toString() ?? 'ACTIVE',
      dob: j['dob']?.toString(),
      gender: j['gender']?.toString(),
      bloodGroup: j['bloodGroup']?.toString(),
      address: j['address']?.toString(),
      guardianName: j['guardianName']?.toString(),
      guardianPhone: j['guardianPhone']?.toString(),
      guardianEmail: j['guardianEmail']?.toString(),
    );
  }
}

class StudentListPageResult {
  final int total;
  final int page;
  final int limit;
  final List<StudentModel> items;

  StudentListPageResult({
    required this.total,
    required this.page,
    required this.limit,
    required this.items,
  });

  factory StudentListPageResult.fromJson(Map<String, dynamic> j) {
    final raw = (j['items'] as List?) ?? [];
    return StudentListPageResult(
      total: (j['total'] as num?)?.toInt() ?? 0,
      page: (j['page'] as num?)?.toInt() ?? 1,
      limit: (j['limit'] as num?)?.toInt() ?? 20,
      items: raw
          .map((e) => StudentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}