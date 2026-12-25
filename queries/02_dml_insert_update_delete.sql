/* =====================================================================
   FILE: 02_dml_insert_update_delete.sql
   TOPIC MAP: #4 Data Manipulation (DML) -> INSERT, UPDATE, DELETE
   Run after schema + seed data are loaded.
   ===================================================================== */
SET search_path TO quickbyte;

-- ---------------------------------------------------------------------
-- INSERT
-- ---------------------------------------------------------------------

-- Single-row insert: a new branch opens
INSERT INTO branches (branch_name, city, state, country, opened_date, seating_capacity, has_drive_thru)
VALUES ('QuickByte Wolfsburg Porschestraße', 'Wolfsburg', 'Lower Saxony', 'Germany', '2026-07-01', 50, TRUE);

-- Multi-row insert: two new menu items launch together
INSERT INTO menu_items (category_id, item_name, price, cost, calories, is_vegetarian)
VALUES
    (1, 'Mushroom Swiss Burger', 7.29, 2.90, 690, FALSE),
    (4, 'Sparkling Lemonade', 2.49, 0.50, 140, TRUE);

-- INSERT ... SELECT: copy today's completed orders into an archive-style table
CREATE TABLE IF NOT EXISTS orders_archive (LIKE orders INCLUDING ALL);
INSERT INTO orders_archive
SELECT * FROM orders
WHERE order_status = 'Completed'
  AND order_date::date = (SELECT MAX(order_date::date) FROM orders);

-- ---------------------------------------------------------------------
-- UPDATE
-- ---------------------------------------------------------------------

-- Update a single row: correct a branch's seating capacity
UPDATE branches
SET seating_capacity = 65
WHERE branch_name = 'QuickByte Wolfsburg Porschestraße';

-- Conditional update across many rows: a chain-wide price increase for
-- one category (inflation adjustment), rounded to 2 decimals
UPDATE menu_items
SET price = ROUND(price * 1.05, 2)
WHERE category_id = (SELECT category_id FROM categories WHERE category_name = 'Beverages');

-- Update using a join-like pattern (UPDATE ... FROM): give loyalty points
-- to every customer who has placed at least 3 completed orders
UPDATE customers c
SET loyalty_points = c.loyalty_points + 50
FROM (
    SELECT customer_id
    FROM orders
    WHERE order_status = 'Completed' AND customer_id IS NOT NULL
    GROUP BY customer_id
    HAVING COUNT(*) >= 3
) frequent
WHERE c.customer_id = frequent.customer_id;

-- ---------------------------------------------------------------------
-- DELETE
-- ---------------------------------------------------------------------

-- Delete specific rows: remove a discontinued, never-ordered menu item
-- (safe because we filter on a NOT EXISTS check first)
DELETE FROM menu_items
WHERE item_name = 'Sparkling Lemonade'
  AND NOT EXISTS (
      SELECT 1 FROM order_items oi WHERE oi.item_id = menu_items.item_id
  );

-- Delete with a subquery condition: clear out cancelled orders older
-- than 60 days (their order_items first, to respect the FK)
DELETE FROM order_items
WHERE order_id IN (
    SELECT order_id FROM orders
    WHERE order_status = 'Cancelled'
      AND order_date < CURRENT_DATE - INTERVAL '60 days'
);

DELETE FROM orders
WHERE order_status = 'Cancelled'
  AND order_date < CURRENT_DATE - INTERVAL '60 days';

-- Clean up the scratch archive table created above
DROP TABLE IF EXISTS orders_archive;
