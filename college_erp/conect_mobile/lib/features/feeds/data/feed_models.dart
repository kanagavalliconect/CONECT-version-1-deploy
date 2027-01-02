class FeedPost {
  final String id;
  final String collegeId;
  final String source;
  final String? authorId;
  final String title;
  final String? content;
  final String? category;
  final String? imageUrl;
  final String? videoUrl;
  final bool isBreaking;
  final DateTime publishedAt;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final FeedAuthor? author;
  final String? collegeName;
  final int clapCount;
  final int commentCount;
  final int repostCount;
  final bool clapped;
  final bool reposted;
  final bool isFollowing;
  final String? followStatus;
  final bool isMe;
  final String? replyContent;

  FeedPost({
    required this.id,
    required this.collegeId,
    this.source = 'COLLEGE',
    this.authorId,
    required this.title,
    this.content,
    this.category,
    this.imageUrl,
    this.videoUrl,
    required this.isBreaking,
    required this.publishedAt,
    required this.createdAt,
    this.updatedAt,
    this.author,
    this.collegeName,
    this.clapCount = 0,
    this.commentCount = 0,
    this.repostCount = 0,
    this.clapped = false,
    this.reposted = false,
    this.isFollowing = false,
    this.followStatus,
    this.isMe = false,
    this.replyContent,
  });

  factory FeedPost.fromJson(Map<String, dynamic> j) {
    final source = j['source']?.toString().toUpperCase() ?? 'COLLEGE';
    final mediaUrl = j['mediaUrl']?.toString().trim();
    final rawImageUrl = j['imageUrl']?.toString().trim();
    final rawVideoUrl = j['videoUrl']?.toString().trim();
    final lowerMedia = mediaUrl?.toLowerCase() ?? '';
    final isVideoMedia = mediaUrl != null &&
        (lowerMedia.startsWith('data:video/') ||
            lowerMedia.contains('/video/upload/') ||
            RegExp(r'\.(mp4|mov|webm|m4v|avi|mkv)(\?.*)?$', caseSensitive: false)
                .hasMatch(mediaUrl));
    return FeedPost(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        source: source,
        authorId: j['authorId']?.toString(),
        title: j['title']?.toString() ?? '',
        content: j['content']?.toString(),
        category: j['category']?.toString(),
        imageUrl: rawImageUrl != null && rawImageUrl.isNotEmpty
            ? rawImageUrl
            : (rawVideoUrl == null && !isVideoMedia &&
                    mediaUrl != null &&
                    mediaUrl.isNotEmpty
                ? mediaUrl
                : null),
        videoUrl: rawVideoUrl != null && rawVideoUrl.isNotEmpty
            ? rawVideoUrl
            : (isVideoMedia ? mediaUrl : null),
        isBreaking: j['isBreaking'] == true,
        publishedAt: j['publishedAt'] != null
            ? DateTime.tryParse(j['publishedAt'].toString()) ?? DateTime.now()
            : (DateTime.tryParse(j['createdAt']?.toString() ?? '') ?? DateTime.now()),
        createdAt: j['createdAt'] != null
            ? DateTime.tryParse(j['createdAt'].toString()) ?? DateTime.now()
            : DateTime.now(),
        updatedAt: j['updatedAt'] != null
            ? DateTime.tryParse(j['updatedAt'].toString())
            : null,
        author: j['author'] is Map ? FeedAuthor.fromJson(j['author']) : null,
        collegeName: j['college'] is Map
            ? j['college']['name']?.toString()
            : (j['collegeName']?.toString() ??
                j['schoolName']?.toString() ??
                j['institutionName']?.toString()),
        clapCount: (j['clapCount'] as num?)?.toInt() ?? (j['reactionsCount'] as num?)?.toInt() ?? 0,
        commentCount: (j['commentCount'] as num?)?.toInt() ?? (j['commentsCount'] as num?)?.toInt() ?? 0,
        repostCount: (j['repostCount'] as num?)?.toInt() ?? 0,
        clapped: j['clapped'] == true,
        reposted: j['reposted'] == true,
        isFollowing: j['isFollowing'] == true,
        followStatus: j['followStatus']?.toString(),
        isMe: j['isMe'] == true,
        replyContent: j['replyContent']?.toString(),
      );
  }
}

class FeedAuthor {
  final String id;
  final String name;
  final String? email;
  final String? avatarUrl;
  final String? role;

  FeedAuthor({
    required this.id,
    required this.name,
    this.email,
    this.avatarUrl,
    this.role,
  });

  factory FeedAuthor.fromJson(Map<String, dynamic> j) => FeedAuthor(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Author',
        email: j['email']?.toString(),
        avatarUrl: j['avatarUrl']?.toString(),
        role: j['role']?.toString(),
      );
}

class FeedListResponse {
  final List<FeedPost> posts;
  final int page;
  final int take;
  final int total;
  final int totalPages;

  FeedListResponse({
    required this.posts,
    required this.page,
    required this.take,
    required this.total,
    required this.totalPages,
  });

  factory FeedListResponse.fromJson(Map<String, dynamic> j) {
    // Backend returns { posts, meta: { page, take, total, totalPages } }.
    // Fall back to top-level keys for backward compatibility.
    final meta = (j['meta'] is Map) ? (j['meta'] as Map) : const <dynamic, dynamic>{};
    int pick(String key, int fallback) {
      final v = meta[key] ?? j[key];
      return (v as num?)?.toInt() ?? fallback;
    }

    final page = pick('page', 1);
    final take = pick('take', pick('limit', 20));
    final hasMore = meta['hasMore'] == true;
    return FeedListResponse(
      posts: (j['posts'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(FeedPost.fromJson)
              .toList() ??
          [],
      page: page,
      take: take,
      total: pick('total', 0),
      totalPages: pick('totalPages', hasMore ? page + 1 : page),
    );
  }
}

class FeedProfile {
  final String id;
  final String name;
  final String? role;
  final String? avatarUrl;
  final String? coverUrl;
  final String? bio;
  final Map<String, dynamic>? academic;
  final int posts;
  final int claps;
  final int reposts;
  final int followers;
  final int following;
  final bool isFollowing;
  final String? followStatus;
  final bool isMe;

  FeedProfile({
    required this.id,
    required this.name,
    this.role,
    this.avatarUrl,
    this.coverUrl,
    this.bio,
    this.academic,
    this.posts = 0,
    this.claps = 0,
    this.reposts = 0,
    this.followers = 0,
    this.following = 0,
    this.isFollowing = false,
    this.followStatus,
    this.isMe = false,
  });

  factory FeedProfile.fromJson(Map<String, dynamic> j) {
    final stats = (j['stats'] as Map?)?.cast<String, dynamic>() ?? {};
    return FeedProfile(
      id: j['communityId']?.toString() ?? j['id']?.toString() ?? '',
      name: j['name']?.toString() ?? 'User',
      role: j['role']?.toString(),
      avatarUrl: j['avatarUrl']?.toString(),
      coverUrl: j['coverUrl']?.toString(),
      bio: j['bio']?.toString(),
      academic: (j['academic'] as Map?)?.cast<String, dynamic>(),
      posts: (stats['posts'] as num?)?.toInt() ?? (j['posts'] as num?)?.toInt() ?? 0,
      claps: (stats['claps'] as num?)?.toInt() ?? 0,
      reposts: (stats['reposts'] as num?)?.toInt() ?? 0,
      followers: (stats['followers'] as num?)?.toInt() ?? (j['followersCount'] as num?)?.toInt() ?? 0,
      following: (stats['following'] as num?)?.toInt() ?? (j['followingCount'] as num?)?.toInt() ?? 0,
      isFollowing: j['isFollowing'] == true,
      followStatus: j['followStatus']?.toString(),
      isMe: j['isMe'] == true,
    );
  }

  FeedProfile copyWith({
    String? name,
    String? role,
    String? avatarUrl,
    String? coverUrl,
    String? bio,
    Map<String, dynamic>? academic,
    int? posts,
    int? claps,
    int? reposts,
    int? followers,
    int? following,
    bool? isFollowing,
    String? followStatus,
    bool? isMe,
  }) =>
      FeedProfile(
        id: id,
        name: name ?? this.name,
        role: role ?? this.role,
        avatarUrl: avatarUrl ?? this.avatarUrl,
        coverUrl: coverUrl ?? this.coverUrl,
        bio: bio ?? this.bio,
        academic: academic ?? this.academic,
        posts: posts ?? this.posts,
        claps: claps ?? this.claps,
        reposts: reposts ?? this.reposts,
        followers: followers ?? this.followers,
        following: following ?? this.following,
        isFollowing: isFollowing ?? this.isFollowing,
        followStatus: followStatus ?? this.followStatus,
        isMe: isMe ?? this.isMe,
      );
}

/// A follower / following entry (User or CollegeAdmin identity).
class FollowUser {
  final String id;
  final String name;
  final String? avatarUrl;
  final String? role;
  final bool isMe;

  FollowUser({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.role,
    this.isMe = false,
  });

  factory FollowUser.fromJson(Map<String, dynamic> j) => FollowUser(
        id: j['communityId']?.toString() ?? j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? 'User',
        avatarUrl: j['avatarUrl']?.toString(),
        role: j['role']?.toString(),
        isMe: j['isMe'] == true,
      );
}

class FeedComment {
  final String id;
  final String content;
  final String? userId;
  final FeedAuthor? user;
  final int replyCount;
  final List<FeedComment> replies;
  final DateTime createdAt;
  final String? parentId;
  final String? source;
  final bool canEdit;

  FeedComment({
    required this.id,
    required this.content,
    this.userId,
    this.user,
    this.replyCount = 0,
    this.replies = const [],
    required this.createdAt,
    this.parentId,
    this.source,
    this.canEdit = true,
  });

  factory FeedComment.fromJson(Map<String, dynamic> j) => FeedComment(
        id: j['id']?.toString() ?? '',
        content: j['content']?.toString() ?? '',
        userId: j['userId']?.toString(),
        user: j['user'] is Map ? FeedAuthor.fromJson(j['user']) : null,
        replyCount: (j['replyCount'] as num?)?.toInt() ?? 0,
        parentId: j['parentId']?.toString(),
        source: j['source']?.toString(),
        canEdit: j['canEdit'] != false,
        replies: (j['replies'] as List?)
                ?.whereType<Map<String, dynamic>>()
                .map(FeedComment.fromJson)
                .toList() ??
            const [],
        createdAt: j['createdAt'] != null
            ? DateTime.tryParse(j['createdAt'].toString()) ?? DateTime.now()
            : DateTime.now(),
      );
}
