
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/social_user_model.dart';
import '../../data/repositories/social_chat_repository.dart';

final socialChatRepositoryProvider = Provider<SocialChatRepository>(
  (ref) => SocialChatRepository(),
);

final socialSearchProvider =
    StateNotifierProvider<SocialSearchNotifier, AsyncValue<List<SocialUserModel>>>(
  (ref) => SocialSearchNotifier(
    ref.read(socialChatRepositoryProvider),
  ),
);

class SocialSearchNotifier
    extends StateNotifier<AsyncValue<List<SocialUserModel>>> {
  final SocialChatRepository _repository;

  SocialSearchNotifier(this._repository)
      : super(const AsyncValue.data([]));

  Future<void> search(String query) async {
    final value = query.trim();

    if (value.isEmpty) {
      state = const AsyncValue.data([]);
      return;
    }

    state = const AsyncValue.loading();

    try {
      final users = await _repository.searchUsers(value);
      state = AsyncValue.data(users);
    } catch (error, stackTrace) {
      state = AsyncValue.error(error, stackTrace);
    }
  }

  void clear() {
    state = const AsyncValue.data([]);
  }
}
