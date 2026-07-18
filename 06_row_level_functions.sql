/* =====================================================================
   FILE: 06_row_level_functions.sql
   TOPIC MAP: #7 Row-Level Functions
   String Functions, Numeric Functions, Date & Time Functions,
   Null Functions, CASE Statement
   ===================================================================== */
SET search_path TO quickbyte;

-- ---------------------------------------------------------------------
-- STRING FUNCTIONS
-- ---------------------------------------------------------------------

-- CONCAT: build a friendly display name for a branch
SELECT CONCAT(branch_name, ' (', city, ')') AS branch_display
FROM branches;

-- LOWER / UPPER
SELECT LOWER(item_name) AS lower_name, UPPER(item_name) AS upper_name
FROM menu_items
LIMIT 5;

-- TRIM: strip stray whitespace often seen in imported/legacy data
SELECT TRIM('  QuickByte Berlin Alexanderplatz  ') AS cleaned_name;

-- REPLACE: normalize a naming convention across branches
SELECT REPLACE(branch_name, 'QuickByte', 'QB') AS short_branch_name
FROM branches;

-- LEN / LENGTH: character length of each item name
-- Postgres/ANSI SQL: LENGTH(). SQL Server equivalent: LEN().
SELECT item_name, LENGTH(item_name) AS name_length
FROM menu_items
ORDER BY name_length DESC;

-- LEFT / RIGHT: first 3 and last 3 characters of a branch's city
SELECT city, LEFT(city, 3) AS city_prefix, RIGHT(city, 3) AS city_suffix
FROM branches;

-- SUBSTRING: pull out the middle portion of a string (e.g. area code
-- style slice from a formatted phone number "+49-30-1000001")
SELECT contact_phone, SUBSTRING(contact_phone FROM 5 FOR 2) AS area_code
FROM suppliers;

-- ---------------------------------------------------------------------
-- NUMERIC FUNCTIONS
-- ---------------------------------------------------------------------

-- ROUND: profit margin per item, rounded to 2 decimals
SELECT item_name, price, cost, ROUND(price - cost, 2) AS profit_per_unit
FROM menu_items;

-- ABS: absolute variance between two branches' seating capacity
SELECT ABS(60 - 90) AS seating_capacity_gap;

-- ---------------------------------------------------------------------
-- DATE & TIME FUNCTIONS
-- ---------------------------------------------------------------------

-- Current date/time
SELECT CURRENT_DATE AS today, CURRENT_TIMESTAMP AS right_now;

-- Extract parts of a date
SELECT
    order_id,
    order_date,
    EXTRACT(YEAR FROM order_date)  AS order_year,
    EXTRACT(MONTH FROM order_date) AS order_month,
    EXTRACT(DOW FROM order_date)   AS day_of_week_num,  -- 0 = Sunday
    TO_CHAR(order_date, 'Day')     AS day_of_week_name
FROM orders
LIMIT 10;

-- Date arithmetic: how many days since each branch opened
SELECT branch_name, opened_date, CURRENT_DATE - opened_date AS days_open
FROM branches
ORDER BY days_open DESC;

-- DATE_TRUNC: bucket orders by week for a trend view
SELECT DATE_TRUNC('week', order_date) AS week_start, COUNT(*) AS orders_in_week
FROM orders
GROUP BY week_start
ORDER BY week_start;

-- AGE(): human-readable interval between two timestamps
SELECT order_id, AGE(CURRENT_TIMESTAMP, order_date) AS time_since_order
FROM orders
ORDER BY order_date
LIMIT 5;

-- ---------------------------------------------------------------------
-- NULL FUNCTIONS
-- ---------------------------------------------------------------------

-- COALESCE: show 'Walk-in' whenever an order has no linked customer
-- (Postgres/ANSI standard function; SQL Server's ISNULL(a, b) does the
-- same two-argument job, COALESCE is the portable version and accepts
-- more than two arguments)
SELECT order_id, COALESCE(customer_id::text, 'Walk-in') AS customer_label
FROM orders
LIMIT 10;

-- NULLIF: avoid a divide-by-zero when computing cost-to-price ratio
-- for any item that was (hypothetically) priced at zero
SELECT item_name, cost / NULLIF(price, 0) AS cost_to_price_ratio
FROM menu_items;

-- IS NULL / IS NOT NULL: orders missing a customer link vs orders that have one
SELECT COUNT(*) FILTER (WHERE customer_id IS NULL)     AS walk_in_orders,
       COUNT(*) FILTER (WHERE customer_id IS NOT NULL) AS loyalty_orders
FROM orders;

-- CASE WHEN doubling as a null-safe bucket (also ties into the Case
-- Statement topic below)
SELECT
    order_id,
    CASE
        WHEN customer_id IS NULL THEN 'Walk-in'
        ELSE 'Loyalty Member'
    END AS customer_segment
FROM orders
LIMIT 10;

-- ---------------------------------------------------------------------
-- CASE STATEMENT
-- ---------------------------------------------------------------------

-- Simple CASE: bucket menu items into price tiers
SELECT
    item_name,
    price,
    CASE
        WHEN price < 3.00 THEN 'Budget'
        WHEN price BETWEEN 3.00 AND 6.00 THEN 'Standard'
        ELSE 'Premium'
    END AS price_tier
FROM menu_items
ORDER BY price;

-- CASE inside an aggregate: pivot-style summary of order types per branch
SELECT
    b.branch_name,
    COUNT(*) FILTER (WHERE o.order_type = 'Dine-in')    AS dine_in_count,
    COUNT(*) FILTER (WHERE o.order_type = 'Drive-thru') AS drive_thru_count,
    COUNT(*) FILTER (WHERE o.order_type = 'Delivery')   AS delivery_count,
    COUNT(*) FILTER (WHERE o.order_type = 'Takeout')    AS takeout_count
FROM orders o
JOIN branches b ON b.branch_id = o.branch_id
GROUP BY b.branch_name
ORDER BY b.branch_name;
