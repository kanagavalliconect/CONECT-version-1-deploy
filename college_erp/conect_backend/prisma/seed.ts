import { PrismaClient } from '@prisma/client';
import * as bcrypt from 'bcrypt';

const prisma = new PrismaClient();

async function main() {
  console.log('🧹 Clearing existing data...');

  const safeDelete = async (fn: () => Promise<any>) => {
    try { await fn(); } catch {}
  };

  await safeDelete(() => prisma.dailyChallengeAttempt.deleteMany());
  await safeDelete(() => prisma.dailyChallenge.deleteMany());
  await safeDelete(() => prisma.staffAttendance.deleteMany());
  await safeDelete(() => prisma.staffPayroll.deleteMany());
  await safeDelete(() => prisma.staffLeave.deleteMany());
  await safeDelete(() => prisma.staff.deleteMany());
  await safeDelete(() => prisma.collegeActivity.deleteMany());
  await safeDelete(() => prisma.collegePayment.deleteMany());
  await safeDelete(() => prisma.collegeModule.deleteMany());
  await safeDelete(() => prisma.collegeAdmin.deleteMany());
  await safeDelete(() => prisma.college.deleteMany());
  await safeDelete(() => prisma.module.deleteMany());
  await safeDelete(() => prisma.auditLog.deleteMany());
  await safeDelete(() => prisma.user.deleteMany());

  console.log('🌱 Seeding...\n');

  // ══════════════════════════════════════════════════════
  // 1. Module Catalog
  // ══════════════════════════════════════════════════════
  const modules = [
    { key: 'dashboard', name: 'Dashboard', description: 'College dashboard and overview', category: 'College', isCore: true, defaultPrice: 0, displayOrder: 0 },
    { key: 'staff', name: 'Staff Management', description: 'Manage faculty and staff records, leave, payroll, attendance', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 1 },
  { key: 'feed', name: 'Campus Feed', description: 'College news, announcements and activity feed for students and staff', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 16 },
    { key: 'student_mgmt', name: 'Student Management', description: 'Manage student admissions and records', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 2 },
    { key: 'attendance', name: 'Attendance', description: 'Track student and staff attendance', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 3 },
    { key: 'timetable', name: 'Timetable', description: 'Class and exam timetable management', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 4 },
    { key: 'exams', name: 'Exams', description: 'Exam scheduling and results', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 5 },
    { key: 'results', name: 'Results', description: 'Student result and grade management', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 6 },
    { key: 'homework', name: 'Homework', description: 'Homework assignment and submission', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 7 },
    { key: 'lms', name: 'LMS', description: 'Learning management system', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 8 },
    { key: 'library', name: 'Library', description: 'Library catalog and book management', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 9 },
    { key: 'fees', name: 'Fees', description: 'Fee collection and tracking', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 10 },
    { key: 'events', name: 'Events', description: 'College events and calendar', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 11 },
    { key: 'careers', name: 'Careers', description: 'Placement and career opportunities', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 12 },
    { key: 'placement', name: 'Placement', description: 'Campus placement management', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 13 },
    { key: 'internship', name: 'Internship', description: 'Internship tracking and management', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 14 },
    { key: 'clubs', name: 'Clubs', description: 'Student clubs and organizations', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 15 },
    { key: 'games', name: 'Games', description: 'Educational games and puzzles', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 17 },
    { key: 'chat', name: 'Chat', description: 'Messaging and communication', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 18 },
  { key: 'reports', name: 'Reports', description: 'Analytics and reports', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 19 },
  { key: 'transport', name: 'GPS Bus Live Tracking', description: 'GPS bus tracking and route management', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 20 },
  { key: 'discipline', name: 'Discipline Management', description: 'Disciplinary cases with admin approval and actions', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 21 },
  { key: 'hostel_management', name: 'Hostel Management', description: 'Hostel buildings, rooms, beds, student allotment and applications', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 22 },
  { key: 'lesson_plan', name: 'Lesson Plan', description: 'Teacher lesson planning, review, approval and progress tracking', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 25 },
  { key: 'admissions', name: 'Admission Management', description: 'Admission applications and applicant pipeline', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 23 },
  { key: 'notifications', name: 'Notifications & Communication', description: 'In-app announcements, notifications and events', category: 'College', isCore: false, defaultPrice: 0, displayOrder: 24 },
];

  for (const m of modules) {
    await prisma.module.create({ data: m });
  }

  console.log(`✅ Module catalog seeded: ${modules.length} modules`);

  // ══════════════════════════════════════════════════════
  // 2. College
  // ══════════════════════════════════════════════════════
  const college = await prisma.college.create({
    data: {
      code: 'COL-2026-0001',
      name: 'Springfield College of Engineering',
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

  console.log(`✅ College created: ${college.name} (${college.code})`);

  // Enable all modules for this college
  for (const m of modules) {
    await prisma.collegeModule.create({
      data: { collegeId: college.id, moduleKey: m.key, enabled: true },
    });
  }

  console.log(`✅ All modules enabled for college`);

  // ══════════════════════════════════════════════════════
  // 3. Users (all password: password123)
  // ══════════════════════════════════════════════════════
  const hashed = await bcrypt.hash('password123', 10);
  const superAdminHashed = await bcrypt.hash('123456', 10);

  // Super Admin
  const superAdmin = await prisma.user.create({
    data: {
      email: 'super@conect.com',
      password: superAdminHashed,
      name: 'Super Admin',
      role: 'SUPER_ADMIN',
    },
  });

  // College Admin
  const collegeAdmin = await prisma.collegeAdmin.create({
    data: {
      email: 'college@admin.com',
      password: hashed,
      name: 'College Admin User',
      role: 'COLLEGE_ADMIN',
      collegeId: college.id,
    },
  });

  // College Faculty
  await prisma.collegeAdmin.create({
    data: {
      email: 'college.faculty@admin.com',
      password: hashed,
      name: 'Rajesh Kumar',
      role: 'COLLEGE_FACULTY',
      collegeId: college.id,
    },
  });

  // College Student
  await prisma.collegeAdmin.create({
    data: {
      email: 'college.student@admin.com',
      password: hashed,
      name: 'Neha Shah',
      role: 'COLLEGE_STUDENT',
      collegeId: college.id,
    },
  });

  console.log('✅ Users created (all password: password123)');

  // ══════════════════════════════════════════════════════
  // 4-7. Staff, Leave, Payroll, Attendance
  // ══════════════════════════════════════════════════════
  try {
    const staff1 = await prisma.staff.create({
      data: {
        employeeId: 'COL-STF-001',
        collegeId: college.id,
        name: 'Dr. Anita Desai',
        email: 'anita.desai@springfieldcollege.edu',
        phone: '+91 98765 12346',
        role: 'PRINCIPAL',
        department: 'Administration',
        designation: 'Principal',
        employmentType: 'PERMANENT',
        status: 'ACTIVE',
        dateOfJoining: new Date('2015-06-01'),
        salary: 120000,
        qualifications: 'PhD, M.Tech',
        experienceYears: 15,
      },
    });

    const staff2 = await prisma.staff.create({
      data: {
        employeeId: 'COL-STF-002',
        collegeId: college.id,
        name: 'Rajesh Kumar',
        email: 'rajesh.kumar@springfieldcollege.edu',
        phone: '+91 98765 12347',
        role: 'HOD',
        department: 'Computer Science',
        designation: 'Head of Department - CSE',
        employmentType: 'PERMANENT',
        status: 'ACTIVE',
        dateOfJoining: new Date('2018-01-15'),
        salary: 85000,
        qualifications: 'M.Tech CSE',
        experienceYears: 8,
      },
    });

    const staff3 = await prisma.staff.create({
      data: {
        employeeId: 'COL-STF-003',
        collegeId: college.id,
        name: 'Priya Sharma',
        email: 'priya.sharma@springfieldcollege.edu',
        phone: '+91 98765 12348',
        role: 'ASSISTANT_PROFESSOR',
        department: 'Computer Science',
        designation: 'Assistant Professor',
        employmentType: 'PERMANENT',
        status: 'ACTIVE',
        dateOfJoining: new Date('2020-07-01'),
        salary: 55000,
        qualifications: 'M.E. CSE',
        experienceYears: 4,
      },
    });

    const staff4 = await prisma.staff.create({
      data: {
        employeeId: 'COL-STF-004',
        collegeId: college.id,
        name: 'Amit Singh',
        email: 'amit.singh@springfieldcollege.edu',
        phone: '+91 98765 12349',
        role: 'ASSISTANT_PROFESSOR',
        department: 'Mathematics',
        designation: 'Assistant Professor',
        employmentType: 'PERMANENT',
        status: 'ACTIVE',
        dateOfJoining: new Date('2019-03-10'),
        salary: 52000,
        qualifications: 'M.Sc Mathematics',
        experienceYears: 6,
      },
    });

    const staff5 = await prisma.staff.create({
      data: {
        employeeId: 'COL-STF-005',
        collegeId: college.id,
        name: 'Sneha Patel',
        email: 'sneha.patel@springfieldcollege.edu',
        phone: '+91 98765 12350',
        role: 'LIBRARIAN',
        department: 'Library',
        designation: 'Librarian',
        employmentType: 'PERMANENT',
        status: 'ACTIVE',
        dateOfJoining: new Date('2021-05-15'),
        salary: 48000,
        qualifications: 'M.Lib.I.Sc.',
        experienceYears: 3,
      },
    });

    console.log(`✅ Staff created: ${[staff1, staff2, staff3, staff4, staff5].length} members`);

    // 5. Leave Applications
    await prisma.staffLeave.create({
      data: {
        staffId: staff3.id,
        collegeId: college.id,
        leaveType: 'CASUAL',
        startDate: new Date('2026-12-01'),
        endDate: new Date('2026-12-02'),
        days: 2,
        reason: 'Personal work',
        status: 'PENDING',
      },
    });

    await prisma.staffLeave.create({
      data: {
        staffId: staff4.id,
        collegeId: college.id,
        leaveType: 'SICK',
        startDate: new Date('2026-11-20'),
        endDate: new Date('2026-11-21'),
        days: 2,
        reason: 'Medical leave',
        status: 'APPROVED',
        approvedBy: collegeAdmin.id,
        approvedAt: new Date(),
      },
    });

    console.log('✅ Leave applications created');

    // 6. Payroll
    await prisma.staffPayroll.create({
      data: {
        staffId: staff1.id,
        collegeId: college.id,
        month: 11,
        year: 2026,
        basic: 80000,
        allowances: 20000,
        deductions: 5000,
        netPay: 95000,
        status: 'PAID',
        paidAt: new Date(),
        paymentRef: 'PAY-2026-11-001',
      },
    });

    await prisma.staffPayroll.create({
      data: {
        staffId: staff2.id,
        collegeId: college.id,
        month: 11,
        year: 2026,
        basic: 60000,
        allowances: 15000,
        deductions: 3000,
        netPay: 72000,
        status: 'PENDING',
      },
    });

    console.log('✅ Payroll records created');

    // 7. Attendance
    for (const s of [staff1, staff2, staff3, staff4]) {
      await prisma.staffAttendance.create({
        data: {
          staffId: s.id,
          collegeId: college.id,
          date: new Date(),
          status: 'PRESENT',
          checkIn: new Date(),
        },
      });
    }

    console.log('✅ Attendance records created');
  } catch (_) {
    console.log('⚠️ Staff sections skipped (Staff table not in database)');
  }

  console.log('✅ All data seeded\n');

  const counts = {
    modules: await prisma.module.count(),
    colleges: await prisma.college.count(),
    users: await prisma.user.count(),
    collegeAdmins: await prisma.collegeAdmin.count(),
  };

  let staffCount = 0;
  try { staffCount = await prisma.staff.count(); } catch {}

  console.log('✅ All data seeded\n');

  console.log('╔═════════════════════════════════════════════════════════╗');
  console.log('║       🎉 SEED COMPLETE 🎉             ║');
  console.log('╚═════════════════════════════════════════════════════════╝');
  console.log(`\n📊 Database:`);
  console.log(`  Modules:    ${counts.modules}`);
  console.log(`  Colleges:   ${counts.colleges}`);
  console.log(`  Users:      ${counts.users}`);

  console.log(`\n🔐 Test Logins:`);
  console.log(`  Super Admin:   super@conect.com (password: 123456)`);
  console.log(`  College Admin: college@admin.com (password: password123)`);
  console.log(`  Faculty:       college.faculty@admin.com (password: password123)`);
  console.log(`  Student:       college.student@admin.com (password: password123)\n`);
}

main()
  .catch((e) => {
    console.error('❌ Seed failed:', e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
