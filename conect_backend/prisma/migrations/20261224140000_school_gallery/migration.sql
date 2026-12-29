CREATE TABLE "GalleryAlbum" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "description" TEXT,
    "category" TEXT NOT NULL,
    "eventDate" TIMESTAMP(3) NOT NULL,
    "coverObjectKey" TEXT,
    "createdById" TEXT NOT NULL,
    "visibility" TEXT NOT NULL DEFAULT 'SCHOOL',
    "approvalStatus" TEXT NOT NULL DEFAULT 'PENDING',
    "isPublished" BOOLEAN NOT NULL DEFAULT false,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,
    CONSTRAINT "GalleryAlbum_pkey" PRIMARY KEY ("id")
);

CREATE TABLE "GalleryMedia" (
    "id" TEXT NOT NULL,
    "schoolId" TEXT NOT NULL,
    "albumId" TEXT NOT NULL,
    "mediaType" TEXT NOT NULL,
    "storageKey" TEXT NOT NULL,
    "thumbnailKey" TEXT,
    "contentType" TEXT NOT NULL,
    "sizeBytes" INTEGER NOT NULL,
    "caption" TEXT,
    "uploadedById" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "GalleryMedia_pkey" PRIMARY KEY ("id")
);

CREATE INDEX "GalleryAlbum_schoolId_isPublished_eventDate_idx" ON "GalleryAlbum"("schoolId", "isPublished", "eventDate");
CREATE INDEX "GalleryAlbum_schoolId_category_eventDate_idx" ON "GalleryAlbum"("schoolId", "category", "eventDate");
CREATE INDEX "GalleryAlbum_createdById_approvalStatus_idx" ON "GalleryAlbum"("createdById", "approvalStatus");
CREATE INDEX "GalleryMedia_schoolId_albumId_createdAt_idx" ON "GalleryMedia"("schoolId", "albumId", "createdAt");
CREATE INDEX "GalleryMedia_albumId_mediaType_idx" ON "GalleryMedia"("albumId", "mediaType");

ALTER TABLE "GalleryAlbum" ADD CONSTRAINT "GalleryAlbum_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "GalleryAlbum" ADD CONSTRAINT "GalleryAlbum_createdById_fkey" FOREIGN KEY ("createdById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "GalleryMedia" ADD CONSTRAINT "GalleryMedia_albumId_fkey" FOREIGN KEY ("albumId") REFERENCES "GalleryAlbum"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "GalleryMedia" ADD CONSTRAINT "GalleryMedia_uploadedById_fkey" FOREIGN KEY ("uploadedById") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "GalleryMedia" ADD CONSTRAINT "GalleryMedia_schoolId_fkey" FOREIGN KEY ("schoolId") REFERENCES "School"("id") ON DELETE CASCADE ON UPDATE CASCADE;
