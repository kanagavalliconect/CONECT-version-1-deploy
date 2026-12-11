import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { json, urlencoded } from 'express'; // ✅ Import this
import type { NextFunction, Request, Response } from 'express';
import { verify as verifyJwt, type JwtPayload } from 'jsonwebtoken';
import { InstitutionContextService } from './database/institution-context.service';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);

  const institutionContext = app.get(InstitutionContextService);
  app.use((request: Request, _response: Response, next: NextFunction) => {
    const authorization = request.headers.authorization;
    const token = authorization?.match(/^Bearer\s+(.+)$/i)?.[1];
    let role: unknown;

    try {
      const secret = process.env.JWT_SECRET;
      if (token && secret) {
        role = (verifyJwt(token, secret) as JwtPayload).role;
      }
    } catch {
      // The JWT guard returns the usual unauthorized response for bad tokens.
    }

    const institution =
      typeof role === 'string' && role.startsWith('COLLEGE_')
        ? 'COLLEGE'
        : 'SCHOOL';
    institutionContext.run(institution, next);
  });
  
  // ✅ Allow large base64 images
  app.use(json({ limit: '10mb' }));
  app.use(urlencoded({ extended: true, limit: '10mb' }));
  
  app.setGlobalPrefix('api');
  app.enableCors();
  
  await app.listen(process.env.PORT || 3000);
}
bootstrap();
