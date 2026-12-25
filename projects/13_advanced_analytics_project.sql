/* =====================================================================
   PROJECT 3: ADVANCED DATA ANALYTICS
   TOPIC MAP: #12 SQL Projects -> Advanced Data Analytics Project

   GOAL: The flagship piece for a portfolio -- questions a Data
   Analyst / BI Developer would actually be asked, solved with CTEs,
   window functions, and ranking together. Each query answers one
   realistic business question a QuickByte regional manager might ask.
   ===================================================================== */
SET search_path TO quickbyte;

-- ---------------------------------------------------------------------
-- Q1: Rank branches by revenue, and show each one's percentage of
-- total chain revenue (contribution analysis)
-- ---------------------------------------------------------------------
WITH branch_revenue AS (
    SELECT b.branch_id, b.branch_name, SUM(oi.quantity * oi.unit_price) AS revenue
    FROM branches b
    JOIN orders o       ON o.branch_id = b.branch_id
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY b.branch_id, b.branch_name
)
SELECT
    branch_name,
    ROUND(revenue, 2) AS revenue,
    RANK() OVER (ORDER BY revenue DESC) AS branch_rank,
    ROUND(100.0 * revenue / SUM(revenue) OVER (), 1) AS pct_of_chain_revenue
FROM branch_revenue
ORDER BY branch_rank;

-- ---------------------------------------------------------------------
-- Q2: Month-over-month revenue growth, chain-wide (a metric every
-- regional manager reports upward)
-- ---------------------------------------------------------------------
WITH monthly_revenue AS (
    SELECT DATE_TRUNC('month', o.order_date) AS month,
           SUM(oi.quantity * oi.unit_price) AS revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY DATE_TRUNC('month', o.order_date)
)
SELECT
    TO_CHAR(month, 'YYYY-MM') AS month,
    ROUND(revenue, 2) AS revenue,
    ROUND(revenue - LAG(revenue) OVER (ORDER BY month), 2) AS change_vs_prev_month,
    ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month)) /
          NULLIF(LAG(revenue) OVER (ORDER BY month), 0), 1) AS pct_change
FROM monthly_revenue
ORDER BY month;

-- ---------------------------------------------------------------------
-- Q3: Top 3 best-selling menu items PER CATEGORY (a segmented top-N,
-- the single most-requested pattern in real BI dashboards)
-- ---------------------------------------------------------------------
WITH item_sales AS (
    SELECT
        c.category_name,
        m.item_name,
        SUM(oi.quantity) AS units_sold,
        RANK() OVER (PARTITION BY c.category_name ORDER BY SUM(oi.quantity) DESC) AS rank_in_category
    FROM order_items oi
    JOIN menu_items m  ON m.item_id = oi.item_id
    JOIN categories c  ON c.category_id = m.category_id
    GROUP BY c.category_name, m.item_name
)
SELECT category_name, item_name, units_sold, rank_in_category
FROM item_sales
WHERE rank_in_category <= 3
ORDER BY category_name, rank_in_category;

-- ---------------------------------------------------------------------
-- Q4: Customer lifetime value (LTV) tiers -- who are the top spenders
-- worth a loyalty campaign?
-- ---------------------------------------------------------------------
WITH customer_spend AS (
    SELECT
        c.customer_id,
        c.first_name || ' ' || c.last_name AS customer_name,
        SUM(oi.quantity * oi.unit_price) AS lifetime_spend,
        COUNT(DISTINCT o.order_id) AS total_orders
    FROM customers c
    JOIN orders o       ON o.customer_id = c.customer_id
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY c.customer_id, c.first_name, c.last_name
)
SELECT
    customer_name,
    ROUND(lifetime_spend, 2) AS lifetime_spend,
    total_orders,
    NTILE(4) OVER (ORDER BY lifetime_spend DESC) AS spend_quartile,
    CASE
        WHEN NTILE(4) OVER (ORDER BY lifetime_spend DESC) = 1 THEN 'VIP'
        WHEN NTILE(4) OVER (ORDER BY lifetime_spend DESC) = 2 THEN 'High Value'
        WHEN NTILE(4) OVER (ORDER BY lifetime_spend DESC) = 3 THEN 'Regular'
        ELSE 'Occasional'
    END AS loyalty_tier
FROM customer_spend
ORDER BY lifetime_spend DESC;

-- ---------------------------------------------------------------------
-- Q5: Employee productivity -- revenue generated per employee, ranked
-- within their own branch (fair comparison: only vs local colleagues)
-- ---------------------------------------------------------------------
WITH employee_revenue AS (
    SELECT
        e.branch_id,
        e.employee_id,
        e.first_name || ' ' || e.last_name AS employee_name,
        e.job_role,
        SUM(oi.quantity * oi.unit_price) AS revenue_handled
    FROM employees e
    JOIN orders o       ON o.employee_id = e.employee_id
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY e.branch_id, e.employee_id, e.first_name, e.last_name, e.job_role
)
SELECT
    b.branch_name,
    employee_name,
    job_role,
    ROUND(revenue_handled, 2) AS revenue_handled,
    DENSE_RANK() OVER (PARTITION BY er.branch_id ORDER BY revenue_handled DESC) AS rank_in_branch
FROM employee_revenue er
JOIN branches b ON b.branch_id = er.branch_id
ORDER BY b.branch_name, rank_in_branch;

-- ---------------------------------------------------------------------
-- Q6: Basket analysis -- which two menu items are most frequently
-- bought together in the same order? (a simplified market-basket query)
-- ---------------------------------------------------------------------
SELECT
    m1.item_name AS item_a,
    m2.item_name AS item_b,
    COUNT(*) AS times_bought_together
FROM order_items oi1
JOIN order_items oi2 ON oi1.order_id = oi2.order_id AND oi1.item_id < oi2.item_id
JOIN menu_items m1 ON m1.item_id = oi1.item_id
JOIN menu_items m2 ON m2.item_id = oi2.item_id
GROUP BY m1.item_name, m2.item_name
ORDER BY times_bought_together DESC
LIMIT 10;

-- ---------------------------------------------------------------------
-- Q7: Rolling 7-day revenue average per branch -- smooths out daily
-- noise, the kind of line a dashboard chart actually plots
-- ---------------------------------------------------------------------
WITH daily_revenue AS (
    SELECT
        b.branch_id, b.branch_name,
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
    ROUND(AVG(daily_revenue) OVER (
        PARTITION BY branch_id ORDER BY sales_date
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ), 2) AS rolling_7day_avg
FROM daily_revenue
ORDER BY branch_name, sales_date;
