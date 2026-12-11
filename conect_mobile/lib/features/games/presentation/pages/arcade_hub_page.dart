import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
// ⬇️ REPLACE filename with the EXACT one from feed_page.dart
import '../../../../core/theme/theme_tokens.dart';

import 'arcade_games/snake_game.dart';
import 'arcade_games/math_sprint_game.dart';
import 'arcade_games/science_quiz_game.dart';
import 'arcade_games/word_scramble_game.dart';
import 'arcade_games/number_builder_game.dart';
import 'arcade_games/elements_match_game.dart';

class ArcadeHubPage extends ConsumerWidget {
  final VoidCallback onBack;
  const ArcadeHubPage({super.key, required this.onBack});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider); // ✅ theme tokens

    // ✅ Game accent colours now come from theme tokens
    final games = [
      _GameItem('Snake', Icons.gesture, t.success, 'Eat apples, grow longer.'),
      _GameItem('Math Sprint', Icons.calculate, t.accent,
          'Solve math against the clock.'),
      _GameItem('Science Quiz', Icons.science, t.purple,
          'Test your science knowledge.'),
      _GameItem('Word Scramble', Icons.text_fields, t.orange,
          'Unscramble the letters fast.'),
      _GameItem('Elements Match', Icons.extension, t.danger,
          'Match chemical elements.'),
      _GameItem('Number Builder', Icons.numbers, t.primary,
          'Build the target number.'),
    ];

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        title: Text(
          'Arcade Hub',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: t.textOnPrimary, // ✅ white in dark
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: t.textOnPrimary),
          onPressed: onBack,
        ),
        backgroundColor: t.primary,
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(20),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 0.78,
        ),
        itemCount: games.length,
        itemBuilder: (context, index) {
          final g = games[index];
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => _GameWrapper(game: g),
                ),
              );
            },
            child: Container(
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: t.border),
                boxShadow: [
                  BoxShadow(
                    color: g.color.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: g.color.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(g.icon, color: g.color, size: 28),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      g.title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: t.textPrimary, // ✅ white in dark
                      ),
                    ),
                    const SizedBox(height: 4),
                    Flexible(
                      child: Text(
                        g.desc,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: t.textMuted, // ✅ muted from theme
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GameItem {
  final String title;
  final IconData icon;
  final Color color;
  final String desc;
  _GameItem(this.title, this.icon, this.color, this.desc);
}

// Wrapper to handle the score submission and leaderboard display
class _GameWrapper extends ConsumerStatefulWidget {
  final dynamic game;
  const _GameWrapper({required this.game});

  @override
  ConsumerState<_GameWrapper> createState() => _GameWrapperState();
}

class _GameWrapperState extends ConsumerState<_GameWrapper> {
  bool _loading = true;
  List<dynamic> _leaderboard = [];
  bool _gameFinished = false;
  int _finalScore = 0;

  @override
  void initState() {
    super.initState();
    _fetchLeaderboard();
  }

  String get _apiKey {
    final key = widget.game.title.toString().toUpperCase();
    if (key.contains('SNAKE')) return 'SNAKE';
    if (key.contains('MATH')) return 'MATH_SPRINT';
    if (key.contains('SCIENCE')) return 'SCIENCE_QUIZ';
    if (key.contains('WORD')) return 'WORD_SCRAMBLE';
    if (key.contains('ELEMENT')) return 'ELEMENTS_MATCH';
    return 'NUMBER_BUILDER';
  }

  Future<void> _fetchLeaderboard() async {
    try {
      final res = await DioClient.instance.client
          .get('/games/arcade/leaderboard/$_apiKey');
      if (!mounted) return;
      setState(() {
        _leaderboard = res.data as List;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitScore(int score) async {
    setState(() {
      _gameFinished = true;
      _finalScore = score;
    });
    try {
      await DioClient.instance.client.post('/games/arcade/submit', data: {
        'gameType': _apiKey,
        'score': score,
      });
      _fetchLeaderboard();
    } catch (e) {
      // Handle silently
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider); // ✅ theme tokens
    final gameColor = widget.game.color as Color;
    final gameTitle = widget.game.title as String;

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        title: Text(
          gameTitle,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: t.textOnPrimary, // ✅ white in dark
          ),
        ),
        backgroundColor: t.primary,
        foregroundColor: t.textOnPrimary,
      ),
      body: Column(
        children: [
          // ─── THE GAME AREA ───
          Expanded(
            flex: 3,
            child: _buildGameLogic(gameTitle),
          ),

          // ─── GLOBAL LEADERBOARD ───
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.35,
            child: Container(
              decoration: BoxDecoration(
                color: t.surface, // ✅ themed panel
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 10,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      '🏆 Global Top Players',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: t.textPrimary, // ✅ white in dark
                      ),
                    ),
                  ),
                  if (_loading)
                    Expanded(
                      child: Center(
                        child: CircularProgressIndicator(color: t.primary),
                      ),
                    )
                  else if (_leaderboard.isEmpty)
                    Expanded(
                      child: Center(
                        child: Text(
                          'No scores yet. Be the first!',
                          style: TextStyle(color: t.textMuted),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _leaderboard.length,
                        itemBuilder: (ctx, i) {
                          final entry = _leaderboard[i];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: t.primary.withOpacity(0.1),
                              child: Text(
                                '${entry['rank']}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: t.primary,
                                ),
                              ),
                            ),
                            title: Text(
                              entry['name']?.toString() ?? 'Unknown',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: t.textPrimary, // ✅ white in dark
                              ),
                            ),
                            subtitle: Text(
                              entry['schoolName']?.toString() ?? '',
                              style: TextStyle(
                                fontSize: 11,
                                color: t.textMuted,
                              ),
                            ),
                            trailing: Text(
                              '${entry['highScore']}',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                color: gameColor, // per-game accent
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGameLogic(String title) {
    if (title.contains('Snake')) {
      return SnakeGame(onScore: _submitScore);
    }
    if (title.contains('Math')) {
      return MathSprintGame(onScore: _submitScore);
    }
    if (title.contains('Science')) {
      return ScienceQuizGame(onScore: _submitScore);
    }
    if (title.contains('Word')) {
      return WordScrambleGame(onScore: _submitScore);
    }
    if (title.contains('Number')) {
      return NumberBuilderGame(onScore: _submitScore);
    }
    if (title.contains('Element')) {
      return ElementsMatchGame(onScore: _submitScore);
    }
    final t = ref.read(themeTokensProvider);
    return Center(
      child: Text(
        'Game under construction',
        style: TextStyle(color: t.textPrimary),
      ),
    );
  }
}
