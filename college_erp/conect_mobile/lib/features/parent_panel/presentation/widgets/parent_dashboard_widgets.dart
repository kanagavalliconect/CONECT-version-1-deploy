import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../chat/presentation/providers/chat_provider.dart';
import '../../data/parent_repository.dart';

/// Top navigation bar: Conect + Parent Panel · chat · bell · avatar (same as student).
class ParentTopBar extends StatelessWidget {
  final VoidCallback? onProfileTap;
  final VoidCallback? onChatTap;
  final String name;
  final String? avatarUrl;
  final Widget bell;

  const ParentTopBar({
    super.key,
    this.onProfileTap,
    this.onChatTap,
    required this.name,
    this.avatarUrl,
    required this.bell,
  });

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).take(2).toList();
    final s = parts.map((w) => w.isEmpty ? '' : w[0].toUpperCase()).join();
    return s.isEmpty ? 'P' : s;
  }

  @override
  Widget build(BuildContext context) {
    final hasUrl = avatarUrl != null && avatarUrl!.trim().isNotEmpty;
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Conect',
                  style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                      letterSpacing: -0.5)),
              Text('Parent Panel',
                  style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted)),
            ],
          ),
        ),
        ParentChatButton(onTap: onChatTap),
        const SizedBox(width: 4),
        bell,
        const SizedBox(width: 10),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onProfileTap,
            customBorder: const CircleBorder(),
            child: CircleAvatar(
              radius: 21,
              backgroundColor: AppColors.primary.withOpacity(0.12),
              backgroundImage: hasUrl ? NetworkImage(avatarUrl!) : null,
              child: hasUrl
                  ? null
                  : Text(_initials,
                      style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 15,
                          fontWeight: FontWeight.w900)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Child-scoped notification bell (uses the selected child's unread count).
class ParentNotificationsBell extends ConsumerStatefulWidget {
  final String? childId;
  final VoidCallback onTap;
  const ParentNotificationsBell({super.key, this.childId, required this.onTap});

  @override
  ConsumerState<ParentNotificationsBell> createState() =>
      _ParentNotificationsBellState();
}

class _ParentNotificationsBellState extends ConsumerState<ParentNotificationsBell> {
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ParentNotificationsBell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.childId != widget.childId) _load();
  }

  Future<void> _load() async {
    try {
      final c = await parentRepositoryProvider.unreadCount(childId: widget.childId);
      if (mounted) setState(() => _unread = c);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Notifications',
          icon: const Icon(Icons.notifications_none_rounded, color: AppColors.primary),
          onPressed: () async {
            widget.onTap();
            _load();
          },
        ),
        if (_unread > 0)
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
              child: Text(_unread > 99 ? '99+' : '$_unread',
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

/// Chat entry button for the parent header with a live unread badge.
/// Opens the parent's teacher conversations (`GET /chat/threads`).
class ParentChatButton extends ConsumerStatefulWidget {
  final VoidCallback? onTap;
  const ParentChatButton({super.key, this.onTap});

  @override
  ConsumerState<ParentChatButton> createState() => _ParentChatButtonState();
}

class _ParentChatButtonState extends ConsumerState<ParentChatButton> {
  @override
  void initState() {
    super.initState();
    // Warm the unread count so the badge is correct on first paint.
    Future.microtask(() => ref.invalidate(unreadCountProvider));
  }

  @override
  Widget build(BuildContext context) {
    final unread = ref.watch(unreadCountProvider).valueOrNull ?? 0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Messages',
          icon: const Icon(Icons.chat_bubble_outline_rounded,
              color: AppColors.primary),
          onPressed: () async {
            if (widget.onTap != null) {
              widget.onTap!();
            } else {
              Navigator.of(context).pushNamed('/chat');
            }
            ref.invalidate(unreadCountProvider);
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

/// Selectable child card (son / daughter) for the parent dashboard.
class ParentChildCard extends StatelessWidget {
  final String name;
  final String? relation;
  final String? college;
  final int attendancePercent;
  final int totalDue;
  final bool selected;
  final VoidCallback onTap;

  const ParentChildCard({
    super.key,
    required this.name,
    this.relation,
    this.college,
    required this.attendancePercent,
    required this.totalDue,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 170,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 2 : 1),
          boxShadow: selected
              ? [BoxShadow(color: AppColors.primary.withOpacity(0.25), blurRadius: 14, offset: const Offset(0, 6))]
              : [],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: selected
                      ? Colors.white.withOpacity(0.2)
                      : AppColors.primary.withOpacity(0.12),
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'C',
                    style: TextStyle(
                        color: selected ? Colors.white : AppColors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14),
                  ),
                ),
                const Spacer(),
                if (relation != null && relation!.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: selected
                          ? Colors.white.withOpacity(0.18)
                          : AppColors.purple.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(relation!,
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: selected ? Colors.white : AppColors.purple)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : AppColors.textPrimary)),
            if (college != null && college!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(college!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11,
                      color: selected
                          ? Colors.white.withOpacity(0.85)
                          : AppColors.textMuted)),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                _chip(Icons.fact_check_rounded, '$attendancePercent%', selected),
                const SizedBox(width: 8),
                _chip(Icons.account_balance_wallet_rounded, '₹$totalDue', selected),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String text, bool selected) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: selected
            ? Colors.white.withOpacity(0.18)
            : AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: selected ? Colors.white : AppColors.textMuted),
          const SizedBox(width: 3),
          Text(text,
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : AppColors.textPrimary)),
        ],
      ),
    );
  }
}

/// Maroon header card shown at the top of the parent Campus dashboard.
class ParentHeaderCard extends StatelessWidget {
  final String greeting;
  final String name;
  final String? college;
  final String? avatarUrl;
  final VoidCallback? onProfileTap;

  const ParentHeaderCard({
    super.key,
    required this.greeting,
    required this.name,
    this.college,
    this.avatarUrl,
    this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.25),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: onProfileTap,
            child: CircleAvatar(
              radius: 26,
              backgroundColor: Colors.white.withOpacity(0.2),
              backgroundImage:
                  (avatarUrl != null && avatarUrl!.isNotEmpty)
                      ? NetworkImage(avatarUrl!)
                      : null,
              child: (avatarUrl == null || avatarUrl!.isEmpty)
                  ? Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'P',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(greeting,
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.85), fontSize: 12.5)),
                const SizedBox(height: 2),
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800)),
                if (college != null && college!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(college!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.8), fontSize: 12)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact stat card (attendance / fees) for the parent dashboard.
class ParentStatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const ParentStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Module tile used in the parent Campus module grid.
class ParentModuleCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const ParentModuleCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const Spacer(),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
            const SizedBox(height: 2),
            Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }
}