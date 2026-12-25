/* =====================================================================
   FILE: 03_select_basics.sql
   TOPIC MAP: #2 Query Data (SELECT)
   SELECT, FROM, WHERE, ORDER BY, GROUP BY, HAVING, DISTINCT, TOP/LIMIT,
   Query Order & Execution
   ===================================================================== */
SET search_path TO quickbyte;

-- SELECT + FROM: list every branch we operate
SELECT branch_name, city, opened_date
FROM branches;

-- WHERE: branches that opened after 2019 and have a drive-thru
SELECT branch_name, city, opened_date, has_drive_thru
FROM branches
WHERE opened_date > '2019-01-01'
  AND has_drive_thru = TRUE;

-- ORDER BY: menu items from priciest to cheapest
SELECT item_name, price
FROM menu_items
ORDER BY price DESC;

-- ORDER BY multiple columns: city A-Z, then newest branch first within a city
SELECT branch_name, city, opened_date
FROM branches
ORDER BY city ASC, opened_date DESC;

-- GROUP BY: total menu items per category
SELECT c.category_name, COUNT(*) AS item_count
FROM menu_items m
JOIN categories c ON c.category_id = m.category_id
GROUP BY c.category_name;

-- GROUP BY + HAVING: branches with more than 20 completed orders total
SELECT branch_id, COUNT(*) AS completed_orders
FROM orders
WHERE order_status = 'Completed'
GROUP BY branch_id
HAVING COUNT(*) > 20
ORDER BY completed_orders DESC;

-- DISTINCT: every unique order type we support
SELECT DISTINCT order_type FROM orders;

-- DISTINCT on multiple columns: unique (branch, order_type) combinations seen
SELECT DISTINCT branch_id, order_type FROM orders ORDER BY branch_id;

-- TOP-N pattern (PostgreSQL uses LIMIT; SQL Server uses "SELECT TOP 5"):
-- the 5 most expensive menu items
SELECT item_name, price
FROM menu_items
ORDER BY price DESC
LIMIT 5;
-- SQL Server equivalent: SELECT TOP 5 item_name, price FROM menu_items ORDER BY price DESC;

-- LIMIT + OFFSET for pagination: page 2 of menu items, 10 per page
SELECT item_name, price
FROM menu_items
ORDER BY item_id
LIMIT 10 OFFSET 10;

/* ---------------------------------------------------------------------
   Query Order & Execution
   SQL is written in one order but the database engine EVALUATES it in
   a different order. Understanding this explains why, e.g., you can't
   reference a SELECT alias inside a WHERE clause.

   WRITTEN order:                     LOGICAL EXECUTION order:
   1. SELECT                          1. FROM
   2. FROM                            2. WHERE (row filtering)
   3. WHERE                           3. GROUP BY (grouping)
   4. GROUP BY                        4. HAVING (group filtering)
   5. HAVING                          5. SELECT (incl. window functions)
   6. ORDER BY                        6. ORDER BY
   7. LIMIT                           7. LIMIT

   Example that only makes sense once you know this: WHERE runs before
   SELECT, so you cannot do `WHERE order_total > 50` if order_total is
   an alias defined in SELECT -- you'd repeat the expression, or wrap
   the query in a CTE/subquery instead.
   --------------------------------------------------------------------- */

-- This FAILS in Postgres because `item_count` doesn't exist yet when WHERE runs:
-- SELECT COUNT(*) AS item_count FROM menu_items WHERE item_count > 5;

-- Correct approach: filter using the underlying expression, or wrap in a CTE
SELECT * FROM (
    SELECT c.category_name, COUNT(*) AS item_count
    FROM menu_items m
    JOIN categories c ON c.category_id = m.category_id
    GROUP BY c.category_name
) category_counts
WHERE item_count > 3;
