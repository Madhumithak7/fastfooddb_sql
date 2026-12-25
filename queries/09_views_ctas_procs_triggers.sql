/* =====================================================================
   FILE: 09_views_ctas_procs_triggers.sql
   TOPIC MAP: #9 Advanced SQL Techniques (part 2)
   Views, CTAS Table & Temp Tables, Stored Procedure, Triggers
   ===================================================================== */
SET search_path TO quickbyte;

-- ---------------------------------------------------------------------
-- VIEWS: a saved, reusable query that behaves like a virtual table
-- ---------------------------------------------------------------------

CREATE OR REPLACE VIEW vw_branch_daily_sales AS
SELECT
    b.branch_id,
    b.branch_name,
    o.order_date::date AS sales_date,
    SUM(oi.quantity * oi.unit_price) AS gross_revenue,
    COUNT(DISTINCT o.order_id) AS order_count
FROM branches b
JOIN orders o       ON o.branch_id = b.branch_id
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'Completed'
GROUP BY b.branch_id, b.branch_name, o.order_date::date;

-- Once created, query it exactly like a table
SELECT * FROM vw_branch_daily_sales
ORDER BY sales_date DESC, branch_name
LIMIT 15;

-- ---------------------------------------------------------------------
-- CTAS (CREATE TABLE AS SELECT): materialize a query's result as a
-- real, physical table -- useful for expensive queries you'll reuse,
-- or for snapshotting a report
-- ---------------------------------------------------------------------

DROP TABLE IF EXISTS branch_performance_snapshot;
CREATE TABLE branch_performance_snapshot AS
SELECT
    b.branch_id,
    b.branch_name,
    b.city,
    SUM(oi.quantity * oi.unit_price) AS total_revenue,
    COUNT(DISTINCT o.order_id) AS total_orders
FROM branches b
JOIN orders o       ON o.branch_id = b.branch_id
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'Completed'
GROUP BY b.branch_id, b.branch_name, b.city;

SELECT * FROM branch_performance_snapshot ORDER BY total_revenue DESC;

-- ---------------------------------------------------------------------
-- TEMP TABLES: exist only for the current session, auto-dropped after
-- -- handy for staging intermediate results in a multi-step script
-- ---------------------------------------------------------------------

DROP TABLE IF EXISTS temp_top_items;
CREATE TEMP TABLE temp_top_items AS
SELECT
    m.item_id,
    m.item_name,
    SUM(oi.quantity) AS total_units_sold
FROM menu_items m
JOIN order_items oi ON oi.item_id = m.item_id
GROUP BY m.item_id, m.item_name
ORDER BY total_units_sold DESC
LIMIT 5;

SELECT * FROM temp_top_items;

-- ---------------------------------------------------------------------
-- STORED PROCEDURE: reusable, callable logic that lives in the database
-- (Postgres uses PROCEDURE for actions with no return value, and
-- FUNCTION when you need to return data -- both are shown here)
-- ---------------------------------------------------------------------

-- A procedure that restocks an ingredient at a branch
CREATE OR REPLACE PROCEDURE restock_ingredient(
    p_branch_id INT,
    p_ingredient_name VARCHAR,
    p_added_quantity NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE inventory
    SET quantity_on_hand = quantity_on_hand + p_added_quantity,
        last_restocked = CURRENT_DATE
    WHERE branch_id = p_branch_id
      AND ingredient_name = p_ingredient_name;

    IF NOT FOUND THEN
        RAISE NOTICE 'No matching inventory row for branch % / ingredient %', p_branch_id, p_ingredient_name;
    END IF;
END;
$$;

-- Call it
CALL restock_ingredient(1, 'Beef Patties', 150);

-- A function that returns a value: total lifetime revenue for one branch
CREATE OR REPLACE FUNCTION get_branch_revenue(p_branch_id INT)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(oi.quantity * oi.unit_price), 0)
    INTO v_total
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.branch_id = p_branch_id
      AND o.order_status = 'Completed';

    RETURN v_total;
END;
$$;

-- Call it
SELECT get_branch_revenue(1) AS branch_1_revenue;

-- ---------------------------------------------------------------------
-- TRIGGERS: code that runs automatically when a table changes
-- ---------------------------------------------------------------------

-- An audit table that logs every price change to menu items
CREATE TABLE IF NOT EXISTS menu_price_audit (
    audit_id     SERIAL PRIMARY KEY,
    item_id      INT NOT NULL,
    old_price    NUMERIC(6,2),
    new_price    NUMERIC(6,2),
    changed_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- The trigger function: what to actually do
CREATE OR REPLACE FUNCTION log_menu_price_change()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.price IS DISTINCT FROM OLD.price THEN
        INSERT INTO menu_price_audit (item_id, old_price, new_price)
        VALUES (OLD.item_id, OLD.price, NEW.price);
    END IF;
    RETURN NEW;
END;
$$;

-- The trigger itself: fire the function after any UPDATE on menu_items
DROP TRIGGER IF EXISTS trg_menu_price_audit ON menu_items;
CREATE TRIGGER trg_menu_price_audit
AFTER UPDATE ON menu_items
FOR EACH ROW
EXECUTE FUNCTION log_menu_price_change();

-- Demonstrate it: change a price, then check the audit table caught it
UPDATE menu_items SET price = 5.99 WHERE item_name = 'Classic Beef Burger';
SELECT * FROM menu_price_audit;
