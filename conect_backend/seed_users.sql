INSERT INTO "User" (id, email, "passwordHash", "firstName", "lastName", role, "createdAt", "updatedAt")
VALUES
  (gen_random_uuid()::text, 'superadmin@conect.app', '$2b$10$ID0pHn3Q0XBMYWw7pFQoZeWlDb2i4THfx9zHYywBKM4I0fSm7W1SW', 'Super', 'Admin', 'SUPER_ADMIN', NOW(), NOW()),
  (gen_random_uuid()::text, 'admin@conect.app', '$2b$10$ID0pHn3Q0XBMYWw7pFQoZeWlDb2i4THfx9zHYywBKM4I0fSm7W1SW', 'School', 'Admin', 'ADMIN', NOW(), NOW())
ON CONFLICT (email) DO UPDATE SET
  "passwordHash" = EXCLUDED."passwordHash",
  "updatedAt" = NOW();