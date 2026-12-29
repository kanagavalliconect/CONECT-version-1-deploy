const { PrismaClient } = require("@prisma/client");
const prisma = new PrismaClient();

async function main() {
  console.log("\n========== TABLES ==========");

  const tables = await prisma.$queryRaw`
    SELECT
      t.table_name,
      COUNT(c.column_name)::int AS column_count
    FROM information_schema.tables t
    LEFT JOIN information_schema.columns c
      ON c.table_name = t.table_name
      AND c.table_schema = t.table_schema
    WHERE t.table_schema = 'public'
      AND t.table_name IN ('ParentChild', 'ChatMessage', 'Follow')
    GROUP BY t.table_name
    ORDER BY t.table_name
  `;
  console.log(tables);

  console.log("\n========== COLUMNS ==========");

  const columns = await prisma.$queryRaw`
    SELECT table_name, column_name, data_type, is_nullable
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name IN ('ParentChild', 'ChatMessage', 'Follow')
    ORDER BY table_name, ordinal_position
  `;
  console.log(columns);

  console.log("\n========== INDEXES ==========");

  const indexes = await prisma.$queryRaw`
    SELECT tablename, indexname, indexdef
    FROM pg_indexes
    WHERE schemaname = 'public'
      AND tablename IN ('ParentChild', 'ChatMessage', 'Follow')
    ORDER BY tablename, indexname
  `;
  console.log(indexes);

  console.log("\n========== FOREIGN KEYS ==========");

  const constraints = await prisma.$queryRaw`
    SELECT
      tc.table_name,
      tc.constraint_name,
      tc.constraint_type
    FROM information_schema.table_constraints tc
    WHERE tc.table_schema = 'public'
      AND tc.table_name IN ('ParentChild', 'ChatMessage', 'Follow')
    ORDER BY tc.table_name, tc.constraint_type
  `;
  console.log(constraints);
}

main()
  .catch(console.error)
  .finally(() => prisma.$disconnect());
