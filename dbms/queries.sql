-- =====================================================================
-- Canteen Management System : SQL queries (run against canteen.db)
-- Sales figures use COMPLETED orders only (status_id = 1), same as the EDA.
-- =====================================================================

-- ---------------------------- A. BASIC ------------------------------

-- Q1. Overall KPIs
SELECT COUNT(*)                                   AS total_orders,
       SUM(status_id = 1)                         AS completed_orders,
       SUM(CASE WHEN status_id = 1 THEN total_amount END) AS total_revenue,
       ROUND(AVG(CASE WHEN status_id = 1 THEN total_amount END), 2) AS avg_order_value,
       ROUND(AVG(rating), 2)                      AS avg_rating
FROM orders;

-- Q2. Orders by status, with percentage share
SELECT s.status_name,
       COUNT(*) AS orders,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM orders), 1) AS pct
FROM orders o JOIN order_status s ON s.status_id = o.status_id
GROUP BY s.status_name
ORDER BY orders DESC;

-- Q3. Menu with category (JOIN), vegetarian items only
SELECT m.menu_id, m.item_name, c.category_name, m.price
FROM menu m JOIN category c ON c.category_id = m.category_id
WHERE m.is_veg = 1
ORDER BY c.category_name, m.price DESC
LIMIT 10;

-- ------------------------ B. SALES ANALYSIS -------------------------

-- Q4. Top 10 items by revenue
SELECT m.item_name, c.category_name,
       SUM(o.quantity)     AS units_sold,
       SUM(o.total_amount) AS revenue
FROM orders o
JOIN menu m     ON m.menu_id     = o.menu_id
JOIN category c ON c.category_id = m.category_id
WHERE o.status_id = 1
GROUP BY m.menu_id
ORDER BY revenue DESC
LIMIT 10;

-- Q5. Category-wise revenue, units and average rating
SELECT c.category_name,
       COUNT(*)                    AS orders,
       SUM(o.quantity)             AS units,
       SUM(o.total_amount)         AS revenue,
       ROUND(AVG(o.rating), 2)     AS avg_rating
FROM orders o
JOIN menu m     ON m.menu_id     = o.menu_id
JOIN category c ON c.category_id = m.category_id
WHERE o.status_id = 1
GROUP BY c.category_name
ORDER BY revenue DESC;

-- Q6. Monthly revenue
SELECT substr(order_date, 1, 7) AS month,
       COUNT(*)                 AS completed_orders,
       SUM(total_amount)        AS revenue
FROM orders
WHERE status_id = 1
GROUP BY month
ORDER BY month;

-- Q7. Peak hours: orders and revenue per hour of the day
SELECT CAST(substr(order_time, 1, 2) AS INTEGER) AS hour,
       COUNT(*)          AS orders,
       SUM(total_amount) AS revenue
FROM orders
WHERE status_id = 1
GROUP BY hour
ORDER BY orders DESC;

-- Q8. Revenue by payment mode
SELECT pm.mode_name,
       COUNT(*)                        AS orders,
       SUM(o.total_amount)             AS revenue,
       ROUND(AVG(o.total_amount), 2)   AS avg_bill
FROM orders o JOIN payment_mode pm ON pm.payment_mode_id = o.payment_mode_id
WHERE o.status_id = 1
GROUP BY pm.mode_name
ORDER BY orders DESC;

-- Q9. Cancellation rate by category (GROUP BY + conditional aggregation)
SELECT c.category_name,
       COUNT(*)                                          AS orders,
       SUM(o.status_id = 2)                              AS cancelled,
       ROUND(100.0 * SUM(o.status_id = 2) / COUNT(*), 2) AS cancel_pct
FROM orders o
JOIN menu m     ON m.menu_id     = o.menu_id
JOIN category c ON c.category_id = m.category_id
GROUP BY c.category_name
ORDER BY cancel_pct DESC;

-- ----------------- C. RATINGS (HAVING, SUBQUERY) --------------------

-- Q10. Best rated items with at least 100 reviews (HAVING)
SELECT m.item_name,
       COUNT(o.rating)         AS reviews,
       ROUND(AVG(o.rating), 2) AS avg_rating
FROM orders o JOIN menu m ON m.menu_id = o.menu_id
GROUP BY m.menu_id
HAVING COUNT(o.rating) >= 100
ORDER BY avg_rating DESC
LIMIT 5;

-- Q11. Items rated below the overall average rating (subquery)
SELECT m.item_name, ROUND(AVG(o.rating), 3) AS avg_rating
FROM orders o JOIN menu m ON m.menu_id = o.menu_id
GROUP BY m.menu_id
HAVING AVG(o.rating) < (SELECT AVG(rating) FROM orders)
ORDER BY avg_rating;

-- ------------------- D. INVENTORY (JOIN, VIEW) ----------------------

-- Q12. Items that need reordering, with supplier (uses view)
SELECT item_name, category_name, closing_stock, reorder_level, supplier_name
FROM vw_stock_status
WHERE stock_status = 'Reorder'
ORDER BY closing_stock;

-- Q13. Supplier-wise summary of items to reorder
SELECT supplier_name,
       COUNT(*)                      AS items,
       SUM(stock_status = 'Reorder') AS need_reorder
FROM vw_stock_status
GROUP BY supplier_name
ORDER BY need_reorder DESC;

-- Q14. Estimated profit per item = (price - unit_cost) x units sold (uses view)
SELECT item_name, category_name, units_sold, revenue, est_profit,
       ROUND(100.0 * est_profit / revenue, 1) AS margin_pct
FROM vw_item_performance
ORDER BY est_profit DESC
LIMIT 10;

-- Q15. Wastage cost per item (what the canteen lost on the stock-date)
SELECT m.item_name, i.wastage, ROUND(i.wastage * i.unit_cost, 2) AS wastage_cost
FROM inventory i JOIN menu m ON m.menu_id = i.menu_id
WHERE i.wastage > 0
ORDER BY wastage_cost DESC;

-- ------------- E. ADVANCED (WINDOW FUNCTIONS, CTE) ------------------

-- Q16. Rank items inside each category by revenue (window function)
SELECT category_name, item_name, revenue,
       RANK() OVER (PARTITION BY category_name ORDER BY revenue DESC) AS rank_in_category
FROM vw_item_performance
ORDER BY category_name, rank_in_category;

-- Q17. Daily revenue with 7-day moving average (window function on a view)
SELECT order_date, revenue,
       ROUND(AVG(revenue) OVER (ORDER BY order_date
             ROWS BETWEEN 6 PRECEDING AND CURRENT ROW), 0) AS moving_avg_7d
FROM vw_daily_sales
ORDER BY order_date
LIMIT 10;

-- Q18. Month-on-month revenue growth (CTE + LAG)
WITH monthly AS (
    SELECT substr(order_date, 1, 7) AS month, SUM(total_amount) AS revenue
    FROM orders WHERE status_id = 1 GROUP BY month
)
SELECT month, revenue,
       ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month))
             / LAG(revenue) OVER (ORDER BY month), 1) AS growth_pct
FROM monthly
ORDER BY month;

-- Q19. Busiest weekday: average revenue per day of week (0 = Sunday)
SELECT CASE strftime('%w', order_date)
            WHEN '0' THEN 'Sunday'    WHEN '1' THEN 'Monday'
            WHEN '2' THEN 'Tuesday'   WHEN '3' THEN 'Wednesday'
            WHEN '4' THEN 'Thursday'  WHEN '5' THEN 'Friday'
            ELSE 'Saturday' END AS weekday,
       ROUND(AVG(revenue), 0) AS avg_daily_revenue
FROM vw_daily_sales
GROUP BY strftime('%w', order_date)
ORDER BY avg_daily_revenue DESC;

-- Q20. Best-selling item in each time slot (CTE + window)
WITH slot_sales AS (
    SELECT CASE WHEN h < 11 THEN 'Breakfast (8-11)'
                WHEN h < 15 THEN 'Lunch (11-15)'
                ELSE 'Evening (15-18)' END AS time_slot,
           item_name, SUM(quantity) AS units
    FROM (SELECT CAST(substr(order_time,1,2) AS INTEGER) AS h, m.item_name, o.quantity
          FROM orders o JOIN menu m ON m.menu_id = o.menu_id
          WHERE o.status_id = 1)
    GROUP BY time_slot, item_name
), ranked AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY time_slot ORDER BY units DESC) AS rn
    FROM slot_sales
)
SELECT time_slot, item_name, units FROM ranked WHERE rn = 1;

-- ------------- F. DML, TRIGGER and CONSTRAINT DEMOS -----------------
-- Everything below is rolled back, so the database stays unchanged.
BEGIN;

-- Q21. Insert a new order (total_amount is calculated automatically)
INSERT INTO orders(order_id, order_date, order_time, menu_id, quantity, unit_price,
                   payment_mode_id, status_id, rating)
VALUES ('ORD99999', '2026-12-01', '12:30:00', 'M007', 2, 110, 2, 1, 5);
SELECT order_id, quantity, unit_price, total_amount FROM orders WHERE order_id = 'ORD99999';

-- Q22. Update: mark a menu item unavailable
UPDATE menu SET available = 0 WHERE menu_id = 'M022';
SELECT menu_id, item_name, available FROM menu WHERE menu_id = 'M022';

-- Q23. Trigger demo: ordering that unavailable item now fails with an error
-- (uncomment to see: "Item is not available on the menu")
-- INSERT INTO orders(order_id, order_date, order_time, menu_id, quantity, unit_price,
--                    payment_mode_id, status_id) VALUES ('ORD99998','2026-12-01','12:31:00','M022',1,15,1,1);

-- Q24. Delete the test order
DELETE FROM orders WHERE order_id = 'ORD99999';
SELECT COUNT(*) AS orders_after_delete FROM orders;

ROLLBACK;
