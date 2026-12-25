/* =====================================================================
   FILE: 07_aggregate_and_window_functions.sql
   TOPIC MAP: #8 Aggregation & Analytical Functions
   Aggregate Functions, Window Basics, Window Aggregate Func,
   Window Ranking Func, Window Value Func
   ===================================================================== */
SET search_path TO quickbyte;

-- ---------------------------------------------------------------------
-- AGGREGATE FUNCTIONS: COUNT, SUM, AVG, MIN, MAX
-- ---------------------------------------------------------------------

SELECT
    COUNT(*)                       AS total_orders,
    SUM(oi.quantity * oi.unit_price) AS gross_revenue,
    AVG(oi.unit_price)              AS avg_item_price,
    MIN(oi.unit_price)              AS cheapest_line_item,
    MAX(oi.unit_price)              AS priciest_line_item
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'Completed';

-- Grouped aggregates: revenue per branch
SELECT
    b.branch_name,
    COUNT(DISTINCT o.order_id)            AS order_count,
    SUM(oi.quantity * oi.unit_price)      AS branch_revenue,
    ROUND(AVG(oi.quantity * oi.unit_price), 2) AS avg_line_value
FROM branches b
JOIN orders o       ON o.branch_id = b.branch_id
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'Completed'
GROUP BY b.branch_name
ORDER BY branch_revenue DESC;

/* ---------------------------------------------------------------------
   WINDOW BASICS
   A window function computes a value across a set of rows related to
   the current row -- WITHOUT collapsing them into one row like GROUP BY
   does. The core syntax:

       function(...) OVER (
           PARTITION BY <column(s)>   -- optional: reset the window per group
           ORDER BY <column(s)>       -- optional: defines row order for
                                          ranking/running calculations
       )
   --------------------------------------------------------------------- */

-- A window function alongside normal, ungrouped columns -- every row
-- still appears, but now also carries the chain-wide average price
SELECT
    item_name,
    price,
    ROUND(AVG(price) OVER (), 2) AS chain_avg_price,
    ROUND(price - AVG(price) OVER (), 2) AS diff_from_avg
FROM menu_items
ORDER BY diff_from_avg DESC;

-- ---------------------------------------------------------------------
-- WINDOW AGGREGATE FUNCTIONS: COUNT, SUM, AVG, MAX, MIN (over a window)
-- ---------------------------------------------------------------------

-- Per-branch order count AND running (cumulative) count, ordered by date
SELECT
    o.order_id,
    b.branch_name,
    o.order_date,
    COUNT(*) OVER (PARTITION BY b.branch_id) AS branch_total_orders,
    COUNT(*) OVER (PARTITION BY b.branch_id ORDER BY o.order_date) AS running_order_count
FROM orders o
JOIN branches b ON b.branch_id = o.branch_id
ORDER BY b.branch_name, o.order_date
LIMIT 20;

-- Running revenue total per branch, ordered by date (classic "running total")
SELECT
    b.branch_name,
    o.order_date,
    ROUND(SUM(oi.quantity * oi.unit_price), 2) AS order_value,
    ROUND(SUM(SUM(oi.quantity * oi.unit_price)) OVER (
        PARTITION BY b.branch_id ORDER BY o.order_date
    ), 2) AS running_branch_revenue
FROM branches b
JOIN orders o       ON o.branch_id = b.branch_id
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'Completed'
GROUP BY b.branch_name, b.branch_id, o.order_date, o.order_id
ORDER BY b.branch_name, o.order_date
LIMIT 20;

-- Highest single order value per branch, shown next to every row
-- (MAX() OVER, no ORDER BY -- looks at the whole partition, not "so far")
SELECT
    b.branch_name,
    o.order_id,
    ROUND(SUM(oi.quantity * oi.unit_price), 2) AS order_value,
    MAX(ROUND(SUM(oi.quantity * oi.unit_price), 2)) OVER (PARTITION BY b.branch_id) AS branch_best_order
FROM branches b
JOIN orders o       ON o.branch_id = b.branch_id
JOIN order_items oi ON oi.order_id = o.order_id
GROUP BY b.branch_name, b.branch_id, o.order_id
ORDER BY b.branch_name;

-- ---------------------------------------------------------------------
-- WINDOW RANKING FUNCTIONS: ROW_NUMBER, RANK, DENSE_RANK, NTILE,
-- CUME_DIST, PERCENT_RANK
-- ---------------------------------------------------------------------

SELECT
    item_name,
    price,
    ROW_NUMBER() OVER (ORDER BY price DESC)  AS row_num,       -- always unique, 1..n
    RANK()       OVER (ORDER BY price DESC)  AS price_rank,    -- ties share a rank, gaps after
    DENSE_RANK() OVER (ORDER BY price DESC)  AS price_dense_rank, -- ties share a rank, no gaps
    NTILE(4)     OVER (ORDER BY price DESC)  AS price_quartile,   -- splits rows into 4 buckets
    ROUND(CUME_DIST()     OVER (ORDER BY price)::numeric, 2) AS cumulative_distribution,
    ROUND(PERCENT_RANK()  OVER (ORDER BY price)::numeric, 2) AS percent_rank
FROM menu_items
ORDER BY price DESC;

-- Practical use: the single most expensive item bought in each branch
-- (ROW_NUMBER + filter is the standard "top-N per group" pattern)
SELECT * FROM (
    SELECT
        b.branch_name,
        m.item_name,
        oi.unit_price,
        ROW_NUMBER() OVER (PARTITION BY b.branch_id ORDER BY oi.unit_price DESC) AS rn
    FROM branches b
    JOIN orders o       ON o.branch_id = b.branch_id
    JOIN order_items oi ON oi.order_id = o.order_id
    JOIN menu_items m   ON m.item_id = oi.item_id
) ranked
WHERE rn = 1
ORDER BY branch_name;

-- ---------------------------------------------------------------------
-- WINDOW VALUE FUNCTIONS: LAG, LEAD, FIRST_VALUE, LAST_VALUE
-- ---------------------------------------------------------------------

-- LAG / LEAD: compare each branch's daily revenue to the previous and
-- next day it had sales -- great for spotting day-over-day swings
WITH daily_branch_revenue AS (
    SELECT
        b.branch_id,
        b.branch_name,
        o.order_date::date AS sales_date,
        SUM(oi.quantity * oi.unit_price) AS daily_revenue
    FROM branches b
    JOIN orders o       ON o.branch_id = b.branch_id
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY b.branch_id, b.branch_name, o.order_date::date
)
SELECT
    branch_name,
    sales_date,
    ROUND(daily_revenue, 2) AS daily_revenue,
    ROUND(LAG(daily_revenue)  OVER (PARTITION BY branch_id ORDER BY sales_date), 2) AS prev_day_revenue,
    ROUND(LEAD(daily_revenue) OVER (PARTITION BY branch_id ORDER BY sales_date), 2) AS next_day_revenue
FROM daily_branch_revenue
ORDER BY branch_name, sales_date
LIMIT 20;

-- FIRST_VALUE / LAST_VALUE: each branch's first-ever and most recent
-- order date, shown alongside every order row
SELECT DISTINCT
    b.branch_name,
    FIRST_VALUE(o.order_date) OVER (PARTITION BY b.branch_id ORDER BY o.order_date) AS first_order_date,
    LAST_VALUE(o.order_date) OVER (
        PARTITION BY b.branch_id ORDER BY o.order_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    ) AS last_order_date
FROM branches b
JOIN orders o ON o.branch_id = b.branch_id
ORDER BY b.branch_name;
