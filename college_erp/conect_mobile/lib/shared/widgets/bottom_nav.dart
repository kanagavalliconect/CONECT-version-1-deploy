import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';

class ConectBottomNav extends ConsumerStatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const ConectBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  ConsumerState<ConectBottomNav> createState() => _ConectBottomNavState();
}

class _ConectBottomNavState extends ConsumerState<ConectBottomNav>
    with SingleTickerProviderStateMixin {

  late AnimationController _bounceController;

  static const _items = [
    _NavItem(
      icon: Icons.work_outline,
      activeIcon: Icons.work,
      label: 'Careers',
      color: Color(0xFF8B5CF6),
    ),
    _NavItem(
      icon: Icons.school_outlined,
      activeIcon: Icons.school,
      label: 'Campus',
      color: AppColors.primary,
    ),
    _NavItem(
      icon: Icons.event_outlined,
      activeIcon: Icons.event,
      label: 'Events',
      color: Color(0xFFF97316),
    ),
    _NavItem(
      icon: Icons.sports_esports_outlined,
      activeIcon: Icons.sports_esports,
      label: 'Games',
      color: Color(0xFF10B981),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
  }

  @override
  void didUpdateWidget(covariant ConectBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _bounceController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _bounceController.dispose();
    super.dispose();
  }

    @override
  Widget build(BuildContext context) {
    // ✅ Do not render bottom nav for Super Admin
    final user = ref.watch(authProvider).user;
    if (user?.role == 'SUPER_ADMIN') {
      return const SizedBox.shrink();
    }

    return Container(
      // ✅ Full-width, no rounded corners
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(


        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: List.generate(_items.length, (index) {
              final item = _items[index];
              final isActive = widget.currentIndex == index;
              return Expanded(
                child: _NavButton(
                  item: item,
                  isActive: isActive,
                  bounceAnimation: _bounceController,
                  onTap: () {
                    if (widget.currentIndex == index) {
                      HapticFeedback.mediumImpact();
                      return;
                    }
                    HapticFeedback.selectionClick();
                    widget.onTap(index);
                  },
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
class _NavButton extends StatelessWidget {
  final _NavItem item;
  final bool isActive;
  final AnimationController bounceAnimation;
  final VoidCallback onTap;

  const _NavButton({
    required this.item,
    required this.isActive,
    required this.bounceAnimation,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: bounceAnimation,
        builder: (context, child) {
          final t = bounceAnimation.value;
          final bounce = t == 0
              ? 0.0
              : (t < 0.5 ? -6 * (1 - t * 2) : 3 * (t - 0.5) * 2);
          return Transform.translate(
            offset: Offset(0, isActive ? bounce : 0),
            child: child,
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ✅ Active top indicator line
              AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                width: isActive ? 24 : 0,
                height: 3,
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: item.color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              AnimatedScale(
                scale: isActive ? 1.05 : 0.9,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) {
                    return ScaleTransition(scale: animation, child: child);
                  },
                  child: Icon(
                    isActive ? item.activeIcon : item.icon,
                    key: ValueKey(isActive),
                    size: 22,
                    color: isActive ? item.color : AppColors.textMuted,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                  color: isActive ? item.color : AppColors.textMuted,
                  letterSpacing: 0.2,
                ),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final Color color;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.color,
  });
}
