import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/games_provider.dart';

class DailyChallengeScreen extends ConsumerStatefulWidget {
  final VoidCallback onBack;
  const DailyChallengeScreen({super.key, required this.onBack});

  @override
  ConsumerState<DailyChallengeScreen> createState() =>
      _DailyChallengeScreenState();
}

class _DailyChallengeScreenState extends ConsumerState<DailyChallengeScreen> {
  final _moveController = TextEditingController();
  final _startTime = DateTime.now();
  bool _submitting = false;
  String? _resultMessage;
  bool _solved = false;
  Timer? _countdownTimer;
  Duration _timeUntilReset = Duration.zero;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateCountdown();
    });
  }

  @override
  void dispose() {
    _moveController.dispose();
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _updateCountdown() {
    final challenge = ref.read(dailyChallengeProvider).valueOrNull;
    if (challenge == null) return;

    final diff = challenge.resetAt.difference(DateTime.now());
    if (diff.isNegative) {
      setState(() => _timeUntilReset = Duration.zero);
    } else {
      setState(() => _timeUntilReset = diff);
    }
  }

  Future<void> _submit(DailyChallenge challenge) async {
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
        '/games/daily-challenge/${challenge.id}/submit',
        data: {'move': move, 'timeTaken': timeTaken},
      );
      final data = res.data;

      setState(() {
        if (data['correct'] == true) {
          _solved = true;
          _resultMessage = data['alreadySolved'] == true
              ? '✅ Already solved! +${data['pointsEarned']} pts'
              : '🎉 ${data['message']} +${data['pointsEarned']} pts';
          ref.invalidate(dailyChallengeProvider);
          ref.invalidate(dailyLeaderboardProvider);
          ref.invalidate(myStatsProvider);
          ref.invalidate(leaderboardProvider);
          HapticFeedback.mediumImpact();
        } else {
          _resultMessage = '❌ ${data['message'] ?? 'Try again'}';
          HapticFeedback.heavyImpact();
        }
      });
    } catch (e) {
      setState(() => _resultMessage = 'Error: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _formatCountdown(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final challengeAsync = ref.watch(dailyChallengeProvider);
    final leaderboardAsync = ref.watch(dailyLeaderboardProvider);

    return Column(
      children: [
        // ─── HEADER ───
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: widget.onBack,
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'Daily Challenge',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.timer_outlined,
                            color: Colors.white, size: 14),
                        const SizedBox(width: 4),
                        Text(
                          _timeUntilReset == Duration.zero
                              ? 'Resetting...'
                              : _formatCountdown(_timeUntilReset),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 48),
                child: Text(
                  'Solve today\'s puzzle to win 500 bonus points',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),

        // ─── BODY ───
        Expanded(
          child: challengeAsync.when(
            loading: () => Center(
                child: CircularProgressIndicator(color: AppColors.primary)),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 42, color: AppColors.danger),
                    const SizedBox(height: 12),
                    Text('Failed to load: $e', textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => ref.invalidate(dailyChallengeProvider),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
            data: (challenge) {
              if (challenge == null) {
                return Center(
                  child: Text(
                    'No challenge available.\nAdmin needs to add puzzles.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                );
              }

              _solved = challenge.solved;
              if (_timeUntilReset == Duration.zero &&
                  challenge.resetAt.isAfter(DateTime.now())) {
                _updateCountdown();
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Bonus badge + Title
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFF3CD), Color(0xFFFFE79C)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: AppColors.warning.withOpacity(0.4)),
                      ),
                      child: Row(
                        children: [
                          const Text('🎯', style: TextStyle(fontSize: 32)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  challenge.puzzle.title,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '+${challenge.bonusPoints} BONUS POINTS',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.warning,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (challenge.solved)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.success,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Row(
                                children: [
                                  Icon(Icons.check,
                                      color: Colors.white, size: 14),
                                  SizedBox(width: 4),
                                  Text(
                                    'SOLVED',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // FEN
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
                            challenge.puzzle.fen,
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

                    // Hint
                    if (!challenge.solved)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: AppColors.primary.withOpacity(0.2)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.tips_and_updates_rounded,
                                color: AppColors.primary, size: 20),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Enter the winning move in UCI format (e.g. h5f7)',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (!challenge.solved) const SizedBox(height: 16),

                    // Input (only if not solved)
                    if (!challenge.solved) ...[
                      TextField(
                        controller: _moveController,
                        enabled: !_submitting,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submit(challenge),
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
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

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
                      ),

                    if (!challenge.solved)
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed:
                              _submitting ? null : () => _submit(challenge),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _submitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  'Submit for ${challenge.bonusPoints} Bonus',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),

                    // ─── Daily Leaderboard ───
                    const SizedBox(height: 24),
                    Text(
                      'Today\'s Champions',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    leaderboardAsync.when(
                      loading: () => Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(
                              color: AppColors.primary),
                        ),
                      ),
                      error: (_, __) => const Text('Failed to load'),
                      data: (entries) {
                        if (entries.isEmpty) {
                          return Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Center(
                              child: Text(
                                'Be the first to solve today! 🏆',
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          );
                        }

                        return Container(
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            children: entries.map((e) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: e.isMe
                                      ? AppColors.primary.withOpacity(0.06)
                                      : Colors.transparent,
                                  border: const Border(
                                    top: BorderSide(
                                      color: AppColors.border,
                                      width: 0.5,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 24,
                                      child: Text(
                                        '${e.rank}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    CircleAvatar(
                                      radius: 12,
                                      backgroundColor:
                                          AppColors.primary.withOpacity(0.15),
                                      child: Text(
                                        e.name.isNotEmpty
                                            ? e.name[0].toUpperCase()
                                            : '?',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            e.isMe ? '${e.name} (You)' : e.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: e.isMe
                                                  ? FontWeight.w800
                                                  : FontWeight.w600,
                                              color: e.isMe
                                                  ? AppColors.primary
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                          if (e.institutionName.isNotEmpty)
                                            Text(
                                              e.institutionName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 10,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '+${e.pointsEarned}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.warning,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        );
                      },
                    ),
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
