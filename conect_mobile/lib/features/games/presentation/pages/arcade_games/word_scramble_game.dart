import 'package:flutter/material.dart';

class WordScrambleGame extends StatefulWidget {
  final Function(int) onScore;
  const WordScrambleGame({super.key, required this.onScore});
  @override
  State<WordScrambleGame> createState() => _WordScrambleGameState();
}

class _WordScrambleGameState extends State<WordScrambleGame> {
  int score = 0;
  int currentWord = 0;
  bool gameOver = false;
  final TextEditingController _controller = TextEditingController();

  final List<Map<String, String>> words = [
    {'scrambled': 'PALPE', 'answer': 'APPLE'},
    {'scrambled': 'LCHOSO', 'answer': 'SCHOOL'},
    {'scrambled': 'TCOPMURE', 'answer': 'COMPUTER'},
    {'scrambled': 'NEPILC', 'answer': 'PENCIL'},
    {'scrambled': 'TCEHARE', 'answer': 'TEACHER'},
  ];

  void _submit() {
    final input = _controller.text.toUpperCase().trim();
    if (input == words[currentWord]['answer']) score += 20;
    if (currentWord < words.length - 1) {
      setState(() {
        currentWord++;
        _controller.clear();
      });
    } else {
      setState(() => gameOver = true);
      widget.onScore(score);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (gameOver) {
      return Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('Game Over!',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          Text('Score: $score', style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () => setState(() {
              score = 0;
              currentWord = 0;
              gameOver = false;
              _controller.clear();
            }),
            child: const Text('Play Again'),
          )
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('Unscramble: ${words[currentWord]['scrambled']}',
            style: const TextStyle(
                fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2)),
        const SizedBox(height: 32),
        TextField(
          controller: _controller,
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
              hintText: 'Enter answer', border: OutlineInputBorder()),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue, foregroundColor: Colors.white),
              child: const Text('Submit'),
            ))
      ]),
    );
  }
}
