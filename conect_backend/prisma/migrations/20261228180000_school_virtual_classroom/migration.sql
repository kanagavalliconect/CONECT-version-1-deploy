CREATE TABLE "VirtualClassroom" (
  "id" TEXT NOT NULL,
  "schoolId" TEXT NOT NULL,
  "classRoomId" TEXT NOT NULL,
  "subjectId" TEXT NOT NULL,
  "teacherId" TEXT NOT NULL,
  "createdById" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "description" TEXT,
  "roomName" TEXT NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'SCHEDULED',
  "startsAt" TIMESTAMP(3) NOT NULL,
  "endsAt" TIMESTAMP(3) NOT NULL,
  "durationMinutes" INTEGER NOT NULL DEFAULT 45,
  "waitingRoomEnabled" BOOLEAN NOT NULL DEFAULT true,
  "recordingEnabled" BOOLEAN NOT NULL DEFAULT false,
  "recordingStatus" TEXT NOT NULL DEFAULT 'DISABLED',
  "startedAt" TIMESTAMP(3),
  "endedAt" TIMESTAMP(3),
  "cancelledAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "VirtualClassroom_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "VirtualClassroomAttendance" (
  "id" TEXT NOT NULL,
  "classroomId" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "role" TEXT NOT NULL,
  "status" TEXT NOT NULL DEFAULT 'WAITING',
  "joinedAt" TIMESTAMP(3),
  "leftAt" TIMESTAMP(3),
  "totalSeconds" INTEGER NOT NULL DEFAULT 0,
  "joinCount" INTEGER NOT NULL DEFAULT 0,
  "admittedAt" TIMESTAMP(3),
  "admittedById" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "VirtualClassroomAttendance_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "VirtualClassroomMessage" (
  "id" TEXT NOT NULL,
  "classroomId" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "content" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "VirtualClassroomMessage_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "VirtualClassroomResource" (
  "id" TEXT NOT NULL,
  "classroomId" TEXT NOT NULL,
  "uploadedById" TEXT NOT NULL,
  "title" TEXT NOT NULL,
  "fileName" TEXT NOT NULL,
  "fileUrl" TEXT NOT NULL,
  "mimeType" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "VirtualClassroomResource_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "VirtualClassroomPoll" (
  "id" TEXT NOT NULL,
  "classroomId" TEXT NOT NULL,
  "createdById" TEXT NOT NULL,
  "question" TEXT NOT NULL,
  "options" JSONB NOT NULL,
  "isActive" BOOLEAN NOT NULL DEFAULT true,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "closedAt" TIMESTAMP(3),
  CONSTRAINT "VirtualClassroomPoll_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "VirtualClassroomPollResponse" (
  "id" TEXT NOT NULL,
  "pollId" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "answer" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "VirtualClassroomPollResponse_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "VirtualClassroomRecording" (
  "id" TEXT NOT NULL,
  "classroomId" TEXT NOT NULL,
  "createdById" TEXT NOT NULL,
  "providerId" TEXT,
  "storageKey" TEXT,
  "fileUrl" TEXT,
  "status" TEXT NOT NULL DEFAULT 'STARTING',
  "startedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "endedAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "VirtualClassroomRecording_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX "VirtualClassroom_roomName_key" ON "VirtualClassroom"("roomName");
CREATE INDEX "VirtualClassroom_schoolId_startsAt_status_idx" ON "VirtualClassroom"("schoolId", "startsAt", "status");
CREATE INDEX "VirtualClassroom_classRoomId_startsAt_idx" ON "VirtualClassroom"("classRoomId", "startsAt");
CREATE INDEX "VirtualClassroom_teacherId_startsAt_idx" ON "VirtualClassroom"("teacherId", "startsAt");
CREATE UNIQUE INDEX "VirtualClassroomAttendance_classroomId_userId_key" ON "VirtualClassroomAttendance"("classroomId", "userId");
CREATE INDEX "VirtualClassroomAttendance_classroomId_status_createdAt_idx" ON "VirtualClassroomAttendance"("classroomId", "status", "createdAt");
CREATE INDEX "VirtualClassroomAttendance_userId_updatedAt_idx" ON "VirtualClassroomAttendance"("userId", "updatedAt");
CREATE INDEX "VirtualClassroomMessage_classroomId_createdAt_idx" ON "VirtualClassroomMessage"("classroomId", "createdAt");
CREATE INDEX "VirtualClassroomResource_classroomId_createdAt_idx" ON "VirtualClassroomResource"("classroomId", "createdAt");
CREATE INDEX "VirtualClassroomPoll_classroomId_createdAt_idx" ON "VirtualClassroomPoll"("classroomId", "createdAt");
CREATE UNIQUE INDEX "VirtualClassroomPollResponse_pollId_userId_key" ON "VirtualClassroomPollResponse"("pollId", "userId");
CREATE INDEX "VirtualClassroomPollResponse_pollId_createdAt_idx" ON "VirtualClassroomPollResponse"("pollId", "createdAt");
CREATE INDEX "VirtualClassroomRecording_classroomId_createdAt_idx" ON "VirtualClassroomRecording"("classroomId", "createdAt");

ALTER TABLE "VirtualClassroom" ADD CONSTRAINT "VirtualClassroom_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroom" ADD CONSTRAINT "VirtualClassroom_classRoomId_fkey" FOREIGN KEY ("classRoomId") REFERENCES "ClassRoom"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroom" ADD CONSTRAINT "VirtualClassroom_subjectId_fkey" FOREIGN KEY ("subjectId") REFERENCES "Subject"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroom" ADD CONSTRAINT "VirtualClassroom_teacherId_fkey" FOREIGN KEY ("teacherId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroom" ADD CONSTRAINT "VirtualClassroom_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroomAttendance" ADD CONSTRAINT "VirtualClassroomAttendance_classroomId_fkey" FOREIGN KEY ("classroomId") REFERENCES "VirtualClassroom"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroomAttendance" ADD CONSTRAINT "VirtualClassroomAttendance_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroomMessage" ADD CONSTRAINT "VirtualClassroomMessage_classroomId_fkey" FOREIGN KEY ("classroomId") REFERENCES "VirtualClassroom"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroomMessage" ADD CONSTRAINT "VirtualClassroomMessage_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroomResource" ADD CONSTRAINT "VirtualClassroomResource_classroomId_fkey" FOREIGN KEY ("classroomId") REFERENCES "VirtualClassroom"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroomResource" ADD CONSTRAINT "VirtualClassroomResource_uploadedById_fkey" FOREIGN KEY ("uploadedById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroomPoll" ADD CONSTRAINT "VirtualClassroomPoll_classroomId_fkey" FOREIGN KEY ("classroomId") REFERENCES "VirtualClassroom"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroomPoll" ADD CONSTRAINT "VirtualClassroomPoll_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroomPollResponse" ADD CONSTRAINT "VirtualClassroomPollResponse_pollId_fkey" FOREIGN KEY ("pollId") REFERENCES "VirtualClassroomPoll"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroomPollResponse" ADD CONSTRAINT "VirtualClassroomPollResponse_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroomRecording" ADD CONSTRAINT "VirtualClassroomRecording_classroomId_fkey" FOREIGN KEY ("classroomId") REFERENCES "VirtualClassroom"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "VirtualClassroomRecording" ADD CONSTRAINT "VirtualClassroomRecording_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
