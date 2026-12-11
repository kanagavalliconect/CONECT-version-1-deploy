class MessageModel {
  final String id;
  final String senderId;
  final String receiverId;
  final String content;
  final DateTime createdAt;
  final DateTime? readAt;

  MessageModel({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.content,
    required this.createdAt,
    this.readAt,
  });

  factory MessageModel.fromJson(Map<String, dynamic> json) => MessageModel(
        id: json['id'] ?? '',
        senderId: json['senderId'] ?? '',
        receiverId: json['receiverId'] ?? '',
        content: json['content'] ?? '',
        createdAt: DateTime.parse(json['createdAt']),
        readAt: json['readAt'] != null ? DateTime.parse(json['readAt']) : null,
      );
}

class ChatThread {
  final String partnerId;
  final String partnerName;
  final String partnerRole;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final bool unread;

  ChatThread({
    required this.partnerId,
    required this.partnerName,
    required this.partnerRole,
    required this.lastMessage,
    this.lastMessageAt,
    this.unread = false,
  });

  factory ChatThread.fromJson(Map<String, dynamic> json) {
    final p = json['partner'] as Map<String, dynamic>;
    return ChatThread(
      partnerId: p['id'] ?? '',
      partnerName: '${p['firstName']} ${p['lastName']}',
      partnerRole: p['role'] ?? 'STUDENT',
      lastMessage: json['lastMessage'] ?? '',
      lastMessageAt: json['lastMessageAt'] != null
          ? DateTime.parse(json['lastMessageAt'])
          : null,
      unread: json['unread'] == true,
    );
  }
}
