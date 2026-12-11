ALTER TABLE "Theme"
  ALTER COLUMN "primaryColor" SET DEFAULT '#0F172A',
  ALTER COLUMN "secondaryColor" SET DEFAULT '#1E293B',
  ALTER COLUMN "accentColor" SET DEFAULT '#2563EB',
  ALTER COLUMN "sidebarColor" SET DEFAULT '#0F172A';

-- Rows without a Super Admin assignment represent the institution default.
UPDATE "Theme"
SET "themeName" = 'Default',
    "primaryColor" = '#0F172A',
    "secondaryColor" = '#1E293B',
    "accentColor" = '#2563EB',
    "sidebarColor" = '#0F172A',
    "backgroundColor" = '#F7F8FA',
    "surfaceColor" = '#FFFFFF',
    "textColor" = '#1F1B1C',
    "themeMode" = 'light'
WHERE NOT EXISTS (
  SELECT 1
  FROM "User" AS assigner
  WHERE assigner."id" = "Theme"."updatedBy"
    AND assigner."role" = 'SUPER_ADMIN'
);
