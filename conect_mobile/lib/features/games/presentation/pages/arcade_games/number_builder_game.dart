import 'dart:math';
import 'package:flutter/material.dart';

class NumberBuilderGame extends StatefulWidget {
  final Function(int) onScore;
  const NumberBuilderGame({super.key, required this.onScore});
  @override
  State<NumberBuilderGame> createState() => _NumberBuilderGameState();
}

class _NumberBuilderGameState extends State<NumberBuilderGame> {
  int score = 0;
  int target = 0;
  int current = 0;
  bool gameOver = false;

  @override
  void initState() {
    super.initState();
    _generateTarget();
  }

  void _generateTarget() {
    target = Random().nextInt(50) + 10;
  }

  void _addNumber(int val) {
    setState(() {
      current += val;
      if (current == target) {
        score += 10;
        current = 0;
        _generateTarget();
      } else if (current > target) {
        current = 0;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('Target: $target',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 32),
        Text('Current Sum: $current', style: const TextStyle(fontSize: 20)),
        const SizedBox(height: 32),
        Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [1, 5, 10, 20]
                .map((num) => ElevatedButton(
                      onPressed: () => _addNumber(num),
                      style: ElevatedButton.styleFrom(
                          minimumSize: const Size(80, 80),
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white),
                      child: Text('+$num',
                          style: const TextStyle(
                              fontSize: 20, fontWeight: FontWeight.bold)),
                    ))
                .toList()),
      ]),
    );
  }
}
