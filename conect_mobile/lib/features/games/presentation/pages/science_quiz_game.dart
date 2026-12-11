import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ⬇️ REPLACE filename with the EXACT one from feed_page.dart
import '../../../../core/theme/theme_tokens.dart';

class ScienceQuizGame extends ConsumerStatefulWidget {
  final Function(int) onScore;
  const ScienceQuizGame({super.key, required this.onScore});

  @override
  ConsumerState<ScienceQuizGame> createState() => _ScienceQuizGameState();
}

class _ScienceQuizGameState extends ConsumerState<ScienceQuizGame> {
  int score = 0;
  int currentQuestion = 0;
  bool gameOver = false;

  final List<Map<String, dynamic>> questions = [
    {
      'q': 'What is the chemical symbol for water?',
      'options': ['H2O', 'CO2', 'O2', 'NaCl'],
      'ans': 0
    },
    {
      'q': 'Which planet is known as the Red Planet?',
      'options': ['Earth', 'Mars', 'Jupiter', 'Saturn'],
      'ans': 1
    },
    {
      'q': 'What is the largest mammal?',
      'options': ['Elephant', 'Blue Whale', 'Giraffe', 'Hippopotamus'],
      'ans': 1
    },
    {
      'q': 'What gas do plants absorb?',
      'options': ['Oxygen', 'Nitrogen', 'Carbon Dioxide', 'Hydrogen'],
      'ans': 2
    },
    {
      'q': 'How many bones in the adult human body?',
      'options': ['206', '300', '150', '250'],
      'ans': 0
    },
  ];

  void _checkAnswer(int index) {
    if (index == questions[currentQuestion]['ans']) score += 20;
    if (currentQuestion < questions.length - 1) {
      setState(() => currentQuestion++);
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
              'Quiz Complete!',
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
                currentQuestion = 0;
                gameOver = false;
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

    final q = questions[currentQuestion];
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Question ${currentQuestion + 1}/${questions.length}',
            style: TextStyle(
              fontSize: 16,
              color: t.textMuted, // ✅ theme-muted instead of Colors.grey
            ),
          ),
          const SizedBox(height: 16),
          Text(
            q['q'],
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: t.textPrimary, // ✅ white in dark, dark in light
            ),
          ),
          const SizedBox(height: 32),
          ...List.generate(
            q['options'].length,
            (i) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => _checkAnswer(i),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 50),
                    backgroundColor: t.surface, // ✅ themed card bg
                    foregroundColor: t.textPrimary, // ✅ readable option text
                    side: BorderSide(color: t.border, width: 1.5),
                    elevation: 0,
                  ),
                  child: Text(
                    q['options'][i],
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
