import 'dart:async';
import 'package:flutter/material.dart';

class MathSprintGame extends StatefulWidget {
  final Function(int) onScore;
  const MathSprintGame({super.key, required this.onScore});
  @override
  State<MathSprintGame> createState() => _MathSprintGameState();
}

class _MathSprintGameState extends State<MathSprintGame> {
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
        if (timeLeft > 0)
          timeLeft--;
        else
          _endGame();
      });
    });
  }

  void _generateQuestion() {
    num1 = (DateTime.now().millisecondsSinceEpoch % 12) + 1;
    num2 = (DateTime.now().microsecondsSinceEpoch % 12) + 1;
    answer = num1 * num2;
    options = [answer, answer + 2, answer - 3, answer + 5]..shuffle();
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
    if (gameOver) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Time is up!',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            Text('Score: $score', style: const TextStyle(fontSize: 18)),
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
              child: const Text('Play Again'),
            )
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
              Text('Score: $score',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800)),
              Text('Time: ${timeLeft}s',
                  style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.red)),
            ],
          ),
          const SizedBox(height: 32),
          Text('$num1 × $num2',
              style:
                  const TextStyle(fontSize: 48, fontWeight: FontWeight.w900)),
          const SizedBox(height: 32),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: options
                .map((opt) => ElevatedButton(
                      onPressed: () => _checkAnswer(opt),
                      style: ElevatedButton.styleFrom(
                          minimumSize: const Size(100, 60),
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white),
                      child: Text('$opt',
                          style: const TextStyle(
                              fontSize: 24, fontWeight: FontWeight.w800)),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }
}
