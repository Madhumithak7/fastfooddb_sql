/* =====================================================================
   FILE: 08_subqueries_and_cte.sql
   TOPIC MAP: #9 Advanced SQL Techniques (part 1)
   Subqueries (Basics, Examples, vs Joins), CTE (Basics, Non-Recursive,
   Recursive, CTE vs Subqueries)
   ===================================================================== */
SET search_path TO quickbyte;

-- ---------------------------------------------------------------------
-- SUBQUERIES BASICS: a query nested inside another query
-- ---------------------------------------------------------------------

-- Scalar subquery: the single most expensive menu item (MAX)
SELECT item_name, price
FROM menu_items
WHERE price = (SELECT MAX(price) FROM menu_items);

-- Scalar subquery: the single cheapest menu item (MIN)
SELECT item_name, price
FROM menu_items
WHERE price = (SELECT MIN(price) FROM menu_items);

-- ---------------------------------------------------------------------
-- SUBQUERIES EXAMPLES
-- ---------------------------------------------------------------------

-- Subquery in WHERE: branches whose revenue beats the chain-wide average
SELECT branch_name FROM branches
WHERE branch_id IN (
    SELECT o.branch_id
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    GROUP BY o.branch_id
    HAVING SUM(oi.quantity * oi.unit_price) > (
        SELECT AVG(branch_total)
        FROM (
            SELECT SUM(oi2.quantity * oi2.unit_price) AS branch_total
            FROM orders o2
            JOIN order_items oi2 ON oi2.order_id = o2.order_id
            GROUP BY o2.branch_id
        ) branch_totals
    )
);

-- Subquery in SELECT (correlated): each menu item next to how many
-- times it's been ordered
SELECT
    m.item_name,
    (SELECT COUNT(*) FROM order_items oi WHERE oi.item_id = m.item_id) AS times_ordered
FROM menu_items m
ORDER BY times_ordered DESC;

-- Subquery in FROM (a "derived table"): average revenue per branch,
-- then filter on that average
SELECT branch_id, avg_order_value
FROM (
    SELECT o.branch_id, AVG(oi.quantity * oi.unit_price) AS avg_order_value
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    GROUP BY o.branch_id
) branch_avgs
WHERE avg_order_value > 5;

-- EXISTS: branches that have at least one Drive-thru order recorded
SELECT branch_name FROM branches b
WHERE EXISTS (
    SELECT 1 FROM orders o WHERE o.branch_id = b.branch_id AND o.order_type = 'Drive-thru'
);

-- ---------------------------------------------------------------------
-- SUBQUERIES vs JOINS
-- Both can express "branches above the chain average" or "top item per
-- branch" -- joins are usually faster for retrieving columns from the
-- other table; subqueries are often clearer for existence checks or
-- single-value comparisons (MAX/MIN thresholds).
-- ---------------------------------------------------------------------

-- Same question ("branches with a Drive-thru order") solved with a JOIN
-- instead of EXISTS -- notice we need DISTINCT here because a join
-- multiplies rows, which the subquery version avoided
SELECT DISTINCT b.branch_name
FROM branches b
JOIN orders o ON o.branch_id = b.branch_id AND o.order_type = 'Drive-thru';

-- The "most expensive item" question solved with a JOIN instead of a
-- scalar subquery, using a window function -- more efficient when you
-- need this per group rather than for the whole table
SELECT item_name, price FROM (
    SELECT item_name, price, RANK() OVER (ORDER BY price DESC) AS rnk
    FROM menu_items
) ranked
WHERE rnk = 1;

-- ---------------------------------------------------------------------
-- CTE BASICS: WITH <name> AS (...) makes a query reusable and readable
-- ---------------------------------------------------------------------

WITH branch_revenue AS (
    SELECT o.branch_id, SUM(oi.quantity * oi.unit_price) AS total_revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY o.branch_id
)
SELECT b.branch_name, ROUND(br.total_revenue, 2) AS total_revenue
FROM branch_revenue br
JOIN branches b ON b.branch_id = br.branch_id
ORDER BY total_revenue DESC;

-- ---------------------------------------------------------------------
-- NON-RECURSIVE CTE: chaining multiple CTEs together, each building on
-- the last -- a very common real-world reporting pattern
-- ---------------------------------------------------------------------

WITH branch_revenue AS (
    SELECT o.branch_id, SUM(oi.quantity * oi.unit_price) AS total_revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY o.branch_id
),
chain_average AS (
    SELECT AVG(total_revenue) AS avg_revenue FROM branch_revenue
)
SELECT
    b.branch_name,
    ROUND(br.total_revenue, 2) AS branch_revenue,
    ROUND(ca.avg_revenue, 2)   AS chain_avg_revenue,
    CASE WHEN br.total_revenue > ca.avg_revenue THEN 'Above Average' ELSE 'Below Average' END AS performance
FROM branch_revenue br
JOIN branches b ON b.branch_id = br.branch_id
CROSS JOIN chain_average ca
ORDER BY branch_revenue DESC;

-- ---------------------------------------------------------------------
-- RECURSIVE CTE: build a management hierarchy (employee -> manager ->
-- manager's manager...) starting from the branch managers, and a
-- calendar date-spine as a second classic recursive example
-- ---------------------------------------------------------------------

-- Recursive CTE #1: employee reporting chain
WITH RECURSIVE org_chain AS (
    -- anchor: employees with no manager (branch managers)
    SELECT employee_id, first_name, last_name, manager_id, 1 AS level
    FROM employees
    WHERE manager_id IS NULL

    UNION ALL

    -- recursive step: find each employee whose manager was found in the
    -- previous level
    SELECT e.employee_id, e.first_name, e.last_name, e.manager_id, oc.level + 1
    FROM employees e
    JOIN org_chain oc ON e.manager_id = oc.employee_id
)
SELECT * FROM org_chain ORDER BY level, employee_id;

-- Recursive CTE #2: generate a calendar spine for the last 14 days
-- (a common building block for "no-sales days should still show as 0")
WITH RECURSIVE date_spine AS (
    SELECT CURRENT_DATE - INTERVAL '13 days' AS calendar_date
    UNION ALL
    SELECT calendar_date + INTERVAL '1 day'
    FROM date_spine
    WHERE calendar_date < CURRENT_DATE
)
SELECT calendar_date::date FROM date_spine;

-- ---------------------------------------------------------------------
-- CTE vs SUBQUERIES: a CTE is really just a named, reusable subquery.
-- Prefer a CTE when: the same derived result is used more than once,
-- or when breaking a complex query into readable, named steps helps
-- (as in the chained branch_revenue -> chain_average example above).
-- Prefer an inline subquery for a single, throwaway, one-off filter.
-- ---------------------------------------------------------------------
