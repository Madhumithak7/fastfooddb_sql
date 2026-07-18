/* =====================================================================
   FILE: 01_schema_ddl.sql
   TOPIC MAP: #3 Data Definition (DDL) -> CREATE, ALTER, DROP
   SCENARIO: QuickByte Burger Co. - a 13-branch fast food chain
   DATABASE: PostgreSQL 14+

   Run this first. It builds every table used across the whole
   portfolio (schema/, seed/, queries/, projects/).
   ===================================================================== */

-- Fresh start (safe to re-run while developing)
DROP SCHEMA IF EXISTS quickbyte CASCADE;
CREATE SCHEMA quickbyte;
SET search_path TO quickbyte;

-- ---------------------------------------------------------------------
-- CREATE: core dimension tables
-- ---------------------------------------------------------------------

CREATE TABLE branches (
    branch_id        SERIAL PRIMARY KEY,
    branch_name      VARCHAR(100) NOT NULL,
    city             VARCHAR(50)  NOT NULL,
    state            VARCHAR(50),
    country          VARCHAR(50)  NOT NULL DEFAULT 'Germany',
    opened_date      DATE         NOT NULL,
    seating_capacity INT          NOT NULL CHECK (seating_capacity >= 0),
    has_drive_thru   BOOLEAN      NOT NULL DEFAULT TRUE
);

CREATE TABLE employees (
    employee_id   SERIAL PRIMARY KEY,
    branch_id     INT NOT NULL REFERENCES branches(branch_id),
    first_name    VARCHAR(50) NOT NULL,
    last_name     VARCHAR(50) NOT NULL,
    email         VARCHAR(120) UNIQUE,
    phone         VARCHAR(30),
    job_role      VARCHAR(30) NOT NULL,   -- Branch Manager, Shift Supervisor, Cashier, Cook, Drive-Thru Attendant
    hourly_rate   NUMERIC(6,2) NOT NULL CHECK (hourly_rate > 0),
    hire_date     DATE NOT NULL,
    manager_id    INT REFERENCES employees(employee_id)  -- self-referencing FK
);

CREATE TABLE categories (
    category_id   SERIAL PRIMARY KEY,
    category_name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE menu_items (
    item_id      SERIAL PRIMARY KEY,
    category_id  INT NOT NULL REFERENCES categories(category_id),
    item_name    VARCHAR(100) NOT NULL,
    price        NUMERIC(6,2) NOT NULL CHECK (price >= 0),
    cost         NUMERIC(6,2) NOT NULL CHECK (cost >= 0),
    calories     INT,
    is_active    BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE customers (
    customer_id    SERIAL PRIMARY KEY,
    first_name     VARCHAR(50) NOT NULL,
    last_name      VARCHAR(50) NOT NULL,
    email          VARCHAR(120) UNIQUE,
    phone          VARCHAR(30),
    loyalty_points INT NOT NULL DEFAULT 0,
    signup_date    DATE NOT NULL DEFAULT CURRENT_DATE
);

CREATE TABLE suppliers (
    supplier_id    SERIAL PRIMARY KEY,
    supplier_name  VARCHAR(100) NOT NULL,
    contact_email  VARCHAR(120),
    contact_phone  VARCHAR(30)
);

CREATE TABLE inventory (
    inventory_id      SERIAL PRIMARY KEY,
    branch_id         INT NOT NULL REFERENCES branches(branch_id),
    supplier_id       INT NOT NULL REFERENCES suppliers(supplier_id),
    ingredient_name   VARCHAR(100) NOT NULL,
    quantity_on_hand  NUMERIC(10,2) NOT NULL CHECK (quantity_on_hand >= 0),
    unit              VARCHAR(20) NOT NULL,
    reorder_level     NUMERIC(10,2) NOT NULL,
    last_restocked    DATE NOT NULL
);

-- ---------------------------------------------------------------------
-- CREATE: transactional (fact) tables
-- ---------------------------------------------------------------------

CREATE TABLE orders (
    order_id      SERIAL PRIMARY KEY,
    branch_id     INT NOT NULL REFERENCES branches(branch_id),
    customer_id   INT REFERENCES customers(customer_id),   -- nullable: walk-ins may skip loyalty signup
    employee_id   INT NOT NULL REFERENCES employees(employee_id),
    order_date    TIMESTAMP NOT NULL,
    order_type    VARCHAR(20) NOT NULL,   -- Dine-in, Drive-thru, Delivery, Takeout
    order_status  VARCHAR(20) NOT NULL DEFAULT 'Completed'  -- Completed, Cancelled, Refunded
);

CREATE TABLE order_items (
    order_item_id  SERIAL PRIMARY KEY,
    order_id       INT NOT NULL REFERENCES orders(order_id),
    item_id        INT NOT NULL REFERENCES menu_items(item_id),
    quantity       INT NOT NULL CHECK (quantity > 0),
    unit_price     NUMERIC(6,2) NOT NULL,
    discount_pct   NUMERIC(4,2) NOT NULL DEFAULT 0
);

CREATE TABLE employee_shifts (
    shift_id     SERIAL PRIMARY KEY,
    employee_id  INT NOT NULL REFERENCES employees(employee_id),
    branch_id    INT NOT NULL REFERENCES branches(branch_id),
    shift_date   DATE NOT NULL,
    start_time   TIME NOT NULL,
    end_time     TIME NOT NULL
);

-- ---------------------------------------------------------------------
-- ALTER: demonstrating schema evolution (common real-world pattern:
-- the schema was live, then requirements changed)
-- ---------------------------------------------------------------------

-- Add a column
ALTER TABLE menu_items ADD COLUMN is_vegetarian BOOLEAN NOT NULL DEFAULT FALSE;

-- Add a column with a check constraint in one statement
ALTER TABLE branches ADD COLUMN square_meters INT CHECK (square_meters > 0);

-- Rename a column
ALTER TABLE customers RENAME COLUMN phone TO phone_number;

-- Change a column's data type
ALTER TABLE employees ALTER COLUMN job_role TYPE VARCHAR(40);

-- Add a NOT NULL constraint after the fact (needs existing rows to comply)
ALTER TABLE inventory ALTER COLUMN unit SET NOT NULL;

-- Drop a column
ALTER TABLE branches DROP COLUMN IF EXISTS square_meters;

-- Add a table-level constraint after creation
ALTER TABLE order_items ADD CONSTRAINT chk_discount_range
    CHECK (discount_pct BETWEEN 0 AND 100);

-- ---------------------------------------------------------------------
-- DROP: demonstrated safely on a scratch table so nothing in the
-- real schema is destroyed
-- ---------------------------------------------------------------------

CREATE TABLE scratch_demo (id INT, note VARCHAR(50));
DROP TABLE scratch_demo;                 -- plain DROP
DROP TABLE IF EXISTS scratch_demo;       -- idempotent DROP, safe to re-run
