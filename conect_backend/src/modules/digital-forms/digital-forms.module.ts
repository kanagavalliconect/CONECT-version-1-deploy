import { Module } from '@nestjs/common';
import { DigitalFormsController } from './digital-forms.controller';
import { DigitalFormsService } from './digital-forms.service';
import { NotificationsModule } from '../notifications/notifications.module';

@Module({ imports: [NotificationsModule], controllers: [DigitalFormsController], providers: [DigitalFormsService] })
export class DigitalFormsModule {}
