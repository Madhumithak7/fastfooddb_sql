/* =====================================================================
   FILE: 05_joins_and_set_operators.sql
   TOPIC MAP: #6 Combining Data
   JOINS (Basic: INNER/LEFT/RIGHT/FULL, Advanced: Anti Joins, Cross Join,
   choosing the right join, joining multiple tables)
   SET Operators: UNION, UNION ALL, EXCEPT, INTERSECT
   ===================================================================== */
SET search_path TO quickbyte;

-- ---------------------------------------------------------------------
-- BASIC JOINS
-- ---------------------------------------------------------------------

-- INNER JOIN: only orders that have a matching branch and employee
-- (every order should match, since both are NOT NULL FKs -- this is
-- the "give me only rows present in both tables" join)
SELECT o.order_id, b.branch_name, e.first_name || ' ' || e.last_name AS employee_name
FROM orders o
INNER JOIN branches b ON b.branch_id = o.branch_id
INNER JOIN employees e ON e.employee_id = o.employee_id
LIMIT 10;

-- LEFT JOIN: every branch, plus its orders if any exist (keeps branches
-- with zero orders, e.g. a brand-new branch would still show up with NULLs)
SELECT b.branch_name, o.order_id, o.order_date
FROM branches b
LEFT JOIN orders o ON o.branch_id = b.branch_id
ORDER BY b.branch_name;

-- RIGHT JOIN: same logic, flipped table order (rarely used in practice --
-- most teams prefer rewriting as a LEFT JOIN for readability)
SELECT o.order_id, b.branch_name
FROM orders o
RIGHT JOIN branches b ON b.branch_id = o.branch_id
ORDER BY b.branch_name
LIMIT 15;

-- FULL (OUTER) JOIN: every branch AND every supplier relationship,
-- even ones that don't currently intersect (illustrative: branches vs
-- suppliers have no direct FK, so we join through inventory and still
-- want unmatched branches or suppliers to appear)
SELECT b.branch_name, s.supplier_name
FROM branches b
FULL JOIN inventory i ON i.branch_id = b.branch_id
FULL JOIN suppliers s ON s.supplier_id = i.supplier_id
LIMIT 15;

-- ---------------------------------------------------------------------
-- ADVANCED JOINS
-- ---------------------------------------------------------------------

-- LEFT ANTI JOIN: branches that have never logged a single order
-- (LEFT JOIN + filter for "no match" -- Postgres has no native ANTI JOIN
-- keyword, this pattern is the standard way to express it)
SELECT b.branch_name
FROM branches b
LEFT JOIN orders o ON o.branch_id = b.branch_id
WHERE o.order_id IS NULL;

-- RIGHT ANTI JOIN: same idea, mirrored -- menu items that have NEVER
-- appeared in any order_items row
SELECT m.item_name
FROM order_items oi
RIGHT JOIN menu_items m ON m.item_id = oi.item_id
WHERE oi.order_item_id IS NULL;

-- FULL ANTI JOIN: rows that exist on ONE side only, neither in both --
-- e.g. suppliers with no inventory rows recorded, or inventory pointing
-- at a supplier that no longer exists (data-quality check pattern)
SELECT s.supplier_id, s.supplier_name, i.inventory_id
FROM suppliers s
FULL JOIN inventory i ON i.supplier_id = s.supplier_id
WHERE s.supplier_id IS NULL OR i.inventory_id IS NULL;

-- CROSS JOIN: every branch paired with every menu category -- useful as
-- a "scaffold" so we can later LEFT JOIN in actual sales and see zeros
-- for combinations that never happened
SELECT b.branch_name, c.category_name
FROM branches b
CROSS JOIN categories c
ORDER BY b.branch_name, c.category_name
LIMIT 20;

/* How to choose the right join:
   - INNER JOIN  -> you only want rows that exist on both sides
   - LEFT JOIN   -> you want everything from the "main" table, matched
                    data if it exists (most common join in reporting)
   - RIGHT JOIN  -> same as LEFT, just flip the table order instead
   - FULL JOIN   -> you need to see unmatched rows from BOTH sides
                    (great for data-quality / reconciliation checks)
   - ANTI JOIN   -> you specifically want the *unmatched* rows only
   - CROSS JOIN  -> you want every combination (a scaffold, a calendar
                    spine, or true combinatorial cases like a size chart)
*/

-- ---------------------------------------------------------------------
-- Joining multiple tables: full order detail across 5 tables at once
-- ---------------------------------------------------------------------

SELECT
    o.order_id,
    b.branch_name,
    b.city,
    COALESCE(c.first_name || ' ' || c.last_name, 'Walk-in') AS customer_name,
    e.first_name || ' ' || e.last_name AS served_by,
    m.item_name,
    oi.quantity,
    oi.unit_price,
    ROUND(oi.quantity * oi.unit_price * (1 - oi.discount_pct / 100.0), 2) AS line_total
FROM orders o
JOIN branches b       ON b.branch_id = o.branch_id
JOIN employees e      ON e.employee_id = o.employee_id
LEFT JOIN customers c ON c.customer_id = o.customer_id
JOIN order_items oi   ON oi.order_id = o.order_id
JOIN menu_items m     ON m.item_id = oi.item_id
ORDER BY o.order_id
LIMIT 20;

-- ---------------------------------------------------------------------
-- SET OPERATORS
-- ---------------------------------------------------------------------

-- UNION: a combined "contact list" of employees and customers (dedups
-- automatically -- shouldn't matter here since the emails differ, but
-- UNION always removes exact duplicate rows across the two result sets)
SELECT first_name, last_name, email, 'Employee' AS person_type FROM employees
UNION
SELECT first_name, last_name, email, 'Customer' AS person_type FROM customers;

-- UNION ALL: same combined list but keeps every row, including exact
-- duplicates -- faster than UNION because Postgres skips the de-dup step
SELECT first_name, last_name, email, 'Employee' AS person_type FROM employees
UNION ALL
SELECT first_name, last_name, email, 'Customer' AS person_type FROM customers;

-- EXCEPT: branches that have inventory records but have logged no
-- orders at all (rows in the first query NOT present in the second)
SELECT branch_id FROM branches
EXCEPT
SELECT DISTINCT branch_id FROM orders;

-- INTERSECT: employees who both have a completed order on record AND
-- have a shift scheduled (rows present in BOTH result sets)
SELECT DISTINCT employee_id FROM orders WHERE order_status = 'Completed'
INTERSECT
SELECT DISTINCT employee_id FROM employee_shifts;
