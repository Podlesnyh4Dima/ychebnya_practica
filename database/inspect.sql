-- Inspect the physical model using PostgreSQL system catalogs.
SELECT version();

SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'studio' AND table_type = 'BASE TABLE'
ORDER BY table_name;

SELECT CASE contype
           WHEN 'p' THEN 'PRIMARY KEY'
           WHEN 'f' THEN 'FOREIGN KEY'
           WHEN 'u' THEN 'UNIQUE'
           WHEN 'c' THEN 'CHECK'
       END AS constraint_kind,
       count(*) AS constraint_count
FROM pg_constraint
WHERE connamespace = 'studio'::regnamespace
  AND contype IN ('p', 'f', 'u', 'c')
GROUP BY contype
ORDER BY contype;

SELECT tablename, indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'studio'
ORDER BY tablename, indexname;

-- Example of selecting records for a leaderboard.
SELECT event_id, player_id, score
FROM studio.leaderboard_entry
ORDER BY event_id, score DESC, player_id ASC
LIMIT 10;
