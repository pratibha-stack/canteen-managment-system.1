-- =====================================================================
-- Canteen Management System : schema (SQLite 3.31+)
-- Normalised to 3NF.   Run:  sqlite3 canteen.db < schema.sql
-- (load_data.py runs this file automatically)
-- =====================================================================
PRAGMA foreign_keys = ON;

DROP VIEW  IF EXISTS vw_orders_full;
DROP VIEW  IF EXISTS vw_daily_sales;
DROP VIEW  IF EXISTS vw_stock_status;
DROP VIEW  IF EXISTS vw_item_performance;
DROP TRIGGER IF EXISTS trg_block_unavailable_item;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS inventory;
DROP TABLE IF EXISTS menu;
DROP TABLE IF EXISTS supplier;
DROP TABLE IF EXISTS category;
DROP TABLE IF EXISTS payment_mode;
DROP TABLE IF EXISTS order_status;

-- ---------- lookup / master tables ----------
CREATE TABLE category (
    category_id   INTEGER PRIMARY KEY,
    category_name TEXT NOT NULL UNIQUE
);

CREATE TABLE supplier (
    supplier_id   INTEGER PRIMARY KEY,
    supplier_name TEXT NOT NULL UNIQUE
);

CREATE TABLE payment_mode (
    payment_mode_id INTEGER PRIMARY KEY,
    mode_name       TEXT NOT NULL UNIQUE
);

CREATE TABLE order_status (
    status_id   INTEGER PRIMARY KEY,
    status_name TEXT NOT NULL UNIQUE
);

INSERT INTO order_status (status_id, status_name) VALUES
    (1,'Completed'), (2,'Cancelled'), (3,'Pending');
INSERT INTO payment_mode (payment_mode_id, mode_name) VALUES
    (1,'Cash'), (2,'UPI'), (3,'Card');

-- ---------- menu ----------
CREATE TABLE menu (
    menu_id     TEXT    PRIMARY KEY,                 -- e.g. M001
    item_name   TEXT    NOT NULL UNIQUE,
    category_id INTEGER NOT NULL REFERENCES category(category_id),
    price       REAL    NOT NULL CHECK (price > 0),
    is_veg      INTEGER NOT NULL CHECK (is_veg    IN (0,1)),   -- 1 = Yes
    available   INTEGER NOT NULL CHECK (available IN (0,1))    -- 1 = Yes
);

-- ---------- inventory (one row per item per stock date) ----------
CREATE TABLE inventory (
    inventory_id  TEXT    PRIMARY KEY,               -- e.g. INV001
    menu_id       TEXT    NOT NULL REFERENCES menu(menu_id),
    supplier_id   INTEGER NOT NULL REFERENCES supplier(supplier_id),
    stock_date    TEXT    NOT NULL,                  -- YYYY-MM-DD
    opening_stock INTEGER NOT NULL CHECK (opening_stock >= 0),
    quantity_sold INTEGER NOT NULL CHECK (quantity_sold >= 0),
    wastage       INTEGER NOT NULL CHECK (wastage >= 0),
    closing_stock INTEGER NOT NULL CHECK (closing_stock >= 0),
    reorder_level INTEGER NOT NULL CHECK (reorder_level >= 0),
    unit_cost     REAL    NOT NULL CHECK (unit_cost > 0),
    UNIQUE (menu_id, stock_date),
    CHECK (closing_stock = opening_stock - quantity_sold - wastage)
);

-- ---------- orders (50,000 rows) ----------
CREATE TABLE orders (
    order_id        TEXT    PRIMARY KEY,             -- e.g. ORD00001
    order_date      TEXT    NOT NULL,                -- YYYY-MM-DD
    order_time      TEXT    NOT NULL,                -- HH:MM:SS
    menu_id         TEXT    NOT NULL REFERENCES menu(menu_id),
    quantity        INTEGER NOT NULL CHECK (quantity BETWEEN 1 AND 10),
    unit_price      REAL    NOT NULL CHECK (unit_price > 0),   -- price at time of sale
    total_amount    REAL    GENERATED ALWAYS AS (quantity * unit_price) STORED,
    payment_mode_id INTEGER NOT NULL REFERENCES payment_mode(payment_mode_id),
    status_id       INTEGER NOT NULL REFERENCES order_status(status_id),
    rating          INTEGER CHECK (rating BETWEEN 1 AND 5),
    -- business rule found in the data: only completed orders (status 1) are rated
    CHECK (rating IS NULL OR status_id = 1)
);

CREATE INDEX idx_orders_date   ON orders(order_date);
CREATE INDEX idx_orders_menu   ON orders(menu_id);
CREATE INDEX idx_orders_status ON orders(status_id);

-- ---------- trigger: stop orders for items marked unavailable ----------
CREATE TRIGGER trg_block_unavailable_item
BEFORE INSERT ON orders
WHEN (SELECT available FROM menu WHERE menu_id = NEW.menu_id) = 0
BEGIN
    SELECT RAISE(ABORT, 'Item is not available on the menu');
END;

-- ---------- views ----------
CREATE VIEW vw_orders_full AS
SELECT o.order_id, o.order_date, o.order_time,
       CAST(substr(o.order_time,1,2) AS INTEGER) AS order_hour,
       m.item_name, c.category_name, o.quantity, o.unit_price, o.total_amount,
       pm.mode_name AS payment_mode, s.status_name AS order_status, o.rating
FROM orders o
JOIN menu          m  ON m.menu_id          = o.menu_id
JOIN category      c  ON c.category_id      = m.category_id
JOIN payment_mode  pm ON pm.payment_mode_id = o.payment_mode_id
JOIN order_status  s  ON s.status_id        = o.status_id;

CREATE VIEW vw_daily_sales AS
SELECT order_date,
       COUNT(*)          AS completed_orders,
       SUM(quantity)     AS items_sold,
       SUM(total_amount) AS revenue
FROM orders
WHERE status_id = 1
GROUP BY order_date;

-- stock_status is derived from closing_stock vs reorder_level, so it is a view, not a column
CREATE VIEW vw_stock_status AS
SELECT i.inventory_id, m.item_name, c.category_name, i.stock_date,
       i.closing_stock, i.reorder_level, sp.supplier_name,
       CASE WHEN i.closing_stock <= i.reorder_level THEN 'Reorder' ELSE 'OK' END AS stock_status
FROM inventory i
JOIN menu     m  ON m.menu_id      = i.menu_id
JOIN category c  ON c.category_id  = m.category_id
JOIN supplier sp ON sp.supplier_id = i.supplier_id;

CREATE VIEW vw_item_performance AS
SELECT m.menu_id, m.item_name, c.category_name,
       SUM(o.quantity)                                          AS units_sold,
       SUM(o.total_amount)                                      AS revenue,
       ROUND(AVG(o.rating),2)                                   AS avg_rating,
       ROUND(SUM(o.quantity * (o.unit_price - i.unit_cost)),2)  AS est_profit
FROM orders o
JOIN menu      m ON m.menu_id     = o.menu_id
JOIN category  c ON c.category_id = m.category_id
JOIN inventory i ON i.menu_id     = m.menu_id
WHERE o.status_id = 1
GROUP BY m.menu_id;
