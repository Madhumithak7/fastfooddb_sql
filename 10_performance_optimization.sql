/* =====================================================================
   FILE: 10_performance_optimization.sql
   TOPIC MAP: #10 Performance Optimization
   Indexes, Partitions, Performance Tips
   ===================================================================== */
SET search_path TO quickbyte;

-- ---------------------------------------------------------------------
-- INDEXES: speed up lookups on columns used often in WHERE/JOIN/ORDER BY
-- ---------------------------------------------------------------------

-- Before: a filter on order_date has to scan every row (sequential scan)
EXPLAIN ANALYZE
SELECT * FROM orders WHERE order_date::date = CURRENT_DATE - INTERVAL '5 days';

-- Create an index on the column we filter on constantly
CREATE INDEX IF NOT EXISTS idx_orders_order_date ON orders (order_date);

-- A composite index: queries that filter by branch AND sort/filter by date
CREATE INDEX IF NOT EXISTS idx_orders_branch_date ON orders (branch_id, order_date);

-- A foreign-key column that's joined constantly deserves an index too
CREATE INDEX IF NOT EXISTS idx_order_items_order_id ON order_items (order_id);
CREATE INDEX IF NOT EXISTS idx_order_items_item_id ON order_items (item_id);

-- After: re-run EXPLAIN ANALYZE and compare the plan -- look for
-- "Index Scan" instead of "Seq Scan", and a lower execution time
EXPLAIN ANALYZE
SELECT * FROM orders WHERE order_date::date = CURRENT_DATE - INTERVAL '5 days';

-- A partial index: most queries only care about completed orders, so
-- index just those rows to keep the index small and fast
CREATE INDEX IF NOT EXISTS idx_orders_completed
ON orders (branch_id)
WHERE order_status = 'Completed';

-- ---------------------------------------------------------------------
-- PARTITIONS: split a large table into smaller physical chunks so
-- queries that only need one time range don't scan the whole table
-- ---------------------------------------------------------------------

-- A partitioned version of orders, by year (declarative partitioning)
CREATE TABLE orders_partitioned (
    order_id      INT NOT NULL,
    branch_id     INT NOT NULL,
    customer_id   INT,
    employee_id   INT NOT NULL,
    order_date    TIMESTAMP NOT NULL,
    order_type    VARCHAR(20) NOT NULL,
    order_status  VARCHAR(20) NOT NULL
) PARTITION BY RANGE (order_date);

CREATE TABLE orders_2025 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-01-01') TO ('2026-01-01');

CREATE TABLE orders_2026 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2026-01-01') TO ('2027-01-01');

-- Copy today's data in -- Postgres automatically routes each row to
-- the correct partition based on order_date
INSERT INTO orders_partitioned
SELECT * FROM orders;

-- A query that only touches the 2026 partition -- Postgres uses
-- "partition pruning" to skip orders_2025 entirely
EXPLAIN ANALYZE
SELECT COUNT(*) FROM orders_partitioned WHERE order_date >= '2026-01-01';

-- Clean up the demo partitioned table (real chain would keep it and
-- add a new yearly partition each January instead)
DROP TABLE IF EXISTS orders_partitioned;

/* ---------------------------------------------------------------------
   PERFORMANCE TIPS (patterns applied throughout this repo)

   1. Select only the columns you need -- avoid SELECT * in production
      reporting code, especially on wide tables.
   2. Filter as early as possible -- a WHERE clause on an indexed column
      beats filtering after a join whenever you can push it down.
   3. Use EXISTS instead of IN with a large subquery when you only need
      a yes/no match -- it can short-circuit on the first hit.
   4. Avoid wrapping indexed columns in functions in WHERE clauses
      (e.g. WHERE order_date::date = ... prevents the planner from using
      a plain index on order_date -- better to filter with a range:
      WHERE order_date >= '2026-07-01' AND order_date < '2026-07-02').
   5. Prefer UNION ALL over UNION when you know there won't be
      duplicates -- UNION pays for a de-dup sort you don't need.
   6. Use EXPLAIN ANALYZE before and after adding an index to confirm
      it actually changed the plan -- don't assume, verify.
   7. Aggregate on the smallest table first when joining a big fact
      table to several small dimension tables, so the join has less
      work to do.
   --------------------------------------------------------------------- */

-- Tip #4 in practice: the "sargable" rewrite of a date filter
-- Non-sargable (prevents index usage):
--   WHERE order_date::date = CURRENT_DATE - INTERVAL '5 days'
-- Sargable (index-friendly) rewrite:
SELECT * FROM orders
WHERE order_date >= (CURRENT_DATE - INTERVAL '5 days')
  AND order_date <  (CURRENT_DATE - INTERVAL '4 days');
