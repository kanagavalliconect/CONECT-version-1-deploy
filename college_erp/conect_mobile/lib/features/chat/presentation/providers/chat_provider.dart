import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/community_client.dart';
import '../../data/chat_socket.dart';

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
            ? DateTime.parse(json['lastMessageAt'].toString()).toLocal()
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
            ? DateTime.parse(json['createdAt'].toString()).toLocal()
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

class ChatPartner {
  final String id;
  final String name;
  final String role;
  ChatPartner({required this.id, required this.name, required this.role});

  factory ChatPartner.fromJson(Map<String, dynamic> json) => ChatPartner(
        id: json['communityId']?.toString() ?? json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Unknown',
        role: json['role']?.toString() ?? 'STUDENT',
      );
}

class ChatParent {
  final String id;
  final String name;
  ChatParent({required this.id, required this.name});

  factory ChatParent.fromJson(Map<String, dynamic> json) => ChatParent(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Parent',
      );
}

class ChatStudent {
  final String id;
  final String name;
  final bool hasAccount;
  final List<ChatParent> parents;
  ChatStudent({
    required this.id,
    required this.name,
    this.hasAccount = true,
    this.parents = const [],
  });

  factory ChatStudent.fromJson(Map<String, dynamic> json) => ChatStudent(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Student',
        hasAccount: json['hasAccount'] != false,
        parents: (json['parents'] as List?)
                ?.map((e) => ChatParent.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

class ChatClassroom {
  final String key;
  final String department;
  final String courseName;
  final String courseCode;
  final String semesterId;
  final String semesterName;
  final List<ChatStudent> students;

  ChatClassroom({
    required this.key,
    required this.department,
    required this.courseName,
    required this.courseCode,
    required this.semesterId,
    required this.semesterName,
    required this.students,
  });

  String get label => [courseName, semesterName].where((e) => e.isNotEmpty).join(' · ');

  factory ChatClassroom.fromJson(Map<String, dynamic> json) => ChatClassroom(
        key: json['key']?.toString() ?? '',
        department: json['department']?.toString() ?? '',
        courseName: json['courseName']?.toString() ?? '',
        courseCode: json['courseCode']?.toString() ?? '',
        semesterId: json['semesterId']?.toString() ?? '',
        semesterName: json['semesterName']?.toString() ?? '',
        students: (json['students'] as List?)
                ?.map((e) => ChatStudent.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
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

  Future<List<ChatThread>> getThreads() async {
    final res = await DioClient.instance.client.get('/chat/threads');
    final raw = (res.data as List?) ?? [];
    final local = raw
        .map((e) => ChatThread.fromJson(e as Map<String, dynamic>))
        .toList();
    try {
      final shared = await CommunityClient.instance.client.get('/community/chat/threads');
      final threads = ((shared.data as List?) ?? [])
          .map((e) => ChatThread.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      return [...threads, ...local];
    } catch (_) {
      return local;
    }
  }

  Future<List<ChatPartner>> getPartners() async {
    final res = await DioClient.instance.client.get('/chat/partners');
    final raw = (res.data as List?) ?? [];
    final local = raw
        .map((e) => ChatPartner.fromJson(e as Map<String, dynamic>))
        .toList();
    try {
      final response = await CommunityClient.instance.client.get('/community/profiles');
      final profiles = (response.data as List?) ?? [];
      final schoolMembers = profiles
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((e) => e['source'] == 'SCHOOL')
          .map(ChatPartner.fromJson)
          .toList();
      return [...local, ...schoolMembers];
    } catch (_) {
      return local;
    }
  }

  Future<List<ChatClassroom>> getClasses() async {
    final res = await DioClient.instance.client.get('/chat/classes');
    final raw = (res.data as List?) ?? [];
    return raw
        .map((e) => ChatClassroom.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<MessageModel>> getMessages(String partnerId) async {
    if (_isCommunityMember(partnerId)) {
      final res = await CommunityClient.instance.client.get(_communityPath(partnerId, '/messages'));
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
      final res = await CommunityClient.instance.client.post(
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
      await CommunityClient.instance.client.post(_communityPath(partnerId, '/read'));
      return;
    }
    await DioClient.instance.client
        .post('/chat/messages/$partnerId/read');
  }

  Future<int> unreadCount() async {
    final res =
        await DioClient.instance.client.get('/chat/unread-count');
    final local = (res.data['count'] as num?)?.toInt() ?? 0;
    try {
      final shared = await CommunityClient.instance.client.get('/community/chat/unread-count');
      return local + ((shared.data['count'] as num?)?.toInt() ?? 0);
    } catch (_) {
      return local;
    }
  }
}

final chatRepoProvider = Provider<ChatRepository>((ref) {
  return ChatRepository();
});

final threadsProvider = FutureProvider.autoDispose<List<ChatThread>>((ref) async {
  return ref.watch(chatRepoProvider).getThreads();
});

final partnersProvider =
    FutureProvider.autoDispose<List<ChatPartner>>((ref) async {
  return ref.watch(chatRepoProvider).getPartners();
});

final classesProvider =
    FutureProvider.autoDispose<List<ChatClassroom>>((ref) async {
  return ref.watch(chatRepoProvider).getClasses();
});

final messagesProvider = FutureProvider.autoDispose
    .family<List<MessageModel>, String>((ref, partnerId) async {
  // Mark messages as read when opening
  await ref.read(chatRepoProvider).markRead(partnerId);
  return ref.watch(chatRepoProvider).getMessages(partnerId);
});

final unreadCountProvider = FutureProvider.autoDispose<int>((ref) async {
  return ref.watch(chatRepoProvider).unreadCount();
});

// Typing indicator state (per partner)
final typingStateProvider =
    StateProvider.family<bool, String>((ref, partnerId) => false);

// Online state (per partner)
final onlineStateProvider =
    StateProvider.family<bool, String>((ref, partnerId) => false);
