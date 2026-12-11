import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../features/auth/presentation/providers/auth_provider.dart';

class ShellPage extends ConsumerWidget {
  final StatefulNavigationShell shell;
  const ShellPage({super.key, required this.shell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showFeed = ref.watch(authProvider).hasModule('feed');

    return Scaffold(
      body: shell,
      extendBody: true,
      bottomNavigationBar: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        height: 70,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(35),
          border: Border.all(color: AppColors.border, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withOpacity(0.08),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            // ── Left nav items ──
            if (showFeed) ...[
              _navItem(context, 0, 0, Icons.layers, 'Feeds'),
              _navItem(context, 1, 1, Icons.work_outline_rounded, 'Careers'),
            ] else ...[
              _navItem(context, 0, 1, Icons.work_outline_rounded, 'Careers'),
            ],

            // Center Floating "My Campus" Button → branch 2 (campus)
            Expanded(
              child: GestureDetector(
                onTap: () => shell.goBranch(2, initialLocation: 2 == shell.currentIndex),
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(25),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withOpacity(0.4),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.school, color: Colors.white, size: 20),
                        SizedBox(width: 6),
                        Text('My Campus', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // ── Right nav items ──
            _navItem(context, showFeed ? 2 : 1, showFeed ? 3 : 1, Icons.calendar_month_outlined, 'Events'),
            _navItem(context, showFeed ? 3 : 2, showFeed ? 4 : 2, Icons.sports_esports_outlined, 'Games'),
          ],
        ),
      ),
    );
  }

  Widget _navItem(BuildContext context, int visualIndex, int branchIndex, IconData icon, String label) {
    final active = shell.currentIndex == branchIndex;
    return Expanded(
      child: InkWell(
        onTap: () => shell.goBranch(branchIndex, initialLocation: branchIndex == shell.currentIndex),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: active ? AppColors.primary : AppColors.textMuted, size: 22),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: active ? AppColors.primary : AppColors.textMuted,
                  fontSize: 10,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
