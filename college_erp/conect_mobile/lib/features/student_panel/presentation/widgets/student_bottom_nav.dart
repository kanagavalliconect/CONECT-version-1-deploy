import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Student bottom navigation — 5 fixed tabs (same layout as the teacher panel).
/// Index mapping (fixed):
///   0 Feeds · 1 Careers · 2 Campus · 3 Events · 4 Games
/// The Campus tab (dashboard with all module boxes) uses a maroon background.
class StudentBottomNav extends StatelessWidget {
  final int current;
  final ValueChanged<int> onTap;
  const StudentBottomNav({
    super.key,
    required this.current,
    required this.onTap,
  });

  static const _items = [
    (label: 'Feeds', icon: Icons.dynamic_feed_rounded),
    (label: 'Careers', icon: Icons.work_outline_rounded),
    (label: 'Campus', icon: Icons.school_rounded),
    (label: 'Events', icon: Icons.event_available_rounded),
    (label: 'Games', icon: Icons.sports_esports_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surfaceAlt,
      child: SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: List.generate(_items.length, (i) {
              final item = _items[i];
              final active = current == i;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: active ? AppColors.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.icon,
                          size: 22,
                          color: active ? Colors.white : AppColors.textMuted,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                active ? FontWeight.w800 : FontWeight.w600,
                            color: active ? Colors.white : AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}