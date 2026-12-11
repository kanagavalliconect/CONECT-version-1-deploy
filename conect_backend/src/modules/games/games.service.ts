import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Injectable()
export class GamesService {
  constructor(private prisma: PrismaService) {}

  async getCurrentPuzzle(user: JwtUser) {
    const puzzle = await this.prisma.gamePuzzle.findFirst({
      orderBy: { createdAt: 'desc' },
    });
    if (!puzzle) return null;
    return {
      id: puzzle.id,
      title: puzzle.title,
      fen: puzzle.fen,
      difficulty: puzzle.difficulty,
      category: puzzle.category,
    };
  }

    async submitArcadeScore(user: JwtUser, gameType: any, score: number) {
    return this.prisma.arcadeScore.create({
      data: {
        gameType,
        userId: user.id,
        score,
      },
    });
  }

  async getArcadeLeaderboard(gameType: any) {
    // This pulls the top 10 scores across ALL schools for this specific game
    const scores = await this.prisma.arcadeScore.groupBy({
      by: ['userId'],
      where: { gameType },
      _max: { score: true }, // Get their highest score, not sum
      orderBy: { _max: { score: 'desc' } },
      take: 10,
    });

    const userIds = scores.map((s) => s.userId);
    const users = await this.prisma.user.findMany({
      where: { id: { in: userIds } },
      select: { 
        id: true, 
        name: true, 
        avatarUrl: true,
        school: { select: { name: true } } // Show their school on the global leaderboard
      },
    });

    const userMap = Object.fromEntries(users.map((u) => [u.id, u]));

    return scores.map((s, idx) => ({
      rank: idx + 1,
      userId: s.userId,
      name: userMap[s.userId]?.name ?? 'Unknown',
      avatarUrl: userMap[s.userId]?.avatarUrl ?? null,
      schoolName: userMap[s.userId]?.school?.name ?? 'Unknown School',
      highScore: s._max.score ?? 0,
    }));
  }

  async getQuiz() {
    // Return 5 random quiz questions from a JSON field or hardcoded set
    // For now, hardcode a starter quiz — you can move these to a table later
    const quizzes = [
      {
        id: 'q1',
        question: 'Which is the largest planet in our solar system?',
        options: ['Earth', 'Jupiter', 'Saturn', 'Neptune'],
        correctIndex: 1,
        category: 'Science',
      },
      {
        id: 'q2',
        question: 'What is 15 × 12?',
        options: ['180', '170', '190', '200'],
        correctIndex: 0,
        category: 'Math',
      },
      {
        id: 'q3',
        question: 'Who wrote "Romeo and Juliet"?',
        options: ['Charles Dickens', 'Jane Austen', 'William Shakespeare', 'Mark Twain'],
        correctIndex: 2,
        category: 'Literature',
      },
      {
        id: 'q4',
        question: 'What is the chemical symbol for gold?',
        options: ['Au', 'Ag', 'Gd', 'Go'],
        correctIndex: 0,
        category: 'Science',
      },
      {
        id: 'q5',
        question: 'In which year did India gain independence?',
        options: ['1945', '1947', '1950', '1952'],
        correctIndex: 1,
        category: 'History',
      },
    ];

    // Shuffle
    return quizzes.sort(() => Math.random() - 0.5).slice(0, 5);
  }

  async leaderboard(user: JwtUser) {
    // School-scoped leaderboard
    const users = await this.prisma.user.findMany({
      where: { schoolId: user.schoolId },
      select: { id: true, name: true, avatarUrl: true },
    });

    const scores = await this.prisma.gameScore.groupBy({
      by: ['userId'],
      where: { userId: { in: users.map((u) => u.id) } },
      _sum: { score: true },
      orderBy: { _sum: { score: 'desc' } },
      take: 20,
    });

    const userMap = Object.fromEntries(users.map((u) => [u.id, u]));

    return scores.map((s, idx) => ({
      rank: idx + 1,
      userId: s.userId,
      name: userMap[s.userId]?.name ?? 'Unknown',
      avatarUrl: userMap[s.userId]?.avatarUrl ?? null,
      totalScore: s._sum.score ?? 0,
      isMe: s.userId === user.id,
    }));
  }

  async myStats(user: JwtUser) {
    const scores = await this.prisma.gameScore.findMany({
      where: { userId: user.id },
      orderBy: { createdAt: 'desc' },
      take: 30,
    });

    const totalScore = scores.reduce((sum, s) => sum + s.score, 0);
    const gamesPlayed = scores.length;

    // Calculate streak
    let streak = 0;
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const dates = new Set(
      scores.map((s) => {
        const d = new Date(s.createdAt);
        d.setHours(0, 0, 0, 0);
        return d.getTime();
      }),
    );

    let checkDate = today;
    while (dates.has(checkDate.getTime())) {
      streak++;
      checkDate.setDate(checkDate.getDate() - 1);
    }

    return {
      totalScore,
      gamesPlayed,
      streak,
      rank: 0, // filled by leaderboard
    };
  }

  async submit(user: JwtUser, puzzleId: string, move: string, timeTaken: number) {
    const puzzle = await this.prisma.gamePuzzle.findUnique({
      where: { id: puzzleId },
    });
    if (!puzzle) throw new NotFoundException('Puzzle not found');

    // Basic validation: compare to solution
    const normalizedMove = move.trim().toLowerCase().replace(/[+#]/g, '');
    const normalizedSolution = puzzle.solution.trim().toLowerCase().replace(/[+#]/g, '');
    const correct = normalizedMove === normalizedSolution;

    if (!correct) return { correct: false, score: 0 };

    const baseScore = puzzle.difficulty === 'EASY' ? 100
      : puzzle.difficulty === 'MEDIUM' ? 200 : 300;
    const timeBonus = Math.max(0, 60 - timeTaken);
    const score = baseScore + timeBonus;

    await this.prisma.gameScore.create({
      data: { puzzleId, userId: user.id, score },
    });

    return { correct: true, score, message: 'Excellent move!' };
  }

    async getDailyChallenge(user: JwtUser) {
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    // Find or create today's challenge
    let challenge = await this.prisma.dailyChallenge.findUnique({
      where: { date: today },
      include: { puzzle: true },
    });

    // Auto-create if missing — pick a random puzzle
    if (!challenge) {
      const allPuzzles = await this.prisma.gamePuzzle.findMany();
      if (allPuzzles.length === 0) return null;

      const randomPuzzle = allPuzzles[Math.floor(Math.random() * allPuzzles.length)];

      challenge = await this.prisma.dailyChallenge.create({
        data: {
          date: today,
          puzzleId: randomPuzzle.id,
          bonusPoints: 500,
        },
        include: { puzzle: true },
      });
    }

    // Check user's attempt status
    const attempt = await this.prisma.dailyChallengeAttempt.findUnique({
      where: {
        challengeId_userId: {
          challengeId: challenge.id,
          userId: user.id,
        },
      },
    });

    // Calculate time until reset (midnight)
    const tomorrow = new Date(today);
    tomorrow.setDate(tomorrow.getDate() + 1);

    return {
      id: challenge.id,
      date: challenge.date.toISOString(),
      bonusPoints: challenge.bonusPoints,
      puzzle: {
        id: challenge.puzzle.id,
        title: challenge.puzzle.title,
        fen: challenge.puzzle.fen,
        difficulty: challenge.puzzle.difficulty,
      },
      solved: attempt?.solved ?? false,
      attemptsCount: attempt?.attemptsCount ?? 0,
      pointsEarned: attempt?.pointsEarned ?? 0,
      resetAt: tomorrow.toISOString(),
    };
  }

  async submitDailyChallenge(
    user: JwtUser,
    challengeId: string,
    move: string,
    timeTaken: number,
  ) {
    const challenge = await this.prisma.dailyChallenge.findUnique({
      where: { id: challengeId },
      include: { puzzle: true },
    });
    if (!challenge) throw new NotFoundException('Daily challenge not found');

    // Check if already solved
    const existing = await this.prisma.dailyChallengeAttempt.findUnique({
      where: {
        challengeId_userId: {
          challengeId,
          userId: user.id,
        },
      },
    });

    if (existing?.solved) {
      return {
        correct: true,
        alreadySolved: true,
        pointsEarned: existing.pointsEarned,
        message: 'You already solved today\'s challenge!',
      };
    }

    // Validate move
    const normalizedMove = move.trim().toLowerCase().replace(/[+#]/g, '');
    const normalizedSolution = challenge.puzzle.solution
      .trim()
      .toLowerCase()
      .replace(/[+#]/g, '');
    const correct = normalizedMove === normalizedSolution;

    if (!correct) {
      // Increment attempt count even if wrong
      await this.prisma.dailyChallengeAttempt.upsert({
        where: {
          challengeId_userId: {
            challengeId,
            userId: user.id,
          },
        },
        update: { attemptsCount: { increment: 1 } },
        create: {
          challengeId,
          userId: user.id,
          solved: false,
          pointsEarned: 0,
          attemptsCount: 1,
        },
      });

      return { correct: false, pointsEarned: 0, message: 'Not quite. Try again!' };
    }

    // Correct — award points
    const timeBonus = Math.max(0, 120 - timeTaken) * 2;
    const totalPoints = challenge.bonusPoints + timeBonus;

    await this.prisma.dailyChallengeAttempt.upsert({
      where: {
        challengeId_userId: {
          challengeId,
          userId: user.id,
        },
      },
      update: {
        solved: true,
        pointsEarned: totalPoints,
      },
      create: {
        challengeId,
        userId: user.id,
        solved: true,
        pointsEarned: totalPoints,
        attemptsCount: 1,
      },
    });

    // Add to leaderboard
    await this.prisma.gameScore.create({
      data: {
        puzzleId: challenge.puzzleId,
        userId: user.id,
        score: totalPoints,
      },
    });

    return {
      correct: true,
      alreadySolved: false,
      pointsEarned: totalPoints,
      message: '🎉 Daily Challenge solved!',
    };
  }

  async getDailyLeaderboard(user: JwtUser) {
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    const challenge = await this.prisma.dailyChallenge.findUnique({
      where: { date: today },
      include: {
        attempts: {
          where: { solved: true },
          orderBy: { createdAt: 'asc' },
          include: {
            user: { select: { id: true, name: true, avatarUrl: true } },
          },
          take: 20,
        },
      },
    });

    if (!challenge) return [];

    return challenge.attempts.map((attempt, idx) => ({
      rank: idx + 1,
      userId: attempt.user.id,
      name: attempt.user.name,
      avatarUrl: attempt.user.avatarUrl,
      pointsEarned: attempt.pointsEarned,
      solvedAt: attempt.createdAt.toISOString(),
      isMe: attempt.user.id === user.id,
    }));
  }

  async submitQuiz(user: JwtUser, correct: number, total: number, timeTaken: number) {
    const score = correct * 50 + Math.max(0, 60 - timeTaken) * 2;

    // Store as a GameScore without a puzzle (need nullable puzzleId or use a special ID)
    // For now we skip DB write — the score is returned for immediate feedback
    // In production, create a QuizAttempt table

    return {
      score,
      correct,
      total,
      accuracy: total > 0 ? Math.round((correct / total) * 100) : 0,
    };
  }
}