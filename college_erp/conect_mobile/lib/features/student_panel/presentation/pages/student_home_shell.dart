import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../careers/presentation/pages/careers_page.dart';
import '../../../careers/presentation/providers/careers_provider.dart';
import '../../../events/presentation/pages/events_page.dart';
import '../../../events/presentation/providers/events_provider.dart';
import '../../../feeds/presentation/pages/feeds_page.dart';
import '../../../games/presentation/pages/games_page.dart';
import '../widgets/student_bottom_nav.dart';
import 'student_dashboard_page.dart';
import '../../../auth/data/repositories/auth_repository.dart';
import '../../../auth/presentation/widgets/welcome_popup.dart';

/// Student application shell — ONE scaffold with the shared bottom navigation.
/// Tabs (fixed index, same as the teacher panel):
///   0 Feeds · 1 Careers · 2 Campus · 3 Events · 4 Games
///
/// The app opens on Feeds (index 0). Campus (index 2) shows the embedded
/// [StudentDashboardPage] with all module boxes. All state is preserved across
/// tab switches via [IndexedStack].
class StudentHomeShell extends ConsumerStatefulWidget {
  const StudentHomeShell({super.key});

  @override
  ConsumerState<StudentHomeShell> createState() => _StudentHomeShellState();
}

class _StudentHomeShellState extends ConsumerState<StudentHomeShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _showWelcomeIfNeeded();
  }

  Future<void> _showWelcomeIfNeeded() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    final shown = await ref.read(authRepositoryProvider).isWelcomeShown(user.role);
    if (shown) return;
    await Future.delayed(const Duration(milliseconds: 100));
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => WelcomePopup(
        role: user.role,
        name: user.name,
        collegeName: user.collegeName ?? 'your institution',
      ),
    ).then((_) {
      if (mounted) ref.read(authRepositoryProvider).markWelcomeShown(user.role);
    });
  }

  void _onTap(int i) {
    final cid = ref.read(authProvider).user?.collegeId;
    if (i == 1) ref.invalidate(careersProvider(cid));
    if (i == 3) ref.invalidate(eventsProvider(cid));
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final collegeId = ref.watch(authProvider).user?.collegeId;

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      body: SafeArea(
        child: IndexedStack(
          index: _tab,
          children: [
            const FeedsPage(embedded: true),
            CareersPage(collegeId: collegeId),
            const StudentDashboardPage(embedded: true),
            EventsPage(collegeId: collegeId),
            const GamesPage(),
          ],
        ),
      ),
      bottomNavigationBar: StudentBottomNav(current: _tab, onTap: _onTap),
    );
  }
}