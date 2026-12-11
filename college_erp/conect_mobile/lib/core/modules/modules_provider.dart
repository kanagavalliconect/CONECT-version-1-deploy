import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/dio_client.dart';

/// Enabled module keys for the current user's college (from `GET /me/modules`).
/// Used to gate module visibility in the teacher / student panels (e.g. Chat).
/// While loading or on error the set is empty, so gated entries stay hidden.
final modulesProvider = FutureProvider.autoDispose<Set<String>>((ref) async {
  final res = await DioClient.instance.client.get('/me/modules');
  final list = (res.data is Map ? res.data['modules'] as List? : null) ?? [];
  return list.map((e) => e.toString()).toSet();
});

/// Convenience: whether [key] is enabled for the current college.
bool moduleEnabled(AsyncValue<Set<String>> modules, String key) =>
    modules.valueOrNull?.contains(key) ?? false;