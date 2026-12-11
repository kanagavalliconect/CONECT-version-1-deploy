
import * as XLSX from 'xlsx';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { BadRequestException, Injectable } from '@nestjs/common';

@Injectable()
export class ReportsService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  private buildWorkbook(sheets: { name: string; rows: any[] }[]): Buffer {
    const wb = XLSX.utils.book_new();
    for (const s of sheets) {
      const ws = XLSX.utils.json_to_sheet(s.rows.length ? s.rows : [{}]);
      if (s.rows.length > 0) {
        const keys = Object.keys(s.rows[0]);
        ws['!cols'] = keys.map((k) => {
          const maxLen = Math.max(
            k.length,
            ...s.rows.map((r) => (r[k]?.toString() ?? '').length),
          );
          return { wch: Math.min(Math.max(maxLen + 2, 10), 40) };
        });
      }
      XLSX.utils.book_append_sheet(wb, ws, s.name.slice(0, 31));
    }
    return XLSX.write(wb, { type: 'buffer', bookType: 'xlsx' });
  }

  async exportInstitutionData(
  user: JwtUser,
  filters: {
    type?: string;
    classRoomId?: string;
    academicYear?: string;
    status?: string;
    gender?: string;
    specialization?: string;
    subject?: string;
    designation?: string;
    department?: string;
  },
): Promise<Buffer> {
  const { schoolId } = this.schoolScope.scope(user);

  const allowedTypes = [
    'all',
    'classes',
    'students',
    'teachers',
    'principal',
    'staff',
    'coordinators',
  ];

  const type = filters.type || 'all';

  if (!allowedTypes.includes(type)) {
    throw new BadRequestException('Invalid export type');
  }

  // Verify that the selected class belongs to this institution.
  if (filters.classRoomId) {
    const classroom = await this.prisma.classRoom.findFirst({
      where: {
        id: filters.classRoomId,
        schoolId,
      },
      select: { id: true },
    });

    if (!classroom) {
      throw new BadRequestException(
        'Selected class does not belong to this institution',
      );
    }
  }

  const includeClasses = type === 'all' || type === 'classes';
  const includeStudents = type === 'all' || type === 'students';
  const includeTeachers = type === 'all' || type === 'teachers';
  const includePrincipal = type === 'all' || type === 'principal';
  const includeStaff = type === 'all' || type === 'staff';
  const includeCoordinators =
    type === 'all' || type === 'coordinators';

  const school = await this.prisma.school.findUnique({
    where: { id: schoolId },
    select: {
      name: true,
      code: true,
      academicYear: true,
      principalName: true,
      chairmanName: true,
      email: true,
      phone: true,
      addressLine1: true,
      city: true,
      state: true,
      country: true,
    },
  });

  if (!school) {
    throw new BadRequestException('Institution not found');
  }

  const sheets: { name: string; rows: any[] }[] = [];

  // --------------------------------------------------
  // CLASSES
  // --------------------------------------------------

  if (includeClasses) {
    const classes = await this.prisma.classRoom.findMany({
      where: {
        schoolId,
        ...(filters.classRoomId && { id: filters.classRoomId }),
        ...(filters.academicYear && {
          academicYear: filters.academicYear,
        }),
      },
      include: {
        classTeacher: {
          select: {
            name: true,
            email: true,
          },
        },
        _count: {
          select: { students: true },
        },
      },
      orderBy: [
        { name: 'asc' },
        { section: 'asc' },
      ],
    });

    sheets.push({
      name: 'Classes',
      rows: classes.map((c) => ({
        Class: c.name,
        Section: c.section,
        'Academic Year': c.academicYear,
        'Class Teacher': c.classTeacher?.name ?? '',
        'Teacher Email': c.classTeacher?.email ?? '',
        Capacity: c.capacity ?? '',
        'Total Students': c._count.students,
      })),
    });
  }

  // --------------------------------------------------
  // STUDENTS
  // --------------------------------------------------

  if (includeStudents) {
    const students = await this.prisma.studentProfile.findMany({
      where: {
        schoolId,
        ...(filters.classRoomId && {
          classRoomId: filters.classRoomId,
        }),
        ...(filters.status && {
          status: filters.status,
        }),
        ...(filters.gender && {
          gender: filters.gender,
        }),
        ...(filters.academicYear && {
          classRoom: {
            academicYear: filters.academicYear,
          },
        }),
      },
      include: {
        user: {
          select: {
            name: true,
            email: true,
            phone: true,
          },
        },
        classRoom: {
          select: {
            name: true,
            section: true,
            academicYear: true,
          },
        },
      },
      orderBy: [
        { admissionNo: 'asc' },
      ],
    });

    sheets.push({
      name: 'Students',
      rows: students.map((s) => ({
        'Admission No': s.admissionNo,
        'Student Name': s.user.name,
        Email: s.user.email,
        Phone: s.user.phone ?? '',
        'Class Name': s.classRoom?.name ?? '',
        Section: s.classRoom?.section ?? '',
        'Academic Year': s.classRoom?.academicYear ?? '',
        'Roll Number': s.rollNo ?? '',
        Gender: s.gender ?? '',
        'Date of Birth': s.dob?.toISOString().slice(0, 10) ?? '',
        'Blood Group': s.bloodGroup ?? '',
        Address: s.address ?? '',
        'Guardian Name': s.guardianName ?? '',
        'Guardian Phone': s.guardianPhone ?? '',
        'Guardian Email': s.guardianEmail ?? '',
        Status: s.status,
        'Admission Status': s.admissionStatus,
      })),
    });
  }

  // --------------------------------------------------
  // TEACHERS
  // --------------------------------------------------

  if (includeTeachers) {
    const teachers = await this.prisma.teacherProfile.findMany({
      where: {
        schoolId,
        ...(filters.status && {
          status: filters.status,
        }),
        ...(filters.specialization && {
          specialization: {
            contains: filters.specialization,
            mode: 'insensitive',
          },
        }),
        ...(filters.subject && {
          subjects: {
            has: filters.subject,
          },
        }),
        ...(filters.classRoomId && {
          classRoomIds: {
            has: filters.classRoomId,
          },
        }),
      },
      include: {
        user: {
          select: {
            name: true,
            email: true,
            phone: true,
          },
        },
      },
      orderBy: {
        employeeNo: 'asc',
      },
    });

    const teacherRows = await Promise.all(
      teachers.map(async (t) => {
        const assignedClasses = await this.prisma.classRoom.findMany({
          where: {
            schoolId,
            id: { in: t.classRoomIds },
            ...(filters.academicYear && {
              academicYear: filters.academicYear,
            }),
          },
          select: {
            name: true,
            section: true,
          },
        });

        return {
          'Employee No': t.employeeNo,
          Name: t.user.name,
          Email: t.user.email,
          Phone: t.user.phone ?? '',
          Qualification: t.qualification ?? '',
          Specialization: t.specialization ?? '',
          Subjects: t.subjects.join(', '),
          'Assigned Classes': assignedClasses
            .map((c) => `${c.name}-${c.section}`)
            .join(', '),
          'Joining Date':
            t.joiningDate?.toISOString().slice(0, 10) ?? '',
          Status: t.status,
        };
      }),
    );

    sheets.push({
      name: 'Teachers',
      rows: teacherRows,
    });
  }

  // --------------------------------------------------
  // PRINCIPAL
  // --------------------------------------------------

  if (includePrincipal) {
    sheets.push({
      name: 'Principal',
      rows: [
        {
          Institution: school.name,
          'Institution Code': school.code,
          'Principal Name': school.principalName ?? '',
          'Chairman Name': school.chairmanName ?? '',
          Email: school.email ?? '',
          Phone: school.phone ?? '',
          Address: [
            school.addressLine1,
            school.city,
            school.state,
            school.country,
          ]
            .filter(Boolean)
            .join(', '),
          'Academic Year': school.academicYear,
        },
      ],
    });
  }

  // --------------------------------------------------
  // NON-TEACHING STAFF
  // --------------------------------------------------

  if (includeStaff) {
    const staff = await this.prisma.staffProfile.findMany({
      where: {
        schoolId,
        category: 'NON_TEACHING',
        ...(filters.status && {
          status: filters.status,
        }),
        ...(filters.designation && {
          designation: {
            contains: filters.designation,
            mode: 'insensitive',
          },
        }),
        ...(filters.department && {
          department: {
            contains: filters.department,
            mode: 'insensitive',
          },
        }),
      },
      include: {
        user: {
          select: {
            name: true,
            email: true,
            phone: true,
          },
        },
      },
      orderBy: {
        employeeNo: 'asc',
      },
    });

    sheets.push({
      name: 'Non Teaching Staff',
      rows: staff.map((s) => ({
        'Employee No': s.employeeNo,
        Name: s.user.name,
        Email: s.user.email,
        Phone: s.user.phone ?? '',
        Designation: s.designation,
        Department: s.department ?? '',
        Responsibilities: s.responsibilities.join(', '),
        'Joining Date':
          s.joiningDate?.toISOString().slice(0, 10) ?? '',
        Status: s.status,
      })),
    });
  }

  // --------------------------------------------------
  // COORDINATORS
  // --------------------------------------------------

  if (includeCoordinators) {
    const coordinators = await this.prisma.staffProfile.findMany({
      where: {
        schoolId,
        category: 'COORDINATOR',
        ...(filters.status && {
          status: filters.status,
        }),
        ...(filters.designation && {
          designation: {
            contains: filters.designation,
            mode: 'insensitive',
          },
        }),
        ...(filters.department && {
          department: {
            contains: filters.department,
            mode: 'insensitive',
          },
        }),
      },
      include: {
        user: {
          select: {
            name: true,
            email: true,
            phone: true,
          },
        },
      },
      orderBy: {
        employeeNo: 'asc',
      },
    });

    sheets.push({
      name: 'Coordinators',
      rows: coordinators.map((c) => ({
        'Employee No': c.employeeNo,
        Name: c.user.name,
        Email: c.user.email,
        Phone: c.user.phone ?? '',
        Designation: c.designation,
        Department: c.department ?? '',
        Responsibilities: c.responsibilities.join(', '),
        'Joining Date':
          c.joiningDate?.toISOString().slice(0, 10) ?? '',
        Status: c.status,
      })),
    });
  }

  // --------------------------------------------------
  // OVERVIEW
  // --------------------------------------------------

  if (type === 'all') {
    const [studentCount, teacherCount, staffCount, coordinatorCount, classCount] =
      await Promise.all([
        this.prisma.studentProfile.count({ where: { schoolId } }),
        this.prisma.teacherProfile.count({ where: { schoolId } }),
        this.prisma.staffProfile.count({
          where: { schoolId, category: 'NON_TEACHING' },
        }),
        this.prisma.staffProfile.count({
          where: { schoolId, category: 'COORDINATOR' },
        }),
        this.prisma.classRoom.count({ where: { schoolId } }),
      ]);

    sheets.unshift({
      name: 'Overview',
      rows: [
        { Metric: 'Institution', Value: school.name },
        { Metric: 'Institution Code', Value: school.code },
        { Metric: 'Academic Year', Value: school.academicYear },
        { Metric: 'Principal', Value: school.principalName ?? '' },
        { Metric: 'Total Classes', Value: classCount },
        { Metric: 'Total Students', Value: studentCount },
        { Metric: 'Total Teachers', Value: teacherCount },
        { Metric: 'Non-Teaching Staff', Value: staffCount },
        { Metric: 'Coordinators', Value: coordinatorCount },
      ],
    });
  }

  return this.buildWorkbook(sheets);
}

  async attendanceReport(user: JwtUser, from: string, to: string): Promise<Buffer> {
    const { schoolId } = this.schoolScope.scope(user);
    const start = new Date(from); start.setHours(0,0,0,0);
    const end = new Date(to); end.setHours(0,0,0,0); end.setDate(end.getDate()+1);

    const records = await this.prisma.attendance.findMany({
      where: { schoolId, date: { gte: start, lt: end } },
      include: {
        student: {
          select: {
            name: true,
            studentProfile: {
              select: {
                admissionNo: true,
                rollNo: true,
                classRoom: { select: { name: true, section: true } },
              },
            },
          },
        },
      },
      orderBy: [{ date: 'asc' }],
    });

    const rows = records.map((r) => ({
      Date: r.date.toISOString().slice(0, 10),
      Class: r.student.studentProfile?.classRoom
        ? `${r.student.studentProfile.classRoom.name}-${r.student.studentProfile.classRoom.section}` : '',
      'Admission No': r.student.studentProfile?.admissionNo ?? '',
      'Roll No': r.student.studentProfile?.rollNo ?? '',
      'Student Name': r.student.name,
      Status: r.status,
      'Check In': r.checkIn?.toISOString() ?? '',
    }));

    const total = records.length;
    const present = records.filter((r) => r.status === 'PRESENT').length;
    const absent = records.filter((r) => r.status === 'ABSENT').length;
    const late = records.filter((r) => r.status === 'LATE').length;
    const leave = records.filter((r) => r.status === 'LEAVE').length;
    const summaryRows = [
      { Metric: 'From', Value: from },
      { Metric: 'To', Value: to },
      { Metric: 'Total', Value: total },
      { Metric: 'Present', Value: present },
      { Metric: 'Absent', Value: absent },
      { Metric: 'Late', Value: late },
      { Metric: 'Leave', Value: leave },
      { Metric: 'Attendance %', Value: total > 0 ? Math.round((present/total)*100) + '%' : '0%' },
    ];
    return this.buildWorkbook([
      { name: 'Summary', rows: summaryRows },
      { name: 'Attendance Records', rows },
    ]);
  }

  async feeReport(user: JwtUser, from?: string, to?: string): Promise<Buffer> {
    const { schoolId } = this.schoolScope.scope(user);
    const where: any = { schoolId };
    if (from && to) {
      const start = new Date(from); start.setHours(0,0,0,0);
      const end = new Date(to); end.setHours(0,0,0,0); end.setDate(end.getDate()+1);
      where.createdAt = { gte: start, lt: end };
    }
    const fees = await this.prisma.fee.findMany({
      where,
      include: {
        student: {
          select: {
            name: true,
            studentProfile: {
              select: {
                admissionNo: true,
                classRoom: { select: { name: true, section: true } },
              },
            },
          },
        },
      },
      orderBy: [{ status: 'asc' }, { dueDate: 'asc' }],
    });
    const rows = fees.map((f) => ({
      'Fee ID': f.id.slice(0, 8).toUpperCase(),
      Title: f.title,
      Class: f.student.studentProfile?.classRoom
        ? `${f.student.studentProfile.classRoom.name}-${f.student.studentProfile.classRoom.section}` : '',
      'Admission No': f.student.studentProfile?.admissionNo ?? '',
      Student: f.student.name,
      Amount: f.amount,
      Status: f.status,
      'Due Date': f.dueDate.toISOString().slice(0, 10),
      'Paid Date': f.paidAt?.toISOString().slice(0, 10) ?? '',
    }));
    const sum = (s: string) => fees.filter(f => f.status === s).reduce((a,f)=>a+f.amount,0);
    const count = (s: string) => fees.filter(f => f.status === s).length;
    const totalAmount = fees.reduce((a,f)=>a+f.amount,0);
    const summaryRows = [
      { Metric: 'Total fees', Value: fees.length },
      { Metric: 'Paid count', Value: count('PAID') },
      { Metric: 'Paid amount', Value: sum('PAID') },
      { Metric: 'Pending count', Value: count('PENDING') },
      { Metric: 'Pending amount', Value: sum('PENDING') },
      { Metric: 'Overdue count', Value: count('OVERDUE') },
      { Metric: 'Overdue amount', Value: sum('OVERDUE') },
      { Metric: 'Collection %', Value: totalAmount > 0 ? Math.round((sum('PAID')/totalAmount)*100)+'%' : '0%' },
    ];
    return this.buildWorkbook([
      { name: 'Summary', rows: summaryRows },
      { name: 'Fees', rows },
    ]);
  }

  async academicReport(user: JwtUser, examId?: string): Promise<Buffer> {
    const { schoolId } = this.schoolScope.scope(user);
    const where: any = { schoolId, published: true };
    if (examId) where.id = examId;
    const exams = await this.prisma.exam.findMany({
      where,
      include: {
        classRoom: { select: { name: true, section: true } },
        marks: { include: { student: { include: { user: { select: { name: true } } } } } },
      },
      orderBy: { startDate: 'desc' },
      take: examId ? 1 : 20,
    });
    const rows: any[] = [];
    for (const exam of exams) {
      for (const m of exam.marks) {
        rows.push({
          Exam: exam.name,
          Class: `${exam.classRoom.name}-${exam.classRoom.section}`,
          'Admission No': m.student.admissionNo,
          Student: m.student.user.name,
          Subject: m.subject,
          'Marks Obtained': m.marksObtained,
          'Max Marks': m.maxMarks,
          Grade: m.grade ?? '',
          'Pass Marks': exam.passMarks,
          Result: m.marksObtained >= exam.passMarks ? 'PASS' : 'FAIL',
        });
      }
    }
    const summaryRows = exams.map((exam) => {
      const marks = exam.marks;
      const totalObt = marks.reduce((a,m)=>a+m.marksObtained,0);
      const totalMax = marks.reduce((a,m)=>a+m.maxMarks,0);
      const passed = marks.filter(m => m.marksObtained >= exam.passMarks).length;
      return {
        Exam: exam.name,
        Class: `${exam.classRoom.name}-${exam.classRoom.section}`,
        'Total Marks': marks.length,
        'Average %': totalMax > 0 ? Math.round((totalObt/totalMax)*100) : 0,
        'Pass %': marks.length > 0 ? Math.round((passed/marks.length)*100) : 0,
      };
    });
    return this.buildWorkbook([
      { name: 'Exam Summary', rows: summaryRows },
      { name: 'Marks', rows },
    ]);
  }

  async teacherReport(user: JwtUser, from: string, to: string): Promise<Buffer> {
    const { schoolId } = this.schoolScope.scope(user);
    const start = new Date(from); start.setHours(0,0,0,0);
    const end = new Date(to); end.setHours(0,0,0,0); end.setDate(end.getDate()+1);
    const records = await this.prisma.teacherAttendance.findMany({
      where: { schoolId, date: { gte: start, lt: end } },
      include: {
        teacher: {
          select: {
            name: true,
            teacherProfile: { select: { employeeNo: true, specialization: true } },
          },
        },
      },
      orderBy: [{ date: 'asc' }],
    });
    const rows = records.map((r) => ({
      Date: r.date.toISOString().slice(0, 10),
      'Employee No': r.teacher.teacherProfile?.employeeNo ?? '',
      Teacher: r.teacher.name,
      Specialization: r.teacher.teacherProfile?.specialization ?? '',
      Status: r.status,
      'Check In': r.checkIn?.toISOString() ?? '',
      Note: r.note ?? '',
    }));
    return this.buildWorkbook([{ name: 'Teacher Attendance', rows }]);
  }

  async institutionReport(user: JwtUser): Promise<Buffer> {
    const { schoolId } = this.schoolScope.scope(user);
    const [school, students, teachers, classes] = await Promise.all([
      this.prisma.school.findUnique({
        where: { id: schoolId },
        select: { name: true, code: true, academicYear: true, addressLine1: true, city: true, state: true, phone: true, email: true },
      }),
      this.prisma.studentProfile.findMany({
        where: { schoolId, status: 'ACTIVE' },
        include: { user: { select: { name: true, email: true } }, classRoom: { select: { name: true, section: true } } },
      }),
      this.prisma.teacherProfile.findMany({
        where: { schoolId },
        include: { user: { select: { name: true, email: true } } },
      }),
      this.prisma.classRoom.findMany({
        where: { schoolId },
        include: { _count: { select: { students: true } } },
        orderBy: [{ name: 'asc' }, { section: 'asc' }],
      }),
    ]);
    const overviewRows = [
      { Metric: 'Institution', Value: school?.name ?? '' },
      { Metric: 'Code', Value: school?.code ?? '' },
      { Metric: 'Academic Year', Value: school?.academicYear ?? '' },
      { Metric: 'Address', Value: [school?.addressLine1, school?.city, school?.state].filter(Boolean).join(', ') },
      { Metric: 'Phone', Value: school?.phone ?? '' },
      { Metric: 'Email', Value: school?.email ?? '' },
      { Metric: 'Total Students', Value: students.length },
      { Metric: 'Total Teachers', Value: teachers.length },
      { Metric: 'Total Classes', Value: classes.length },
    ];
    const classRows = classes.map((c) => ({
      Class: `${c.name}-${c.section}`,
      'Academic Year': c.academicYear,
      Students: c._count.students,
    }));
    const studentRows = students.map((s) => ({
      'Admission No': s.admissionNo,
      Name: s.user.name,
      Email: s.user.email,
      Class: s.classRoom ? `${s.classRoom.name}-${s.classRoom.section}` : '',
      'Roll No': s.rollNo ?? '',
      Gender: s.gender ?? '',
      'Guardian Phone': s.guardianPhone ?? '',
      Status: s.status,
    }));
    const teacherRows = teachers.map((t) => ({
      'Employee No': t.employeeNo,
      Name: t.user.name,
      Email: t.user.email,
      Qualification: t.qualification ?? '',
      Specialization: t.specialization ?? '',
      Subjects: (t.subjects ?? []).join(', '),
      Status: t.status,
    }));
    return this.buildWorkbook([
      { name: 'Overview', rows: overviewRows },
      { name: 'Classes', rows: classRows },
      { name: 'Students', rows: studentRows },
      { name: 'Teachers', rows: teacherRows },
    ]);
  }
}
