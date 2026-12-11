class ProfileModel {
  final String id;
  final String name;
  final String? username;
  final String role;
  final String? avatarUrl;
  final String? coverImageUrl;
  final String? bio;
  final bool isOwnProfile;
  final bool isFollowing;
  final int postsCount;
  final int followersCount;
  final int followingCount;

  const ProfileModel({
    required this.id,
    required this.name,
    this.username,
    required this.role,
    this.avatarUrl,
    this.coverImageUrl,
    this.bio,
    this.isOwnProfile = false,
    this.isFollowing = false,
    this.postsCount = 0,
    this.followersCount = 0,
    this.followingCount = 0,
  });

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    return ProfileModel(
      id: json['communityId']?.toString() ?? json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'User',
      username: json['username']?.toString(),
      role: json['role']?.toString() ?? 'PUBLIC',
      avatarUrl: json['avatarUrl']?.toString(),
      coverImageUrl: json['coverImageUrl']?.toString(),
      bio: json['bio']?.toString(),
      isOwnProfile: json['isOwnProfile'] == true || json['isMe'] == true,
      isFollowing: json['isFollowing'] == true,
      postsCount: (json['postsCount'] as num?)?.toInt() ?? 0,
      followersCount: (json['followersCount'] as num?)?.toInt() ?? 0,
      followingCount: (json['followingCount'] as num?)?.toInt() ?? 0,
    );
  }
}
