
class PostModel {
  final String id;
  final String authorId;
  final String authorName;
  final String? authorAvatarUrl;
  final String authorRole;
  final String category;
  final String? title;
  final String content;
  final String? hashtags;
  final String? mediaUrl;
  final int reactionsCount;
  final int commentsCount;
  final String? myReaction;
  final bool isSaved;
  final DateTime createdAt;
  final String schoolName;
  final String audience;
  final int reportCount;
  final String? status;
  final String source;

  PostModel({
    required this.id,
    this.authorId = '',
    required this.authorName,
    this.authorAvatarUrl,
    required this.authorRole,
    required this.category,
    this.title,
    required this.content,
    this.hashtags,
    this.mediaUrl,
    required this.reactionsCount,
    required this.commentsCount,
    this.myReaction,
    this.isSaved = false,
    this.schoolName = '',
    required this.createdAt,
    this.audience = 'INSTITUTION',
    this.reportCount = 0,
    this.status = 'PUBLISHED',
    this.source = 'SCHOOL',
  });

  factory PostModel.fromJson(Map<String, dynamic> json) {
    String resolveName() {
      final author = json['author'];

      if (author is Map && author['name'] != null) {
        return author['name'].toString();
      }

      if (json['authorName'] != null) {
        return json['authorName'].toString();
      }

      if (author is String && author.isNotEmpty) {
        return author;
      }

      return 'Unknown';
    }

    String resolveAuthorId() {
      final author = json['author'];
      final rawId = author is Map && author['id'] != null
          ? author['id'].toString()
          : json['authorId']?.toString() ?? '';

      if (rawId.isEmpty ||
          rawId.startsWith('SCHOOL:') ||
          rawId.startsWith('COLLEGE:')) {
        return rawId;
      }

      final source = json['source']?.toString().toUpperCase();
      return '${source == 'COLLEGE' ? 'COLLEGE' : 'SCHOOL'}:$rawId';
    }

    String? resolveAvatar() {
      final author = json['author'];

      if (author is Map && author['avatarUrl'] != null) {
        return author['avatarUrl'].toString();
      }

      if (json['authorAvatarUrl'] != null) {
        return json['authorAvatarUrl'].toString();
      }

      return null;
    }

    String resolveRole() {
      final author = json['author'];

      if (author is Map && author['role'] != null) {
        return author['role'].toString();
      }

      if (json['authorRole'] != null) {
        return json['authorRole'].toString();
      }

      return 'STUDENT';
    }

    return PostModel(
      id: json['id']?.toString() ?? '',
      authorId: resolveAuthorId(),
      authorName: resolveName(),
      authorAvatarUrl: resolveAvatar(),
      authorRole: resolveRole(),
      category: json['category']?.toString() ?? 'ALL',
      title: json['title']?.toString(),
      content: json['content']?.toString() ?? '',
      hashtags: json['hashtags']?.toString(),
      mediaUrl: json['mediaUrl']?.toString(),
      reactionsCount: (json['reactionsCount'] as num?)?.toInt() ??
          (json['reactions'] is List
              ? (json['reactions'] as List).length
              : 0),
      commentsCount: (json['commentsCount'] as num?)?.toInt() ??
          (json['comments'] is List
              ? (json['comments'] as List).length
              : 0),
      myReaction: json['myReaction']?.toString(),
      isSaved: json['isSaved'] == true,
      schoolName: json['school'] is Map
          ? (json['school']['name']?.toString() ?? '')
          : (json['schoolName']?.toString() ?? ''),
      audience: json['audience']?.toString() ?? 'INSTITUTION',
      reportCount: (json['reportCount'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString(),
      source: json['source']?.toString() ?? 'SCHOOL',
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : DateTime.now(),
    );
  }

  PostModel copyWith({
    String? content,
    String? title,
    String? category,
    String? hashtags,
    bool clearTitle = false,
    bool clearHashtags = false,
    int? reactionsCount,
    int? commentsCount,
    String? myReaction,
    bool? isSaved,
    bool clearReaction = false,
  }) {
    return PostModel(
      id: id,
      authorId: authorId,
      authorName: authorName,
      authorAvatarUrl: authorAvatarUrl,
      authorRole: authorRole,
      category: category ?? this.category,
      title: clearTitle ? null : (title ?? this.title),
      content: content ?? this.content,
      hashtags: clearHashtags ? null : (hashtags ?? this.hashtags),
      mediaUrl: mediaUrl,
      reactionsCount: reactionsCount ?? this.reactionsCount,
      commentsCount: commentsCount ?? this.commentsCount,
      myReaction: clearReaction ? null : (myReaction ?? this.myReaction),
      isSaved: isSaved ?? this.isSaved,
      createdAt: createdAt,
      schoolName: schoolName,
      audience: audience,
      reportCount: reportCount,
      status: status,
      source: source,
    );
  }

  int get readingTimeMinutes =>
      (content.split(RegExp(r'\s+')).length / 200)
          .ceil()
          .clamp(1, 60);
}
