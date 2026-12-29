import { strict as assert } from 'assert';
import { test } from 'node:test';
import { Role } from '@prisma/client';
import { PrismaService } from '../src/database/prisma.service';
import { VirtualClassroomService } from '../src/modules/virtual-classroom/virtual-classroom.service';

const user = (role: Role, id = 'user-1') => ({
  id,
  sub: id,
  name: id,
  email: `${id}@example.invalid`,
  role,
  schoolId: 'school-1',
});

test('parent accounts cannot join a live meeting', async () => {
  let classroomRead = false;
  const service = new VirtualClassroomService(
    { virtualClassroom: { findFirst: async () => { classroomRead = true; return null; } } } as unknown as PrismaService,
    {} as never,
  );

  await assert.rejects(service.join(user('PARENT'), 'class-1'), /Parents can view class information but cannot join live classes/);
  assert.equal(classroomRead, false);
});

test('students cannot start or manage a class', async () => {
  const service = new VirtualClassroomService(
    { virtualClassroom: { findFirst: async () => ({ id: 'class-1', classRoomId: 'room-1', subjectId: 'subject-1', teacherId: 'teacher-1' }) } } as unknown as PrismaService,
    {} as never,
  );

  await assert.rejects(service.start(user('STUDENT'), 'class-1'), /Only the assigned teacher or an administrator/);
});

test('teachers cannot manage classes assigned to another teacher', async () => {
  const service = new VirtualClassroomService(
    {
      virtualClassroom: { findFirst: async () => ({ id: 'class-1', classRoomId: 'room-1', subjectId: 'subject-1', teacherId: 'teacher-1' }) },
      teacherProfile: { findFirst: async () => ({ id: 'profile-2' }) },
    } as unknown as PrismaService,
    {} as never,
  );

  await assert.rejects(service.start(user('TEACHER', 'teacher-2'), 'class-1'), /Only the assigned teacher or an administrator/);
});

test('school admins can access class attendance reports', async () => {
  let attendanceRead = false;
  const service = new VirtualClassroomService(
    {
      virtualClassroom: { findFirst: async () => ({ id: 'class-1', classRoomId: 'room-1', subjectId: 'subject-1', teacherId: 'teacher-1' }) },
      virtualClassroomAttendance: { findMany: async () => { attendanceRead = true; return []; } },
    } as unknown as PrismaService,
    {} as never,
  );

  const result = await service.attendance(user('ADMIN'), 'class-1');
  assert.deepEqual(result, []);
  assert.equal(attendanceRead, true);
});
