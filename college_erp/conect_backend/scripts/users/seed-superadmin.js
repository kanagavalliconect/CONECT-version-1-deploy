const { PrismaClient } = require('@prisma/client');
const bcrypt = require('bcrypt');

const prisma = new PrismaClient();

async function main() {
  // Add collegeId column to User table if it doesn't exist
  await prisma.$queryRawUnsafe(`ALTER TABLE "User" ADD COLUMN IF NOT EXISTS "collegeId" TEXT`);
  console.log('Added collegeId column to User table');

  const password = await bcrypt.hash('password123', 10);

  // Create or find college
  let college = await prisma.college.findFirst({
    where: { code: 'COL-2026-0001' }
  });
  
  if (!college) {
    college = await prisma.college.create({
      data: {
        code: 'COL-2026-0001',
        name: 'Springfield College of Education',
        type: 'Engineering College',
        establishedYear: 2010,
        email: 'info@springfieldcollege.edu',
        phone: '+91 98765 12345',
        addressLine1: '456 Engineering Road',
        city: 'Pune',
        state: 'Maharashtra',
        country: 'India',
        pincode: '411001',
        academicYear: '2026-2027',
        departments: ['Computer Science', 'Mechanical', 'Electronics', 'Civil'],
        courses: ['B.Tech CSE', 'B.Tech ME', 'B.Tech ECE', 'B.Tech CE', 'M.Tech CSE'],
        semesterSystem: 'Semester',
        ugPrograms: ['B.Tech CSE', 'B.Tech ME', 'B.Tech ECE', 'B.Tech CE'],
        pgPrograms: ['M.Tech CSE'],
        phdPrograms: [],
        accreditation: 'NAAC A++',
        chairmanName: 'Dr. Ramesh Kulkarni',
        principalName: 'Dr. Anita Desai',
        subscriptionPlan: 'Premium',
        subscriptionStart: new Date(),
        subscriptionEnd: new Date(Date.now() + 365 * 24 * 60 * 60 * 1000),
        status: 'ACTIVE',
      },
    });
    console.log('College created:', college.name);
  } else {
    console.log('College already exists:', college.name);
  }

  // Create or find Super Admin
  let superAdmin = await prisma.user.findUnique({
    where: { email: 'super@conect.com' }
  });
  
  if (!superAdmin) {
    superAdmin = await prisma.user.create({
      data: {
        email: 'super@conect.com',
        password: password,
        name: 'Super Admin',
        role: 'SUPER_ADMIN',
        collegeId: college.id,
      },
    });
    console.log('Super Admin created:', superAdmin.email);
  } else {
    console.log('Super Admin already exists:', superAdmin.email);
  }

  // Enable all modules
  const moduleKeys = [
    'dashboard', 'staff', 'student_mgmt', 'attendance', 'timetable',
    'exams', 'results', 'homework', 'lms', 'library', 'fees',
    'events', 'careers', 'placement', 'internship',
    'clubs', 'games', 'chat', 'reports', 'transport'
  ];

  for (const m of moduleKeys) {
    const existing = await prisma.collegeModule.findFirst({
      where: { collegeId: college.id, moduleKey: m }
    });
    if (!existing) {
      await prisma.collegeModule.create({
        data: { collegeId: college.id, moduleKey: m, enabled: true },
      });
    }
  }
  console.log('All', moduleKeys.length, 'modules enabled');

  // College Admin
  let collegeAdmin = await prisma.user.findUnique({
    where: { email: 'college@admin.com' }
  });
  if (!collegeAdmin) {
    collegeAdmin = await prisma.user.create({
      data: {
        email: 'college@admin.com',
        password: password,
        name: 'College Admin',
        role: 'COLLEGE_ADMIN',
        collegeId: college.id,
      },
    });
    console.log('College Admin created');
  } else {
    console.log('College Admin already exists');
  }

  // Faculty
  let faculty = await prisma.user.findUnique({
    where: { email: 'faculty@college.com' }
  });
  if (!faculty) {
    faculty = await prisma.user.create({
      data: {
        email: 'faculty@college.com',
        password: password,
        name: 'College Faculty',
        role: 'COLLEGE_FACULTY',
        collegeId: college.id,
      },
    });
    console.log('Faculty created');
  } else {
    console.log('Faculty already exists');
  }

  // Student
  let student = await prisma.user.findUnique({
    where: { email: 'cstudent@college.com' }
  });
  if (!student) {
    student = await prisma.user.create({
      data: {
        email: 'cstudent@college.com',
        password: password,
        name: 'College Student',
        role: 'COLLEGE_STUDENT',
        collegeId: college.id,
      },
    });
    console.log('Student created');
  } else {
    console.log('Student already exists');
  }
  
  console.log('\nAll logins use password: password123');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
