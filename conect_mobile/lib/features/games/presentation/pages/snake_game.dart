import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ⬇️ REPLACE filename with the EXACT one from feed_page.dart
import '../../../../core/theme/theme_tokens.dart';

class SnakeGame extends ConsumerStatefulWidget {
  final Function(int) onScore;
  const SnakeGame({super.key, required this.onScore});

  @override
  ConsumerState<SnakeGame> createState() => _SnakeGameState();
}

class _SnakeGameState extends ConsumerState<SnakeGame> {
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
      setState(() => _moveSnake());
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
    food = Point(
      (DateTime.now().millisecondsSinceEpoch % gridSize),
      (DateTime.now().microsecondsSinceEpoch % gridSize),
    );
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

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            'Score: $score',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: t.textPrimary, // ✅ white in dark / dark in light
            ),
          ),
        ),
        Expanded(
          child: AspectRatio(
            aspectRatio: 1,
            child: Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: t.surfaceAlt, // ✅ themed board bg (was Colors.grey[900])
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.border, width: 1.5),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final cellSize = constraints.maxWidth / gridSize;
                  return Stack(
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
                                  ? t.success // ✅ head = theme success
                                  : isSnake
                                      ? t.success.withOpacity(0.55) // ✅ body
                                      : isFood
                                          ? t.danger // ✅ food = theme danger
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
                                    color: t.textPrimary, // ✅ white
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
                  );
                },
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
                  foregroundColor: t.textOnPrimary, // ✅ white arrow
                ),
                icon: const Icon(Icons.arrow_back),
              ),
              Column(children: [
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
              ]),
              IconButton.filled(
                onPressed: () => _changeDir(Direction.right),
                style: IconButton.styleFrom(
                  backgroundColor: t.primary,
                  foregroundColor: t.textOnPrimary, // ✅ white arrow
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
