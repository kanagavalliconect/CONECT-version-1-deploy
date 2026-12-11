import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../careers/presentation/pages/careers_page.dart';
import '../../../events/presentation/pages/events_page.dart';
import '../../../feeds/presentation/pages/feeds_page.dart';
import '../../../games/presentation/pages/games_page.dart';
import '../widgets/public_bottom_nav.dart';
import '../widgets/public_notifications.dart';

/// Public application shell — ONE scaffold with the shared bottom navigation.
/// Tabs (fixed index):
///   0 Feeds · 1 Careers · 2 Events · 3 Games
///
/// Public users are NOT linked to any college. The notifications bell (top bar
/// of the Feeds home) shows community warnings sent by the Super Admin.
class PublicHomeShell extends ConsumerStatefulWidget {
  const PublicHomeShell({super.key});

  @override
  ConsumerState<PublicHomeShell> createState() => _PublicHomeShellState();
}

class _PublicHomeShellState extends ConsumerState<PublicHomeShell> {
  int _tab = 0;

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  void _onTap(int i) {
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    // Public users have no college; content is global.
    const collegeId = null;

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      body: IndexedStack(
        index: _tab,
        children: [
          FeedsPage(
            embedded: true,
            topBarTrailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PublicNotificationsBell(onTap: () {}),
                IconButton(
                  tooltip: 'Sign out',
                  icon: const Icon(Icons.logout_rounded,
                      color: AppColors.primary),
                  onPressed: _logout,
                ),
              ],
            ),
          ),
          const CareersPage(collegeId: collegeId),
          const EventsPage(collegeId: collegeId),
          const GamesPage(),
        ],
      ),
      bottomNavigationBar: PublicBottomNav(current: _tab, onTap: _onTap),
    );
  }
}