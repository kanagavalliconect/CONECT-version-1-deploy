import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http_parser/http_parser.dart';
import '../../../../core/network/dio_client.dart';

class ChatContact {
  final String id;
  final String name;
  final String role;
  final String? avatarUrl;
  final List<ChatClassOption> classes;
  final List<ChatChild> children;

  ChatContact({
    required this.id,
    required this.name,
    required this.role,
    this.avatarUrl,
    this.classes = const [],
    this.children = const [],
  });

  factory ChatContact.fromJson(Map<String, dynamic> json) {
    return ChatContact(
      id: json['communityId']?.toString() ?? json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unknown',
      role: json['role']?.toString() ?? 'STUDENT',
      avatarUrl: json['avatarUrl']?.toString(),
      classes: ((json['classes'] as List?) ?? [])
          .whereType<Map>()
          .map((item) =>
              ChatClassOption.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      children: ((json['children'] as List?) ?? [])
          .whereType<Map>()
          .map((item) => ChatChild.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
    );
  }
}

class ChatClassOption {
  final String id;
  final String label;

  const ChatClassOption({required this.id, required this.label});

  factory ChatClassOption.fromJson(Map<String, dynamic> json) =>
      ChatClassOption(
        id: json['id']?.toString() ?? '',
        label: json['label']?.toString() ??
            '${json['name'] ?? ''} - ${json['section'] ?? ''}',
      );
}

class ChatChild {
  final String name;
  final String classLabel;

  const ChatChild({required this.name, required this.classLabel});

  factory ChatChild.fromJson(Map<String, dynamic> json) => ChatChild(
        name: json['name']?.toString() ?? 'Student',
        classLabel: json['classLabel']?.toString() ?? 'Class not assigned',
      );
}

class ChatAttachment {
  final String url;
  final String name;
  final String mimeType;
  final int sizeBytes;
  final String resourceType;
  final String publicId;

  const ChatAttachment({
    required this.url,
    required this.name,
    required this.mimeType,
    required this.sizeBytes,
    required this.resourceType,
    required this.publicId,
  });

  factory ChatAttachment.fromJson(Map<String, dynamic> json) => ChatAttachment(
        url: json['url']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Attachment',
        mimeType: json['mimeType']?.toString() ?? '',
        sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
        resourceType: json['resourceType']?.toString() ?? '',
        publicId: json['publicId']?.toString() ?? '',
      );

  Map<String, dynamic> toJson() => {
        'url': url,
        'name': name,
        'mimeType': mimeType,
        'sizeBytes': sizeBytes,
        'resourceType': resourceType,
        'publicId': publicId,
      };
}

class ChatThread {
  final String partnerId;
  final String name;
  final String role;
  final String lastMessage;
  final DateTime lastMessageAt;
  final int unread;
  final List<ChatClassOption> classes;
  final List<ChatChild> children;

  ChatThread({
    required this.partnerId,
    required this.name,
    required this.role,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.unread,
    this.classes = const [],
    this.children = const [],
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
        classes: ((json['classes'] as List?) ?? [])
            .whereType<Map>()
            .map((item) =>
                ChatClassOption.fromJson(Map<String, dynamic>.from(item)))
            .toList(),
        children: ((json['children'] as List?) ?? [])
            .whereType<Map>()
            .map((item) => ChatChild.fromJson(Map<String, dynamic>.from(item)))
            .toList(),
      );
}

class MessageModel {
  final String id;
  final String senderId;
  final String receiverId;
  final String content;
  final DateTime createdAt;
  final DateTime? readAt;
  final List<ChatAttachment> attachments;

  MessageModel({
    required this.id,
    required this.senderId,
    required this.receiverId,
    required this.content,
    required this.createdAt,
    this.readAt,
    this.attachments = const [],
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
        attachments: ((json['attachments'] as List?) ?? [])
            .whereType<Map>()
            .map((item) =>
                ChatAttachment.fromJson(Map<String, dynamic>.from(item)))
            .toList(),
      );

  MessageModel copyWith({DateTime? readAt}) => MessageModel(
        id: id,
        senderId: senderId,
        receiverId: receiverId,
        content: content,
        createdAt: createdAt,
        readAt: readAt ?? this.readAt,
        attachments: attachments,
      );
}

class ChatRepository {
  bool _isCommunityMember(String id) =>
      id.startsWith('SCHOOL:') || id.startsWith('COLLEGE:');

  String _communityPath(String partnerId, String suffix) {
    final parts = partnerId.split(':');
    if (parts.length < 2 || !_isCommunityMember(partnerId)) {
      throw ArgumentError.value(
          partnerId, 'partnerId', 'Invalid community member key');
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
      final response =
          await DioClient.instance.client.get('/community/profiles');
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

  Future<List<ChatClassOption>> getClasses() async {
    final response = await DioClient.instance.client.get('/chat/classes');
    return ((response.data as List?) ?? [])
        .whereType<Map>()
        .map(
            (item) => ChatClassOption.fromJson(Map<String, dynamic>.from(item)))
        .where((item) => item.id.isNotEmpty)
        .toList();
  }

  Future<List<ChatThread>> getThreads() async {
    final res = await DioClient.instance.client.get('/chat/threads');
    final raw = (res.data as List?) ?? [];

    final local =
        raw.map((e) => ChatThread.fromJson(e as Map<String, dynamic>)).toList();
    try {
      final shared =
          await DioClient.instance.client.get('/community/chat/threads');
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
      final res = await DioClient.instance.client
          .get(_communityPath(partnerId, '/messages'));
      return ((res.data as List?) ?? [])
          .map(
              (e) => MessageModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    }
    final res =
        await DioClient.instance.client.get('/chat/messages/$partnerId');
    final raw = (res.data as List?) ?? [];

    return raw
        .map((e) => MessageModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<MessageModel> sendMessage(String partnerId, String content,
      {List<ChatAttachment> attachments = const []}) async {
    if (_isCommunityMember(partnerId)) {
      final res = await DioClient.instance.client.post(
        _communityPath(partnerId, '/messages'),
        data: {
          'content': content,
          'attachments': attachments.map((item) => item.toJson()).toList()
        },
      );
      return MessageModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    }
    final res = await DioClient.instance.client
        .post('/chat/messages/$partnerId', data: {
      'content': content,
      'attachments': attachments.map((item) => item.toJson()).toList(),
    });

    return MessageModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<ChatAttachment> uploadAttachment(
      String partnerId, PlatformFile file) async {
    final mediaType = _mediaType(file.extension);
    final MultipartFile multipart;
    if (kIsWeb) {
      final bytes = file.bytes;
      if (bytes == null)
        throw StateError('The selected file could not be read.');
      multipart = MultipartFile.fromBytes(
        bytes,
        filename: file.name,
        contentType: mediaType,
      );
    } else {
      final path = file.path;
      if (path == null)
        throw StateError('The selected file has no local path.');
      multipart = await MultipartFile.fromFile(
        path,
        filename: file.name,
        contentType: mediaType,
      );
    }
    final form = FormData.fromMap({
      'file': multipart,
    });
    final response = await DioClient.instance.client.post(
      '/chat/messages/$partnerId/attachments',
      data: form,
    );
    return ChatAttachment.fromJson(
        Map<String, dynamic>.from(response.data as Map));
  }

  MediaType? _mediaType(String? extension) {
    final ext = extension?.toLowerCase();
    if (ext == 'pdf') return MediaType('application', 'pdf');
    const images = {
      'jpg': 'jpeg',
      'jpeg': 'jpeg',
      'png': 'png',
      'gif': 'gif',
      'webp': 'webp',
      'heic': 'heic'
    };
    const videos = {
      'mp4': 'mp4',
      'mov': 'quicktime',
      'webm': 'webm',
      'avi': 'x-msvideo',
      'm4v': 'x-m4v',
      'mkv': 'x-matroska'
    };
    if (images.containsKey(ext)) return MediaType('image', images[ext]!);
    if (videos.containsKey(ext)) return MediaType('video', videos[ext]!);
    return null;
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
      final shared =
          await DioClient.instance.client.get('/community/chat/unread-count');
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

final chatClassesProvider =
    FutureProvider.autoDispose<List<ChatClassOption>>((ref) {
  return ref.watch(chatRepoProvider).getClasses();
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
