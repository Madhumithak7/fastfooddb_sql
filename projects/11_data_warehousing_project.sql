/* =====================================================================
   PROJECT 1: DATA WAREHOUSING
   TOPIC MAP: #12 SQL Projects -> Data Warehousing Project

   GOAL: Turn the transactional (OLTP) schema into a simple star schema
   for reporting -- one fact table (sales) surrounded by dimension
   tables (branch, employee, item, date). This is the pattern behind
   real BI tools like Power BI / Tableau dashboards.
   ===================================================================== */
SET search_path TO quickbyte;

-- ---------------------------------------------------------------------
-- DIMENSION TABLES
-- ---------------------------------------------------------------------

DROP TABLE IF EXISTS dim_branch;
CREATE TABLE dim_branch AS
SELECT branch_id, branch_name, city, state, country, opened_date, has_drive_thru
FROM branches;
ALTER TABLE dim_branch ADD PRIMARY KEY (branch_id);

DROP TABLE IF EXISTS dim_item;
CREATE TABLE dim_item AS
SELECT m.item_id, m.item_name, c.category_name, m.price, m.cost, m.is_vegetarian
FROM menu_items m
JOIN categories c ON c.category_id = m.category_id;
ALTER TABLE dim_item ADD PRIMARY KEY (item_id);

DROP TABLE IF EXISTS dim_employee;
CREATE TABLE dim_employee AS
SELECT employee_id, branch_id, first_name || ' ' || last_name AS employee_name, job_role, hire_date
FROM employees;
ALTER TABLE dim_employee ADD PRIMARY KEY (employee_id);

-- A proper date dimension, generated once, reused by every fact query
DROP TABLE IF EXISTS dim_date;
CREATE TABLE dim_date AS
SELECT
    d::date AS date_key,
    EXTRACT(YEAR FROM d)    AS year,
    EXTRACT(MONTH FROM d)   AS month,
    TO_CHAR(d, 'Month')     AS month_name,
    EXTRACT(DOW FROM d)     AS day_of_week,
    TO_CHAR(d, 'Day')       AS day_name,
    EXTRACT(WEEK FROM d)    AS iso_week
FROM generate_series(
    (SELECT MIN(order_date)::date FROM orders),
    (SELECT MAX(order_date)::date FROM orders),
    INTERVAL '1 day'
) AS d;
ALTER TABLE dim_date ADD PRIMARY KEY (date_key);

-- ---------------------------------------------------------------------
-- FACT TABLE: one row per order line item, ready for slicing by any dimension
-- ---------------------------------------------------------------------

DROP TABLE IF EXISTS fact_sales;
CREATE TABLE fact_sales AS
SELECT
    oi.order_item_id,
    o.order_id,
    o.branch_id,
    o.employee_id,
    o.customer_id,
    oi.item_id,
    o.order_date::date AS date_key,
    o.order_type,
    o.order_status,
    oi.quantity,
    oi.unit_price,
    oi.discount_pct,
    ROUND(oi.quantity * oi.unit_price * (1 - oi.discount_pct / 100.0), 2) AS net_revenue
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id;

CREATE INDEX ON fact_sales (branch_id);
CREATE INDEX ON fact_sales (date_key);
CREATE INDEX ON fact_sales (item_id);

-- ---------------------------------------------------------------------
-- REPORTING QUERIES against the star schema -- this is the payoff:
-- BI-style questions become simple joins on small, purpose-built tables
-- ---------------------------------------------------------------------

-- Monthly revenue trend, chain-wide
SELECT
    dd.year, dd.month, TRIM(dd.month_name) AS month_name,
    ROUND(SUM(fs.net_revenue), 2) AS monthly_revenue
FROM fact_sales fs
JOIN dim_date dd ON dd.date_key = fs.date_key
WHERE fs.order_status = 'Completed'
GROUP BY dd.year, dd.month, dd.month_name
ORDER BY dd.year, dd.month;

-- Revenue by branch and category, side by side (classic BI matrix)
SELECT
    db.branch_name,
    di.category_name,
    ROUND(SUM(fs.net_revenue), 2) AS revenue
FROM fact_sales fs
JOIN dim_branch db ON db.branch_id = fs.branch_id
JOIN dim_item di   ON di.item_id = fs.item_id
WHERE fs.order_status = 'Completed'
GROUP BY db.branch_name, di.category_name
ORDER BY db.branch_name, revenue DESC;

-- Day-of-week performance (are weekends busier than weekdays?)
SELECT
    TRIM(dd.day_name) AS day_of_week,
    ROUND(SUM(fs.net_revenue), 2) AS total_revenue,
    COUNT(DISTINCT fs.order_id) AS total_orders
FROM fact_sales fs
JOIN dim_date dd ON dd.date_key = fs.date_key
WHERE fs.order_status = 'Completed'
GROUP BY dd.day_of_week, dd.day_name
ORDER BY dd.day_of_week;
