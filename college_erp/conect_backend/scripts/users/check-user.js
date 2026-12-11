const { PrismaClient } = require('@prisma/client');
const bcrypt = require('bcrypt');

const prisma = new PrismaClient();

(async () => {
  const email = 'ekanagavalli28@gmail.com';
  const u = await prisma.user.findUnique({ where: { email } });

  if (!u) {
    console.log('❌ USER NOT FOUND in DB:', email);
    await prisma.$disconnect();
    return;
  }

  console.log('✅ User found');
  console.log('   id       :', u.id);
  console.log('   email    :', u.email);
  console.log('   name     :', u.name);
  console.log('   role     :', u.role);
  console.log('   schoolId :', u.schoolId);

  const match = await bcrypt.compare('admin123', u.password);
  console.log('   password matches admin123 :', match);

  await prisma.$disconnect();
})().catch((e) => {
  console.error('❌', e.message);
  process.exit(1);
});
