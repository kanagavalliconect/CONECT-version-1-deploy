import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../providers/games_provider.dart';
import '../widgets/chess_board.dart';
import '../widgets/quiz_game.dart';
import '../widgets/leaderboard_podium.dart';
import '../widgets/daily_challenge_screen.dart';
import 'arcade_hub_page.dart';

/// Maximum width of the dashboard content on tablets / desktop.
const double _maxContentWidth = 900;

class GamesPage extends ConsumerStatefulWidget {
  const GamesPage({super.key});
  @override
  ConsumerState<GamesPage> createState() => _GamesPageState();
}

class _GamesPageState extends ConsumerState<GamesPage> {
  String _selectedGame = 'hub';

  void _backToHub() => setState(() => _selectedGame = 'hub');

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final isHub = _selectedGame == 'hub';

    return Scaffold(
      backgroundColor: t.background,
      // Existing application drawer (unchanged).
      drawer: const AppDrawer(),
      // Exactly ONE AppBar, shown on the hub. The individual games
      // (chess / quiz / daily) keep their own full-screen layouts and
      // their existing onBack callbacks.
      appBar: isHub ? _buildAppBar(context, t) : null,
      body: isHub
          ? _buildHub(context)
          : SafeArea(
              bottom: false,
              child: _selectedGame == 'chess'
                  ? ChessBoardGame(onBack: _backToHub)
                  : _selectedGame == 'quiz'
                      ? QuizGame(onBack: _backToHub)
                      : DailyChallengeScreen(onBack: _backToHub),
            ),
    );
  }

  // ------------------------------------------------------
  // SINGLE APP BAR
  // ------------------------------------------------------

  PreferredSizeWidget _buildAppBar(BuildContext context, ThemeTokens t) {
    // Opened from another page -> back arrow.
    // Opened as a root / drawer destination -> menu icon.
    // Never both.
    final canGoBack = GoRouter.of(context).canPop();

    return AppBar(
      backgroundColor: t.primary,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      toolbarHeight: 64,
      titleSpacing: 0,
      leading: Builder(
        builder: (ctx) => IconButton(
          tooltip: canGoBack ? 'Back' : 'Open navigation menu',
          icon: Icon(
            canGoBack ? Icons.arrow_back_rounded : Icons.menu_rounded,
            color: Colors.white,
            size: 24,
          ),
          onPressed: () {
            HapticFeedback.selectionClick();
            if (canGoBack) {
              context.pop();
            } else {
              Scaffold.of(ctx).openDrawer();
            }
          },
        ),
      ),
      title: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Campus Brain Arena',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          SizedBox(height: 2),
          Text(
            'Test your mind · Earn points · Climb ranks',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Refresh',
          icon: const Icon(
            Icons.refresh_rounded,
            color: Colors.white,
            size: 22,
          ),
          onPressed: () {
            HapticFeedback.selectionClick();
            _refreshAll();
          },
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  void _refreshAll() {
    ref.invalidate(myStatsProvider);
    ref.invalidate(leaderboardProvider);
    ref.invalidate(dailyChallengeProvider);
  }

  // ------------------------------------------------------
  // HUB
  // ------------------------------------------------------

  Widget _buildHub(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final statsAsync = ref.watch(myStatsProvider);
    final leaderboardAsync = ref.watch(leaderboardProvider);
    final dailyAsync = ref.watch(dailyChallengeProvider);

    return RefreshIndicator(
      color: t.primary,
      backgroundColor: t.surface,
      onRefresh: () async => _refreshAll(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final hPad = width >= 700 ? 24.0 : 16.0;

          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(hPad, 20, hPad, 100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ─── STATISTICS ───
                      _sectionHeader(
                        t,
                        icon: Icons.insights_rounded,
                        title: 'Your Performance',
                        trailing: null,
                      ),
                      const SizedBox(height: 12),
                      statsAsync.when(
                        loading: () => _statsSkeleton(t),
                        error: (_, __) => _statsError(t),
                        data: (stats) => Row(
                          // No CrossAxisAlignment.stretch here: this Row sits
                          // inside a vertical scroll view (unbounded height),
                          // and stretch would force an infinite height.
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _statCard(
                                t,
                                label: 'Total Score',
                                value: '${stats.totalScore}',
                                icon: Icons.stars_rounded,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _statCard(
                                t,
                                label: 'Games Played',
                                value: '${stats.gamesPlayed}',
                                icon: Icons.sports_esports_rounded,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _statCard(
                                t,
                                label: 'Current Streak',
                                value: '${stats.streak}',
                                icon: Icons.local_fire_department_rounded,
                                highlight: stats.streak > 0,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // ─── GAME MODES ───
                      const SizedBox(height: 28),
                      _sectionHeader(
                        t,
                        icon: Icons.emoji_events_rounded,
                        title: 'Choose Your Challenge',
                        trailing: _pill(
                          t,
                          '4 GAMES',
                          background: t.primary.withOpacity(0.10),
                          foreground: t.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildGameGrid(t, width - hPad * 2, dailyAsync),

                      // ─── LEADERBOARD ───
                      const SizedBox(height: 28),
                      _sectionHeader(
                        t,
                        icon: Icons.leaderboard_rounded,
                        title: 'Top Players',
                        trailing: _pill(
                          t,
                          'THIS WEEK',
                          background: t.surface,
                          foreground: t.textMuted,
                          border: t.border,
                        ),
                      ),
                      const SizedBox(height: 12),
                      leaderboardAsync.when(
                        loading: () => SizedBox(
                          height: 200,
                          child: Center(
                            child: CircularProgressIndicator(color: t.primary),
                          ),
                        ),
                        error: (_, __) => _leaderboardError(t),
                        data: (entries) => LeaderboardPodium(entries: entries),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildGameGrid(
    ThemeTokens t,
    double availableWidth,
    AsyncValue<dynamic> dailyAsync,
  ) {
    const gap = 12.0;
    final twoColumns = availableWidth >= 640;
    final itemWidth =
        twoColumns ? (availableWidth - gap) / 2 : availableWidth;

    final cards = <Widget>[
      // Arcade Hub
      _GameCard(
        icon: Icons.sports_esports_rounded,
        title: 'Arcade Hub',
        subtitle: 'Snake, Math Sprint, Word Scramble & more',
        color: Colors.deepPurple,
        badge: 'NEW',
        actionLabel: 'Play',
        onTap: () {
          HapticFeedback.mediumImpact();
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ArcadeHubPage(
                onBack: () => Navigator.pop(context),
              ),
            ),
          );
        },
      ),
      // Chess
      _GameCard(
        icon: Icons.grid_on_rounded,
        title: 'Chess Puzzle',
        subtitle: 'Solve daily tactical challenges',
        color: t.primary,
        badge: 'STRATEGY',
        actionLabel: 'Play',
        onTap: () {
          HapticFeedback.mediumImpact();
          setState(() => _selectedGame = 'chess');
        },
      ),
      // Quiz
      _GameCard(
        icon: Icons.quiz_rounded,
        title: 'Quiz Challenge',
        subtitle: '5 questions · 60 seconds',
        color: t.accent,
        badge: 'QUICK',
        actionLabel: 'Play',
        onTap: () {
          HapticFeedback.mediumImpact();
          setState(() => _selectedGame = 'quiz');
        },
      ),
      // Daily
      dailyAsync.when(
        loading: () => _GameCard(
          icon: Icons.emoji_events_rounded,
          title: 'Daily Challenge',
          subtitle: 'Loading…',
          color: t.warning,
          badge: 'BONUS',
          actionLabel: 'Play',
          onTap: () {
            HapticFeedback.mediumImpact();
            setState(() => _selectedGame = 'daily');
          },
        ),
        error: (_, __) => _GameCard(
          icon: Icons.emoji_events_rounded,
          title: 'Daily Challenge',
          subtitle: 'Tap to open',
          color: t.warning,
          badge: 'BONUS',
          actionLabel: 'Play',
          onTap: () {
            HapticFeedback.mediumImpact();
            setState(() => _selectedGame = 'daily');
          },
        ),
        data: (challenge) {
          final solved = challenge?.solved ?? false;
          return _GameCard(
            icon: solved
                ? Icons.check_circle_rounded
                : Icons.emoji_events_rounded,
            title: 'Daily Challenge',
            subtitle: solved
                ? 'Completed · +${challenge!.pointsEarned} pts'
                : 'Bonus 500 pts · Resets midnight',
            color: solved ? t.success : t.warning,
            badge: solved ? 'DONE' : 'BONUS',
            actionLabel: solved ? 'View' : 'Play',
            onTap: () {
              HapticFeedback.mediumImpact();
              setState(() => _selectedGame = 'daily');
            },
          );
        },
      ),
    ];

    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: cards
          .map((card) => SizedBox(width: itemWidth, child: card))
          .toList(),
    );
  }

  // ------------------------------------------------------
  // SMALL BUILDING BLOCKS
  // ------------------------------------------------------

  Widget _sectionHeader(
    ThemeTokens t, {
    required IconData icon,
    required String title,
    required Widget? trailing,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: t.primary.withOpacity(0.09),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: t.primary, size: 18),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: t.textPrimary,
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing,
        ],
      ],
    );
  }

  Widget _pill(
    ThemeTokens t,
    String text, {
    required Color background,
    required Color foreground,
    Color? border,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: border != null ? Border.all(color: border) : null,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: foreground,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _statCard(
    ThemeTokens t, {
    required String label,
    required String value,
    required IconData icon,
    bool highlight = false,
  }) {
    final accent = highlight ? t.warning : t.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlight ? accent.withOpacity(0.55) : t.border,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accent.withOpacity(0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: accent, size: 18),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: t.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: t.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statsSkeleton(ThemeTokens t) {
    return Row(
      children: List.generate(3, (index) {
        return Expanded(
          child: Container(
            height: 112,
            margin: EdgeInsets.only(right: index == 2 ? 0 : 10),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: t.border),
            ),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: t.primary,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _statsError(ThemeTokens t) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: t.danger, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Unable to load your stats',
              style: TextStyle(
                color: t.textMuted,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: () => ref.invalidate(myStatsProvider),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Retry'),
            style: FilledButton.styleFrom(
              backgroundColor: t.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _leaderboardError(ThemeTokens t) {
    return Container(
      height: 200,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline_rounded, color: t.danger, size: 32),
            const SizedBox(height: 8),
            Text(
              'Failed to load leaderboard',
              style: TextStyle(color: t.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => ref.invalidate(leaderboardProvider),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
              style: FilledButton.styleFrom(
                backgroundColor: t.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                textStyle: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------
// GAME CARD (hover on desktop, ripple on touch)
// ------------------------------------------------------

class _GameCard extends ConsumerStatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final String badge;
  final String actionLabel;
  final VoidCallback onTap;

  const _GameCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.badge,
    required this.actionLabel,
    required this.onTap,
  });

  @override
  ConsumerState<_GameCard> createState() => _GameCardState();
}

class _GameCardState extends ConsumerState<_GameCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovering ? widget.color.withOpacity(0.6) : t.border,
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(_hovering ? 0.08 : 0.03),
              blurRadius: _hovering ? 14 : 8,
              offset: Offset(0, _hovering ? 5 : 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: widget.color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(widget.icon, color: widget.color, size: 26),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: t.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: widget.color.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                widget.badge,
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w900,
                                  color: widget.color,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: t.textMuted,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: widget.onTap,
                    icon: const Icon(Icons.play_arrow_rounded, size: 18),
                    label: Text(widget.actionLabel),
                    style: FilledButton.styleFrom(
                      backgroundColor: t.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      minimumSize: const Size(0, 38),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
