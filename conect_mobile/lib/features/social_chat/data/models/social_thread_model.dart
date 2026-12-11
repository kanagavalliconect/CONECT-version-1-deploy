
import 'social_message_model.dart';
import 'social_user_model.dart';

class SocialThreadModel {
  final String id;
  final SocialUserModel partner;
  final SocialMessageModel? lastMessage;
  final DateTime lastMessageAt;
  final int unreadCount;

  const SocialThreadModel({
    required this.id,
    required this.partner,
    this.lastMessage,
    required this.lastMessageAt,
    this.unreadCount = 0,
  });

  factory SocialThreadModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final partnerJson = json['partner'] is Map
        ? Map<String, dynamic>.from(json['partner'])
        : <String, dynamic>{};

    final messageJson = json['lastMessage'] is Map
        ? Map<String, dynamic>.from(json['lastMessage'])
        : null;

    return SocialThreadModel(
      id: json['id']?.toString() ?? '',
      partner: SocialUserModel.fromJson(partnerJson),
      lastMessage: messageJson == null
          ? null
          : SocialMessageModel.fromJson(messageJson),
      lastMessageAt: DateTime.tryParse(
            json['lastMessageAt']?.toString() ?? '',
          ) ??
          DateTime.now(),
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }
}
