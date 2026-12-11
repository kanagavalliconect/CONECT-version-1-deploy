
import {
  OnGatewayConnection,
  OnGatewayDisconnect,
  OnGatewayInit,
  WebSocketGateway,
  WebSocketServer,
  SubscribeMessage,
  ConnectedSocket,
  MessageBody,
} from '@nestjs/websockets';

import { UnauthorizedException } from '@nestjs/common';
import { Server, Socket } from 'socket.io';
import { verify } from 'jsonwebtoken';

import { PrismaService } from '../../database/prisma.service';
import { InstitutionContextService } from '../../database/institution-context.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@WebSocketGateway({
  namespace: '/social-chat',
  cors: {
    origin: '*',
  },
})
export class SocialChatGateway
  implements OnGatewayInit, OnGatewayConnection, OnGatewayDisconnect
{
  @WebSocketServer()
  server: Server;

  constructor(
    private readonly prisma: PrismaService,
    private readonly institutionContext: InstitutionContextService,
  ) {}

  afterInit(server: Server) {
    server.use((socket, next) => {
      this.authenticateSocket(socket)
        .then(() => next())
        .catch(() => next(new Error('Unauthorized')));
    });
  }

  private async authenticateSocket(socket: Socket): Promise<void> {
    const token =
      socket.handshake.auth?.token ||
      socket.handshake.headers.authorization?.replace(/^Bearer\s+/i, '');

    if (!token || typeof token !== 'string') {
      throw new UnauthorizedException();
    }

    const secret = process.env.JWT_SECRET;
    if (!secret) throw new UnauthorizedException();

    const payload = verify(token, secret) as {
      sub?: string;
      role?: string;
    };

    if (!payload.sub) {
      throw new UnauthorizedException();
    }

    const institution = payload.role?.startsWith('COLLEGE_') ? 'COLLEGE' : 'SCHOOL';
    socket.data.institution = institution;
    socket.use((_, next) =>
      this.institutionContext.run(institution, next),
    );

    const user = await this.institutionContext.run(institution, () =>
      this.prisma.user.findUnique({
        where: { id: payload.sub },
        select: {
          id: true,
          email: true,
          name: true,
          role: true,
          schoolId: true,
          status: true,
        },
      }),
    );

    if (!user || user.status !== 'ACTIVE') {
      throw new UnauthorizedException();
    }

    const authenticatedUser: JwtUser = {
      id: user.id,
      sub: user.id,
      email: user.email,
      name: user.name,
      role: user.role,
      schoolId: user.schoolId,
      status: user.status,
    };

    socket.data.user = authenticatedUser;
  }

  handleConnection(client: Socket) {
    const user = client.data.user as JwtUser | undefined;

    if (!user) {
      client.disconnect(true);
      return;
    }

    // Users can join only their own server-assigned room.
    client.join(`user:${user.id}`);

    console.log(`Social chat connected: ${user.id}`);
  }

  handleDisconnect(client: Socket) {
    const user = client.data.user as JwtUser | undefined;

    if (user) {
      console.log(`Social chat disconnected: ${user.id}`);
    }
  }

  // Validate mutual following before sending typing events.
  private async canCommunicate(
    userId: string,
    partnerId: string,
  ): Promise<boolean> {
    if (
      !partnerId ||
      typeof partnerId !== 'string' ||
      userId === partnerId
    ) {
      return false;
    }

    const [partner, outgoingFollow, incomingFollow] = await Promise.all([
      this.prisma.user.findFirst({
        where: {
          id: partnerId,
          status: 'ACTIVE',
        },
        select: { id: true },
      }),
      this.prisma.follow.findFirst({
        where: {
          followerId: userId,
          followingId: partnerId,
        },
        select: { id: true },
      }),
      this.prisma.follow.findFirst({
        where: {
          followerId: partnerId,
          followingId: userId,
        },
        select: { id: true },
      }),
    ]);

    return !!partner && !!outgoingFollow && !!incomingFollow;
  }

  @SubscribeMessage('typing:start')
  async handleTypingStart(
    @ConnectedSocket() client: Socket,
    @MessageBody() data: { receiverId?: string },
  ) {
    const user = client.data.user as JwtUser;
    const receiverId = data?.receiverId;

    if (
      typeof receiverId !== 'string' ||
      !(await this.canCommunicate(user.id, receiverId))
    ) {
      return;
    }

    this.server.to(`user:${receiverId}`).emit('typing:start', {
      senderId: user.id,
    });
  }

  @SubscribeMessage('typing:stop')
  async handleTypingStop(
    @ConnectedSocket() client: Socket,
    @MessageBody() data: { receiverId?: string },
  ) {
    const user = client.data.user as JwtUser;
    const receiverId = data?.receiverId;

    if (
      typeof receiverId !== 'string' ||
      !(await this.canCommunicate(user.id, receiverId))
    ) {
      return;
    }

    this.server.to(`user:${receiverId}`).emit('typing:stop', {
      senderId: user.id,
    });
  }


notifyNewMessage(message: {
  id: string;
  conversationId: string | null;
  senderId: string;
  receiverId: string;
  content: string;
  createdAt: Date;
  readAt: Date | null;
}) {
  // Social chat messages must belong to a conversation.
  if (!message.conversationId) {
    return;
  }

  this.server.to(`user:${message.receiverId}`).emit(
    'message:new',
    message,
  );
}


  
  // Called after incoming messages have been marked as read.
  notifyRead(
    senderId: string,
    readerId: string,
    readAt: Date,
  ) {
    this.server.to(`user:${senderId}`).emit('message:read', {
      readerId,
      readAt,
    });
  }
}
