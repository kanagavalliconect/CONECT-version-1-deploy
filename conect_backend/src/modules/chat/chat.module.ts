import { Module } from '@nestjs/common';
import { ChatController } from './chat.controller';
import { ChatService } from './chat.service';
import { ChatGateway } from './chat.gateway';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { ModuleAccessGuard } from '../../common/guards/module-access.guard';
import { SchoolsModule } from '../schools/schools.module';
import { NotificationsModule } from '../notifications/notifications.module';

@Module({
  imports: [SchoolsModule, NotificationsModule],
  controllers: [ChatController],
  providers: [
    ChatService,
    ChatGateway,
    SchoolScopeService,
    ModuleAccessGuard,
  ],
})
export class ChatModule {}