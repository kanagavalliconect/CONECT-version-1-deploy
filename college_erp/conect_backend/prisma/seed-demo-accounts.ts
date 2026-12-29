import { PrismaClient, Role } from '@prisma/client';
import bcrypt from 'bcrypt';

const prisma = new PrismaClient();
const demoPassword = process.env.DEMO_ACCOUNT_PASSWORD ?? '';

if (!demoPassword || demoPassword.length < 12) {
  throw new Error('Set DEMO_ACCOUNT_PASSWORD to the requested strong demo password.');
}

async function main() {
  // bcrypt's callback and promise overloads are both exposed in @types/bcrypt.
  // Keep the awaited result explicitly typed as a string for Prisma writes.
  const password: string = await bcrypt.hash(demoPassword, 12) as string;

  // Seed the college catalog idempotently so the Super Admin catalog is
  // populated even when this database has not had the general seed run.
  const moduleCatalog = [
    { key: 'dashboard', name: 'Dashboard', description: 'College dashboard and overview', isCore: true, displayOrder: 0 },
    { key: 'staff', name: 'Staff Management', description: 'Manage faculty and staff records, leave, payroll, attendance', displayOrder: 1 },
    { key: 'student_mgmt', name: 'Student Management', description: 'Manage student admissions and records', displayOrder: 2 },
    { key: 'attendance', name: 'Attendance', description: 'Track student and staff attendance', displayOrder: 3 },
    { key: 'timetable', name: 'Timetable', description: 'Class and exam timetable management', displayOrder: 4 },
    { key: 'exams', name: 'Exams', description: 'Exam scheduling and results', displayOrder: 5 },
    { key: 'results', name: 'Results', description: 'Student result and grade management', displayOrder: 6 },
    { key: 'homework', name: 'Homework', description: 'Homework assignment and submission', displayOrder: 7 },
    { key: 'lms', name: 'LMS', description: 'Learning management system', displayOrder: 8 },
    { key: 'library', name: 'Library', description: 'Library catalog and book management', displayOrder: 9 },
    { key: 'fees', name: 'Fees', description: 'Fee collection and tracking', displayOrder: 10 },
    { key: 'events', name: 'Events', description: 'College events and calendar', displayOrder: 11 },
    { key: 'careers', name: 'Careers', description: 'Placement and career opportunities', displayOrder: 12 },
    { key: 'placement', name: 'Placement', description: 'Campus placement management', displayOrder: 13 },
    { key: 'internship', name: 'Internship', description: 'Internship tracking and management', displayOrder: 14 },
    { key: 'clubs', name: 'Clubs', description: 'Student clubs and organizations', displayOrder: 15 },
    { key: 'feed', name: 'Campus Feed', description: 'College news, announcements and activity feed for students and staff', displayOrder: 16 },
    { key: 'games', name: 'Games', description: 'Educational games and puzzles', displayOrder: 17 },
    { key: 'chat', name: 'Chat', description: 'Messaging and communication', displayOrder: 18 },
    { key: 'reports', name: 'Reports', description: 'Analytics and reports', displayOrder: 19 },
    { key: 'transport', name: 'GPS Bus Live Tracking', description: 'GPS bus tracking and route management', displayOrder: 20 },
    { key: 'discipline', name: 'Discipline Management', description: 'Disciplinary cases with admin approval and actions', displayOrder: 21 },
    { key: 'hostel_management', name: 'Hostel Management', description: 'Hostel buildings, rooms, beds, student allotment and applications', displayOrder: 22 },
    { key: 'admissions', name: 'Admission Management', description: 'Admission applications and applicant pipeline', displayOrder: 23 },
    { key: 'notifications', name: 'Notifications & Communication', description: 'In-app announcements, notifications and events', displayOrder: 24 },
  ];
  for (const module of moduleCatalog) {
    await prisma.module.upsert({
      where: { key: module.key },
      update: { ...module, category: 'College' },
      create: { ...module, category: 'College', defaultPrice: 0 },
    });
  }

  const college = await prisma.college.upsert({
    where: { code: 'CONECT-DEMO-COLLEGE' },
    update: { name: 'CONECT Demo College', status: 'ACTIVE', isActive: true },
    create: {
      code: 'CONECT-DEMO-COLLEGE',
      name: 'CONECT Demo College',
      status: 'ACTIVE',
      isActive: true,
      type: 'College',
      courses: [],
    },
  });

  const superAdmin = await prisma.user.upsert({
    where: { email: 'superadmin@conectdemo.com' },
    update: { password, name: 'CONECT Demo Super Admin', role: Role.SUPER_ADMIN, collegeId: null, isActive: true },
    create: { email: 'superadmin@conectdemo.com', password, name: 'CONECT Demo Super Admin', role: Role.SUPER_ADMIN },
  });

  const collegeAdmin = await prisma.collegeAdmin.upsert({
    where: { email: 'collegeadmin@conectdemo.com' },
    update: { password, name: 'CONECT Demo College Admin', role: 'COLLEGE_ADMIN', collegeId: college.id },
    create: { email: 'collegeadmin@conectdemo.com', password, name: 'CONECT Demo College Admin', role: 'COLLEGE_ADMIN', collegeId: college.id },
  });

  const facultyUser = await prisma.user.upsert({
    where: { email: 'faculty@conectdemo.com' },
    update: { password, name: 'CONECT Demo Faculty', role: Role.COLLEGE_FACULTY, collegeId: college.id, isActive: true },
    create: { email: 'faculty@conectdemo.com', password, name: 'CONECT Demo Faculty', role: Role.COLLEGE_FACULTY, collegeId: college.id },
  });
  const faculty = await prisma.staff.upsert({
    where: { userId: facultyUser.id },
    update: { name: facultyUser.name, email: facultyUser.email, role: 'ASSISTANT_PROFESSOR', status: 'ACTIVE' },
    create: {
      employeeId: 'DEMO-FACULTY-001', collegeId: college.id, userId: facultyUser.id,
      name: facultyUser.name, email: facultyUser.email, role: 'ASSISTANT_PROFESSOR',
      department: 'Computer Science', designation: 'Assistant Professor',
    },
  });

  const studentUser = await prisma.user.upsert({
    where: { email: 'student@conectdemo.com' },
    update: { password, name: 'CONECT Demo Student', role: Role.COLLEGE_STUDENT, collegeId: college.id, isActive: true },
    create: { email: 'student@conectdemo.com', password, name: 'CONECT Demo Student', role: Role.COLLEGE_STUDENT, collegeId: college.id },
  });
  const student = await prisma.student.upsert({
    where: { userId: studentUser.id },
    update: { name: studentUser.name, email: studentUser.email, status: 'ACTIVE' },
    create: {
      studentId: 'DEMO-STUDENT-001', admissionNo: 'DEMO-ADM-001', collegeId: college.id,
      userId: studentUser.id, name: studentUser.name, email: studentUser.email,
      department: 'Computer Science', course: 'B.Sc. Computer Science', semester: 1,
    },
  });

  const parentUser = await prisma.user.upsert({
    where: { email: 'parent@conectdemo.com' },
    update: { password, name: 'CONECT Demo Parent', role: Role.PARENT, collegeId: college.id, parentOf: student.id, isActive: true },
    create: { email: 'parent@conectdemo.com', password, name: 'CONECT Demo Parent', role: Role.PARENT, collegeId: college.id, parentOf: student.id },
  });
  await prisma.parentChild.upsert({
    where: { parentUserId_studentId: { parentUserId: parentUser.id, studentId: student.id } },
    update: { relation: 'Parent' },
    create: { parentUserId: parentUser.id, studentId: student.id, relation: 'Parent' },
  });

  const modules = await prisma.module.findMany({
    where: { category: 'College' },
    select: { key: true },
  });
  for (const module of modules) {
    await prisma.collegeModule.upsert({
      where: { collegeId_moduleKey: { collegeId: college.id, moduleKey: module.key } },
      update: { enabled: true, expiresAt: null },
      create: { collegeId: college.id, moduleKey: module.key, enabled: true },
    });
  }

  console.log(JSON.stringify({
    college: { id: college.id, name: college.name },
    accounts: [
      { id: superAdmin.id, email: superAdmin.email, role: superAdmin.role },
      { id: collegeAdmin.id, email: collegeAdmin.email, role: collegeAdmin.role },
      { id: facultyUser.id, email: facultyUser.email, role: facultyUser.role, profileId: faculty.id },
      { id: studentUser.id, email: studentUser.email, role: studentUser.role, profileId: student.id },
      { id: parentUser.id, email: parentUser.email, role: parentUser.role, linkedStudentId: student.id },
    ],
  }, null, 2));
}

main()
  .catch((error) => { console.error(error); process.exitCode = 1; })
  .finally(async () => prisma.$disconnect());
