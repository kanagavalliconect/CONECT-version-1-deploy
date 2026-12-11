import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/games_provider.dart';

class ChessBoardGame extends ConsumerStatefulWidget {
  final VoidCallback onBack;
  const ChessBoardGame({super.key, required this.onBack});

  @override
  ConsumerState<ChessBoardGame> createState() => _ChessBoardGameState();
}

class _ChessBoardGameState extends ConsumerState<ChessBoardGame> {
  final _moveController = TextEditingController();
  final _startTime = DateTime.now();
  bool _submitting = false;
  String? _resultMessage;
  bool _solved = false;

  @override
  void dispose() {
    _moveController.dispose();
    super.dispose();
  }

  Future<void> _submit(PuzzleModel puzzle) async {
    final move = _moveController.text.trim().toLowerCase();
    if (move.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a move')),
      );
      return;
    }

    setState(() {
      _submitting = true;
      _resultMessage = null;
    });

    final timeTaken = DateTime.now().difference(_startTime).inSeconds;

    try {
      final res = await DioClient.instance.client.post(
        '/games/puzzle/${puzzle.id}/submit',
        data: {'move': move, 'timeTaken': timeTaken},
      );
      final data = res.data;

      setState(() {
        if (data['correct'] == true) {
          _solved = true;
          _resultMessage =
              '🎉 ${data['message'] ?? 'Correct!'} +${data['score']} pts';
          _moveController.clear();
          ref.invalidate(leaderboardProvider);
          ref.invalidate(myStatsProvider);
          HapticFeedback.mediumImpact();
        } else {
          _resultMessage = '❌ Not quite. Try another move.';
          HapticFeedback.heavyImpact();
        }
      });
    } catch (e) {
      setState(() => _resultMessage = 'Error: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final puzzleAsync = ref.watch(puzzleProvider);

    return Column(
      children: [
        // ─── HEADER ───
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
                'Chess Puzzle',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),

        // ─── BODY ───
        Expanded(
          child: puzzleAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 42, color: AppColors.danger),
                    const SizedBox(height: 12),
                    const Text('Failed to load puzzle',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => ref.invalidate(puzzleProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
            data: (puzzle) {
              if (puzzle == null) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withOpacity(0.08),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.grid_on_rounded,
                              size: 48, color: AppColors.primary),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No puzzles yet',
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Your admin needs to add puzzles first',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 13, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ─── Title + Difficulty ───
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              puzzle.difficulty,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              puzzle.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ─── FEN Display ───
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'BOARD POSITION (FEN)',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textMuted,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            puzzle.fen,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: AppColors.textPrimary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ─── Hint box ───
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.primary.withOpacity(0.2)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.tips_and_updates_rounded,
                              color: AppColors.primary, size: 20),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Enter the winning move in UCI format. Example: h5f7 = Queen from h5 to f7',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // ─── Move Input ───
                    TextField(
                      controller: _moveController,
                      enabled: !_solved && !_submitting,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(puzzle),
                      textCapitalization: TextCapitalization.none,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'monospace',
                        letterSpacing: 2,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Your Move',
                        hintText: 'h5f7',
                        prefixIcon: Icon(Icons.sports_esports_rounded),
                        helperText: 'Lowercase, no spaces',
                      ),
                    ),
                    const SizedBox(height: 12),

                    // ─── Result message ───
                    if (_resultMessage != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: _solved
                                ? AppColors.success.withOpacity(0.1)
                                : AppColors.danger.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _solved
                                  ? AppColors.success
                                  : AppColors.danger,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _solved ? Icons.check_circle : Icons.cancel,
                                color: _solved
                                    ? AppColors.success
                                    : AppColors.danger,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _resultMessage!,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: _solved
                                        ? AppColors.success
                                        : AppColors.danger,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    // ─── Submit ───
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: (_submitting || _solved)
                            ? null
                            : () => _submit(puzzle),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: _submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2),
                              )
                            : Text(
                                _solved ? 'Puzzle Solved! ✓' : 'Submit Move',
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w700),
                              ),
                      ),
                    ),

                    if (_solved) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            _solved = false;
                            _resultMessage = null;
                            _moveController.clear();
                          });
                          ref.invalidate(puzzleProvider);
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Try Another Puzzle'),
                      ),
                    ],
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
