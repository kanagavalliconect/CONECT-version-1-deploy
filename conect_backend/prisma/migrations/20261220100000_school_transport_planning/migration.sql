CREATE TYPE "SchoolTransportDirection" AS ENUM ('OUTBOUND', 'RETURN');
CREATE TYPE "SchoolTransportTripStatus" AS ENUM ('SCHEDULED', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED');

CREATE TABLE "SchoolTransportRoute" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "routePoints" JSONB,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "SchoolTransportRoute_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "SchoolTransportStop" (
    "id" TEXT NOT NULL,
    "routeId" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "latitude" DOUBLE PRECISION NOT NULL,
    "longitude" DOUBLE PRECISION NOT NULL,
    "sequence" INTEGER NOT NULL,
    CONSTRAINT "SchoolTransportStop_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "SchoolTransportVehicle" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "number" TEXT NOT NULL,
    "capacity" INTEGER NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "SchoolTransportVehicle_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "SchoolTransportTrip" (
    "id" TEXT NOT NULL,
    "routeId" TEXT NOT NULL,
    "vehicleId" TEXT NOT NULL,
    "scheduledAt" TIMESTAMP(3) NOT NULL,
    "direction" "SchoolTransportDirection" NOT NULL DEFAULT 'OUTBOUND',
    "status" "SchoolTransportTripStatus" NOT NULL DEFAULT 'SCHEDULED',
    "startedAt" TIMESTAMP(3),
    "endedAt" TIMESTAMP(3),
    "distanceKm" DOUBLE PRECISION,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "SchoolTransportTrip_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "SchoolTransportStopVisit" (
    "id" TEXT NOT NULL,
    "tripId" TEXT NOT NULL,
    "stopId" TEXT NOT NULL,
    "arrivedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "SchoolTransportStopVisit_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "SchoolTransportRoute_schoolId_idx" ON "SchoolTransportRoute"("schoolId");
CREATE UNIQUE INDEX "SchoolTransportStop_routeId_sequence_key" ON "SchoolTransportStop"("routeId", "sequence");
CREATE UNIQUE INDEX "SchoolTransportVehicle_schoolId_number_key" ON "SchoolTransportVehicle"("schoolId", "number");
CREATE INDEX "SchoolTransportTrip_routeId_scheduledAt_idx" ON "SchoolTransportTrip"("routeId", "scheduledAt");
CREATE INDEX "SchoolTransportTrip_vehicleId_scheduledAt_idx" ON "SchoolTransportTrip"("vehicleId", "scheduledAt");
CREATE UNIQUE INDEX "SchoolTransportStopVisit_tripId_stopId_key" ON "SchoolTransportStopVisit"("tripId", "stopId");
CREATE INDEX "SchoolTransportStopVisit_stopId_idx" ON "SchoolTransportStopVisit"("stopId");

ALTER TABLE "SchoolTransportRoute" ADD CONSTRAINT "SchoolTransportRoute_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportStop" ADD CONSTRAINT "SchoolTransportStop_routeId_fkey" FOREIGN KEY ("routeId") REFERENCES "SchoolTransportRoute"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportVehicle" ADD CONSTRAINT "SchoolTransportVehicle_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportTrip" ADD CONSTRAINT "SchoolTransportTrip_routeId_fkey" FOREIGN KEY ("routeId") REFERENCES "SchoolTransportRoute"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportTrip" ADD CONSTRAINT "SchoolTransportTrip_vehicleId_fkey" FOREIGN KEY ("vehicleId") REFERENCES "SchoolTransportVehicle"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportStopVisit" ADD CONSTRAINT "SchoolTransportStopVisit_tripId_fkey" FOREIGN KEY ("tripId") REFERENCES "SchoolTransportTrip"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportStopVisit" ADD CONSTRAINT "SchoolTransportStopVisit_stopId_fkey" FOREIGN KEY ("stopId") REFERENCES "SchoolTransportStop"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

CREATE TYPE "SchoolTransportBoardingEvent" AS ENUM ('BOARDED', 'REACHED_SCHOOL', 'DROPPED_OFF');

CREATE TABLE "SchoolTransportAssignment" (
    "id" TEXT NOT NULL,
    "studentId" TEXT NOT NULL,
    "routeId" TEXT NOT NULL,
    "pickupStopId" TEXT NOT NULL,
    "dropStopId" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "SchoolTransportAssignment_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "SchoolTransportBoardingRecord" (
    "id" TEXT NOT NULL,
    "tripId" TEXT NOT NULL,
    "assignmentId" TEXT NOT NULL,
    "event" "SchoolTransportBoardingEvent" NOT NULL,
    "recordedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "SchoolTransportBoardingRecord_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "SchoolTransportAssignment_studentId_key" ON "SchoolTransportAssignment"("studentId");
CREATE INDEX "SchoolTransportAssignment_routeId_idx" ON "SchoolTransportAssignment"("routeId");
CREATE UNIQUE INDEX "SchoolTransportBoardingRecord_tripId_assignmentId_event_key" ON "SchoolTransportBoardingRecord"("tripId", "assignmentId", "event");
CREATE INDEX "SchoolTransportBoardingRecord_assignmentId_idx" ON "SchoolTransportBoardingRecord"("assignmentId");

ALTER TABLE "SchoolTransportAssignment" ADD CONSTRAINT "SchoolTransportAssignment_studentId_fkey" FOREIGN KEY ("studentId") REFERENCES "StudentProfile"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportAssignment" ADD CONSTRAINT "SchoolTransportAssignment_routeId_fkey" FOREIGN KEY ("routeId") REFERENCES "SchoolTransportRoute"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportAssignment" ADD CONSTRAINT "SchoolTransportAssignment_pickupStopId_fkey" FOREIGN KEY ("pickupStopId") REFERENCES "SchoolTransportStop"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportAssignment" ADD CONSTRAINT "SchoolTransportAssignment_dropStopId_fkey" FOREIGN KEY ("dropStopId") REFERENCES "SchoolTransportStop"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportBoardingRecord" ADD CONSTRAINT "SchoolTransportBoardingRecord_tripId_fkey" FOREIGN KEY ("tripId") REFERENCES "SchoolTransportTrip"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportBoardingRecord" ADD CONSTRAINT "SchoolTransportBoardingRecord_assignmentId_fkey" FOREIGN KEY ("assignmentId") REFERENCES "SchoolTransportAssignment"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

CREATE TABLE "SchoolTransportDevice" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "vehicleId" TEXT,
    "serial" TEXT NOT NULL,
    "model" TEXT NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "SchoolTransportDevice_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "SchoolTransportMaintenance" (
    "id" TEXT NOT NULL,
    "vehicleId" TEXT NOT NULL,
    "description" TEXT NOT NULL,
    "dueAt" TIMESTAMP(3) NOT NULL,
    "completedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "SchoolTransportMaintenance_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "SchoolTransportDevice_vehicleId_key" ON "SchoolTransportDevice"("vehicleId");
CREATE UNIQUE INDEX "SchoolTransportDevice_schoolId_serial_key" ON "SchoolTransportDevice"("schoolId", "serial");
CREATE INDEX "SchoolTransportMaintenance_vehicleId_dueAt_idx" ON "SchoolTransportMaintenance"("vehicleId", "dueAt");
ALTER TABLE "SchoolTransportDevice" ADD CONSTRAINT "SchoolTransportDevice_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportDevice" ADD CONSTRAINT "SchoolTransportDevice_vehicleId_fkey" FOREIGN KEY ("vehicleId") REFERENCES "SchoolTransportVehicle"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportMaintenance" ADD CONSTRAINT "SchoolTransportMaintenance_vehicleId_fkey" FOREIGN KEY ("vehicleId") REFERENCES "SchoolTransportVehicle"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

CREATE TYPE "SchoolTransportCrewRole" AS ENUM ('DRIVER', 'ATTENDANT');
CREATE TABLE "SchoolTransportCrewAssignment" (
    "id" TEXT NOT NULL,
    "vehicleId" TEXT NOT NULL,
    "staffProfileId" TEXT NOT NULL,
    "role" "SchoolTransportCrewRole" NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "SchoolTransportCrewAssignment_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "SchoolTransportCrewAssignment_vehicleId_role_key" ON "SchoolTransportCrewAssignment"("vehicleId", "role");
CREATE INDEX "SchoolTransportCrewAssignment_staffProfileId_idx" ON "SchoolTransportCrewAssignment"("staffProfileId");
ALTER TABLE "SchoolTransportCrewAssignment" ADD CONSTRAINT "SchoolTransportCrewAssignment_vehicleId_fkey" FOREIGN KEY ("vehicleId") REFERENCES "SchoolTransportVehicle"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportCrewAssignment" ADD CONSTRAINT "SchoolTransportCrewAssignment_staffProfileId_fkey" FOREIGN KEY ("staffProfileId") REFERENCES "StaffProfile"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

CREATE TYPE "SchoolTransportTrackingSource" AS ENUM ('SOFTWARE', 'HARDWARE');
CREATE TABLE "SchoolTransportLocation" (
    "id" TEXT NOT NULL,
    "tripId" TEXT NOT NULL,
    "source" "SchoolTransportTrackingSource" NOT NULL,
    "latitude" DOUBLE PRECISION NOT NULL,
    "longitude" DOUBLE PRECISION NOT NULL,
    "speedKmh" DOUBLE PRECISION,
    "heading" DOUBLE PRECISION,
    "accuracyMeters" DOUBLE PRECISION,
    "batteryPercent" DOUBLE PRECISION,
    "signal" TEXT,
    "network" TEXT,
    "recordedAt" TIMESTAMP(3) NOT NULL,
    "receivedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "SchoolTransportLocation_pkey" PRIMARY KEY ("id")
);
CREATE INDEX "SchoolTransportLocation_tripId_source_recordedAt_idx" ON "SchoolTransportLocation"("tripId", "source", "recordedAt");
ALTER TABLE "SchoolTransportLocation" ADD CONSTRAINT "SchoolTransportLocation_tripId_fkey" FOREIGN KEY ("tripId") REFERENCES "SchoolTransportTrip"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

CREATE TYPE "SchoolTransportNotificationKind" AS ENUM ('TRIP_STARTED', 'RETURN_STARTED', 'APPROACHING_STOP', 'BOARDED', 'REACHED_SCHOOL', 'DROPPED_OFF', 'TRIP_COMPLETED');
CREATE TABLE "SchoolTransportNotificationEvent" (
    "id" TEXT NOT NULL,
    "dedupeKey" TEXT NOT NULL,
    "tripId" TEXT NOT NULL,
    "assignmentId" TEXT,
    "kind" "SchoolTransportNotificationKind" NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "deliveredAt" TIMESTAMP(3),
    "recipientsQueuedAt" TIMESTAMP(3),
    "nextResolutionAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "SchoolTransportNotificationEvent_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "SchoolTransportNotificationEvent_dedupeKey_key" ON "SchoolTransportNotificationEvent"("dedupeKey");
CREATE INDEX "SchoolTransportNotificationEvent_deliveredAt_createdAt_idx" ON "SchoolTransportNotificationEvent"("deliveredAt", "createdAt");
CREATE INDEX "SchoolTransportNotificationEvent_recipientsQueuedAt_nextResolutionAt_idx" ON "SchoolTransportNotificationEvent"("recipientsQueuedAt", "nextResolutionAt");
CREATE INDEX "SchoolTransportNotificationEvent_tripId_idx" ON "SchoolTransportNotificationEvent"("tripId");
CREATE INDEX "SchoolTransportNotificationEvent_assignmentId_idx" ON "SchoolTransportNotificationEvent"("assignmentId");
ALTER TABLE "SchoolTransportNotificationEvent" ADD CONSTRAINT "SchoolTransportNotificationEvent_tripId_fkey" FOREIGN KEY ("tripId") REFERENCES "SchoolTransportTrip"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportNotificationEvent" ADD CONSTRAINT "SchoolTransportNotificationEvent_assignmentId_fkey" FOREIGN KEY ("assignmentId") REFERENCES "SchoolTransportAssignment"("id") ON DELETE SET NULL ON UPDATE CASCADE;

CREATE TABLE "SchoolTransportNotificationDelivery" (
    "id" TEXT NOT NULL,
    "eventId" TEXT NOT NULL,
    "recipientId" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "SchoolTransportNotificationDelivery_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "SchoolTransportNotificationDelivery_eventId_recipientId_key" ON "SchoolTransportNotificationDelivery"("eventId", "recipientId");
CREATE INDEX "SchoolTransportNotificationDelivery_recipientId_idx" ON "SchoolTransportNotificationDelivery"("recipientId");
ALTER TABLE "SchoolTransportNotificationDelivery" ADD CONSTRAINT "SchoolTransportNotificationDelivery_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES "SchoolTransportNotificationEvent"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportNotificationDelivery" ADD CONSTRAINT "SchoolTransportNotificationDelivery_recipientId_fkey" FOREIGN KEY ("recipientId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

CREATE TYPE "SchoolTransportPushJobState" AS ENUM ('PENDING', 'PROCESSING', 'COMPLETED', 'FAILED');
CREATE TABLE "SchoolTransportPushJob" (
    "id" TEXT NOT NULL,
    "eventId" TEXT NOT NULL,
    "recipientId" TEXT NOT NULL,
    "state" "SchoolTransportPushJobState" NOT NULL DEFAULT 'PENDING',
    "attempts" INTEGER NOT NULL DEFAULT 0,
    "availableAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "leaseUntil" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "SchoolTransportPushJob_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "SchoolTransportPushJob_eventId_recipientId_key" ON "SchoolTransportPushJob"("eventId", "recipientId");
CREATE INDEX "SchoolTransportPushJob_state_availableAt_idx" ON "SchoolTransportPushJob"("state", "availableAt");
CREATE INDEX "SchoolTransportPushJob_recipientId_idx" ON "SchoolTransportPushJob"("recipientId");
ALTER TABLE "SchoolTransportPushJob" ADD CONSTRAINT "SchoolTransportPushJob_eventId_fkey" FOREIGN KEY ("eventId") REFERENCES "SchoolTransportNotificationEvent"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "SchoolTransportPushJob" ADD CONSTRAINT "SchoolTransportPushJob_recipientId_fkey" FOREIGN KEY ("recipientId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
