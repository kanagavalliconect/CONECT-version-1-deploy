import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
// ⬇️ REPLACE filename with the EXACT one from feed_page.dart
import '../../../../core/theme/theme_tokens.dart';

class ArcadePlaceholderGame extends ConsumerStatefulWidget {
  final dynamic game;
  const ArcadePlaceholderGame({super.key, required this.game});

  @override
  ConsumerState<ArcadePlaceholderGame> createState() =>
      _ArcadePlaceholderGameState();
}

class _ArcadePlaceholderGameState extends ConsumerState<ArcadePlaceholderGame> {
  bool _loading = true;
  List<dynamic> _leaderboard = [];

  @override
  void initState() {
    super.initState();
    _fetchLeaderboard();
  }

  String get _apiKey {
    final title = widget.game.title.toString().toUpperCase();
    if (title.contains('SNAKE')) return 'SNAKE';
    if (title.contains('MATH')) return 'MATH_SPRINT';
    if (title.contains('SCIENCE')) return 'SCIENCE_QUIZ';
    if (title.contains('WORD')) return 'WORD_SCRAMBLE';
    if (title.contains('ELEMENT')) return 'ELEMENTS_MATCH';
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
    final t = ref.read(themeTokensProvider); // ✅ for snackbar colors
    try {
      await DioClient.instance.client.post('/games/arcade/submit', data: {
        'gameType': _apiKey,
        'score': score,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Score of $score submitted!'),
          backgroundColor: t.success,
        ),
      );
      _fetchLeaderboard();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to submit: $e'),
          backgroundColor: t.danger,
        ),
      );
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
            color: t.textOnPrimary,
          ),
        ),
        backgroundColor: gameColor,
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
            height: MediaQuery.of(context).size.height * 0.4,
            child: Container(
              decoration: BoxDecoration(
                color: t.surface, // ✅ themed panel bg
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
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
                        color: t.textPrimary,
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
                              backgroundColor: t.background,
                              child: Text(
                                '${entry['rank']}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: t.textPrimary,
                                ),
                              ),
                            ),
                            title: Text(
                              entry['name']?.toString() ?? 'Unknown',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: t.textPrimary,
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
                                color: gameColor,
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

  // ─── GAME ROUTER ───
  Widget _buildGameLogic(String title) {
    if (title.contains('Snake')) return _SnakeGame(onScore: _submitScore);
    if (title.contains('Math')) return _MathSprint(onScore: _submitScore);

    final t = ref.read(themeTokensProvider);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(widget.game.icon, size: 64, color: widget.game.color),
          const SizedBox(height: 16),
          Text(
            '$title Coming Soon',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: t.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════
// SNAKE GAME
// ══════════════════════════════════════════════════════════════════════════
class _SnakeGame extends ConsumerStatefulWidget {
  final Function(int) onScore;
  const _SnakeGame({required this.onScore});
  @override
  ConsumerState<_SnakeGame> createState() => _SnakeGameState();
}

class _SnakeGameState extends ConsumerState<_SnakeGame> {
  static const int gridSize = 15;
  List<Point> snake = [Point(7, 7)];
  Point food = Point(5, 5);
  Direction dir = Direction.right;
  Timer? timer;
  int score = 0;
  bool gameOver = false;

  @override
  void initState() {
    super.initState();
    _spawnFood();
    _startGame();
  }

  void _startGame() {
    timer = Timer.periodic(const Duration(milliseconds: 250), (t) {
      if (!mounted) return;
      setState(() {
        _moveSnake();
      });
    });
  }

  void _moveSnake() {
    if (gameOver) return;

    Point head = snake.first;
    Point newHead = head;

    switch (dir) {
      case Direction.up:
        newHead = Point(head.x, head.y - 1);
        break;
      case Direction.down:
        newHead = Point(head.x, head.y + 1);
        break;
      case Direction.left:
        newHead = Point(head.x - 1, head.y);
        break;
      case Direction.right:
        newHead = Point(head.x + 1, head.y);
        break;
    }

    if (newHead.x < 0 ||
        newHead.x >= gridSize ||
        newHead.y < 0 ||
        newHead.y >= gridSize ||
        snake.contains(newHead)) {
      _endGame();
      return;
    }

    snake.insert(0, newHead);

    if (newHead == food) {
      score += 10;
      _spawnFood();
    } else {
      snake.removeLast();
    }
  }

  void _spawnFood() {
    food = Point((DateTime.now().millisecondsSinceEpoch % gridSize),
        (DateTime.now().microsecondsSinceEpoch % gridSize));
    if (snake.contains(food)) _spawnFood();
  }

  void _endGame() {
    timer?.cancel();
    setState(() => gameOver = true);
    widget.onScore(score);
  }

  void _changeDir(Direction d) {
    if ((dir == Direction.up && d != Direction.down) ||
        (dir == Direction.down && d != Direction.up) ||
        (dir == Direction.left && d != Direction.right) ||
        (dir == Direction.right && d != Direction.left)) {
      setState(() => dir = d);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider); // ✅ theme tokens
    final cellSize = (MediaQuery.of(context).size.width - 32) / gridSize;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Score: $score',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: t.textPrimary, // ✅ white in dark
            ),
          ),
        ),
        Expanded(
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: t.surfaceAlt, // ✅ themed board bg
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.border, width: 1.5),
              ),
              child: Stack(
                children: [
                  ...List.generate(gridSize * gridSize, (i) {
                    final x = i % gridSize;
                    final y = i ~/ gridSize;
                    final isSnake = snake.contains(Point(x, y));
                    final isHead = snake.first == Point(x, y);
                    final isFood = food == Point(x, y);

                    return Positioned(
                      left: x * cellSize,
                      top: y * cellSize,
                      width: cellSize,
                      height: cellSize,
                      child: Container(
                        decoration: BoxDecoration(
                          color: isHead
                              ? t.success
                              : isSnake
                                  ? t.success.withOpacity(0.55)
                                  : isFood
                                      ? t.danger
                                      : Colors.transparent,
                          border: Border.all(
                            color: t.border.withOpacity(0.35),
                            width: 0.5,
                          ),
                        ),
                      ),
                    );
                  }),
                  if (gameOver)
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: t.surface, // ✅ themed overlay
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: t.border, width: 1.5),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Game Over!',
                              style: TextStyle(
                                color: t.textPrimary, // ✅ white in dark
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () {
                                setState(() {
                                  snake = [Point(7, 7)];
                                  dir = Direction.right;
                                  score = 0;
                                  gameOver = false;
                                  _startGame();
                                });
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: t.primary,
                                foregroundColor: t.textOnPrimary,
                              ),
                              child: const Text('Play Again'),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              IconButton.filled(
                onPressed: () => _changeDir(Direction.left),
                style: IconButton.styleFrom(
                  backgroundColor: t.primary,
                  foregroundColor: t.textOnPrimary,
                ),
                icon: const Icon(Icons.arrow_back),
              ),
              Column(
                children: [
                  IconButton.filled(
                    onPressed: () => _changeDir(Direction.up),
                    style: IconButton.styleFrom(
                      backgroundColor: t.primary,
                      foregroundColor: t.textOnPrimary,
                    ),
                    icon: const Icon(Icons.arrow_upward),
                  ),
                  IconButton.filled(
                    onPressed: () => _changeDir(Direction.down),
                    style: IconButton.styleFrom(
                      backgroundColor: t.primary,
                      foregroundColor: t.textOnPrimary,
                    ),
                    icon: const Icon(Icons.arrow_downward),
                  ),
                ],
              ),
              IconButton.filled(
                onPressed: () => _changeDir(Direction.right),
                style: IconButton.styleFrom(
                  backgroundColor: t.primary,
                  foregroundColor: t.textOnPrimary,
                ),
                icon: const Icon(Icons.arrow_forward),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class Point {
  final int x, y;
  Point(this.x, this.y);
  @override
  bool operator ==(Object other) =>
      other is Point && other.x == x && other.y == y;
  @override
  int get hashCode => x.hashCode ^ y.hashCode;
}

enum Direction { up, down, left, right }

// ══════════════════════════════════════════════════════════════════════════
// MATH SPRINT
// ══════════════════════════════════════════════════════════════════════════
class _MathSprint extends ConsumerStatefulWidget {
  final Function(int) onScore;
  const _MathSprint({required this.onScore});
  @override
  ConsumerState<_MathSprint> createState() => _MathSprintState();
}

class _MathSprintState extends ConsumerState<_MathSprint> {
  int score = 0;
  int timeLeft = 60;
  Timer? timer;
  late int num1, num2, answer;
  late List<int> options;
  bool gameOver = false;

  @override
  void initState() {
    super.initState();
    _generateQuestion();
    _startTimer();
  }

  void _startTimer() {
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() {
        if (timeLeft > 0) {
          timeLeft--;
        } else {
          _endGame();
        }
      });
    });
  }

  void _generateQuestion() {
    num1 = (DateTime.now().millisecondsSinceEpoch % 12) + 1;
    num2 = (DateTime.now().microsecondsSinceEpoch % 12) + 1;
    answer = num1 * num2;

    options = [answer, answer + 2, answer - 3, answer + 5];
    options.shuffle();
  }

  void _checkAnswer(int selected) {
    if (selected == answer) {
      setState(() {
        score += 10;
        _generateQuestion();
      });
    } else {
      setState(() {
        score = (score - 5).clamp(0, 9999);
      });
    }
  }

  void _endGame() {
    timer?.cancel();
    setState(() => gameOver = true);
    widget.onScore(score);
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider); // ✅ theme tokens

    if (gameOver) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Time is up!',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: t.textPrimary, // ✅ white in dark
              ),
            ),
            Text(
              'Score: $score',
              style: TextStyle(
                fontSize: 18,
                color: t.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  score = 0;
                  timeLeft = 60;
                  gameOver = false;
                  _generateQuestion();
                  _startTimer();
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: t.primary,
                foregroundColor: t.textOnPrimary,
              ),
              child: const Text('Play Again'),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Score: $score',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary, // ✅ white in dark
                ),
              ),
              Text(
                'Time: ${timeLeft}s',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: t.danger, // ✅ theme danger
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          Text(
            '$num1 × $num2',
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w900,
              color: t.textPrimary, // ✅ white in dark
            ),
          ),
          const SizedBox(height: 32),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: options
                .map((opt) => ElevatedButton(
                      onPressed: () => _checkAnswer(opt),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(100, 60),
                        backgroundColor: t.primary, // ✅ theme primary
                        foregroundColor: t.textOnPrimary, // ✅ white text
                        elevation: 0,
                      ),
                      child: Text(
                        '$opt',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }
}
