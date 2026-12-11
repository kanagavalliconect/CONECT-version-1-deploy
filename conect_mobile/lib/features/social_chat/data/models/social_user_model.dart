
class SocialUserModel {
  final String id;
  final String name;
  final String? username;
  final String role;
  final String? avatarUrl;
  final bool isFollowing;
  final bool followsYou;
  final bool isMutual;

  const SocialUserModel({
    required this.id,
    required this.name,
    this.username,
    required this.role,
    this.avatarUrl,
    this.isFollowing = false,
    this.followsYou = false,
    this.isMutual = false,
  });

  factory SocialUserModel.fromJson(Map<String, dynamic> json) {
    return SocialUserModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unknown User',
      username: json['username']?.toString(),
      role: json['role']?.toString() ?? '',
      avatarUrl: json['avatarUrl']?.toString(),
      isFollowing: json['isFollowing'] == true,
      followsYou: json['followsYou'] == true,
      isMutual: json['isMutual'] == true,
    );
  }
}
