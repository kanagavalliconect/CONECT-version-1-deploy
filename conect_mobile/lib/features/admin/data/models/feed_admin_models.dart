class FeedAdminDashboardModel {
  final int totalPosts;
  final int publishedPosts;
  final int pendingApproval;
  final int draftPosts;
  final int totalComments;
  final int pendingReports;
  final int totalReactions;
  final List<FeedRecentPost> recent;

  FeedAdminDashboardModel({
    required this.totalPosts,
    required this.publishedPosts,
    required this.pendingApproval,
    required this.draftPosts,
    required this.totalComments,
    required this.pendingReports,
    required this.totalReactions,
    required this.recent,
  });

  factory FeedAdminDashboardModel.fromJson(Map<String, dynamic> j) {
    final s = j['stats'] as Map<String, dynamic>? ?? {};
    return FeedAdminDashboardModel(
      totalPosts: (s['totalPosts'] as num?)?.toInt() ?? 0,
      publishedPosts: (s['publishedPosts'] as num?)?.toInt() ?? 0,
      pendingApproval: (s['pendingApproval'] as num?)?.toInt() ?? 0,
      draftPosts: (s['draftPosts'] as num?)?.toInt() ?? 0,
      totalComments: (s['totalComments'] as num?)?.toInt() ?? 0,
      pendingReports: (s['pendingReports'] as num?)?.toInt() ?? 0,
      totalReactions: (s['totalReactions'] as num?)?.toInt() ?? 0,
      recent: ((j['recent'] as List?) ?? [])
          .map((e) => FeedRecentPost.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class FeedAdminFilter {
  final String? search;
  final String? category;
  final String? status;
  final int page;

  const FeedAdminFilter({
    this.search,
    this.category,
    this.status,
    this.page = 1,
  });

  FeedAdminFilter copyWith({
    String? search,
    String? category,
    String? status,
    int? page,
    bool clearSearch = false,
    bool clearStatus = false,
  }) {
    return FeedAdminFilter(
      search: clearSearch ? null : (search ?? this.search),
      category: category ?? this.category,
      status: clearStatus ? null : (status ?? this.status),
      page: page ?? this.page,
    );
  }
}

class FeedRecentPost {
  final String id;
  final String? title;
  final String content;
  final String category;
  final String status;
  final String authorName;
  final String authorRole;
  final DateTime createdAt;

  FeedRecentPost({
    required this.id,
    this.title,
    required this.content,
    required this.category,
    required this.status,
    required this.authorName,
    required this.authorRole,
    required this.createdAt,
  });

  factory FeedRecentPost.fromJson(Map<String, dynamic> j) => FeedRecentPost(
        id: j['id'].toString(),
        title: j['title']?.toString(),
        content: j['content']?.toString() ?? '',
        category: j['category']?.toString() ?? 'ALL',
        status: j['status']?.toString() ?? 'PUBLISHED',
        authorName: j['authorName']?.toString() ?? '',
        authorRole: j['authorRole']?.toString() ?? '',
        createdAt: DateTime.parse(j['createdAt'].toString()),
      );
}

class FeedPostModel {
  final String id;
  final String? title;
  final String content;
  final String category;
  final String status;
  final String? hashtags;
  final String? mediaUrl;
  final String authorName;
  final String authorRole;
  final String? authorAvatarUrl;
  final int commentsCount;
  final int reactionsCount;
  final int reportsCount;
  final DateTime createdAt;

  FeedPostModel({
    required this.id,
    this.title,
    required this.content,
    required this.category,
    required this.status,
    this.hashtags,
    this.mediaUrl,
    required this.authorName,
    required this.authorRole,
    this.authorAvatarUrl,
    required this.commentsCount,
    required this.reactionsCount,
    required this.reportsCount,
    required this.createdAt,
  });

  factory FeedPostModel.fromJson(Map<String, dynamic> j) => FeedPostModel(
        id: j['id'].toString(),
        title: j['title']?.toString(),
        content: j['content']?.toString() ?? '',
        category: j['category']?.toString() ?? 'ALL',
        status: j['status']?.toString() ?? 'PUBLISHED',
        hashtags: j['hashtags']?.toString(),
        mediaUrl: j['mediaUrl']?.toString(),
        authorName: j['authorName']?.toString() ?? '',
        authorRole: j['authorRole']?.toString() ?? '',
        authorAvatarUrl: j['authorAvatarUrl']?.toString(),
        commentsCount: (j['commentsCount'] as num?)?.toInt() ?? 0,
        reactionsCount: (j['reactionsCount'] as num?)?.toInt() ?? 0,
        reportsCount: (j['reportsCount'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.parse(j['createdAt'].toString()),
      );
}

class FeedPostsPageResult {
  final int total;
  final int page;
  final int limit;
  final List<FeedPostModel> items;

  FeedPostsPageResult({
    required this.total,
    required this.page,
    required this.limit,
    required this.items,
  });

  factory FeedPostsPageResult.fromJson(Map<String, dynamic> j) {
    final raw = (j['items'] as List?) ?? [];
    return FeedPostsPageResult(
      total: (j['total'] as num?)?.toInt() ?? 0,
      page: (j['page'] as num?)?.toInt() ?? 1,
      limit: (j['limit'] as num?)?.toInt() ?? 20,
      items: raw
          .map((e) => FeedPostModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ReportedPostModel {
  final String id;
  final String reason;
  final String? details;
  final String status;
  final DateTime createdAt;
  final DateTime? resolvedAt;
  final String postId;
  final String? postTitle;
  final String postContent;
  final String postAuthorName;
  final String reporterName;
  final String reporterRole;

  ReportedPostModel({
    required this.id,
    required this.reason,
    this.details,
    required this.status,
    required this.createdAt,
    this.resolvedAt,
    required this.postId,
    this.postTitle,
    required this.postContent,
    required this.postAuthorName,
    required this.reporterName,
    required this.reporterRole,
  });

  factory ReportedPostModel.fromJson(Map<String, dynamic> j) {
    final p = j['post'] as Map<String, dynamic>? ?? {};
    return ReportedPostModel(
      id: j['id'].toString(),
      reason: j['reason']?.toString() ?? '',
      details: j['details']?.toString(),
      status: j['status']?.toString() ?? 'PENDING',
      createdAt: DateTime.parse(j['createdAt'].toString()),
      resolvedAt: j['resolvedAt'] != null
          ? DateTime.tryParse(j['resolvedAt'].toString())
          : null,
      postId: p['id']?.toString() ?? '',
      postTitle: p['title']?.toString(),
      postContent: p['content']?.toString() ?? '',
      postAuthorName: p['authorName']?.toString() ?? '',
      reporterName: j['reporterName']?.toString() ?? '',
      reporterRole: j['reporterRole']?.toString() ?? '',
    );
  }
}

class AdminCommentModel {
  final String id;
  final String content;
  final DateTime createdAt;
  final String authorName;
  final String authorRole;
  final String postId;
  final String postExcerpt;

  AdminCommentModel({
    required this.id,
    required this.content,
    required this.createdAt,
    required this.authorName,
    required this.authorRole,
    required this.postId,
    required this.postExcerpt,
  });

  factory AdminCommentModel.fromJson(Map<String, dynamic> j) =>
      AdminCommentModel(
        id: j['id'].toString(),
        content: j['content']?.toString() ?? '',
        createdAt: DateTime.parse(j['createdAt'].toString()),
        authorName: j['authorName']?.toString() ?? '',
        authorRole: j['authorRole']?.toString() ?? '',
        postId: j['postId']?.toString() ?? '',
        postExcerpt: j['postExcerpt']?.toString() ?? '',
      );
}
