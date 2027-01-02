import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/notification_model.dart';
import '../providers/notification_provider.dart';

class NotificationBell extends ConsumerWidget {
  final Color? iconColor;
  final Color? buttonColor;

  const NotificationBell({
    super.key,
    this.iconColor,
    this.buttonColor,
  });

  Future<void> _openNotifications(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final pageContext = context;
    final router = GoRouter.of(context);
    ref.invalidate(notificationsProvider);
    ref.invalidate(unreadNotificationCountProvider);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Consumer(
          builder: (context, sheetRef, child) {
            final t = sheetRef.watch(themeTokensProvider);
            final notificationsAsync = sheetRef.watch(notificationsProvider);

            return Container(
              height: MediaQuery.of(context).size.height * 0.72,
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: t.border,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Notifications',
                            style: TextStyle(
                              color: t.textPrimary,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            try {
                              await sheetRef
                                  .read(notificationRepositoryProvider)
                                  .markAllAsRead();

                              sheetRef.invalidate(notificationsProvider);
                              sheetRef.invalidate(
                                unreadNotificationCountProvider,
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'All notifications marked as read.',
                                    ),
                                  ),
                                );
                              }
                            } catch (e) {
                              debugPrint(
                                  'Could not mark all notifications as read: $e');
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Could not mark notifications as read.',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                          child: const Text('Mark all read'),
                        ),
                      ],
                    ),
                  ),
                  Divider(color: t.border, height: 1),
                  Expanded(
                    child: notificationsAsync.when(
                      loading: () => Center(
                        child: CircularProgressIndicator(
                          color: t.primary,
                        ),
                      ),
                      error: (error, stack) => Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 36,
                            ),
                            const SizedBox(height: 10),
                            const Text('Unable to load notifications'),
                            TextButton(
                              onPressed: () {
                                sheetRef.invalidate(notificationsProvider);
                              },
                              child: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                      data: (notifications) {
                        if (notifications.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.notifications_none_rounded,
                                  size: 52,
                                  color: t.textMuted,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'You are all caught up!',
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'New notifications will appear here.',
                                  style: TextStyle(
                                    color: t.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: notifications.length,
                          separatorBuilder: (_, __) => Divider(
                            height: 1,
                            color: t.border.withOpacity(0.5),
                          ),
                          itemBuilder: (context, index) {
                            final notification = notifications[index];

                            return Material(
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(14),
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 6,
                                ),
                                leading: CircleAvatar(
                                  radius: 23,
                                  backgroundColor: t.primary.withOpacity(0.12),
                                  backgroundImage:
                                      notification.actorAvatarUrl != null &&
                                              notification
                                                  .actorAvatarUrl!.isNotEmpty
                                          ? NetworkImage(
                                              notification.actorAvatarUrl!,
                                            )
                                          : null,
                                  child: notification.actorAvatarUrl == null ||
                                          notification.actorAvatarUrl!.isEmpty
                                      ? Icon(
                                          notification.type == 'FOLLOW'
                                              ? Icons.person_add_alt_1_rounded
                                              : Icons.notifications_rounded,
                                          color: t.primary,
                                        )
                                      : null,
                                ),
                                title: Text(
                                  notification.title,
                                  style: TextStyle(
                                    color: t.textPrimary,
                                    fontWeight: notification.isRead
                                        ? FontWeight.w600
                                        : FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    notification.message,
                                    style: TextStyle(
                                      color: t.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                trailing: notification.isRead
                                    ? null
                                    : Container(
                                        width: 9,
                                        height: 9,
                                        decoration: BoxDecoration(
                                          color: t.primary,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                onTap: () async {
                                  final role =
                                      sheetRef.read(authProvider).user?.role;
                                  final destination = _destinationFor(
                                    notification,
                                    role,
                                  );
                                  var markReadFailed = false;

                                  if (!notification.isRead) {
                                    try {
                                      await sheetRef
                                          .read(notificationRepositoryProvider)
                                          .markAsRead(notification.id);

                                      sheetRef
                                          .invalidate(notificationsProvider);
                                      sheetRef.invalidate(
                                        unreadNotificationCountProvider,
                                      );
                                    } catch (error) {
                                      markReadFailed = true;
                                      debugPrint(
                                        'Could not mark notification as read: $error',
                                      );
                                    }
                                  }

                                  if (!sheetContext.mounted) return;
                                  Navigator.of(sheetContext).pop();

                                  if (destination != null) {
                                    router.go(destination);
                                  }

                                  if (markReadFailed && pageContext.mounted) {
                                    ScaffoldMessenger.of(pageContext)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Could not mark notification as read.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    ref.invalidate(notificationsProvider);
    ref.invalidate(unreadNotificationCountProvider);
  }

  String? _destinationFor(
    NotificationModel notification,
    String? role,
  ) {
    switch (notification.entityType?.toUpperCase()) {
      case 'SCHOLARSHIP':
        return '/scholarships';
      case 'VISITORPASS':
      case 'VISITORSECURITYINCIDENT':
        return '/visitor-passes';
      case 'DISCIPLINE':
        return switch (role?.toUpperCase()) {
          'PARENT' => '/parent/discipline',
          'STUDENT' || 'COLLEGE_STUDENT' => '/student/discipline',
          'TEACHER' || 'COLLEGE_FACULTY' => '/teacher/discipline',
          'ADMIN' || 'COLLEGE_ADMIN' => '/admin/discipline',
          _ => null,
        };
      case 'USER':
        final userId = notification.entityId;
        if (userId == null || userId.isEmpty) return null;
        return '/profile/${Uri.encodeComponent(userId)}';
      case 'CHAT':
        final chatUserId = notification.entityId;
        if (chatUserId == null || chatUserId.isEmpty) return null;
        return '/chat/' + Uri.encodeComponent(chatUserId);
      case 'SOCIAL_CHAT':
        final socialUserId = notification.entityId;
        if (socialUserId == null || socialUserId.isEmpty) return null;
        return '/social-chat/' + Uri.encodeComponent(socialUserId);
      case 'ANNOUNCEMENT':
        return '/announcements';
      case 'INSTITUTION_SUBSCRIPTION':
        final institutionId = notification.entityId;
        if (role?.toUpperCase() != 'SUPER_ADMIN' ||
            institutionId == null ||
            institutionId.isEmpty) return null;
        return '/admin/schools/${Uri.encodeComponent(institutionId)}';
      case 'FEED_ANNOUNCEMENT':
        return '/feeds';
      case 'VIRTUALCLASSROOM':
        return '/virtual-classroom';
      case 'HOMEWORK':
        return switch (role?.toUpperCase()) {
          'PARENT' || 'STUDENT' => '/homework',
          'TEACHER' => '/teacher/homework',
          'ADMIN' => '/admin/homework',
          _ => null,
        };
      default:
        if (notification.type.toUpperCase().startsWith('DISCIPLINE')) {
          return switch (role?.toUpperCase()) {
            'PARENT' => '/parent/discipline',
            'STUDENT' || 'COLLEGE_STUDENT' => '/student/discipline',
            'TEACHER' || 'COLLEGE_FACULTY' => '/teacher/discipline',
            'ADMIN' || 'COLLEGE_ADMIN' => '/admin/discipline',
            _ => null,
          };
        }
        return null;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final unreadAsync = ref.watch(unreadNotificationCountProvider);
    final cardBorder = Color.lerp(t.border, t.surface, 0.45) ?? t.border;
    final resolvedButtonColor = buttonColor ?? t.surface;
    final resolvedIconColor = iconColor ?? t.textPrimary;

    final unreadCount = unreadAsync.valueOrNull ?? 0;

    return Material(
      color: resolvedButtonColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: resolvedButtonColor == Colors.transparent
              ? Colors.transparent
              : cardBorder,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openNotifications(context, ref),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.notifications_none_rounded,
                color: resolvedIconColor,
                size: 22,
              ),
              if (unreadCount > 0)
                Positioned(
                  right: 5,
                  top: 4,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 17,
                      minHeight: 17,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: t.danger,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      unreadCount > 99 ? '99+' : '$unreadCount',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
