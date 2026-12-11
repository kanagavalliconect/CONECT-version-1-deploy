import 'package:flutter/material.dart';

class ElementsMatchGame extends StatefulWidget {
  final Function(int) onScore;
  const ElementsMatchGame({super.key, required this.onScore});
  @override
  State<ElementsMatchGame> createState() => _ElementsMatchGameState();
}

class _ElementsMatchGameState extends State<ElementsMatchGame> {
  int score = 0;
  int currentQ = 0;
  bool gameOver = false;

  final List<Map<String, String>> elements = [
    {'symbol': 'H', 'name': 'Hydrogen'},
    {'symbol': 'O', 'name': 'Oxygen'},
    {'symbol': 'C', 'name': 'Carbon'},
    {'symbol': 'Na', 'name': 'Sodium'},
    {'symbol': 'Au', 'name': 'Gold'},
  ];

  List<String> options = [];

  @override
  void initState() {
    super.initState();
    _generateOptions();
  }

  void _generateOptions() {
    options = elements.map((e) => e['name']!).toList()..shuffle();
  }

  void _checkAnswer(String selected) {
    if (selected == elements[currentQ]['name']) score += 10;
    if (currentQ < elements.length - 1) {
      setState(() {
        currentQ++;
        _generateOptions();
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
              currentQ = 0;
              gameOver = false;
              _generateOptions();
            }),
            child: const Text('Play Again'),
          )
        ]),
      );
    }
    final currentSymbol = elements[currentQ]['symbol'];
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('What element is "$currentSymbol"?',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const SizedBox(height: 32),
        ...List.generate(
            options.length,
            (i) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => _checkAnswer(options[i]),
                        style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 50),
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            side: const BorderSide(color: Colors.black12)),
                        child: Text(options[i],
                            style: const TextStyle(fontSize: 16)),
                      )),
                )),
      ]),
    );
  }
}
