-- =====================================================================
-- STEP 1 (MySQL 8.0.16 or newer): create the database, 7 tables,
-- 4 views and 1 trigger for the Canteen Management System.
-- Paste this whole file into MySQL Workbench and run it (lightning icon).
-- It creates EMPTY tables. Loading the 50,000 orders is Step 2.
-- =====================================================================

DROP DATABASE IF EXISTS canteen_db;
CREATE DATABASE canteen_db CHARACTER SET utf8mb4;
USE canteen_db;

-- ---------- lookup / master tables ----------
CREATE TABLE category (
    category_id   INT AUTO_INCREMENT PRIMARY KEY,
    category_name VARCHAR(30) NOT NULL UNIQUE
);

CREATE TABLE supplier (
    supplier_id   INT AUTO_INCREMENT PRIMARY KEY,
    supplier_name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE payment_mode (
    payment_mode_id INT AUTO_INCREMENT PRIMARY KEY,
    mode_name       VARCHAR(20) NOT NULL UNIQUE
);

CREATE TABLE order_status (
    status_id   INT AUTO_INCREMENT PRIMARY KEY,
    status_name VARCHAR(20) NOT NULL UNIQUE
);

INSERT INTO order_status (status_id, status_name) VALUES (1,'Completed'), (2,'Cancelled'), (3,'Pending');
INSERT INTO payment_mode (payment_mode_id, mode_name) VALUES (1,'Cash'), (2,'UPI'), (3,'Card');
INSERT INTO category (category_id, category_name) VALUES (1,'Drinks'), (2,'Meals'), (3,'Snacks');
INSERT INTO supplier (supplier_id, supplier_name) VALUES
    (1,'Annapurna Traders'), (2,'City Bakery'), (3,'Cool Drinks Agency');

-- ---------- menu ----------
CREATE TABLE menu (
    menu_id     VARCHAR(10)  PRIMARY KEY,                -- e.g. M001
    item_name   VARCHAR(50)  NOT NULL UNIQUE,
    category_id INT          NOT NULL,
    price       DECIMAL(8,2) NOT NULL CHECK (price > 0),
    is_veg      TINYINT(1)   NOT NULL CHECK (is_veg IN (0,1)),      -- 1 = Yes
    available   TINYINT(1)   NOT NULL CHECK (available IN (0,1)),   -- 1 = Yes
    FOREIGN KEY (category_id) REFERENCES category(category_id)
);

-- ---------- inventory (one row per item per stock date) ----------
CREATE TABLE inventory (
    inventory_id  VARCHAR(10)  PRIMARY KEY,              -- e.g. INV001
    menu_id       VARCHAR(10)  NOT NULL,
    supplier_id   INT          NOT NULL,
    stock_date    DATE         NOT NULL,
    opening_stock INT          NOT NULL CHECK (opening_stock >= 0),
    quantity_sold INT          NOT NULL CHECK (quantity_sold >= 0),
    wastage       INT          NOT NULL CHECK (wastage >= 0),
    closing_stock INT          NOT NULL CHECK (closing_stock >= 0),
    reorder_level INT          NOT NULL CHECK (reorder_level >= 0),
    unit_cost     DECIMAL(8,2) NOT NULL CHECK (unit_cost > 0),
    UNIQUE (menu_id, stock_date),
    CHECK (closing_stock = opening_stock - quantity_sold - wastage),
    FOREIGN KEY (menu_id)     REFERENCES menu(menu_id),
    FOREIGN KEY (supplier_id) REFERENCES supplier(supplier_id)
);

-- ---------- orders (will hold 50,000 rows) ----------
CREATE TABLE orders (
    order_id        VARCHAR(12)  PRIMARY KEY,            -- e.g. ORD00001
    order_date      DATE         NOT NULL,
    order_time      TIME         NOT NULL,
    menu_id         VARCHAR(10)  NOT NULL,
    quantity        INT          NOT NULL CHECK (quantity BETWEEN 1 AND 10),
    unit_price      DECIMAL(8,2) NOT NULL CHECK (unit_price > 0),   -- price at time of sale
    total_amount    DECIMAL(10,2) GENERATED ALWAYS AS (quantity * unit_price) STORED,
    payment_mode_id INT          NOT NULL,
    status_id       INT          NOT NULL,
    rating          TINYINT      NULL CHECK (rating BETWEEN 1 AND 5),
    -- business rule found in the data: only Completed orders (status 1) are rated
    CHECK (rating IS NULL OR status_id = 1),
    FOREIGN KEY (menu_id)         REFERENCES menu(menu_id),
    FOREIGN KEY (payment_mode_id) REFERENCES payment_mode(payment_mode_id),
    FOREIGN KEY (status_id)       REFERENCES order_status(status_id)
);

CREATE INDEX idx_orders_date   ON orders(order_date);
CREATE INDEX idx_orders_menu   ON orders(menu_id);
CREATE INDEX idx_orders_status ON orders(status_id);

-- ---------- views ----------
CREATE VIEW vw_orders_full AS
SELECT o.order_id, o.order_date, o.order_time,
       HOUR(o.order_time) AS order_hour,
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
       ROUND(AVG(o.rating), 2)                                  AS avg_rating,
       ROUND(SUM(o.quantity * (o.unit_price - i.unit_cost)), 2) AS est_profit
FROM orders o
JOIN menu      m ON m.menu_id     = o.menu_id
JOIN category  c ON c.category_id = m.category_id
JOIN inventory i ON i.menu_id     = m.menu_id
WHERE o.status_id = 1
GROUP BY m.menu_id, m.item_name, c.category_name;

-- ---------- trigger: block orders for items marked unavailable ----------
DELIMITER $$
CREATE TRIGGER trg_block_unavailable_item
BEFORE INSERT ON orders
FOR EACH ROW
BEGIN
    IF (SELECT available FROM menu WHERE menu_id = NEW.menu_id) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Item is not available on the menu';
    END IF;
END$$
DELIMITER ;

-- ---------- check: you should see 7 tables + 4 views = 11 objects ----------
SHOW FULL TABLES;
