import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ⬇️ REPLACE filename with the EXACT one from feed_page.dart
import '../../../../core/theme/theme_tokens.dart';

class WordScrambleGame extends ConsumerStatefulWidget {
  final Function(int) onScore;
  const WordScrambleGame({super.key, required this.onScore});

  @override
  ConsumerState<WordScrambleGame> createState() => _WordScrambleGameState();
}

class _WordScrambleGameState extends ConsumerState<WordScrambleGame> {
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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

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
                color: t.textPrimary, // ✅ white/dark from theme
              ),
            ),
            Text(
              'Score: $score',
              style: TextStyle(
                fontSize: 18,
                color: t.textPrimary, // ✅ white/dark from theme
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => setState(() {
                score = 0;
                currentWord = 0;
                gameOver = false;
                _controller.clear();
              }),
              style: ElevatedButton.styleFrom(
                backgroundColor: t.primary,
                foregroundColor: t.textOnPrimary, // ✅ white text on button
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
          Text(
            'Unscramble: ${words[currentWord]['scrambled']}',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
              color: t.textPrimary, // ✅ white/dark from theme
            ),
          ),
          const SizedBox(height: 32),
          TextField(
            controller: _controller,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: t.textPrimary, // ✅ typed text color
            ),
            decoration: InputDecoration(
              hintText: 'Enter answer',
              hintStyle: TextStyle(color: t.textMuted),
              border: const OutlineInputBorder(),
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(color: t.border, width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: t.primary, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: t.primary,
                foregroundColor: t.textOnPrimary, // ✅ white text on button
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: const Text(
                'Submit',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
