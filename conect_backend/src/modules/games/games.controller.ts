import { Body, Controller, Get, Param, Post, UseGuards } from '@nestjs/common';
import { IsInt, IsString, Min } from 'class-validator';
import { GamesService } from './games.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';

class SubmitMoveDto {
  @IsString() move: string;
  @IsInt() @Min(0) timeTaken: number;
}

class SubmitQuizDto {
  @IsInt() @Min(0) correct: number;
  @IsInt() @Min(1) total: number;
  @IsInt() @Min(0) timeTaken: number;
}

@Controller('games')
@UseGuards(JwtAuthGuard, ModuleAccessGuard)
@RequireModule('games')
export class GamesController {
  constructor(private games: GamesService) {}

  @Get('puzzle')
  getPuzzle(@CurrentUser() user: JwtUser) {
    return this.games.getCurrentPuzzle(user);
  }

  @Get('quiz')
  getQuiz() {
    return this.games.getQuiz();
  }

  @Get('leaderboard')
  leaderboard(@CurrentUser() user: JwtUser) {
    return this.games.leaderboard(user);
  }

  @Get('my-stats')
  myStats(@CurrentUser() user: JwtUser) {
    return this.games.myStats(user);
  }

  @Get('daily-challenge')
  getDailyChallenge(@CurrentUser() user: JwtUser) {
    return this.games.getDailyChallenge(user);
  }

  @Get('daily-leaderboard')
  getDailyLeaderboard(@CurrentUser() user: JwtUser) {
    return this.games.getDailyLeaderboard(user);
  }

  @Post('daily-challenge/:id/submit')
  submitDaily(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: SubmitMoveDto,
  ) {
    return this.games.submitDailyChallenge(user, id, dto.move, dto.timeTaken);
  }

  @Post('puzzle/:id/submit')
  submit(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: SubmitMoveDto,
  ) {
    return this.games.submit(user, id, dto.move, dto.timeTaken);
  }

    // ─── NEW ARCADE ROUTES ───
  @Post('arcade/submit')
  submitArcadeScore(
    @CurrentUser() user: JwtUser,
    @Body() body: { gameType: string; score: number },
  ) {
    return this.games.submitArcadeScore(user, body.gameType, body.score);
  }

  @Get('arcade/leaderboard/:gameType')
  getArcadeLeaderboard(@Param('gameType') gameType: string) {
    return this.games.getArcadeLeaderboard(gameType);
  }

  @Post('quiz/submit')
  submitQuiz(@CurrentUser() user: JwtUser, @Body() dto: SubmitQuizDto) {
    return this.games.submitQuiz(user, dto.correct, dto.total, dto.timeTaken);
  }
}