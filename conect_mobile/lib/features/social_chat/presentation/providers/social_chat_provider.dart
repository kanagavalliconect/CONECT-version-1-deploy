
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/social_message_model.dart';
import '../../data/models/social_thread_model.dart';
import '../../data/repositories/social_chat_repository.dart';
import 'social_search_provider.dart';

final socialThreadsProvider =
    StateNotifierProvider<SocialThreadsNotifier,
        AsyncValue<List<SocialThreadModel>>>(
  (ref) => SocialThreadsNotifier(
    ref.read(socialChatRepositoryProvider),
  ),
);

class SocialThreadsNotifier
    extends StateNotifier<AsyncValue<List<SocialThreadModel>>> {
  final SocialChatRepository _repository;

  SocialThreadsNotifier(this._repository)
      : super(const AsyncValue.loading());

  Future<void> loadThreads() async {
    state = const AsyncValue.loading();

    try {
      final threads = await _repository.getThreads();
      state = AsyncValue.data(threads);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> refresh() => loadThreads();
}

final socialMessagesProvider = StateNotifierProvider.family<
    SocialMessagesNotifier,
    AsyncValue<List<SocialMessageModel>>,
    String>(
  (ref, partnerId) => SocialMessagesNotifier(
    ref.read(socialChatRepositoryProvider),
    partnerId,
  ),
);

class SocialMessagesNotifier
    extends StateNotifier<AsyncValue<List<SocialMessageModel>>> {
  final SocialChatRepository _repository;
  final String partnerId;

  SocialMessagesNotifier(this._repository, this.partnerId)
      : super(const AsyncValue.loading());

  Future<void> loadMessages() async {
    try {
      final messages = await _repository.getMessages(partnerId);
      state = AsyncValue.data(_sortMessages(messages));
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  Future<void> sendMessage(String content) async {
    final value = content.trim();
    if (value.isEmpty) return;

    try {
      final message = await _repository.sendMessage(
        partnerId: partnerId,
        content: value,
      );

      addMessage(message);
    } catch (error, stackTrace) {
      // Preserve already loaded messages if sending fails.
      final currentMessages = state.valueOrNull ?? [];
      state = AsyncValue.data(currentMessages);
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  /// Adds a message received from the API or Socket.IO.
  /// Duplicate message IDs are ignored.
  void addMessage(SocialMessageModel message) {
    final currentMessages = state.valueOrNull ?? [];

    if (currentMessages.any((item) => item.id == message.id)) {
      return;
    }

    state = AsyncValue.data(
      _sortMessages([...currentMessages, message]),
    );
  }

  /// Updates outgoing messages after the other user reads them.
  void markOutgoingMessagesRead(DateTime readAt) {
    final currentMessages = state.valueOrNull;
    if (currentMessages == null) return;

    final updatedMessages = currentMessages.map((message) {
      if (message.receiverId == partnerId && message.readAt == null) {
        return SocialMessageModel(
          id: message.id,
          conversationId: message.conversationId,
          senderId: message.senderId,
          receiverId: message.receiverId,
          content: message.content,
          createdAt: message.createdAt,
          readAt: readAt,
          sender: message.sender,
        );
      }

      return message;
    }).toList();

    state = AsyncValue.data(updatedMessages);
  }

  List<SocialMessageModel> _sortMessages(
    List<SocialMessageModel> messages,
  ) {
    final sorted = [...messages];

    sorted.sort(
      (a, b) => a.createdAt.compareTo(b.createdAt),
    );

    return sorted;
  }

  Future<void> markRead() async {
    await _repository.markRead(partnerId);
  }
}
