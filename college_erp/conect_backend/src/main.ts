
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { ValidationPipe } from '@nestjs/common';
import { json, urlencoded, static as static_ } from 'express';
import { join } from 'path';
import { HttpExceptionFilter } from './common/filters/http-exception.filter';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);

  // CORS configuration
  app.enableCors({
    origin: true, // Temporary: reflect requesting origin
    credentials: true,
    methods: [
      'GET',
      'HEAD',
      'PUT',
      'PATCH',
      'POST',
      'DELETE',
      'OPTIONS',
    ],
    allowedHeaders: [
      'Content-Type',
      'Accept',
      'Authorization',
    ],
    optionsSuccessStatus: 204,
  });

  // Request validation
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      transform: true,
    }),
  );

  app.useGlobalFilters(new HttpExceptionFilter());

  // Serve uploaded files
  app.use(
    '/uploads',
    static_(join(__dirname, '..', 'uploads')),
  );

  // Request body limits
  app.use(json({ limit: '10mb' }));
  app.use(urlencoded({
    extended: true,
    limit: '10mb',
  }));

  app.setGlobalPrefix('api');

  const port = Number(process.env.PORT || 3001);

  await app.listen(port, '0.0.0.0');

  console.log(`Conect API running on port ${port}`);
}

bootstrap();
