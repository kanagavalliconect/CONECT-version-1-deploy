-- Employee IDs are scoped to a college, so different colleges may reuse an ID.
DROP INDEX IF EXISTS "Staff_employeeId_key";
CREATE UNIQUE INDEX "Staff_collegeId_employeeId_key" ON "Staff"("collegeId", "employeeId");
