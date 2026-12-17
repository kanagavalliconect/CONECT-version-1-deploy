import { ConflictException, ForbiddenException, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service';
import { AttendanceService } from './attendance/attendance.service';
import { StudentService } from './student/student.service';
import { StaffService } from './staff/staff.service';
import { CollegesService } from './colleges/colleges.service';
import { ExamsService } from './exams/exams.service';
import { FeesService } from './fees/fees.service';
import { JwtUser } from '../common/interfaces/jwt-user.interface';
import { Role } from '@prisma/client';

/**
 * Integration tests for academic-year / semester data scoping and multi-college
 * isolation. Runs against the live Postgres test/dev database using a real
 * PrismaService and the real services (single-dependency constructors).
 *
 * All fixtures use a unique suffix and are removed in afterAll so the suite is
 * repeatable and never touches production college data.
 */
describe('Academic scoping & multi-college isolation', () => {
  const prisma = new PrismaService();
  const attendance = new AttendanceService(prisma);
  const students = new StudentService(prisma);
  const staffSvc = new StaffService(prisma);
  const colleges = new CollegesService(prisma);
  const exams = new ExamsService(prisma);
  const fees = new FeesService(prisma);

  const sfx = Date.now().toString(36);
  const codeA = `TSTA${sfx}`;
  const codeB = `TSTB${sfx}`;

  let collegeA: string;
  let collegeB: string;
  let yearA1: string; // current year, college A
  let yearA2: string; // target year, college A
  let courseA: string;
  let offeringA1y1: string;
  let semesterA1s1: string;
  let subjectA: string;
  let studentA: string;
  let studentA2: string;

  const userA = (role: Role = Role.COLLEGE_ADMIN): JwtUser => ({
    id: `u_${sfx}_a`,
    sub: `u_${sfx}_a`,
    email: `a${sfx}@test.local`,
    name: 'Admin A',
    role,
    schoolId: collegeA,
    collegeId: collegeA,
  });
  const userB = (): JwtUser => ({
    id: `u_${sfx}_b`,
    sub: `u_${sfx}_b`,
    email: `b${sfx}@test.local`,
    name: 'Admin B',
    role: Role.COLLEGE_ADMIN,
    schoolId: collegeB,
    collegeId: collegeB,
  });

  beforeAll(async () => {
    await prisma.$connect();

    const a = await prisma.college.create({
      data: { code: codeA, name: `College A ${sfx}`, status: 'ACTIVE' },
    });
    const b = await prisma.college.create({
      data: { code: codeB, name: `College B ${sfx}`, status: 'ACTIVE' },
    });
    collegeA = a.id;
    collegeB = b.id;

    const ya1 = await prisma.academicYear.create({
      data: {
        collegeId: collegeA,
        name: '2050-2051',
        startDate: new Date('2050-06-01'),
        endDate: new Date('2051-05-31'),
        isCurrent: true,
      },
    });
    const ya2 = await prisma.academicYear.create({
      data: {
        collegeId: collegeA,
        name: '2051-2052',
        startDate: new Date('2051-06-01'),
        endDate: new Date('2052-05-31'),
        isCurrent: false,
      },
    });
    yearA1 = ya1.id;
    yearA2 = ya2.id;

    await prisma.academicYear.create({
      data: {
        collegeId: collegeB,
        name: '2050-2051',
        startDate: new Date('2050-06-01'),
        endDate: new Date('2051-05-31'),
        isCurrent: true,
      },
    });

    const dept = await prisma.department.create({
      data: { collegeId: collegeA, name: `Dept ${sfx}`, code: `D${sfx}` },
    });
    const course = await prisma.course.create({
      data: {
        collegeId: collegeA,
        departmentId: dept.id,
        name: `Course ${sfx}`,
        code: `C${sfx}`,
        category: 'UG',
        durationYears: 4,
        totalSemesters: 8,
      },
    });
    courseA = course.id;

    const offering = await prisma.courseOffering.create({
      data: {
        collegeId: collegeA,
        courseId: courseA,
        academicYearId: yearA1,
        yearOfStudy: 1,
      },
    });
    offeringA1y1 = offering.id;

    const sem = await prisma.semester.create({
      data: {
        collegeId: collegeA,
        courseOfferingId: offeringA1y1,
        academicYearId: yearA1,
        semesterNumber: 1,
        name: 'Semester 1',
      },
    });
    semesterA1s1 = sem.id;

    const subj = await prisma.subject.create({
      data: { collegeId: collegeA, name: `Subj ${sfx}`, code: `S${sfx}`, type: 'THEORY' },
    });
    subjectA = subj.id;
    await prisma.courseSubject.create({
      data: {
        collegeId: collegeA,
        courseOfferingId: offeringA1y1,
        semesterId: semesterA1s1,
        subjectId: subjectA,
      },
    });

    const stu = await prisma.student.create({
      data: {
        studentId: `STU${sfx}`,
        admissionNo: `ADM${sfx}`,
        collegeId: collegeA,
        name: 'Student A',
        courseId: courseA,
        status: 'ACTIVE',
      },
    });
    studentA = stu.id;
    await prisma.studentEnrollment.create({
      data: {
        studentId: studentA,
        collegeId: collegeA,
        academicYearId: yearA1,
        courseId: courseA,
        courseOfferingId: offeringA1y1,
        semesterId: semesterA1s1,
        academicYear: '2050-2051',
        isActive: true,
      },
    });

    const stu2 = await prisma.student.create({
      data: {
        studentId: `STU2${sfx}`,
        admissionNo: `ADM2${sfx}`,
        collegeId: collegeA,
        name: 'Student A2',
        courseId: courseA,
        status: 'ACTIVE',
      },
    });
    studentA2 = stu2.id;
    await prisma.studentEnrollment.create({
      data: {
        studentId: studentA2,
        collegeId: collegeA,
        academicYearId: yearA1,
        courseId: courseA,
        courseOfferingId: offeringA1y1,
        semesterId: semesterA1s1,
        academicYear: '2050-2051',
        isActive: true,
      },
    });
  });

  afterAll(async () => {
    // Order matters: children first.
    await prisma.studentAttendance.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.periodAttendance.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.resultSummary.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.feeRefund.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.feePayment.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.studentFee.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.homework.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.disciplineCase.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.staffAttendance.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.staff.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.studentEnrollment.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.student.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.courseSubject.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.semester.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.courseOffering.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.subject.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.course.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.department.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.academicYear.deleteMany({ where: { collegeId: { in: [collegeA, collegeB] } } });
    await prisma.college.deleteMany({ where: { id: { in: [collegeA, collegeB] } } });
    await prisma.$disconnect();
  });

  it('isolates two colleges and blocks cross-college override', async () => {
    const dto: any = {
      courseOfferingId: offeringA1y1,
      semesterId: semesterA1s1,
      date: '2050-07-01',
      records: [{ studentId: studentA, status: 'PRESENT' }],
    };
    // User A trying to act on college B must be denied.
    await expect(
      attendance.markDaily(userA(), dto, collegeB),
    ).rejects.toBeInstanceOf(ForbiddenException);
  });

  it('scopes attendance to the academic year and rejects out-of-range dates', async () => {
    const dto: any = {
      courseOfferingId: offeringA1y1,
      semesterId: semesterA1s1,
      date: '2050-07-01',
      records: [{ studentId: studentA, status: 'PRESENT' }],
    };
    await attendance.markDaily(userA(), dto);

    const row = await prisma.studentAttendance.findFirst({
      where: { collegeId: collegeA, studentId: studentA },
    });
    expect(row?.academicYearId).toBe(yearA1);

    // Date outside the academic year window is rejected.
    const bad = { ...dto, date: '2049-01-01' };
    await expect(attendance.markDaily(userA(), bad)).rejects.toBeInstanceOf(
      ConflictException,
    );
  });

  it('prevents conflicting active enrollments and invalid year/semester combos', async () => {
    // Invalid: semester belongs to a different academic year than the label.
    const otherSem = await prisma.semester.create({
      data: {
        collegeId: collegeA,
        courseOfferingId: offeringA1y1,
        academicYearId: yearA2,
        semesterNumber: 2,
        name: 'Other AY Sem',
      },
    });
    await expect(
      students.enrollStudent(userA(), studentA2, {
        academicYear: '2050-2051',
        courseId: courseA,
        semesterId: otherSem.id,
      }),
    ).rejects.toBeInstanceOf(BadRequestException);
    await prisma.semester.delete({ where: { id: otherSem.id } });

    // Student A already has an active enrollment (2050-2051); a new active one
    // for a different year must be rejected.
    await expect(
      students.enrollStudent(userA(), studentA, {
        academicYear: '2051-2052',
        courseId: courseA,
      }),
    ).rejects.toBeInstanceOf(ConflictException);
  });

  it('scopes fees to the academic year', async () => {
    await fees.assign(userA(), {
      feeType: 'TUITION',
      academicYear: '2050-2051',
      semester: 1,
      dueDate: '2050-08-01',
      students: [{ studentId: studentA, amount: 1000 }],
    } as any);
    const fee = await prisma.studentFee.findFirst({
      where: { collegeId: collegeA, studentId: studentA },
    });
    expect(fee?.academicYearId).toBe(yearA1);
  });

  it('scopes results to the academic year', async () => {
    const res = await exams.upsertResult(userA(), {
      studentId: studentA,
      academicYear: '2050-2051',
      semester: 1,
      sgpa: 8.5,
      cgpa: 8.2,
    });
    expect(res.academicYearId).toBe(yearA1);
  });

  it('rolls over idempotently without copying attendance/results/fees', async () => {
    const beforeAttendance = await prisma.studentAttendance.count({ where: { collegeId: collegeA } });
    const beforeResults = await prisma.resultSummary.count({ where: { collegeId: collegeA } });
    const beforeFees = await prisma.studentFee.count({ where: { collegeId: collegeA } });

    const first = await colleges.rolloverAcademicYear(userA(), collegeA, yearA2);
    expect(first.success).toBe(true);
    expect(first.summary.studentsPromoted).toBeGreaterThanOrEqual(1);

    const targetOfferings = await prisma.courseOffering.count({ where: { collegeId: collegeA, academicYearId: yearA2 } });
    const targetSemesters = await prisma.semester.count({ where: { collegeId: collegeA, academicYearId: yearA2 } });
    const targetEnrollments = await prisma.studentEnrollment.count({ where: { collegeId: collegeA, academicYearId: yearA2 } });

    // Simulate a retry after a partial failure: restore the current flag.
    await prisma.academicYear.updateMany({ where: { collegeId: collegeA }, data: { isCurrent: false } });
    await prisma.academicYear.update({ where: { id: yearA1 }, data: { isCurrent: true } });

    const second = await colleges.rolloverAcademicYear(userA(), collegeA, yearA2);
    expect(second.success).toBe(true);

    // No duplicates after retry.
    expect(await prisma.courseOffering.count({ where: { collegeId: collegeA, academicYearId: yearA2 } })).toBe(targetOfferings);
    expect(await prisma.semester.count({ where: { collegeId: collegeA, academicYearId: yearA2 } })).toBe(targetSemesters);
    expect(await prisma.studentEnrollment.count({ where: { collegeId: collegeA, academicYearId: yearA2 } })).toBe(targetEnrollments);

    // Historical data is preserved (never copied or deleted).
    expect(await prisma.studentAttendance.count({ where: { collegeId: collegeA } })).toBe(beforeAttendance);
    expect(await prisma.resultSummary.count({ where: { collegeId: collegeA } })).toBe(beforeResults);
    expect(await prisma.studentFee.count({ where: { collegeId: collegeA } })).toBe(beforeFees);

    // The promoted student is enrolled in the target year's first (odd)
    // semester — Year 2 = Semester 3 under global numbering.
    const promoted = await prisma.studentEnrollment.findFirst({
      where: { collegeId: collegeA, studentId: studentA, academicYearId: yearA2 },
      include: { semester: true },
    });
    expect(promoted?.isActive).toBe(true);
    expect(promoted?.semesterId).not.toBeNull();
    expect(promoted?.semester?.semesterNumber).toBe(3);
  });

  it('preserves fee payments, refunds, homework, discipline and staff attendance across rollover', async () => {
    // Create historical records tied to the current year (A1).
    const fee = await prisma.studentFee.findFirst({ where: { collegeId: collegeA, studentId: studentA } });
    const payment = await prisma.feePayment.create({
      data: { receiptNo: `RCP${sfx}`, collegeId: collegeA, studentFeeId: fee!.id, studentId: studentA, amount: 500 },
    });
    const refund = await prisma.feeRefund.create({
      data: { collegeId: collegeA, studentFeeId: fee!.id, amount: 100, netRefunded: 100, createdBy: 'test', reason: 'test' },
    });
    const homework = await prisma.homework.create({
      data: {
        collegeId: collegeA,
        courseOfferingId: offeringA1y1,
        semesterId: semesterA1s1,
        subjectId: subjectA,
        teacherId: `T${sfx}`,
        title: 'HW',
        description: 'hist',
        dueDate: new Date('2050-08-01'),
      },
    });
    const discipline = await prisma.disciplineCase.create({
      data: {
        collegeId: collegeA,
        caseNo: `CASE${sfx}`,
        studentId: studentA,
        studentName: 'Student A',
        reportedById: `R${sfx}`,
        category: 'GENERAL',
        severity: 'LOW',
        title: 'Case',
        description: 'hist',
        place: 'class',
        incidentDate: new Date('2050-07-15'),
      },
    });
    const staff = await prisma.staff.create({
      data: { employeeId: `EMP${sfx}`, collegeId: collegeA, name: 'Staff', role: 'LECTURER' },
    });
    const staffAtt = await prisma.staffAttendance.create({
      data: { staffId: staff.id, collegeId: collegeA, date: new Date('2050-07-10'), status: 'PRESENT' },
    });

    // Reset current flag so we can roll over again (idempotent).
    await prisma.academicYear.updateMany({ where: { collegeId: collegeA }, data: { isCurrent: false } });
    await prisma.academicYear.update({ where: { id: yearA1 }, data: { isCurrent: true } });

    await colleges.rolloverAcademicYear(userA(), collegeA, yearA2);

    // Every historical record must still exist, unchanged, with no duplicates.
    expect(await prisma.feePayment.count({ where: { id: payment.id } })).toBe(1);
    expect(await prisma.feeRefund.count({ where: { id: refund.id } })).toBe(1);
    expect(await prisma.homework.count({ where: { id: homework.id } })).toBe(1);
    expect(await prisma.disciplineCase.count({ where: { id: discipline.id } })).toBe(1);
    expect(await prisma.staffAttendance.count({ where: { id: staffAtt.id } })).toBe(1);
    // No copies leaked into the target year.
    expect(await prisma.feePayment.count({ where: { collegeId: collegeA } })).toBe(1);
    expect(await prisma.homework.count({ where: { collegeId: collegeA } })).toBe(1);
    expect(await prisma.disciplineCase.count({ where: { collegeId: collegeA } })).toBe(1);
  });

  it('sets the current year and syncs the college label + blocks unsetting the only current year', async () => {
    // Ensure a clean baseline: A1 current.
    await prisma.academicYear.updateMany({ where: { collegeId: collegeA }, data: { isCurrent: false } });
    await prisma.academicYear.update({ where: { id: yearA1 }, data: { isCurrent: true } });
    await prisma.college.update({ where: { id: collegeA }, data: { academicYear: '2050-2051' } });

    // Switch current year to A2 via academic-year management.
    const switched = await colleges.updateAcademicYear(userA(), collegeA, yearA2, { isCurrent: true });
    expect(switched.isCurrent).toBe(true);
    const college = await prisma.college.findUnique({ where: { id: collegeA }, select: { academicYear: true } });
    expect(college?.academicYear).toBe('2051-2052');

    // Guard: cannot unset the only current year.
    await expect(
      colleges.updateAcademicYear(userA(), collegeA, yearA2, { isCurrent: false }),
    ).rejects.toBeInstanceOf(ConflictException);

    // Restore baseline for any later assertions.
    await prisma.academicYear.updateMany({ where: { collegeId: collegeA }, data: { isCurrent: false } });
    await prisma.academicYear.update({ where: { id: yearA1 }, data: { isCurrent: true } });
    await prisma.college.update({ where: { id: collegeA }, data: { academicYear: '2050-2051' } });
  });

  it('isolates student and staff lists per college (no cross-college leak)', async () => {
    // Create a student + staff in college B.
    const bStu = await prisma.student.create({
      data: { studentId: `B${sfx}`, admissionNo: `BA${sfx}`, collegeId: collegeB, name: 'B Student', status: 'ACTIVE' },
    });
    const bStaff = await prisma.staff.create({
      data: { employeeId: `BE${sfx}`, collegeId: collegeB, name: 'B Staff', role: 'LECTURER' },
    });

    const aStudents = await students.list(userA(), {});
    const aStaff = await staffSvc.list(userA(), {});

    expect(aStudents.data.map((s: any) => s.id)).toContain(studentA);
    expect(aStudents.data.map((s: any) => s.id)).not.toContain(bStu.id);
    expect(aStaff.data.map((s: any) => s.id)).not.toContain(bStaff.id);

    // Cross-college override must be denied, not silently honored.
    await expect(
      students.list(userA(), { overrideCollegeId: collegeB }),
    ).rejects.toBeInstanceOf(ForbiddenException);

    await prisma.student.delete({ where: { id: bStu.id } });
    await prisma.staff.delete({ where: { id: bStaff.id } });
  });

  it('bulk imports departments and courses idempotently with a per-row report', async () => {
    // Departments: one valid, one invalid (missing code).
    const deptRes = await colleges.bulkImportDepartments(userA(), collegeA, [
      { name: 'Bulk Dept', code: `BD${sfx}` },
      { name: 'No Code' },
    ]);
    expect(deptRes.created).toBe(1);
    expect(deptRes.failed).toBe(1);

    // Re-run: same code updates, no duplicate.
    const deptRes2 = await colleges.bulkImportDepartments(userA(), collegeA, [
      { name: 'Bulk Dept Renamed', code: `BD${sfx}` },
    ]);
    expect(deptRes2.updated).toBe(1);
    expect(deptRes2.created).toBe(0);
    const deptCount = await prisma.department.count({ where: { collegeId: collegeA, code: `BD${sfx}` } });
    expect(deptCount).toBe(1);

    const dept = await prisma.department.findFirst({ where: { collegeId: collegeA, code: `BD${sfx}` } });

    // Courses: valid + cross-college departmentId (rejected).
    const courseRes = await colleges.bulkImportCourses(userA(), collegeA, [
      { departmentId: dept!.id, name: 'Bulk Course', code: `BC${sfx}`, category: 'UG', durationYears: 4, totalSemesters: 8 },
      { departmentId: 'does-not-exist', name: 'Bad', code: `BX${sfx}`, category: 'UG', durationYears: 4, totalSemesters: 8 },
      { departmentId: dept!.id, name: 'Missing cat', code: `BY${sfx}`, durationYears: 4, totalSemesters: 8 },
    ]);
    expect(courseRes.created).toBe(1);
    expect(courseRes.failed).toBe(2);

    // Idempotent re-run.
    const courseRes2 = await colleges.bulkImportCourses(userA(), collegeA, [
      { departmentId: dept!.id, name: 'Bulk Course', code: `BC${sfx}`, category: 'UG', durationYears: 4, totalSemesters: 8 },
    ]);
    expect(courseRes2.updated).toBe(1);
    expect(await prisma.course.count({ where: { collegeId: collegeA, code: `BC${sfx}` } })).toBe(1);

    // Cleanup.
    await prisma.course.deleteMany({ where: { collegeId: collegeA, code: { in: [`BC${sfx}`, `BX${sfx}`, `BY${sfx}`] } } });
    await prisma.department.deleteMany({ where: { collegeId: collegeA, code: `BD${sfx}` } });
  });

  it('bulk assigns fees with a per-row report (invalid student reported)', async () => {
    const res = await fees.bulkAssign(userA(), {
      feeType: 'TRANSPORT',
      academicYear: '2050-2051',
      semester: 1,
      dueDate: '2050-08-01',
      rows: [
        { studentId: studentA, amount: 500 },
        { studentId: 'no-such-student', amount: 100 },
      ],
    } as any);
    expect(res.created).toBe(1);
    expect(res.failed).toBe(1);
    const fee = await prisma.studentFee.findFirst({
      where: { collegeId: collegeA, studentId: studentA, feeType: 'TRANSPORT' },
    });
    expect(fee?.academicYearId).toBe(yearA1);
    await prisma.studentFee.deleteMany({ where: { collegeId: collegeA, feeType: 'TRANSPORT' } });
  });

  it('applies a scholarship discount at assign time', async () => {
    const sch = await prisma.scholarship.create({
      data: { collegeId: collegeA, name: `Sch ${sfx}`, type: 'MERIT', amount: 200 },
    });
    await fees.assign(userA(), {
      feeType: 'HOSTEL',
      academicYear: '2050-2051',
      semester: 1,
      dueDate: '2050-08-01',
      students: [{ studentId: studentA, amount: 1000, scholarshipId: sch.id }],
    } as any);
    const fee = await prisma.studentFee.findFirst({
      where: { collegeId: collegeA, studentId: studentA, feeType: 'HOSTEL' },
    });
    expect(fee?.amount).toBe(800); // 1000 - 200 scholarship
    await prisma.studentFee.deleteMany({ where: { collegeId: collegeA, feeType: 'HOSTEL' } });
    await prisma.scholarship.delete({ where: { id: sch.id } });
  });

  it('creates installments and auto-allocates payments across them', async () => {
    await fees.assign(userA(), {
      feeType: 'EXAM',
      academicYear: '2050-2051',
      semester: 2,
      dueDate: '2050-08-01',
      students: [{ studentId: studentA, amount: 1000 }],
    } as any);
    const fee = await prisma.studentFee.findFirst({
      where: { collegeId: collegeA, studentId: studentA, feeType: 'EXAM' },
    });
    const plan = await fees.createInstallments(userA(), fee!.id, {
      count: 2,
      startDate: '2050-08-01',
      intervalDays: 30,
    } as any);
    expect(plan.installments.length).toBe(2);

    // Pay 600 -> first installment (500) PAID, second PARTIAL (100).
    await fees.collect(userA(), {
      mode: 'UPI',
      payments: [{ studentFeeId: fee!.id, amount: 600 }],
    } as any);
    let insts = await fees.listInstallments(userA(), fee!.id);
    expect(insts.find((i: any) => i.amount === 500)?.status).toBe('PAID');
    expect(insts.find((i: any) => i.amount === 500)?.paidAmount).toBe(500);

    // Pay remaining 400 -> all PAID.
    await fees.collect(userA(), {
      mode: 'UPI',
      payments: [{ studentFeeId: fee!.id, amount: 400 }],
    } as any);
    insts = await fees.listInstallments(userA(), fee!.id);
    expect(insts.every((i: any) => i.status === 'PAID')).toBe(true);
    const feeAfter = await prisma.studentFee.findUnique({ where: { id: fee!.id } });
    expect(feeAfter?.status).toBe('PAID');

    await prisma.studentFee.deleteMany({ where: { collegeId: collegeA, feeType: 'EXAM' } });
  });

  it('auto-applies late fee once (idempotent) after due+grace', async () => {
    await fees.assign(userA(), {
      feeType: 'LIBRARY',
      academicYear: '2050-2051',
      semester: 1,
      dueDate: '2000-01-01',
      students: [{ studentId: studentA, amount: 500 }],
    } as any);
    const before = await prisma.studentFee.findFirst({
      where: { collegeId: collegeA, studentId: studentA, feeType: 'LIBRARY' },
    });
    const first = await fees.applyLateFees(userA());
    expect(first.applied).toBeGreaterThanOrEqual(1);
    const after = await prisma.studentFee.findUnique({ where: { id: before!.id } });
    expect(after?.amount).toBe(before!.amount + 500); // lateFeeAmount default 500

    const second = await fees.applyLateFees(userA());
    expect(second.applied).toBe(0); // no double-apply
    await prisma.studentFee.deleteMany({ where: { collegeId: collegeA, feeType: 'LIBRARY' } });
  });

  it('lists defaulters and sends reminders as notifications', async () => {
    // Ensure studentA has a user account to receive a notification.
    const u = await prisma.user.create({
      data: { email: `fee${sfx}@t.local`, password: 'x', name: 'Fee User', role: Role.COLLEGE_STUDENT, collegeId: collegeA },
    });
    await prisma.student.update({ where: { id: studentA }, data: { userId: u.id } });

    const def = await fees.defaulters(userA());
    expect(def.some((d: any) => d.studentId === studentA)).toBe(true);

    const res = await fees.sendReminders(userA(), { studentIds: [studentA] } as any);
    expect(res.sent).toBeGreaterThanOrEqual(1);
    const notes = await prisma.notification.count({ where: { collegeId: collegeA, userId: u.id } });
    expect(notes).toBeGreaterThanOrEqual(1);

    await prisma.notification.deleteMany({ where: { collegeId: collegeA, userId: u.id } });
    await prisma.student.update({ where: { id: studentA }, data: { userId: null } });
    await prisma.user.delete({ where: { id: u.id } });
  });

  it('enforces one active enrollment per student at the DB level', async () => {
    // Attempt to insert a second active enrollment directly must fail.
    await expect(
      prisma.studentEnrollment.create({
        data: {
          studentId: studentA2,
          collegeId: collegeA,
          academicYearId: yearA1,
          academicYear: '2050-2051',
          isActive: true,
        },
      }),
    ).rejects.toBeTruthy();
  });
});