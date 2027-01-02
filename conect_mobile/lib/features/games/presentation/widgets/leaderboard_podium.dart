import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/games_provider.dart';

class LeaderboardPodium extends StatelessWidget {
  final List<LeaderboardEntry> entries;
  const LeaderboardPodium({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Center(
          child: Text(
            'No scores yet. Be the first champion! 🏆',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
        ),
      );
    }

    final top3 = entries.take(3).toList();

    return Column(
      children: [
        // Top 3 podium
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (top3.length > 1) Expanded(child: _podiumCard(top3[1], 2, 110)),
            const SizedBox(width: 8),
            if (top3.isNotEmpty) Expanded(child: _podiumCard(top3[0], 1, 140)),
            const SizedBox(width: 8),
            if (top3.length > 2) Expanded(child: _podiumCard(top3[2], 3, 90)),
          ],
        ),
        const SizedBox(height: 12),
        // Rest of leaderboard
        if (entries.length > 3)
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children:
                  entries.skip(3).take(5).map((e) => _listRow(e)).toList(),
            ),
          ),
      ],
    );
  }

  Widget _podiumCard(LeaderboardEntry entry, int rank, double height) {
    final medal = rank == 1
        ? '🥇'
        : rank == 2
            ? '🥈'
            : '🥉';
    final color = rank == 1
        ? AppColors.warning
        : rank == 2
            ? const Color(0xFF94A3B8)
            : const Color(0xFFB45309);

    return Container(
      height: height,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withOpacity(0.2), color.withOpacity(0.05)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3), width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(medal, style: const TextStyle(fontSize: 24)),
          const SizedBox(height: 8),
          CircleAvatar(
            radius: rank == 1 ? 24 : 18,
            backgroundColor: color.withOpacity(0.2),
            child: Text(
              entry.name.isNotEmpty ? entry.name[0].toUpperCase() : '?',
              style: TextStyle(
                fontSize: rank == 1 ? 16 : 12,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            entry.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          if (entry.institutionName.isNotEmpty)
            Text(
              entry.institutionName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 9, color: AppColors.textMuted),
            ),
          const SizedBox(height: 2),
          Text(
            '${entry.totalScore}',
            style: TextStyle(
              fontSize: rank == 1 ? 16 : 13,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _listRow(LeaderboardEntry entry) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: entry.isMe
            ? AppColors.primary.withOpacity(0.06)
            : Colors.transparent,
        border:
            const Border(top: BorderSide(color: AppColors.border, width: 0.5)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '#${entry.rank}',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted),
            ),
          ),
          CircleAvatar(
            radius: 12,
            backgroundColor: AppColors.primary.withOpacity(0.15),
            child: Text(
              entry.name.isNotEmpty ? entry.name[0].toUpperCase() : '?',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.isMe ? '${entry.name} (You)' : entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: entry.isMe ? FontWeight.w800 : FontWeight.w600,
                    color: entry.isMe ? AppColors.primary : AppColors.textPrimary,
                  ),
                ),
                if (entry.institutionName.isNotEmpty)
                  Text(
                    entry.institutionName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: AppColors.textMuted),
                  ),
              ],
            ),
          ),
          Text(
            '${entry.totalScore} pts',
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.primary),
          ),
        ],
      ),
    );
  }
}
