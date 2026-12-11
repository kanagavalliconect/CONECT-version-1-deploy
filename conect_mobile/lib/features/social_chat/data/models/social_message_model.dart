
class SocialMessageModel {
  final String id;
  final String? conversationId;
  final String senderId;
  final String receiverId;
  final String content;
  final DateTime createdAt;
  final DateTime? readAt;
  final Map<String, dynamic>? sender;

  const SocialMessageModel({
    required this.id,
    this.conversationId,
    required this.senderId,
    required this.receiverId,
    required this.content,
    required this.createdAt,
    this.readAt,
    this.sender,
  });

  bool get isRead => readAt != null;

  factory SocialMessageModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return SocialMessageModel(
      id: json['id']?.toString() ?? '',
      conversationId: json['conversationId']?.toString(),
      senderId: json['senderId']?.toString() ?? '',
      receiverId: json['receiverId']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      createdAt: DateTime.tryParse(
            json['createdAt']?.toString() ?? '',
          ) ??
          DateTime.now(),
      readAt: json['readAt'] == null
          ? null
          : DateTime.tryParse(json['readAt'].toString()),
      sender: json['sender'] is Map
          ? Map<String, dynamic>.from(json['sender'])
          : null,
    );
  }
}
