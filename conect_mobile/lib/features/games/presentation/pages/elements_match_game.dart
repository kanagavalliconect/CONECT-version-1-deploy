import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ⬇️ REPLACE filename with the EXACT one from feed_page.dart
import '../../../../core/theme/theme_tokens.dart';

class ElementsMatchGame extends ConsumerStatefulWidget {
  final Function(int) onScore;
  const ElementsMatchGame({super.key, required this.onScore});

  @override
  ConsumerState<ElementsMatchGame> createState() => _ElementsMatchGameState();
}

class _ElementsMatchGameState extends ConsumerState<ElementsMatchGame> {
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
    final t = ref.watch(themeTokensProvider); // ✅ theme tokens

    if (gameOver) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Game Over!',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: t.textPrimary, // ✅ white in dark, dark in light
              ),
            ),
            Text(
              'Score: $score',
              style: TextStyle(
                fontSize: 18,
                color: t.textPrimary, // ✅ white in dark, dark in light
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => setState(() {
                score = 0;
                currentQ = 0;
                gameOver = false;
                _generateOptions();
              }),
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

    final currentSymbol = elements[currentQ]['symbol'];
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'What element is "$currentSymbol"?',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: t.textPrimary, // ✅ white in dark, dark in light
            ),
          ),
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
                    backgroundColor: t.surface, // ✅ themed option bg
                    foregroundColor: t.textPrimary, // ✅ readable option text
                    side: BorderSide(color: t.border, width: 1.5),
                    elevation: 0,
                  ),
                  child: Text(
                    options[i],
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
