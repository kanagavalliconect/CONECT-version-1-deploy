import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../providers/games_provider.dart';
import '../widgets/chess_board.dart';
import '../widgets/quiz_game.dart';
import '../widgets/leaderboard_podium.dart';
import '../widgets/daily_challenge_screen.dart';

class GamesPage extends ConsumerStatefulWidget {
  const GamesPage({super.key});
  @override
  ConsumerState<GamesPage> createState() => _GamesPageState();
}

class _GamesPageState extends ConsumerState<GamesPage> {
  String _selectedGame = 'hub';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: const AppDrawer(),
      body: SafeArea(
        bottom: false,
        child: _selectedGame == 'hub'
            ? _buildHub(context)
            : _selectedGame == 'chess'
                ? ChessBoardGame(
                    onBack: () => setState(() => _selectedGame = 'hub'),
                  )
                : _selectedGame == 'quiz'
                    ? QuizGame(
                        onBack: () => setState(() => _selectedGame = 'hub'),
                      )
                    : DailyChallengeScreen(
                        onBack: () => setState(() => _selectedGame = 'hub'),
                      ),
      ),
    );
  }

  Widget _buildHub(BuildContext context) {
    final statsAsync = ref.watch(myStatsProvider);
    final leaderboardAsync = ref.watch(leaderboardProvider);
    final dailyAsync = ref.watch(dailyChallengeProvider);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        ref.invalidate(myStatsProvider);
        ref.invalidate(leaderboardProvider);
        ref.invalidate(dailyChallengeProvider);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ─── HERO HEADER ───
            Container(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(32)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.25),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Builder(
                        builder: (ctx) => GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            Scaffold.of(ctx).openDrawer();
                          },
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.menu_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Campus Brain Arena',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Test your mind · Earn points · Climb ranks',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  statsAsync.when(
                    loading: () => const SizedBox(
                      height: 100,
                      child: Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    ),
                    error: (_, __) => const SizedBox(height: 100),
                    data: (stats) {
                      final streakActive = stats.streak > 0;
                      return Row(
                        children: [
                          _statCard(
                            'Total Score',
                            '${stats.totalScore}',
                            Icons.stars_rounded,
                          ),
                          const SizedBox(width: 10),
                          _statCard(
                            'Games',
                            '${stats.gamesPlayed}',
                            Icons.sports_esports_rounded,
                          ),
                          const SizedBox(width: 10),
                          _statCard(
                            'Streak',
                            '${stats.streak}',
                            Icons.local_fire_department_rounded,
                            highlight: streakActive,
                            suffix: streakActive ? '🔥' : '',
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),

            // ─── GAME MODES ───
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
              child: Row(
                children: [
                  const Text(
                    'Choose Your Challenge',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      '3 GAMES',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  _gameModeCard(
                    icon: Icons.grid_on_rounded,
                    title: 'Chess Puzzle',
                    subtitle: 'Solve daily tactical challenges',
                    color: AppColors.primary,
                    badge: 'STRATEGY',
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      setState(() => _selectedGame = 'chess');
                    },
                  ),
                  const SizedBox(height: 12),
                  _gameModeCard(
                    icon: Icons.quiz_rounded,
                    title: 'Quiz Challenge',
                    subtitle: '5 questions · 60 seconds',
                    color: AppColors.accent,
                    badge: 'QUICK',
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      setState(() => _selectedGame = 'quiz');
                    },
                  ),
                  const SizedBox(height: 12),

                                    // Daily Challenge — always tappable
                  dailyAsync.when(
                    loading: () => _gameModeCard(
                      icon: Icons.emoji_events_rounded,
                      title: 'Daily Challenge',
                      subtitle: 'Loading…',
                      color: AppColors.warning,
                      badge: 'BONUS',
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        setState(() => _selectedGame = 'daily');
                      },
                    ),
                    error: (_, __) => _gameModeCard(
                      icon: Icons.emoji_events_rounded,
                      title: 'Daily Challenge',
                      subtitle: 'Tap to open',
                      color: AppColors.warning,
                      badge: 'BONUS',
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        setState(() => _selectedGame = 'daily');
                      },
                    ),
                    data: (challenge) {
                      final solved = challenge?.solved ?? false;
                      return _gameModeCard(
                        icon: Icons.emoji_events_rounded,
                        title: 'Daily Challenge',
                        subtitle: solved
                            ? '✅ Completed · +${challenge!.pointsEarned} pts'
                            : 'Bonus 500 pts · Resets midnight',
                        color: AppColors.warning,
                        badge: solved ? 'DONE' : 'BONUS',
                        onTap: () {
                          HapticFeedback.mediumImpact();
                          setState(() => _selectedGame = 'daily');
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
            // ─── LEADERBOARD ───
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 12),
              child: Row(
                children: [
                  const Text(
                    'Top Players',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Text(
                      'THIS WEEK',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: leaderboardAsync.when(
                loading: () => const SizedBox(
                  height: 200,
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                ),
                error: (_, __) => SizedBox(
                  height: 200,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: AppColors.danger,
                          size: 32,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Failed to load leaderboard',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () =>
                              ref.invalidate(leaderboardProvider),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (entries) => LeaderboardPodium(entries: entries),
              ),
            ),

            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  Widget _statCard(
    String label,
    String value,
    IconData icon, {
    bool highlight = false,
    String suffix = '',
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(highlight ? 0.22 : 0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withOpacity(highlight ? 0.4 : 0.15),
            width: highlight ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              color: Colors.white.withOpacity(highlight ? 1 : 0.7),
              size: 18,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Flexible(
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (suffix.isNotEmpty) ...[
                  const SizedBox(width: 2),
                  Text(
                    suffix,
                    style: const TextStyle(fontSize: 14),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.7),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gameModeCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required String badge,
    required VoidCallback onTap,
    bool locked = false,
  }) {
    return GestureDetector(
      onTap: () {
        if (locked) {
          HapticFeedback.selectionClick();
          _showComingSoon();
        } else {
          onTap();
        }
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: color.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            color: color,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              locked ? Icons.lock_rounded : Icons.arrow_forward_ios_rounded,
              color: locked ? AppColors.textMuted : AppColors.primary,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }

  void _showComingSoon() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Game coming soon!'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}