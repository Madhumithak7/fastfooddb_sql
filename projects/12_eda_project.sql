/* =====================================================================
   PROJECT 2: EXPLORATORY DATA ANALYSIS (EDA)
   TOPIC MAP: #12 SQL Projects -> Exploratory Data Analysis (EDA) project

   GOAL: The kind of first-pass questions a data analyst asks when
   handed this database for the first time -- shape, quality, and
   basic distributions, before building any dashboard.
   ===================================================================== */
SET search_path TO quickbyte;

-- 1. How big is each table? (row counts across the whole schema)
SELECT 'branches' AS table_name, COUNT(*) AS row_count FROM branches
UNION ALL SELECT 'employees', COUNT(*) FROM employees
UNION ALL SELECT 'customers', COUNT(*) FROM customers
UNION ALL SELECT 'menu_items', COUNT(*) FROM menu_items
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'inventory', COUNT(*) FROM inventory
ORDER BY row_count DESC;

-- 2. Data quality check: any NULLs in columns that matter for reporting?
SELECT
    COUNT(*) FILTER (WHERE customer_id IS NULL) AS orders_missing_customer,
    COUNT(*) FILTER (WHERE employee_id IS NULL) AS orders_missing_employee,
    COUNT(*) FILTER (WHERE order_date IS NULL)  AS orders_missing_date
FROM orders;

-- 3. Distribution of orders by type and status -- do the proportions
-- look sane, or is one status suspiciously rare/common?
SELECT order_type, order_status, COUNT(*) AS orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_all_orders
FROM orders
GROUP BY order_type, order_status
ORDER BY orders DESC;

-- 4. Price distribution of the menu -- spot outliers (min/max/avg/median)
SELECT
    MIN(price) AS cheapest,
    MAX(price) AS priciest,
    ROUND(AVG(price), 2) AS avg_price,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY price) AS median_price
FROM menu_items;

-- 5. Are there any menu items that have NEVER been ordered? (dead stock,
-- worth flagging to a menu manager)
SELECT m.item_name
FROM menu_items m
LEFT JOIN order_items oi ON oi.item_id = m.item_id
WHERE oi.order_item_id IS NULL;

-- 6. Which branches are outliers on revenue -- z-score style flag using
-- window functions (how far is each branch from the chain average, in
-- standard deviations?)
WITH branch_revenue AS (
    SELECT o.branch_id, SUM(oi.quantity * oi.unit_price) AS total_revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY o.branch_id
)
SELECT
    b.branch_name,
    ROUND(br.total_revenue, 2) AS total_revenue,
    ROUND((br.total_revenue - AVG(br.total_revenue) OVER ()) /
          NULLIF(STDDEV(br.total_revenue) OVER (), 0), 2) AS revenue_z_score
FROM branch_revenue br
JOIN branches b ON b.branch_id = br.branch_id
ORDER BY revenue_z_score DESC;

-- 7. Customer engagement snapshot: how many customers have never come
-- back after their first order? (one-and-done vs repeat customers)
WITH customer_order_counts AS (
    SELECT customer_id, COUNT(*) AS order_count
    FROM orders
    WHERE customer_id IS NOT NULL
    GROUP BY customer_id
)
SELECT
    CASE WHEN order_count = 1 THEN 'One-time customer' ELSE 'Repeat customer' END AS customer_segment,
    COUNT(*) AS customer_count
FROM customer_order_counts
GROUP BY customer_segment;

-- 8. Peak ordering hours -- when should branches staff up?
SELECT
    EXTRACT(HOUR FROM order_date) AS hour_of_day,
    COUNT(*) AS order_count
FROM orders
GROUP BY hour_of_day
ORDER BY hour_of_day;

-- 9. Inventory risk check: ingredients currently at or below reorder level
SELECT b.branch_name, i.ingredient_name, i.quantity_on_hand, i.reorder_level
FROM inventory i
JOIN branches b ON b.branch_id = i.branch_id
WHERE i.quantity_on_hand <= i.reorder_level
ORDER BY b.branch_name;
