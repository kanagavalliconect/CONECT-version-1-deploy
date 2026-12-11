import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/public_repository.dart';

/// Live unread badge over a bell icon. Opens the public notifications page.
/// Refreshes periodically so a newly-arrived notification updates the badge.
class PublicNotificationsBell extends ConsumerStatefulWidget {
  final VoidCallback onTap;
  const PublicNotificationsBell({super.key, required this.onTap});

  @override
  ConsumerState<PublicNotificationsBell> createState() =>
      _PublicNotificationsBellState();
}

class _PublicNotificationsBellState
    extends ConsumerState<PublicNotificationsBell> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      ref.invalidate(publicUnreadProvider);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(publicUnreadProvider).valueOrNull ?? 0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Notifications',
          icon: const Icon(Icons.notifications_none_rounded,
              color: AppColors.primary),
          onPressed: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const PublicNotificationsPage(),
              ),
            );
            ref.invalidate(publicUnreadProvider);
          },
        ),
        if (unread > 0)
          Positioned(
            right: 6,
            top: 6,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFE5383B),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surface, width: 1.5),
              ),
              child: Text(unread > 99 ? '99+' : '$unread',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w800)),
            ),
          ),
      ],
    );
  }
}

/// Simple list of the public user's notifications (e.g. community warnings).
class PublicNotificationsPage extends ConsumerStatefulWidget {
  const PublicNotificationsPage({super.key});

  @override
  ConsumerState<PublicNotificationsPage> createState() =>
      _PublicNotificationsPageState();
}

class _PublicNotificationsPageState
    extends ConsumerState<PublicNotificationsPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = publicRepositoryProvider.notifications();
  }

  Future<void> _refresh() async {
    setState(() {
      _future = publicRepositoryProvider.notifications();
    });
    await _future;
  }

  Future<void> _markAll() async {
    await publicRepositoryProvider.markAllRead();
    ref.invalidate(publicUnreadProvider);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        title: const Text('Notifications',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        actions: [
          IconButton(
            tooltip: 'Mark all read',
            icon: const Icon(Icons.done_all_rounded),
            onPressed: _markAll,
          ),
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          }
          final items = snapshot.data ?? const [];
          if (items.isEmpty) {
            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _refresh,
              child: ListView(
                children: const [
                  SizedBox(height: 140),
                  Icon(Icons.notifications_none_rounded,
                      size: 48, color: AppColors.textMuted),
                  SizedBox(height: 12),
                  Center(
                    child: Text('No notifications',
                        style: TextStyle(
                            color: AppColors.textMuted, fontSize: 14)),
                  ),
                ],
              ),
            );
          }
          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _refresh,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final n = items[i];
                final read = n['isRead'] == true;
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: read
                      ? null
                      : () async {
                          await publicRepositoryProvider
                              .markRead(n['id'].toString());
                          ref.invalidate(publicUnreadProvider);
                          await _refresh();
                        },
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: read ? AppColors.surface : AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: read
                            ? AppColors.border
                            : AppColors.primary.withOpacity(0.4),
                        width: read ? 1 : 1.5,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.danger.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.warning_amber_rounded,
                              color: AppColors.danger, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(n['title']?.toString() ?? 'Notification',
                                  style: TextStyle(
                                      fontSize: 14,
                                      fontWeight:
                                          read ? FontWeight.w700 : FontWeight.w800,
                                      color: AppColors.textPrimary)),
                              const SizedBox(height: 4),
                              Text(n['message']?.toString() ?? '',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textMuted,
                                      height: 1.35)),
                            ],
                          ),
                        ),
                        if (!read)
                          Container(
                            margin: const EdgeInsets.only(left: 8, top: 2),
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              color: AppColors.danger,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}