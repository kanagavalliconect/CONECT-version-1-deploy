CREATE INDEX "FeedPost_isPublic_publishedAt_id_idx"
ON "FeedPost" ("isPublic", "publishedAt" DESC, "id" ASC);
