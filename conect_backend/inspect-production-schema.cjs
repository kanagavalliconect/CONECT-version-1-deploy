const { PrismaClient } = require("@prisma/client");
const prisma = new PrismaClient();

async function main() {
  const tables = await prisma.$queryRaw`
    SELECT table_name
    FROM information_schema.tables
    WHERE table_schema = 'public'
      AND table_name IN ('ParentChild', 'Follow', 'ChatMessage')
    ORDER BY table_name;
  `;

  const columns = await prisma.$queryRaw`
    SELECT table_name, column_name, data_type, is_nullable, column_default
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name IN ('ParentChild', 'Follow', 'ChatMessage')
    ORDER BY table_name, ordinal_position;
  `;

  const constraints = await prisma.$queryRaw`
    SELECT tc.table_name, tc.constraint_name, tc.constraint_type
    FROM information_schema.table_constraints tc
    WHERE tc.table_schema = 'public'
      AND tc.table_name IN ('ParentChild', 'Follow', 'ChatMessage')
    ORDER BY tc.table_name, tc.constraint_name;
  `;

  console.log("\n=== TABLES ===");
  console.log(JSON.stringify(tables, null, 2));

  console.log("\n=== COLUMNS ===");
  console.log(JSON.stringify(columns, null, 2));

  console.log("\n=== CONSTRAINTS ===");
  console.log(JSON.stringify(constraints, null, 2));
}

main()
  .catch(console.error)
  .finally(() => prisma.$disconnect());
