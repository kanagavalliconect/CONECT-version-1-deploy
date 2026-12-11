const { PrismaClient } = require('@prisma/client');
const bcrypt = require('bcrypt');
const prisma = new PrismaClient();

(async () => {
  const email = 'ekanagavalli28@gmail.com';
  const hashed = await bcrypt.hash('admin123', 10);

  await prisma.user.upsert({
    where: { email },
    update: {
      password: hashed,
      role: 'SUPER_ADMIN',
    },
    create: {
      id: 'user-ekanagavalli',
      email,
      password: hashed,
      name: 'Ekanagavalli',
      role: 'SUPER_ADMIN',
      schoolId: 'seed-school-001',
    },
  });

  console.log('✅ User created/updated successfully');
  console.log('   email    :', email);
  console.log('   password : admin123');
  console.log('   role     : SUPER_ADMIN');
  console.log('   schoolId : seed-school-001');

  await prisma.$disconnect();
})().catch((e) => {
  console.error('❌', e.message);
  process.exit(1);
});
