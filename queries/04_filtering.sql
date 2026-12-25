/* =====================================================================
   FILE: 04_filtering.sql
   TOPIC MAP: #5 Filtering Data
   Comparison Operators, Logical Operators (AND/OR/NOT), BETWEEN, IN, LIKE
   ===================================================================== */
SET search_path TO quickbyte;

-- ---------------------------------------------------------------------
-- Comparison operators: =, !=, <>, <, >, >=, <=
-- ---------------------------------------------------------------------

SELECT item_name, price FROM menu_items WHERE price = 4.49;         -- equals
SELECT item_name, price FROM menu_items WHERE price != 4.49;        -- not equal
SELECT item_name, price FROM menu_items WHERE price <> 4.49;        -- not equal (ANSI form)
SELECT item_name, price FROM menu_items WHERE price < 3.00;         -- less than
SELECT item_name, price FROM menu_items WHERE price > 6.00;         -- greater than
SELECT item_name, price FROM menu_items WHERE price >= 6.99;        -- greater or equal
SELECT item_name, price FROM menu_items WHERE price <= 2.49;        -- less or equal

-- ---------------------------------------------------------------------
-- Logical operators: AND, OR, NOT
-- ---------------------------------------------------------------------

-- AND: vegetarian AND under 300 calories
SELECT item_name, calories, is_vegetarian
FROM menu_items
WHERE is_vegetarian = TRUE AND calories < 300;

-- OR: either a burger-priced item OR a dessert-priced item
SELECT item_name, price
FROM menu_items
WHERE price < 2.00 OR price > 7.00;

-- NOT: every branch that does NOT have a drive-thru
SELECT branch_name, city
FROM branches
WHERE NOT has_drive_thru;

-- ---------------------------------------------------------------------
-- BETWEEN
-- ---------------------------------------------------------------------

-- Menu items priced between €3 and €6 inclusive
SELECT item_name, price
FROM menu_items
WHERE price BETWEEN 3.00 AND 6.00;

-- Orders placed in a specific date range (BETWEEN works on dates too)
SELECT order_id, order_date
FROM orders
WHERE order_date::date BETWEEN CURRENT_DATE - INTERVAL '7 days' AND CURRENT_DATE;

-- ---------------------------------------------------------------------
-- IN
-- ---------------------------------------------------------------------

-- Orders that came through digital-first channels
SELECT order_id, order_type
FROM orders
WHERE order_type IN ('Delivery', 'Takeout');

-- IN with a subquery: menu items belonging to Burgers or Chicken categories
SELECT item_name, category_id
FROM menu_items
WHERE category_id IN (
    SELECT category_id FROM categories WHERE category_name IN ('Burgers', 'Chicken')
);

-- ---------------------------------------------------------------------
-- LIKE
-- ---------------------------------------------------------------------

-- Menu items with "Chicken" anywhere in the name
SELECT item_name FROM menu_items WHERE item_name LIKE '%Chicken%';

-- Branch names starting with "QuickByte B"
SELECT branch_name FROM branches WHERE branch_name LIKE 'QuickByte B%';

-- Single-character wildcard `_`: matches exactly one character, so
-- "_ola%" matches "Cola (Regular)" / "Cola (Large)" (C + ola + anything)
SELECT item_name FROM menu_items WHERE item_name LIKE '_ola%';

-- Case-insensitive match (Postgres-specific ILIKE)
SELECT item_name FROM menu_items WHERE item_name ILIKE '%fries%';
