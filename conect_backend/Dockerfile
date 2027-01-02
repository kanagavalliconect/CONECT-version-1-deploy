# ============================================
# Multi-stage build for NestJS backend
# ============================================

# Stage 1: Build
FROM node:20-alpine AS builder

WORKDIR /app

COPY package*.json ./
COPY prisma ./prisma/

RUN npm ci

COPY . .

RUN npx prisma generate
RUN npm run build

# Stage 2: Runtime
FROM node:20-alpine

WORKDIR /app

RUN apk add --no-cache openssl

COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/prisma ./prisma
COPY --from=builder /app/package*.json ./

EXPOSE 3000

CMD ["sh", "-c", "export DATABASE_URL=\"${SCHOOL_DATABASE_URL:-$DATABASE_URL}\" && (npx prisma migrate resolve --rolled-back 20270104120000_digital_forms || true) && npx prisma migrate deploy && node dist/main.js"]
