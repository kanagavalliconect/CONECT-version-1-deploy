
class NotificationModel {
  final String id;
  final String type;
  final String title;
  final String message;
  final String? actorId;
  final String? actorName;
  final String? actorUsername;
  final String? actorAvatarUrl;
  final bool isRead;
  final DateTime createdAt;
  final String? entityId;
  final String? entityType;

  const NotificationModel({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    this.actorId,
    this.actorName,
    this.actorUsername,
    this.actorAvatarUrl,
    required this.isRead,
    required this.createdAt,
    this.entityId,
    this.entityType,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    final actor = json['actor'] is Map
        ? Map<String, dynamic>.from(json['actor'] as Map)
        : <String, dynamic>{};

    return NotificationModel(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      actorId: json['actorId']?.toString(),
      actorName: actor['name']?.toString(),
      actorUsername: actor['username']?.toString(),
      actorAvatarUrl: actor['avatarUrl']?.toString(),
      isRead: json['isRead'] == true,
      createdAt: DateTime.tryParse(
            json['createdAt']?.toString() ?? '',
          ) ??
          DateTime.now(),
      entityId: json['entityId']?.toString(),
      entityType: json['entityType']?.toString(),
    );
  }
}
