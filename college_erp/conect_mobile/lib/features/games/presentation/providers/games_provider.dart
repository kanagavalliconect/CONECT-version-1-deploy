import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/community_client.dart';

// ─── CHESS PUZZLE ───
class PuzzleModel {
  final String id;
  final String title;
  final String fen;
  final String difficulty;

  PuzzleModel({
    required this.id,
    required this.title,
    required this.fen,
    required this.difficulty,
  });

  factory PuzzleModel.fromJson(Map<String, dynamic> json) => PuzzleModel(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        fen: json['fen']?.toString() ?? '',
        difficulty: json['difficulty']?.toString() ?? 'EASY',
      );
}

// ─── QUIZ ───
class QuizQuestion {
  final String id;
  final String question;
  final List<String> options;
  final int correctIndex;
  final String category;

  QuizQuestion({
    required this.id,
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.category,
  });

  factory QuizQuestion.fromJson(Map<String, dynamic> json) => QuizQuestion(
        id: json['id']?.toString() ?? '',
        question: json['question']?.toString() ?? '',
        options: List<String>.from(json['options'] ?? []),
        correctIndex: (json['correctIndex'] as num?)?.toInt() ?? 0,
        category: json['category']?.toString() ?? 'General',
      );
}

// ─── LEADERBOARD ───
class LeaderboardEntry {
  final int rank;
  final String userId;
  final String name;
  final String? avatarUrl;
  final String institutionName;
  final int totalScore;
  final bool isMe;

  LeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.name,
    this.avatarUrl,
    this.institutionName = '',
    required this.totalScore,
    required this.isMe,
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) => LeaderboardEntry(
        rank: (json['rank'] as num?)?.toInt() ?? 0,
        userId: json['userId']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Unknown',
        avatarUrl: json['avatarUrl']?.toString(),
        institutionName: json['institutionName']?.toString() ?? '',
        totalScore: (json['totalScore'] as num?)?.toInt() ?? 0,
        isMe: json['isMe'] == true,
      );
}

// ─── DAILY CHALLENGE ───
class DailyChallenge {
  final String id;
  final DateTime date;
  final int bonusPoints;
  final PuzzleModel puzzle;
  final bool solved;
  final int attemptsCount;
  final int pointsEarned;
  final DateTime resetAt;

  DailyChallenge({
    required this.id,
    required this.date,
    required this.bonusPoints,
    required this.puzzle,
    required this.solved,
    required this.attemptsCount,
    required this.pointsEarned,
    required this.resetAt,
  });

  factory DailyChallenge.fromJson(Map<String, dynamic> json) => DailyChallenge(
        id: json['id']?.toString() ?? '',
        date: DateTime.parse(json['date'].toString()),
        bonusPoints: (json['bonusPoints'] as num?)?.toInt() ?? 500,
        puzzle: PuzzleModel.fromJson(json['puzzle'] as Map<String, dynamic>),
        solved: json['solved'] == true,
        attemptsCount: (json['attemptsCount'] as num?)?.toInt() ?? 0,
        pointsEarned: (json['pointsEarned'] as num?)?.toInt() ?? 0,
        resetAt: DateTime.parse(json['resetAt'].toString()),
      );
}

class DailyLeaderboardEntry {
  final int rank;
  final String userId;
  final String name;
  final String? avatarUrl;
  final String institutionName;
  final int pointsEarned;
  final DateTime solvedAt;
  final bool isMe;

  DailyLeaderboardEntry({
    required this.rank,
    required this.userId,
    required this.name,
    this.avatarUrl,
    this.institutionName = '',
    required this.pointsEarned,
    required this.solvedAt,
    required this.isMe,
  });

  factory DailyLeaderboardEntry.fromJson(Map<String, dynamic> json) =>
      DailyLeaderboardEntry(
        rank: (json['rank'] as num?)?.toInt() ?? 0,
        userId: json['userId']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        avatarUrl: json['avatarUrl']?.toString(),
        institutionName: json['institutionName']?.toString() ?? '',
        pointsEarned: (json['pointsEarned'] as num?)?.toInt() ?? 0,
        solvedAt: DateTime.parse(json['solvedAt'].toString()),
        isMe: json['isMe'] == true,
      );
}

final dailyChallengeProvider = FutureProvider<DailyChallenge?>((ref) async {
  final res = await DioClient.instance.client.get('/games/daily-challenge');
  if (res.data == null) return null;
  return DailyChallenge.fromJson(res.data as Map<String, dynamic>);
});

final dailyLeaderboardProvider =
    FutureProvider<List<DailyLeaderboardEntry>>((ref) async {
  final res = await CommunityClient.instance.client
      .get('/community/games/daily-leaderboard');
  final raw = (res.data as List?) ?? [];
  return raw
      .map((e) => DailyLeaderboardEntry.fromJson(e as Map<String, dynamic>))
      .toList();
});

// ─── MY STATS ───
class PlayerStats {
  final int totalScore;
  final int gamesPlayed;
  final int streak;

  PlayerStats({
    required this.totalScore,
    required this.gamesPlayed,
    required this.streak,
  });

  factory PlayerStats.fromJson(Map<String, dynamic> json) => PlayerStats(
        totalScore: (json['totalScore'] as num?)?.toInt() ?? 0,
        gamesPlayed: (json['gamesPlayed'] as num?)?.toInt() ?? 0,
        streak: (json['streak'] as num?)?.toInt() ?? 0,
      );
}

// ─── PROVIDERS ───
final puzzleProvider = FutureProvider<PuzzleModel?>((ref) async {
  final res = await DioClient.instance.client.get('/games/puzzle');
  if (res.data == null) return null;
  return PuzzleModel.fromJson(res.data as Map<String, dynamic>);
});

final quizProvider = FutureProvider<List<QuizQuestion>>((ref) async {
  final res = await DioClient.instance.client.get('/games/quiz');
  final raw = (res.data as List?) ?? [];
  return raw.map((e) => QuizQuestion.fromJson(e as Map<String, dynamic>)).toList();
});

final leaderboardProvider = FutureProvider<List<LeaderboardEntry>>((ref) async {
  final res = await CommunityClient.instance.client
      .get('/community/games/leaderboard');
  final raw = (res.data as List?) ?? [];
  return raw.map((e) => LeaderboardEntry.fromJson(e as Map<String, dynamic>)).toList();
});

final myStatsProvider = FutureProvider<PlayerStats>((ref) async {
  final res = await DioClient.instance.client.get('/games/my-stats');
  return PlayerStats.fromJson(res.data as Map<String, dynamic>);
});
