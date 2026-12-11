import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/games_provider.dart';

class QuizGame extends ConsumerStatefulWidget {
  final VoidCallback onBack;
  const QuizGame({super.key, required this.onBack});

  @override
  ConsumerState<QuizGame> createState() => _QuizGameState();
}

class _QuizGameState extends ConsumerState<QuizGame> {
  int _currentIndex = 0;
  int _correct = 0;
  int? _selectedOption;
  bool _answered = false;
  late DateTime _startTime;

  @override
  void initState() {
    super.initState();
    _startTime = DateTime.now();
  }

  void _answer(int index, QuizQuestion q) {
    if (_answered) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedOption = index;
      _answered = true;
      if (index == q.correctIndex) _correct++;
    });

    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        _currentIndex++;
        _selectedOption = null;
        _answered = false;
      });
    });
  }

  Future<void> _finish(List<QuizQuestion> questions) async {
    final timeTaken = DateTime.now().difference(_startTime).inSeconds;
    try {
      final res = await DioClient.instance.client.post(
        '/games/quiz/submit',
        data: {
          'correct': _correct,
          'total': questions.length,
          'timeTaken': timeTaken
        },
      );
      final data = res.data;
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🏆', style: TextStyle(fontSize: 64)),
                const SizedBox(height: 12),
                const Text(
                  'Quiz Complete!',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Score: +${data['score']} pts\n$_correct/${questions.length} correct',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onBack();
                    },
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) widget.onBack();
    }
  }

  @override
  Widget build(BuildContext context) {
    final quizAsync = ref.watch(quizProvider);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back, color: Colors.white),
              ),
              const SizedBox(width: 4),
              const Text(
                'Quiz Challenge',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        Expanded(
          child: quizAsync.when(
            loading: () => Center(
                child: CircularProgressIndicator(color: AppColors.primary)),
            error: (_, __) => const Center(child: Text('Failed to load quiz')),
            data: (questions) {
              if (questions.isEmpty)
                return const Center(child: Text('No quiz available'));
              if (_currentIndex >= questions.length) {
                Future.microtask(() => _finish(questions));
                return Center(
                    child: CircularProgressIndicator(color: AppColors.primary));
              }

              final q = questions[_currentIndex];
              final progress = (_currentIndex + 1) / questions.length;

              return Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Question ${_currentIndex + 1} of ${questions.length}',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            q.category.toUpperCase(),
                            style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                color: AppColors.accent,
                                letterSpacing: 0.4),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: AppColors.border,
                        valueColor:
                            AlwaysStoppedAnimation(AppColors.primary),
                      ),
                    ),
                    const SizedBox(height: 30),
                    Text(
                      q.question,
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          height: 1.3),
                    ),
                    const SizedBox(height: 30),
                    ...List.generate(q.options.length, (i) {
                      final isSelected = _selectedOption == i;
                      final isCorrect = i == q.correctIndex;
                      final showCorrect = _answered && isCorrect;
                      final showWrong = _answered && isSelected && !isCorrect;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GestureDetector(
                          onTap: () => _answer(i, q),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: showCorrect
                                  ? AppColors.success.withOpacity(0.1)
                                  : showWrong
                                      ? AppColors.danger.withOpacity(0.1)
                                      : AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: showCorrect
                                    ? AppColors.success
                                    : showWrong
                                        ? AppColors.danger
                                        : AppColors.border,
                                width: showCorrect || showWrong ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: showCorrect
                                        ? AppColors.success
                                        : showWrong
                                            ? AppColors.danger
                                            : AppColors.primary
                                                .withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Center(
                                    child: showCorrect
                                        ? const Icon(Icons.check,
                                            color: Colors.white, size: 18)
                                        : showWrong
                                            ? const Icon(Icons.close,
                                                color: Colors.white, size: 18)
                                            : Text(
                                                String.fromCharCode(65 + i),
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    q.options[i],
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
