/// UserModel — must expose `displayName` + `schoolName` because
/// dashboard_page.dart uses them.
class UserModel {
  final String id;
  final String email;
  final String name;
  final String role;
  final String schoolId;
  final String? schoolName;
  final String? schoolLogoUrl;
  final String? avatarUrl;
  final String? parentOf;
  final List<String> modules;
  final List<String> disabledModules;
  final String institutionType;
  final Map<String, dynamic>? theme;
  final String? schoolBannerUrl;

  UserModel({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.schoolId,
    this.schoolName,
    this.avatarUrl,
    this.parentOf,
    this.institutionType = 'SCHOOL',
    this.modules = const [],
    this.disabledModules = const [],
    this.theme,
    this.schoolLogoUrl,
    this.schoolBannerUrl,
  });

  /// ✅ Used by ThemeNotifier to detect theme changes precisely.
  int? get themeVersion =>
      theme?['themeVersion'] is int ? theme!['themeVersion'] as int : null;

  /// Dashboard expects this getter — do not rename.
  String get displayName => name;

  factory UserModel.fromJson(Map<String, dynamic> json) => UserModel(
        id: json['id']?.toString() ?? '',
        email: json['email']?.toString() ?? '',
        name: json['name']?.toString() ?? 'User',
        role: json['role']?.toString() ?? 'STUDENT',
        schoolId: json['schoolId']?.toString() ?? '',
        schoolName:
            json['school'] is Map ? json['school']['name']?.toString() : null,
        schoolLogoUrl: json['school'] is Map
            ? json['school']['logoUrl']?.toString()
            : null, // ✅ ADD THIS
        schoolBannerUrl: json['school'] is Map
            ? json['school']['bannerUrl']?.toString()
            : null,

        avatarUrl: json['avatarUrl']?.toString(),
        parentOf: json['parentOf']?.toString(),
        modules: List<String>.from(json['modules'] ?? []),
        disabledModules: List<String>.from(json['disabledModules'] ?? []),
        institutionType: json['institutionType'] as String? ?? 'SCHOOL',
        theme:
            json['theme'] is Map ? json['theme'] as Map<String, dynamic> : null,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'role': role,
        'schoolId': schoolId,
        'schoolName': schoolName,
        'avatarUrl': avatarUrl,
        'parentOf': parentOf,
        'modules': modules,
        'disabledModules': disabledModules,
        'institutionType': institutionType,
        'theme': theme,
        'schoolLogoUrl': schoolLogoUrl, // ✅ ADD THIS
        'schoolBannerUrl': schoolBannerUrl, // ✅ ADD THIS
      };
}
