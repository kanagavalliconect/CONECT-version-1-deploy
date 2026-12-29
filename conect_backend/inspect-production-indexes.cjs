const { PrismaClient } = require("@prisma/client");
const prisma = new PrismaClient();

async function main() {
  const indexes = await prisma.$queryRaw`
    SELECT tablename, indexname, indexdef
    FROM pg_indexes
    WHERE schemaname = 'public'
      AND tablename IN ('ParentChild', 'Follow', 'ChatMessage')
    ORDER BY tablename, indexname;
  `;

  console.log("\n=== PRODUCTION INDEXES ===");
  console.log(JSON.stringify(indexes, null, 2));
}

main().catch(console.error).finally(() => prisma.$disconnect());
