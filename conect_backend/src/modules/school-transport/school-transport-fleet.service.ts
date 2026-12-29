import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolTransportCrewRole } from '@prisma/client';

@Injectable()
export class SchoolTransportFleetService {
  constructor(private readonly db: PrismaService) {}

  async assignCrew(schoolId: string, vehicleId: string, staffProfileId: string, role: SchoolTransportCrewRole) {
    const [vehicle, staff] = await Promise.all([
      this.db.schoolTransportVehicle.findFirst({ where: { id: vehicleId, schoolId }, select: { id: true } }),
      this.db.staffProfile.findFirst({ where: { id: staffProfileId, schoolId, school: { institutionType: 'SCHOOL' } }, select: { id: true } }),
    ]);
    if (!vehicle || !staff) throw new NotFoundException('Vehicle or staff member not found.');
    return this.db.schoolTransportCrewAssignment.upsert({
      where: { vehicleId_role: { vehicleId, role } },
      create: { vehicleId, staffProfileId, role }, update: { staffProfileId },
    });
  }

  async registerDevice(schoolId: string, serial: string, model: string) {
    if (!serial.trim() || !model.trim()) throw new BadRequestException('Enter a device serial and model.');
    const school = await this.db.school.findFirst({ where: { id: schoolId, institutionType: 'SCHOOL' }, select: { id: true } });
    if (!school) throw new NotFoundException('School not found.');
    return this.db.schoolTransportDevice.create({ data: { schoolId, serial: serial.trim(), model: model.trim() } });
  }

  async assignDevice(schoolId: string, deviceId: string, vehicleId: string | null) {
    if (vehicleId) {
      const vehicle = await this.db.schoolTransportVehicle.findFirst({ where: { id: vehicleId, schoolId }, select: { id: true } });
      if (!vehicle) throw new NotFoundException('Vehicle not found.');
    }
    const result = await this.db.schoolTransportDevice.updateMany({ where: { id: deviceId, schoolId }, data: { vehicleId } });
    if (!result.count) throw new NotFoundException('Device not found.');
    return { updated: true };
  }

  async scheduleMaintenance(schoolId: string, vehicleId: string, description: string, dueAt: Date) {
    if (!description.trim() || !Number.isFinite(dueAt.getTime())) throw new BadRequestException('Enter a description and valid due date.');
    const vehicle = await this.db.schoolTransportVehicle.findFirst({ where: { id: vehicleId, schoolId }, select: { id: true } });
    if (!vehicle) throw new NotFoundException('Vehicle not found.');
    return this.db.schoolTransportMaintenance.create({ data: { vehicleId, description: description.trim(), dueAt } });
  }

  async completeMaintenance(schoolId: string, maintenanceId: string, completedAt: Date) {
    if (!Number.isFinite(completedAt.getTime())) throw new BadRequestException('Invalid completion date.');
    const result = await this.db.schoolTransportMaintenance.updateMany({
      where: { id: maintenanceId, vehicle: { schoolId }, completedAt: null }, data: { completedAt },
    });
    if (!result.count) throw new NotFoundException('Open maintenance record not found.');
    return { completed: true };
  }

  async dashboard(schoolId: string, now = new Date()) {
    const [vehicles, routes, activeTrips, assignments, devices, overdueMaintenance] = await Promise.all([
      this.db.schoolTransportVehicle.count({ where: { schoolId } }),
      this.db.schoolTransportRoute.count({ where: { schoolId } }),
      this.db.schoolTransportTrip.count({ where: { route: { schoolId }, status: 'IN_PROGRESS' } }),
      this.db.schoolTransportAssignment.count({ where: { route: { schoolId } } }),
      this.db.schoolTransportDevice.count({ where: { schoolId, active: true } }),
      this.db.schoolTransportMaintenance.count({ where: { vehicle: { schoolId }, completedAt: null, dueAt: { lte: now } } }),
    ]);
    return { vehicles, routes, activeTrips, assignments, devices, overdueMaintenance };
  }
}
