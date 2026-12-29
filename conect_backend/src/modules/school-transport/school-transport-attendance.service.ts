import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { SchoolTransportBoardingEvent } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service';
import { queueTransportEvent } from './school-transport-events';

@Injectable()
export class SchoolTransportAttendanceService {
  constructor(private readonly db: PrismaService) {}

  async tripRoster(schoolId: string, tripId: string) {
    const trip = await this.db.schoolTransportTrip.findFirst({
      where: { id: tripId, route: { schoolId } }, select: { routeId: true, direction: true },
    });
    if (!trip) throw new NotFoundException('Trip not found.');
    const assignments = await this.db.schoolTransportAssignment.findMany({
      where: { routeId: trip.routeId },
      select: {
        id: true, student: { select: { user: { select: { name: true } } } },
        pickupStop: { select: { name: true } }, dropStop: { select: { name: true } },
        records: { where: { tripId }, select: { event: true, recordedAt: true } },
      },
    });
    return assignments.map(a => ({
      assignmentId: a.id, name: a.student.user.name,
      stopName: trip.direction === 'OUTBOUND' ? a.pickupStop.name : a.dropStop.name,
      records: a.records,
    })).sort((a, b) => a.name.localeCompare(b.name));
  }

  async assignStudent(schoolId: string, studentId: string, routeId: string, pickupStopId: string, dropStopId: string) {
    if (pickupStopId === dropStopId) throw new BadRequestException('Pickup and drop-off must be different stops.');
    const [student, route, stops] = await Promise.all([
      this.db.studentProfile.findFirst({ where: { id: studentId, schoolId, school: { institutionType: 'SCHOOL' } }, select: { id: true } }),
      this.db.schoolTransportRoute.findFirst({ where: { id: routeId, schoolId }, select: { id: true } }),
      this.db.schoolTransportStop.findMany({ where: { routeId, id: { in: [pickupStopId, dropStopId] } }, select: { id: true } }),
    ]);
    if (!student || !route || stops.length !== 2) throw new NotFoundException('Student, route or stops not found.');
    return this.db.schoolTransportAssignment.create({ data: { studentId, routeId, pickupStopId, dropStopId } });
  }

  /** Records an explicitly confirmed event. Location alone never records boarding. */
  async recordEvent(schoolId: string, tripId: string, assignmentId: string, event: SchoolTransportBoardingEvent, recordedAt: Date) {
    if (!Number.isFinite(recordedAt.getTime())) throw new BadRequestException('Invalid event time.');
    const [trip, assignment] = await Promise.all([
      this.db.schoolTransportTrip.findFirst({ where: { id: tripId, route: { schoolId }, status: 'IN_PROGRESS' }, select: { routeId: true, direction: true, startedAt: true } }),
      this.db.schoolTransportAssignment.findFirst({ where: { id: assignmentId, route: { schoolId } }, select: { routeId: true } }),
    ]);
    if (!trip?.startedAt || !assignment || assignment.routeId !== trip.routeId) throw new NotFoundException('Active trip assignment not found.');
    if (recordedAt < trip.startedAt || (event === 'REACHED_SCHOOL' && trip.direction !== 'OUTBOUND') ||
      (event === 'DROPPED_OFF' && trip.direction !== 'RETURN')) throw new BadRequestException('Event does not match this trip.');
    if (event !== 'BOARDED') {
      const boarding = await this.db.schoolTransportBoardingRecord.findUnique({ where: { tripId_assignmentId_event: { tripId, assignmentId, event: 'BOARDED' } } });
      if (!boarding || recordedAt < boarding.recordedAt) throw new BadRequestException('Confirm boarding before recording arrival or drop-off.');
    }
    return this.db.$transaction(async tx => {
      const record = await tx.schoolTransportBoardingRecord.upsert({
        where: { tripId_assignmentId_event: { tripId, assignmentId, event } },
        create: { tripId, assignmentId, event, recordedAt }, update: {},
      });
      await queueTransportEvent(tx, tripId, event, assignmentId);
      return record;
    });
  }
}
