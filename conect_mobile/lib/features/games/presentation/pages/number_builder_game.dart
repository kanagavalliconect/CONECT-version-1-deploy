import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// ⬇️ REPLACE filename with the EXACT one from feed_page.dart
import '../../../../core/theme/theme_tokens.dart';

class NumberBuilderGame extends ConsumerStatefulWidget {
  final Function(int) onScore;
  const NumberBuilderGame({super.key, required this.onScore});

  @override
  ConsumerState<NumberBuilderGame> createState() => _NumberBuilderGameState();
}

class _NumberBuilderGameState extends ConsumerState<NumberBuilderGame> {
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
    final t = ref.watch(themeTokensProvider); // ✅ theme tokens

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Target: $target',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: t.textPrimary, // ✅ white in dark, dark in light
            ),
          ),
          const SizedBox(height: 32),
          Text(
            'Current Sum: $current',
            style: TextStyle(
              fontSize: 20,
              color: t.textPrimary, // ✅ white in dark, dark in light
            ),
          ),
          const SizedBox(height: 32),
          Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [1, 5, 10, 20].map((num) {
              return ElevatedButton(
                onPressed: () => _addNumber(num),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(80, 80),
                  backgroundColor: t.primary, // ✅ theme primary
                  foregroundColor: t.textOnPrimary, // ✅ white text on button
                  elevation: 0,
                ),
                child: Text(
                  '+$num',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
