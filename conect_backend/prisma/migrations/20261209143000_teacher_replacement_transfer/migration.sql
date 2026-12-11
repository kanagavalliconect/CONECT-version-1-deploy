-- Keep assignment authorship in teacherId while allowing the active owner to change.
ALTER TABLE "HomeworkAssignment"
ADD COLUMN "assignedTeacherId" TEXT;

CREATE INDEX "HomeworkAssignment_assignedTeacherId_idx"
ON "HomeworkAssignment"("assignedTeacherId");

ALTER TABLE "HomeworkAssignment"
ADD CONSTRAINT "HomeworkAssignment_assignedTeacherId_fkey"
FOREIGN KEY ("assignedTeacherId") REFERENCES "User"("id")
ON DELETE SET NULL ON UPDATE CASCADE;
