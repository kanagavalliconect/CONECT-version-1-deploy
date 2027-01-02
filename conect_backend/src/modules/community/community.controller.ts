import { Controller, Get, Param, Post, Patch, Delete, Query, Body, Req, UseGuards } from '@nestjs/common';
import { Request } from 'express';
import { CommunityAuthGuard, CommunityActor, CommunitySource } from './community-auth.guard';
import { CommunityService } from './community.service';
import { r2Storage } from '../feeds/r2-storage.service';

interface CommunityRequest extends Request { communityActor: CommunityActor; }

@Controller('community')
@UseGuards(CommunityAuthGuard)
export class CommunityController {
  constructor(private readonly community: CommunityService) {}

  @Get('feed')
  feed(
    @Req() req: CommunityRequest,
    @Query('page') page?: string,
    @Query('limit') limit?: string,
    @Query('following') following?: string,
    @Query('authorSource') authorSource?: CommunitySource,
    @Query('authorId') authorId?: string,
    @Query('source') source?: CommunitySource,
    @Query('cursor') cursor?: string,
    @Query('category') category?: string,
  ) {
    return this.community.feed(
      req.communityActor,
      Number(page) || 1,
      Number(limit) || 25,
      following === 'true',
      authorSource,
      authorId,
      source,
      cursor,
      category,
    );
  }

  @Post('feed/school/:id/clap')
  clapSchoolPost(@Req() req: CommunityRequest, @Param('id') id: string, @Body('on') on?: boolean) {
    return this.community.clapSchoolPost(req.communityActor, id, on !== false);
  }

  @Post('feed/school/:id/circulate')
  circulateSchoolPost(@Req() req: CommunityRequest, @Param('id') id: string, @Body('on') on?: boolean) {
    return this.community.circulateSchoolPost(req.communityActor, id, on !== false);
  }

  @Get('feed/school/:id/comments')
  schoolPostComments(@Req() req: CommunityRequest, @Param('id') id: string) {
    return this.community.schoolPostComments(req.communityActor, id);
  }

  @Post('feed/school/:id/comments')
  addSchoolPostComment(@Req() req: CommunityRequest, @Param('id') id: string, @Body() body: { content?: string; parentId?: string }) {
    return this.community.addSchoolPostComment(req.communityActor, id, body?.content, body?.parentId);
  }

  @Patch('feed/comments/:commentId')
  updateCommunityComment(@Req() req: CommunityRequest, @Param('commentId') id: string, @Body('content') content?: string) {
    return this.community.updateCommunityComment(req.communityActor, id, content);
  }

  @Delete('feed/comments/:commentId')
  deleteCommunityComment(@Req() req: CommunityRequest, @Param('commentId') id: string) {
    return this.community.deleteCommunityComment(req.communityActor, id);
  }

  @Get('profiles')
  profiles(@Req() req: CommunityRequest, @Query('search') search?: string) {
    return this.community.searchProfiles(search, req.communityActor);
  }

  @Get('follow-requests')
  followRequests(@Req() req: CommunityRequest) {
    return this.community.followRequests(req.communityActor);
  }

  @Patch('follow-requests/:source/:id')
  respondToFollowRequest(
    @Req() req: CommunityRequest,
    @Param('source') source: CommunitySource,
    @Param('id') id: string,
    @Body('accept') accept?: boolean,
  ) {
    return this.community.respondToFollowRequest(req.communityActor, source, id, accept === true);
  }

  @Get('careers')
  careers(@Req() req: CommunityRequest, @Query('source') source?: CommunitySource) {
    return this.community.discoveryCareers(req.communityActor, source);
  }

  @Get('events')
  events(
    @Req() req: CommunityRequest,
    @Query('category') category?: string,
    @Query('source') source?: CommunitySource,
  ) {
    return this.community.discoveryEvents(req.communityActor, category, source);
  }

  @Get('games/leaderboard')
  gamesLeaderboard(@Req() req: CommunityRequest) {
    return this.community.gamesLeaderboard(req.communityActor);
  }

  @Get('games/daily-leaderboard')
  dailyGamesLeaderboard(@Req() req: CommunityRequest) {
    return this.community.dailyGamesLeaderboard(req.communityActor);
  }

  @Get('careers/:source/:id')
  career(@Req() req: CommunityRequest, @Param('source') source: CommunitySource, @Param('id') id: string) {
    return this.community.discoveryCareer(req.communityActor, source, id);
  }

  @Post('careers/:source/:id/save')
  saveCareer(
    @Req() req: CommunityRequest,
    @Param('source') source: CommunitySource,
    @Param('id') id: string,
  ) {
    return this.community.toggleCareerSave(req.communityActor, source, id);
  }

  @Post('careers/:source/:id/apply')
  async applyCareer(
    @Req() req: CommunityRequest,
    @Param('source') source: CommunitySource,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    const resumeUrl = typeof body?.resumeUrl === 'string' && body.resumeUrl.startsWith('data:')
      ? await r2Storage.uploadDataUri(body.resumeUrl, req.communityActor.id, 'career-resumes', body.resumeFileName || 'resume')
      : body?.resumeUrl;
    return this.community.applyForCareer(req.communityActor, source, id, { ...body, resumeUrl });
  }

  @Get('events/:source/:id')
  event(@Req() req: CommunityRequest, @Param('source') source: CommunitySource, @Param('id') id: string) {
    return this.community.discoveryEvent(req.communityActor, source, id);
  }

  @Post('events/:source/:id/rsvp')
  setEventRsvp(
    @Req() req: CommunityRequest,
    @Param('source') source: CommunitySource,
    @Param('id') id: string,
    @Body('on') on?: boolean,
  ) {
    return this.community.setEventRsvp(req.communityActor, source, id, on !== false);
  }

  @Get('events/:source/:id/attendees')
  eventAttendees(@Req() req: CommunityRequest, @Param('source') source: CommunitySource, @Param('id') id: string) {
    return this.community.eventAttendees(req.communityActor, source, id);
  }

  @Get('events/:source/:id/registrations')
  eventRegistrations(@Req() req: CommunityRequest, @Param('source') source: CommunitySource, @Param('id') id: string) {
    return this.community.eventRegistrations(req.communityActor, source, id);
  }

  @Get('profiles/:source/:id')
  profile(@Req() req: CommunityRequest, @Param('source') source: CommunitySource, @Param('id') id: string) {
    return this.community.profile(source, id, req.communityActor);
  }

  @Post('profiles/:source/:id/follow')
  follow(@Req() req: CommunityRequest, @Param('source') source: CommunitySource, @Param('id') id: string, @Body('on') on?: boolean) {
    return this.community.setFollow(req.communityActor, source, id, on !== false);
  }

  @Get('profiles/:source/:id/followers')
  followers(@Param('source') source: CommunitySource, @Param('id') id: string) {
    return this.community.followList(source, id, 'followers');
  }

  @Get('profiles/:source/:id/following')
  following(@Param('source') source: CommunitySource, @Param('id') id: string) {
    return this.community.followList(source, id, 'following');
  }

  @Get('chat/threads')
  chatThreads(@Req() req: CommunityRequest) {
    return this.community.chatThreads(req.communityActor);
  }

  @Get('chat/unread-count')
  chatUnreadCount(@Req() req: CommunityRequest) {
    return this.community.chatUnreadCount(req.communityActor);
  }

  @Get('chat/:source/:id/messages')
  chatMessages(@Req() req: CommunityRequest, @Param('source') source: CommunitySource, @Param('id') id: string) {
    return this.community.chatMessages(req.communityActor, source, id);
  }

  @Post('chat/:source/:id/messages')
  sendChatMessage(@Req() req: CommunityRequest, @Param('source') source: CommunitySource, @Param('id') id: string, @Body('content') content?: string) {
    return this.community.sendChatMessage(req.communityActor, source, id, content);
  }

  @Post('chat/:source/:id/read')
  markChatRead(@Req() req: CommunityRequest, @Param('source') source: CommunitySource, @Param('id') id: string) {
    return this.community.markChatRead(req.communityActor, source, id);
  }
}
