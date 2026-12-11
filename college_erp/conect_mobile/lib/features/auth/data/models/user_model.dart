/// UserModel — must expose `displayName` + `schoolName` because
/// dashboard_page.dart uses them.
class UserModel {
  final String id;
  final String email;
  final String name;
  final String role;
  final String schoolId;
  final String? staffId;
  final String? studentId;
  final String? schoolName;
  final String? avatarUrl;
  final String? parentOf;
  final List<String> modules;
  final String institutionType;


  UserModel({
    required this.id,
    required this.email,
    
    required this.name,
    required this.role,
    required this.schoolId,
    this.staffId,
    this.studentId,
    this.schoolName,
    this.avatarUrl,
    this.parentOf,
    this.institutionType = 'SCHOOL', 
    this.modules = const [],
  });

  /// Dashboard expects this getter — do not rename.
  String get displayName => name;

  /// College-based app: the backend returns `collegeId` (mapped into
  /// `schoolId` in fromJson). Use this for college-scoped operations.
  String get collegeId => schoolId;

  /// College-based app: the college display name (legacy field `schoolName`).
  String? get collegeName => schoolName;

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
        id: json['id']?.toString() ?? '',
        email: json['email']?.toString() ?? '',
        name: json['name']?.toString() ?? 'User',
        role: json['role']?.toString() ?? 'STUDENT',
        schoolId: json['schoolId']?.toString() ??
            json['collegeId']?.toString() ??
            '',
        staffId: json['staffId']?.toString() ??
            (json['staff'] is Map ? json['staff']['id']?.toString() : null),
        studentId: json['studentId']?.toString() ??
            (json['student'] is Map ? json['student']['id']?.toString() : null),
        schoolName: json['college'] is Map
            ? json['college']['name']?.toString()
            : (json['school'] is Map
                ? json['school']['name']?.toString()
                : json['schoolName']?.toString()),
        avatarUrl: json['avatarUrl']?.toString(),
        parentOf: json['parentOf']?.toString(),
        modules: List<String>.from(json['modules'] ?? []),
        institutionType: json['institutionType'] as String? ?? 'SCHOOL',

      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'role': role,
        'schoolId': schoolId,
        'staffId': staffId,
        'studentId': studentId,
        'schoolName': schoolName,
        'avatarUrl': avatarUrl,
        'parentOf': parentOf,
        'modules': modules,
        'institutionType': institutionType,
      };
}