
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

class ChatContact {
  final String id;
  final String name;
  final String role;
  final String? avatarUrl;

  ChatContact({
    required this.id,
    required this.name,
    required this.role,
    this.avatarUrl,
  });

  factory ChatContact.fromJson(Map<String, dynamic> json) {
    return ChatContact(
      id: json['communityId']?.toString() ?? json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unknown',
      role: json['role']?.toString() ?? 'STUDENT',
      avatarUrl: json['avatarUrl']?.toString(),
    );
  }
}

class ChatThread {
  final String partnerId;
  final String name;
  final String role;
  final String lastMessage;
  final DateTime lastMessageAt;
  final int unread;

  ChatThread({
    required this.partnerId,
    required this.name,
    required this.role,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.unread,
  });

  factory ChatThread.fromJson(Map<String, dynamic> json) => ChatThread(
        partnerId: json['partnerId']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Unknown',
        role: json['role']?.toString() ?? 'STUDENT',
        lastMessage: json['lastMessage']?.toString() ?? '',
        lastMessageAt: json['lastMessageAt'] != null
            ? DateTime.parse(json['lastMessageAt'].toString())
            : DateTime.now(),
        unread: (json['unread'] as num?)?.toInt() ?? 0,
      );
}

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
        id: json['id']?.toString() ?? '',
        senderId: json['senderId']?.toString() ?? '',
        receiverId: json['receiverId']?.toString() ?? '',
        content: json['content']?.toString() ?? '',
        createdAt: json['createdAt'] != null
            ? DateTime.parse(json['createdAt'].toString())
            : DateTime.now(),
        readAt: json['readAt'] != null
            ? DateTime.tryParse(json['readAt'].toString())
            : null,
      );

  MessageModel copyWith({DateTime? readAt}) => MessageModel(
        id: id,
        senderId: senderId,
        receiverId: receiverId,
        content: content,
        createdAt: createdAt,
        readAt: readAt ?? this.readAt,
      );
}

class ChatRepository {
  bool _isCommunityMember(String id) =>
      id.startsWith('SCHOOL:') || id.startsWith('COLLEGE:');

  String _communityPath(String partnerId, String suffix) {
    final parts = partnerId.split(':');
    if (parts.length < 2 || !_isCommunityMember(partnerId)) {
      throw ArgumentError.value(partnerId, 'partnerId', 'Invalid community member key');
    }
    return '/community/chat/${Uri.encodeComponent(parts.first)}/${Uri.encodeComponent(parts.skip(1).join(':'))}$suffix';
  }

  Future<List<ChatContact>> getContacts() async {
    final res = await DioClient.instance.client.get('/chat/contacts');
    final raw = (res.data as List?) ?? [];

    final local = raw
        .map((e) => ChatContact.fromJson(e as Map<String, dynamic>))
        .where((contact) => contact.id.isNotEmpty)
        .toList();
    try {
      final response = await DioClient.instance.client.get('/community/profiles');
      final profiles = (response.data as List?) ?? [];
      final collegeMembers = profiles
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((e) => e['source'] == 'COLLEGE')
          .map(ChatContact.fromJson)
          .toList();
      return [...local, ...collegeMembers];
    } catch (_) {
      return local;
    }
  }

  Future<List<ChatThread>> getThreads() async {
    final res = await DioClient.instance.client.get('/chat/threads');
    final raw = (res.data as List?) ?? [];

    final local = raw
        .map((e) => ChatThread.fromJson(e as Map<String, dynamic>))
        .toList();
    try {
      final shared = await DioClient.instance.client.get('/community/chat/threads');
      final threads = ((shared.data as List?) ?? [])
          .map((e) => ChatThread.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      return [...threads, ...local];
    } catch (_) {
      return local;
    }
  }

  Future<List<MessageModel>> getMessages(String partnerId) async {
    if (_isCommunityMember(partnerId)) {
      final res = await DioClient.instance.client.get(_communityPath(partnerId, '/messages'));
      return ((res.data as List?) ?? [])
          .map((e) => MessageModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    final res =
        await DioClient.instance.client.get('/chat/messages/$partnerId');
    final raw = (res.data as List?) ?? [];

    return raw
        .map((e) => MessageModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<MessageModel> sendMessage(
    String partnerId,
    String content,
  ) async {
    if (_isCommunityMember(partnerId)) {
      final res = await DioClient.instance.client.post(
        _communityPath(partnerId, '/messages'),
        data: {'content': content},
      );
      return MessageModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    }
    final res = await DioClient.instance.client
        .post('/chat/messages/$partnerId', data: {'content': content});

    return MessageModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> markRead(String partnerId) async {
    if (_isCommunityMember(partnerId)) {
      await DioClient.instance.client.post(_communityPath(partnerId, '/read'));
      return;
    }
    await DioClient.instance.client.post('/chat/messages/$partnerId/read');
  }

  Future<int> unreadCount() async {
    final res = await DioClient.instance.client.get('/chat/unread-count');
    final local = (res.data['count'] as num?)?.toInt() ?? 0;
    try {
      final shared = await DioClient.instance.client.get('/community/chat/unread-count');
      return local + ((shared.data['count'] as num?)?.toInt() ?? 0);
    } catch (_) {
      return local;
    }
  }
}

final chatRepoProvider = Provider<ChatRepository>((ref) {
  return ChatRepository();
});

final contactsProvider =
    FutureProvider.autoDispose<List<ChatContact>>((ref) async {
  return ref.watch(chatRepoProvider).getContacts();
});

final threadsProvider =
    FutureProvider.autoDispose<List<ChatThread>>((ref) async {
  return ref.watch(chatRepoProvider).getThreads();
});

final messagesProvider = FutureProvider.autoDispose
    .family<List<MessageModel>, String>((ref, partnerId) async {
  return ref.watch(chatRepoProvider).getMessages(partnerId);
});

final unreadCountProvider = FutureProvider.autoDispose<int>((ref) async {
  return ref.watch(chatRepoProvider).unreadCount();
});

final typingStateProvider =
    StateProvider.family<bool, String>((ref, partnerId) => false);

final onlineStateProvider =
    StateProvider.family<bool, String>((ref, partnerId) => false);
