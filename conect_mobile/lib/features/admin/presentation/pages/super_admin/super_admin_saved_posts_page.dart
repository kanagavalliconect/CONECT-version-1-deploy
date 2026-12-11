import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/super_admin_theme.dart';

final savedPostsProvider =
    FutureProvider.autoDispose<List<dynamic>>((ref) async {
  final res = await DioClient.instance.client.get('/admin/feed/saved-posts');
  return res.data as List;
});

class SuperAdminSavedPostsPage extends ConsumerWidget {
  const SuperAdminSavedPostsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(savedPostsProvider);

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (saved) {
          if (saved.isEmpty)
            return const Center(child: Text('No saved posts found.'));
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: saved.length,
            itemBuilder: (_, i) {
              final s = saved[i];
              final p = s['post'];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.bookmark,
                              color: SuperAdminTheme.maroonPrimary, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            'Saved by ${s['savedBy']} (${s['savedByRole']})',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey),
                          ),
                          const Spacer(),
                          Text(
                            DateFormat('MMM dd')
                                .format(DateTime.parse(s['savedAt'])),
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                      const Divider(),
                      Text(p['title'] ?? 'Untitled',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15)),
                      const SizedBox(height: 4),
                      Text(p['content'],
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13)),
                      const SizedBox(height: 8),
                      Text('Author: ${p['authorName']} · ${p['schoolName']}',
                          style: const TextStyle(
                              fontSize: 11, color: Colors.blueGrey)),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
