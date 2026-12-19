import { ForbiddenException } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service';
import { CollegesService } from './colleges/colleges.service';
import { SubjectService } from './subject/subject.service';
import { JwtUser } from '../common/interfaces/jwt-user.interface';
import { Role } from '@prisma/client';

/**
 * Regression tests for multi-college tenant isolation (cross-college leakage).
 *
 * Verifies that a COLLEGE_ADMIN of tenant A can never read, update, create, or
 * delete anything belonging to tenant B, while SUPER_ADMIN retains full access.
 * Runs against the live Postgres test/dev database; all fixtures are unique and
 * removed in afterAll so the suite is repeatable.
 */
describe('Cross-college tenant isolation (security regression)', () => {
  const prisma = new PrismaService();
  const colleges = new CollegesService(prisma);
  const subjects = new SubjectService(prisma);

  const sfx = Date.now().toString(36);
  const codeA = `TSIA${sfx}`;
  const codeB = `TSIB${sfx}`;

  let collegeA: string;
  let collegeB: string;
  let subjectA: string;
  let departmentB: string;
  let courseB: string;
  let subjectB: string;
  let curriculumB: string;
  let versionB: string;
  let superAdmin: JwtUser;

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

    superAdmin = {
      id: `u_${sfx}_sa`,
      sub: `u_${sfx}_sa`,
      email: `sa${sfx}@test.local`,
      name: 'Super Admin',
      role: Role.SUPER_ADMIN,
      schoolId: '',
      collegeId: '',
    };

    // A subject in college A.
    const subj = await prisma.subject.create({
      data: { collegeId: collegeA, name: `Subj A ${sfx}`, code: `S${sfx}`, type: 'THEORY' },
    });
    subjectA = subj.id;

    // Department, curriculum + curriculum version in college B.
    const deptB = await prisma.department.create({
      data: { collegeId: collegeB, name: `Dept B ${sfx}`, code: `DB${sfx}` },
    });
    departmentB = deptB.id;

    const courseBrec = await prisma.course.create({
      data: {
        collegeId: collegeB,
        departmentId: deptB.id,
        name: `Course B ${sfx}`,
        code: `CRB${sfx}`,
        category: 'UG',
        durationYears: 1,
        totalSemesters: 1,
      },
    });
    courseB = courseBrec.id;

    const subjB = await prisma.subject.create({
      data: { collegeId: collegeB, name: `Subj B ${sfx}`, code: `SB${sfx}`, type: 'THEORY' },
    });
    subjectB = subjB.id;

    const curriculum = await prisma.curriculum.create({
      data: {
        collegeId: collegeB,
        courseId: courseB,
        name: `Curr B ${sfx}`,
        curriculumCode: `CB${sfx}`,
        regulation: 'R',
        effectiveFromBatch: '2050',
        numberOfYears: 1,
        totalSemesters: 1,
        version: '1',
      },
    });
    curriculumB = curriculum.id;

    const version = await prisma.curriculumVersion.create({
      data: {
        collegeId: collegeB,
        curriculumId: curriculumB,
        version: '1',
        yearOfStudy: 1,
        semesterNumber: 1,
        subjectId: subjB.id,
        displayOrder: 1,
        isCompulsory: true,
      },
    });
    versionB = version.id;
  });

  afterAll(async () => {
    await prisma.curriculumVersion.deleteMany({ where: { collegeId: collegeB } });
    await prisma.curriculum.deleteMany({ where: { collegeId: collegeB } });
    // Courses reference departments; delete courses before departments.
    await prisma.course.deleteMany({ where: { collegeId: collegeB } });
    await prisma.department.deleteMany({ where: { collegeId: collegeB } });
    await prisma.subject.deleteMany({ where: { collegeId: collegeB } });
    await prisma.subject.deleteMany({ where: { collegeId: collegeA } });
    await prisma.college.deleteMany({ where: { id: { in: [collegeA, collegeB] } } });
    await prisma.$disconnect();
  });

  it('getById: a college admin cannot read another college, but SUPER_ADMIN can', async () => {
    // College A admin reading college B -> denied.
    await expect(
      colleges.getById(userA(), collegeB),
    ).rejects.toBeInstanceOf(ForbiddenException);

    // College B admin reading college A -> denied.
    await expect(
      colleges.getById(userB(), collegeA),
    ).rejects.toBeInstanceOf(ForbiddenException);

    // Same-college read works.
    await expect(colleges.getById(userA(), collegeA)).resolves.toMatchObject({
      id: collegeA,
    });

    // SUPER_ADMIN retains cross-college access.
    await expect(colleges.getById(superAdmin, collegeB)).resolves.toMatchObject({
      id: collegeB,
    });
  });

  it('list: a college admin only sees their own college; SUPER_ADMIN sees all', async () => {
    const aList = await colleges.list(userA());
    expect(aList.map((c) => c.id)).toEqual([collegeA]);

    const bList = await colleges.list(userB());
    expect(bList.map((c) => c.id)).toEqual([collegeB]);

    const allList = await colleges.list(superAdmin);
    expect(allList.map((c) => c.id)).toContain(collegeA);
    expect(allList.map((c) => c.id)).toContain(collegeB);
  });

  it('updateProfile: a college admin cannot modify another college', async () => {
    await expect(
      colleges.updateProfile(userA(), collegeB, { name: 'Hacked' } as any),
    ).rejects.toBeInstanceOf(ForbiddenException);

    // Verify nothing changed in college B.
    const b = await prisma.college.findUnique({ where: { id: collegeB } });
    expect(b?.name).not.toBe('Hacked');

    // SUPER_ADMIN can update (allowed path still works).
    await colleges.updateProfile(superAdmin, collegeB, { name: 'Updated B' } as any);
    const b2 = await prisma.college.findUnique({ where: { id: collegeB } });
    expect(b2?.name).toBe('Updated B');
  });

  it('Subject CRUD: get/update/delete are blocked for another college', async () => {
    // Create a subject in college B (unique global code).
    const subjB = await prisma.subject.create({
      data: { collegeId: collegeB, name: `Subj Test ${sfx}`, code: `SC${sfx}`, type: 'THEORY' },
    });

    // getById cross-college -> Forbidden.
    await expect(subjects.getById(userA(), subjB.id)).rejects.toBeInstanceOf(
      ForbiddenException,
    );

    // update cross-college -> Forbidden, and value unchanged.
    await expect(
      subjects.update(userA(), subjB.id, { name: 'Hacked' }),
    ).rejects.toBeInstanceOf(ForbiddenException);
    const afterUpdate = await prisma.subject.findUnique({ where: { id: subjB.id } });
    expect(afterUpdate?.name).not.toBe('Hacked');

    // delete cross-college -> Forbidden, and record still exists.
    await expect(subjects.delete(userA(), subjB.id)).rejects.toBeInstanceOf(
      ForbiddenException,
    );
    expect(await prisma.subject.count({ where: { id: subjB.id } })).toBe(1);

    // SUPER_ADMIN can still read/update/delete.
    await expect(subjects.getById(superAdmin, subjB.id)).resolves.toMatchObject({ id: subjB.id });
    await subjects.update(superAdmin, subjB.id, { name: 'Renamed B' });
    await subjects.delete(superAdmin, subjB.id);
    expect(await prisma.subject.count({ where: { id: subjB.id } })).toBe(0);
  });

  it('academic create routes: a college admin cannot write into another college', async () => {
    // createDepartment into college B (from A) -> Forbidden.
    await expect(
      colleges.createDepartment(userA(), collegeB, { name: 'D', code: 'X' } as any),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(await prisma.department.count({ where: { collegeId: collegeB } })).toBeGreaterThan(0); // deptB exists

    // createSubject into college B (from A) -> Forbidden.
    await expect(
      colleges.createSubject(userA(), collegeB, { name: 'S', code: 'X', type: 'THEORY' } as any),
    ).rejects.toBeInstanceOf(ForbiddenException);

    // createAcademicYear into college B (from A) -> Forbidden.
    await expect(
      colleges.createAcademicYear(userA(), collegeB, {
        name: '2050-2051',
        startDate: '2050-06-01',
        endDate: '2051-05-31',
        isCurrent: true,
      } as any),
    ).rejects.toBeInstanceOf(ForbiddenException);

    // createTerm into college B (from A) -> Forbidden.
    await expect(
      colleges.createTerm(userA(), collegeB, 'some-year', {
        name: 'T',
        startDate: '2050-06-01',
        endDate: '2050-08-31',
      } as any),
    ).rejects.toBeInstanceOf(ForbiddenException);

    // createCourseOffering into college B (from A) -> Forbidden.
    await expect(
      colleges.createCourseOffering(userA(), collegeB, {
        courseId: 'some-course',
        academicYearId: 'some-year',
        yearOfStudy: 1,
      } as any),
    ).rejects.toBeInstanceOf(ForbiddenException);

    // createSemester into college B (from A) -> Forbidden.
    await expect(
      colleges.createSemester(userA(), collegeB, {
        courseOfferingId: 'some-offering',
        academicYearId: 'some-year',
        semesterNumber: 1,
        name: 'Sem',
      } as any),
    ).rejects.toBeInstanceOf(ForbiddenException);

    // createCourseSubject into college B (from A) -> Forbidden.
    await expect(
      colleges.createCourseSubject(userA(), collegeB, {
        courseOfferingId: 'some-offering',
        semesterId: 'some-sem',
        subjectId: 'some-subject',
      } as any),
    ).rejects.toBeInstanceOf(ForbiddenException);
  });

  it('curriculum version update/delete: a college admin cannot touch another college', async () => {
    // Update another college's version -> Forbidden.
    await expect(
      colleges.updateCurriculumVersion(userA(), collegeB, curriculumB, versionB, {
        yearOfStudy: 99,
      } as any),
    ).rejects.toBeInstanceOf(ForbiddenException);

    // Delete another college's version -> Forbidden, and it still exists.
    await expect(
      colleges.deleteCurriculumVersion(userA(), collegeB, curriculumB, versionB),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(await prisma.curriculumVersion.count({ where: { id: versionB } })).toBe(1);

    // SUPER_ADMIN can delete it.
    await colleges.deleteCurriculumVersion(superAdmin, collegeB, curriculumB, versionB);
    expect(await prisma.curriculumVersion.count({ where: { id: versionB } })).toBe(0);
  });

  it('cross-college override is rejected by create routes (not silently honored)', async () => {
    // These create methods take an explicit collegeId; a college admin must be
    // forbidden when that collegeId is not their own.
    await expect(
      colleges.createSubject(userA(), collegeB, { name: 'S2', code: 'S2', type: 'THEORY' } as any),
    ).rejects.toBeInstanceOf(ForbiddenException);
  });

  it('missing college id yields Forbidden (no data)', async () => {
    const noCollege: JwtUser = {
      id: `u_${sfx}_nc`,
      sub: `u_${sfx}_nc`,
      email: `nc${sfx}@test.local`,
      name: 'No College',
      role: Role.COLLEGE_ADMIN,
      schoolId: '',
      collegeId: '',
    };
    await expect(colleges.getById(noCollege, collegeA)).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });

  it('a non-super user can still read their OWN college via getById', async () => {
    // Ownership is by collegeId match; role guards at controller level restrict
    // who can call the endpoint, but the service grants same-college reads to
    // any non-SUPER_ADMIN.
    const faculty = { ...userA(), role: Role.COLLEGE_FACULTY as Role };
    await expect(colleges.getById(faculty, collegeA)).resolves.toMatchObject({ id: collegeA });
    // ...but the same faculty is forbidden from another college.
    await expect(colleges.getById(faculty, collegeB)).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });
});
