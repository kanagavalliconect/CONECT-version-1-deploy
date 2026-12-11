INSERT INTO "User" (id, email, "passwordHash", "firstName", "lastName", role, "createdAt", "updatedAt")
VALUES
  (gen_random_uuid()::text, 'superadmin@conect.app', '$2b$10$ybFmCGYpGrc1WDNiurtKT.Pl0Cn2MI94VB6mUZbSLzN75fIT5FqOK', 'Super', 'Admin', 'SUPER_ADMIN', NOW(), NOW()),
  (gen_random_uuid()::text, 'admin@conect.app', '$2b$10$ybFmCGYpGrc1WDNiurtKT.Pl0Cn2MI94VB6mUZbSLzN75fIT5FqOK', 'School', 'Admin', 'ADMIN', NOW(), NOW())
ON CONFLICT (email) DO UPDATE SET
  "passwordHash" = EXCLUDED."passwordHash",
  "updatedAt" = NOW();