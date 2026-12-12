import { PrismaClient } from '@prisma/client';
import * as bcrypt from 'bcrypt';

const prisma = new PrismaClient();

async function main() {
  console.log('🧹 Clearing existing data...');

  // Clear in FK-safe order
  await prisma.dailyChallengeAttempt.deleteMany();
  await prisma.dailyChallenge.deleteMany();
  await prisma.savedJob.deleteMany();
  await prisma.savedPost.deleteMany();
  await prisma.gameScore.deleteMany();
  await prisma.gamePuzzle.deleteMany();
  await prisma.message.deleteMany();
  await prisma.rsvp.deleteMany();
  await prisma.jobApplication.deleteMany();
  await prisma.job.deleteMany();
  await prisma.event.deleteMany();
  await prisma.reaction.deleteMany();
  await prisma.comment.deleteMany();
  await prisma.post.deleteMany();
  await prisma.homework.deleteMany();
  await prisma.attendance.deleteMany();
  await prisma.fee.deleteMany();
  await prisma.schoolModule.deleteMany();
  await prisma.payment.deleteMany();
  await prisma.auditLog.deleteMany();
  await prisma.user.deleteMany();
  await prisma.school.deleteMany();

  console.log('🌱 Seeding...\n');

  // ═══════════════════════════════════════════════════
  // 1. School with all required fields
  // ═══════════════════════════════════════════════════
  const school = await prisma.school.create({
    data: {
      id: 'school-1',
      name: 'Springfield High',
      code: 'SCH-2026-0001',
      type: 'High School',
      board: 'CBSE',
      establishedYear: 1995,
      email: 'info@springfield.edu',
      phone: '+91 98765 43210',
      addressLine1: '123 Education Street',
      city: 'Mumbai',
      state: 'Maharashtra',
      country: 'India',
      pincode: '400001',
      academicYear: '2026-2027',
      classesOffered: ['1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12'],
      sections: ['A', 'B', 'C'],
      medium: 'English',
      studentCapacity: 1200,
      staffCapacity: 80,
      workingDays: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
      sessionStartDate: new Date('2026-04-01'),
      sessionEndDate: new Date('2027-03-31'),
      subscriptionPlan: 'Premium',
      subscriptionStart: new Date(),
      subscriptionEnd: new Date(Date.now() + 365 * 24 * 60 * 60 * 1000),
      status: 'ACTIVE',
    },
  });

  // Create all 12 module configs
  const allModules = [
    'diary', 'attendance', 'fees', 'lms', 'transport', 'library',
    'hostel', 'discipline', 'camera', 'feed_ads', 'admission_crm', 'payroll',
  ];
  for (const moduleKey of allModules) {
    await prisma.schoolModule.create({
      data: { schoolId: school.id, moduleKey, enabled: true },
    });
  }

  console.log(`✅ School created: ${school.name} (${school.code})`);

  // ═══════════════════════════════════════════════════
  // 2. Users (all password: password123)
  // ═══════════════════════════════════════════════════
  const hashed = await bcrypt.hash('password123', 10);
  const superAdminHashed = await bcrypt.hash('jerinoviya@2026', 10);

  // Super Admin
  const admin = await prisma.user.create({
    data: {
      email: 'jerinoviya@admin.com',
      password: superAdminHashed,
      name: 'Admin User',
      role: 'SUPER_ADMIN',
      schoolId: school.id,
    },
  });

  // School Admin
  await prisma.user.create({
    data: {
      email: 'school@admin.com',
      password: hashed,
      name: 'School Admin',
      role: 'ADMIN',
      schoolId: school.id,
    },
  });

  // Student
  const student = await prisma.user.create({
    data: {
      email: 'school.student@admin.com',
      password: hashed,
      name: 'Aarav Sharma',
      role: 'STUDENT',
      schoolId: school.id,
    },
  });

  // Parent (linked to student)
  await prisma.user.create({
    data: {
      email: 'school.parent@admin.com',
      password: hashed,
      name: 'Vikram Singh',
      role: 'PARENT',
      schoolId: school.id,
      parentOf: student.id,
    },
  });

  // Teacher
  const teacher = await prisma.user.create({
    data: {
      email: 'school.teacher@admin.com',
      password: hashed,
      name: 'Priya Sharma',
      role: 'TEACHER',
      schoolId: school.id,
    },
  });

  // Non-teaching Staff
  const staffUser = await prisma.user.create({
    data: {
      email: 'school.staff@admin.com',
      password: hashed,
      name: 'School Staff',
      role: 'STAFF',
      schoolId: school.id,
    },
  });
  await prisma.staffProfile.create({
    data: {
      schoolId: school.id,
      userId: staffUser.id,
      employeeNo: 'DEMO-STF-001',
      designation: 'Office Staff',
      department: 'Administration',
    },
  });

  // Extra student for leaderboard variety
  await prisma.user.create({
    data: {
      email: 'school.student2@admin.com',
      password: hashed,
      name: 'Vivaan Gupta',
      role: 'STUDENT',
      schoolId: school.id,
    },
  });

  console.log('✅ Users created (all password: password123)');

  // ═══════════════════════════════════════════════════
  // 3. Fees
  // ═══════════════════════════════════════════════════
  await prisma.fee.createMany({
    data: [
      { schoolId: school.id, studentId: student.id, title: 'Term 1 Tuition', amount: 24500, status: 'PAID', dueDate: new Date('2025-12-15'), paidAt: new Date('2025-12-10') },
      { schoolId: school.id, studentId: student.id, title: 'Term 2 Tuition', amount: 24500, status: 'PENDING', dueDate: new Date('2026-03-15') },
      { schoolId: school.id, studentId: student.id, title: 'Transport Fee', amount: 8000, status: 'PAID', dueDate: new Date('2026-01-10'), paidAt: new Date('2026-01-08') },
      { schoolId: school.id, studentId: student.id, title: 'Lab Fee', amount: 5000, status: 'OVERDUE', dueDate: new Date('2026-02-01') },
    ],
  });

    // ═══════════════════════════════════════════════════
  // 4. Attendance (30 days)
  // ═══════════════════════════════════════════════════
  const attendanceData: any[] = [];
  for (let d = 0; d < 30; d++) {
    attendanceData.push({
      schoolId: school.id,
      studentId: student.id,
      date: new Date(Date.now() - d * 86400000),
      status: d % 7 === 0 ? 'ABSENT' : 'PRESENT',
      gate: 'Main Gate',
      checkIn: d % 7 === 0 ? null : new Date(Date.now() - d * 86400000),
    });
  }
  await prisma.attendance.createMany({ data: attendanceData });


  // ═══════════════════════════════════════════════════
  // 5. Homework
  // ═══════════════════════════════════════════════════
  await prisma.homework.createMany({
    data: [
      { schoolId: school.id, studentId: student.id, subject: 'Mathematics', title: 'Exercises 5.1', description: 'Integration.', dueDate: new Date(Date.now() + 86400000), submitted: false },
      { schoolId: school.id, studentId: student.id, subject: 'Physics', title: 'Lab report', description: 'Include graphs.', dueDate: new Date(Date.now() + 2 * 86400000), submitted: false },
      { schoolId: school.id, studentId: student.id, subject: 'English', title: 'Essay', description: '500-word analysis.', dueDate: new Date(Date.now() + 4 * 86400000), submitted: false },
      { schoolId: school.id, studentId: student.id, subject: 'Chemistry', title: 'Balancing equations', description: '20 equations.', dueDate: new Date(Date.now() - 86400000), submitted: true },
    ],
  });

  // ═══════════════════════════════════════════════════
  // 6. Posts
  // ═══════════════════════════════════════════════════
  await prisma.post.createMany({
    data: [
      { schoolId: school.id, authorId: teacher.id, category: 'EVENTS', title: 'PTM', content: 'PTM scheduled for March 28.', hashtags: '#PTM' },
      { schoolId: school.id, authorId: admin.id, category: 'EVENTS', title: 'SAVE THE DATE', content: 'Annual Cultural Fest on April 20-22!', hashtags: '#CulturalFest' },
      { schoolId: school.id, authorId: teacher.id, category: 'ACHIEVEMENTS', title: 'STATE CHAMPIONS', content: 'Our robotics team just won the state championship! 🏆', hashtags: '#Robotics #Winners' },
      { schoolId: school.id, authorId: teacher.id, category: 'SPORTS', title: 'SPORTS DAY', content: 'Annual Sports Day was a huge success. Congratulations to all athletes!', hashtags: '#SportsDay' },
    ],
  });

  // ═══════════════════════════════════════════════════
  // 7. Events
  // ═══════════════════════════════════════════════════
  await prisma.event.createMany({
    data: [
      { schoolId: school.id, title: 'Annual Sports Day', category: 'Sports', description: 'Track and field events for all grades.', location: 'Sports Ground', startAt: new Date(Date.now() + 5 * 86400000), endAt: new Date(Date.now() + 5 * 86400000 + 6 * 3600000), attendees: 128 },
      { schoolId: school.id, title: 'Cultural Night 2026', category: 'Cultural', description: 'Dance, music, and drama performances.', location: 'Open Air Theatre', startAt: new Date(Date.now() + 12 * 86400000), endAt: new Date(Date.now() + 12 * 86400000 + 4 * 3600000), attendees: 87 },
      { schoolId: school.id, title: 'Science Exhibition', category: 'Academic', description: 'Student science projects and demos.', location: 'Main Auditorium', startAt: new Date(Date.now() + 3 * 86400000), endAt: new Date(Date.now() + 3 * 86400000 + 5 * 3600000), attendees: 42 },
    ],
  });

  // ═══════════════════════════════════════════════════
  // 8. Jobs
  // ═══════════════════════════════════════════════════
  await prisma.job.createMany({
    data: [
      { schoolId: school.id, title: 'Senior Mathematics Teacher', description: 'Teach PGT Mathematics to Grades 11-12.', salaryMin: 45000, salaryMax: 65000, salaryRange: '₹45,000 - ₹65,000', experience: '4-7 Years', type: 'Full-time', urgent: true, requirements: ['M.Sc. Mathematics', 'B.Ed. preferred', '5+ years teaching'] },
      { schoolId: school.id, title: 'Primary English Teacher', description: 'TGT English for Grades 6-8.', salaryMin: 35000, salaryMax: 50000, salaryRange: '₹35,000 - ₹50,000', experience: '2-4 Years', type: 'Full-time', urgent: false, requirements: ['B.A. English', 'B.Ed. required', 'Excellent verbal skills'] },
      { schoolId: school.id, title: 'School Bus Driver', description: 'Morning and evening school routes.', salaryMin: 20000, salaryMax: 28000, salaryRange: '₹20,000 - ₹28,000', experience: '3+ Years', type: 'Part-time', urgent: true, requirements: ['Valid commercial license', 'Clean driving record'] },
    ],
  });

  // ═══════════════════════════════════════════════════
  // 9. Chat Messages
  // ═══════════════════════════════════════════════════
  const parent = await prisma.user.findUnique({
    where: { email: 'school.parent@admin.com' },
  });
  if (parent) {
    await prisma.message.createMany({
      data: [
        { senderId: parent.id, receiverId: teacher.id, content: 'Hello, how is my child doing in class?', createdAt: new Date(Date.now() - 3 * 3600000) },
        { senderId: teacher.id, receiverId: parent.id, content: 'Your child is doing great! Very attentive.', createdAt: new Date(Date.now() - 2 * 3600000), readAt: new Date(Date.now() - 1 * 3600000) },
        { senderId: parent.id, receiverId: teacher.id, content: 'That\'s wonderful to hear. Thank you!', createdAt: new Date(Date.now() - 30 * 60000) },
      ],
    });
  }

  // ═══════════════════════════════════════════════════
  // 10. Game Puzzles
  // ═══════════════════════════════════════════════════
  await prisma.gamePuzzle.createMany({
    data: [
      { title: 'Back-Rank Mate', fen: '6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1', solution: 'a1a8', category: 'CHESS', difficulty: 'EASY' },
      { title: 'Scholar\'s Mate', fen: 'r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4', solution: 'h5f7', category: 'CHESS', difficulty: 'EASY' },
      { title: 'Fork the Queen', fen: 'r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2N2N2/PPPP1PPP/R1BQK2R w KQkq - 4 4', solution: 'c4f7', category: 'CHESS', difficulty: 'MEDIUM' },
    ],
  });

  console.log('✅ All data seeded\n');

  // ═══════════════════════════════════════════════════
  // Summary
  // ═══════════════════════════════════════════════════
  const counts = {
    schools: await prisma.school.count(),
    users: await prisma.user.count(),
    posts: await prisma.post.count(),
    events: await prisma.event.count(),
    jobs: await prisma.job.count(),
    fees: await prisma.fee.count(),
    attendance: await prisma.attendance.count(),
    homework: await prisma.homework.count(),
    messages: await prisma.message.count(),
    puzzles: await prisma.gamePuzzle.count(),
  };

  console.log('╔══════════════════════════════════════╗');
  console.log('║       🎉 SEED COMPLETE 🎉             ║');
  console.log('╚══════════════════════════════════════╝');
  console.log(`\n📊 Database:`);
  console.log(`  Schools:     ${counts.schools}`);
  console.log(`  Users:       ${counts.users}`);
  console.log(`  Posts:       ${counts.posts}`);
  console.log(`  Events:      ${counts.events}`);
  console.log(`  Jobs:        ${counts.jobs}`);
  console.log(`  Fees:        ${counts.fees}`);
  console.log(`  Attendance:  ${counts.attendance}`);
  console.log(`  Homework:    ${counts.homework}`);
  console.log(`  Messages:    ${counts.messages}`);
  console.log(`  Puzzles:     ${counts.puzzles}`);

  console.log(`\n🔐 Test Logins:`);
  console.log(`  Super Admin:  jerinoviya@admin.com (password: jerinoviya@2026)`);
  console.log(`  School Admin: school@admin.com (password: password123)`);
  console.log(`  Teacher:      school.teacher@admin.com (password: password123)`);
  console.log(`  Student:      school.student@admin.com (password: password123)`);
  console.log(`  Parent:       school.parent@admin.com (password: password123)`);
  console.log(`  Staff:        school.staff@admin.com (password: password123)\n`);
}

main()
  .catch((e) => {
    console.error('❌ Seed failed:', e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
