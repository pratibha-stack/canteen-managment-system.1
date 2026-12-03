# DBMS part: Canteen Management System

## Run it
```
canteen-project/
├── data/   menu.csv, inventory_50000.csv, canteen_orders_50000.csv
└── dbms/   schema.sql, load_data.py, queries.sql, run_queries.py, er_diagram.mmd
```
```
cd dbms
python load_data.py      # builds canteen.db (50,000 orders) and checks totals
python run_queries.py    # runs all 24 queries + constraint tests -> query_results.txt
sqlite3 canteen.db       # optional: explore interactively (.tables, .schema, SELECT ...)
```
Needs only Python + pandas (SQLite ships with Python). Use "DB Browser for SQLite" if you want a GUI for screenshots.

## ER diagram
Paste `er_diagram.mmd` into https://mermaid.live and export PNG/SVG for your report and website.

## Normalisation (write this in your report)
The three CSVs are flat files. The schema separates them into 7 tables.

| Problem in the CSVs | Normal form | Fix |
|---|---|---|
| Orders stored `Food_Item` + `Category` as text; Category depends on the item, not on the order (Order_ID → Food_Item → Category) | 3NF (transitive dependency) | Orders keep only `menu_id`; item name and category live in `menu` |
| Inventory repeated `item_name` and `category` | 3NF | Removed; reached through `menu_id` |
| `supplier`, `Payment_Mode`, `Order_Status` repeated as text | 3NF / no redundancy | Lookup tables `supplier`, `payment_mode`, `order_status` |
| `stock_status` is derived from closing_stock vs reorder_level | no derived data | View `vw_stock_status` |
| `Total_Amount` = Quantity × Price | no derived data | Generated column in `orders` |
| `unit_price` kept in `orders` on purpose | design choice | It is the price at time of sale; menu prices can change later, history must not. (In this data it equals the menu price in all 50,000 rows.) |

1NF: all values atomic, every table has a primary key. 2NF: all primary keys are single columns, so no partial dependencies.

## Integrity rules enforced by the database
PK/FK on every relationship, `CHECK` on price, quantity (1-10), rating (1-5) and stock arithmetic (closing = opening - sold - wastage), `UNIQUE(menu_id, stock_date)`, a rule that **only Completed orders can have a rating** (found in the data), and a trigger that blocks orders for unavailable items. `run_queries.py` proves each one rejects bad data.

## Objects created
- 7 tables, 3 indexes, 1 trigger
- 4 views: `vw_orders_full`, `vw_daily_sales`, `vw_stock_status`, `vw_item_performance`

## Queries (queries.sql)
| Group | Queries | Concepts |
|---|---|---|
| A. Basic | Q1-Q3 | aggregates, JOIN, WHERE, ORDER BY, LIMIT |
| B. Sales | Q4-Q9 | multi-table JOIN, GROUP BY, conditional aggregation, date/time functions |
| C. Ratings | Q10-Q11 | HAVING, scalar subquery |
| D. Inventory | Q12-Q15 | views, supplier summary, profit and wastage cost |
| E. Advanced | Q16-Q20 | window functions (RANK, moving AVG, LAG), CTEs, ROW_NUMBER |
| F. DML | Q21-Q24 | INSERT, UPDATE, DELETE, generated column, trigger (inside a rolled-back transaction) |

## If your course requires MySQL
Only small changes are needed:
- `TEXT PRIMARY KEY` / `UNIQUE TEXT` → `VARCHAR(20)` / `VARCHAR(50)`; `INTEGER PRIMARY KEY` → `INT AUTO_INCREMENT PRIMARY KEY`
- `GENERATED ALWAYS AS (...) STORED` works in MySQL 5.7+; `CHECK` is enforced from 8.0.16; window functions and CTEs need 8.0+
- `substr(x,1,7)` → `SUBSTRING(x,1,7)`; `strftime('%w', d)` → `DAYOFWEEK(d)-1`
- Trigger body: `SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = '...'` instead of `RAISE(ABORT, ...)`
- `SUM(status_id = 1)` works as-is
Ask me and I'll convert the files for you.

## Findings worth noting
- All 50,000 order prices match the menu; all item names map to a menu_id; no duplicates or missing values.
- The inventory file is a single-day snapshot (2026-11-30, 25 items), so inventory queries describe that day only; the profit query applies that day's unit_cost to all sales.
- Orders cover Mon-Sat only (no Sunday), which is why Q19 has six weekdays.
