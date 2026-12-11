import { Test } from '@nestjs/testing';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import { PassportModule } from '@nestjs/passport';
import { JwtModule, JwtService } from '@nestjs/jwt';
import request from 'supertest';
import { Role } from '@prisma/client';

import { PrismaService } from '../src/database/prisma.service';
import { JwtStrategy } from '../src/modules/auth/strategies/jwt.strategy';
import { AttendanceController } from '../src/modules/attendance/attendance.controller';
import { AttendanceService } from '../src/modules/attendance/attendance.service';

/**
 * HTTP-level e2e: real JWT authentication (JwtAuthGuard + JwtStrategy against
 * the DB), role-based authorization (RolesGuard), and college tenant isolation.
 * Uses a focused Nest module (attendance only) to avoid external deps.
 */
describe('Academic scoping HTTP e2e (auth + isolation)', () => {
  let app: INestApplication;
  let jwt: JwtService;
  const prisma = new PrismaService();

  const sfx = Date.now().toString(36);
  let adminAId: string;
  let adminBId: string;
  let studentUserId: string;
  let collegeA: string;
  let collegeB: string;
  let offeringA: string;
  let semesterA: string;
  let studentA: string;

  const token = (sub: string) => jwt.sign({ sub }, { expiresIn: '15m' });

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [
        PassportModule,
        JwtModule.register({
          secret: process.env.JWT_SECRET || 'super-secret-change-me',
          signOptions: { expiresIn: '15m' },
        }),
      ],
      controllers: [AttendanceController],
      providers: [AttendanceService, JwtStrategy, PrismaService],
    }).compile();

    app = moduleRef.createNestApplication();
    app.useGlobalPipes(new ValidationPipe({ whitelist: true, transform: true }));
    await app.init();
    jwt = app.get(JwtService);

    const a = await prisma.college.create({ data: { code: `HA${sfx}`, name: `HTTP A ${sfx}`, status: 'ACTIVE' } });
    const b = await prisma.college.create({ data: { code: `HB${sfx}`, name: `HTTP B ${sfx}`, status: 'ACTIVE' } });
    collegeA = a.id;
    collegeB = b.id;

    const aa = await prisma.collegeAdmin.create({ data: { email: `aa${sfx}@t.local`, password: 'x', name: 'AA', role: 'COLLEGE_ADMIN', collegeId: collegeA } });
    const ab = await prisma.collegeAdmin.create({ data: { email: `ab${sfx}@t.local`, password: 'x', name: 'AB', role: 'COLLEGE_ADMIN', collegeId: collegeB } });
    adminAId = aa.id;
    adminBId = ab.id;

    const su = await prisma.user.create({ data: { email: `su${sfx}@t.local`, password: 'x', name: 'SU', role: Role.COLLEGE_STUDENT, collegeId: collegeA } });
    studentUserId = su.id;

    const ya = await prisma.academicYear.create({ data: { collegeId: collegeA, name: '2050-2051', startDate: new Date('2050-06-01'), endDate: new Date('2051-05-31'), isCurrent: true } });
    const dept = await prisma.department.create({ data: { collegeId: collegeA, name: `HD ${sfx}`, code: `HD${sfx}` } });
    const course = await prisma.course.create({ data: { collegeId: collegeA, departmentId: dept.id, name: `HC ${sfx}`, code: `HC${sfx}`, category: 'UG', durationYears: 4, totalSemesters: 8 } });
    const off = await prisma.courseOffering.create({ data: { collegeId: collegeA, courseId: course.id, academicYearId: ya.id, yearOfStudy: 1 } });
    offeringA = off.id;
    const sem = await prisma.semester.create({ data: { collegeId: collegeA, courseOfferingId: off.id, academicYearId: ya.id, semesterNumber: 1, name: 'S1' } });
    semesterA = sem.id;
    const stu = await prisma.student.create({ data: { studentId: `HS${sfx}`, admissionNo: `HA${sfx}`, collegeId: collegeA, name: 'Stu', courseId: course.id, status: 'ACTIVE' } });
    studentA = stu.id;
    await prisma.studentEnrollment.create({ data: { studentId: studentA, collegeId: collegeA, academicYearId: ya.id, courseId: course.id, courseOfferingId: off.id, semesterId: sem.id, academicYear: '2050-2051', isActive: true } });
  });

  afterAll(async () => {
    await prisma.studentAttendance.deleteMany({ where: { collegeId: collegeA } });
    await prisma.studentEnrollment.deleteMany({ where: { collegeId: collegeA } });
    await prisma.student.deleteMany({ where: { collegeId: collegeA } });
    await prisma.semester.deleteMany({ where: { collegeId: collegeA } });
    await prisma.courseOffering.deleteMany({ where: { collegeId: collegeA } });
    await prisma.course.deleteMany({ where: { collegeId: collegeA } });
    await prisma.department.deleteMany({ where: { collegeId: collegeA } });
    await prisma.academicYear.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.collegeAdmin.deleteMany({ where: { id: { in: [adminAId, adminBId] } } });
    await prisma.user.deleteMany({ where: { id: studentUserId } });
    await prisma.college.deleteMany({ where: { id: { in: [collegeA, collegeB] } } });
    await app.close();
    await prisma.$disconnect();
  });

  it('rejects unauthenticated requests with 401', async () => {
    await request(app.getHttpServer())
      .get(`/colleges/${collegeA}/attendance/daily`)
      .query({ courseOfferingId: offeringA, semesterId: semesterA, date: '2050-07-01' })
      .expect(401);
  });

  it("blocks College A admin from acting on College B's resources (403)", async () => {
    await request(app.getHttpServer())
      .get(`/colleges/${collegeB}/attendance/daily`)
      .set('Authorization', `Bearer ${token(adminAId)}`)
      .query({ courseOfferingId: offeringA, semesterId: semesterA, date: '2050-07-01' })
      .expect(403);
  });

  it('allows College A admin to mark attendance in College A (201)', async () => {
    await request(app.getHttpServer())
      .post(`/colleges/${collegeA}/attendance/daily`)
      .set('Authorization', `Bearer ${token(adminAId)}`)
      .send({ courseOfferingId: offeringA, semesterId: semesterA, date: '2050-07-01', records: [{ studentId: studentA, status: 'PRESENT' }] })
      .expect(201);
  });

  it('forbids a student-role token from admin attendance routes (403)', async () => {
    await request(app.getHttpServer())
      .get(`/colleges/${collegeA}/attendance/daily`)
      .set('Authorization', `Bearer ${token(studentUserId)}`)
      .query({ courseOfferingId: offeringA, semesterId: semesterA, date: '2050-07-01' })
      .expect(403);
  });

  it("blocks College B admin from reading College A student's history (403)", async () => {
    await request(app.getHttpServer())
      .get(`/colleges/${collegeA}/attendance/student/${studentA}`)
      .set('Authorization', `Bearer ${token(adminBId)}`)
      .expect(403);
  });
});