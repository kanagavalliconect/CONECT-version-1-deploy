const { PrismaClient } = require("@prisma/client");
const prisma = new PrismaClient();

async function main() {
  const rows = await prisma.$queryRaw`
    SELECT migration_name, started_at, finished_at, rolled_back_at
    FROM "_prisma_migrations"
    WHERE migration_name = '20261202040000_add_parentchild_chat_follow'
       OR migration_name = '0_init'
    ORDER BY started_at;
  `;
  console.log(JSON.stringify(rows, null, 2));
}

main().catch(console.error).finally(() => prisma.$disconnect());
