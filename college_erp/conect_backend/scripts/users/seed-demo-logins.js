// Demo logins for the COLLEGE database only. Run with COLLEGE_DATABASE_URL pointing at it:
//   DATABASE_URL="$COLLEGE_DATABASE_URL" node scripts/users/seed-demo-logins.js
const { PrismaClient } = require('@prisma/client');
const bcrypt = require('bcrypt');
const prisma = new PrismaClient();

const PASSWORD = 'Demo@1234';
const USERS = [
  ['superadmin@college.demo', 'Demo Super Admin', 'SUPER_ADMIN'],
  ['admin@college.demo', 'Demo College Admin', 'COLLEGE_ADMIN'],
  ['teacher@college.demo', 'Demo Teacher', 'COLLEGE_FACULTY'],
  ['student@college.demo', 'Demo Student', 'COLLEGE_STUDENT'],
  ['parent@college.demo', 'Demo Parent', 'PARENT'],
];

(async () => {
  const college = await prisma.college.findFirst({ orderBy: { createdAt: 'asc' } });
  const password = await bcrypt.hash(PASSWORD, 10);
  for (const [email, name, role] of USERS) {
    await prisma.user.upsert({
      where: { email },
      update: { password, name, role, isActive: true, collegeId: role === 'SUPER_ADMIN' ? null : college?.id ?? null },
      create: { email, password, name, role, collegeId: role === 'SUPER_ADMIN' ? null : college?.id ?? null },
    });
    console.log(`${role.padEnd(16)} ${email} / ${PASSWORD}`);
  }
  await prisma.$disconnect();
})().catch((e) => { console.error(e); process.exit(1); });
