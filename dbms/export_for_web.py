"""Export DBMS results to JSON files that the static website reads.
Run after load_data.py:   python export_for_web.py
Output: ../website/data/*.json  (+ er.mmd)
"""
import json, shutil, sqlite3
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "website" / "data"
OUT.mkdir(parents=True, exist_ok=True)
con = sqlite3.connect(HERE / "canteen.db")
con.row_factory = sqlite3.Row


def q(sql):
    return [dict(r) for r in con.execute(sql)]


def dump(name, obj):
    (OUT / f"{name}.json").write_text(json.dumps(obj, indent=1))


DONE = "WHERE status_id = 1"
dump("kpis", q(f"""SELECT COUNT(*) total_orders, SUM(status_id=1) completed,
    SUM(status_id=2) cancelled, SUM(status_id=3) pending,
    SUM(CASE WHEN status_id=1 THEN total_amount END) revenue,
    ROUND(AVG(CASE WHEN status_id=1 THEN total_amount END),2) avg_order,
    ROUND(AVG(rating),2) avg_rating FROM orders""")[0])
dump("monthly", q(f"SELECT substr(order_date,1,7) month, SUM(total_amount) revenue FROM orders {DONE} GROUP BY month ORDER BY month"))
dump("hourly", q(f"SELECT CAST(substr(order_time,1,2) AS INT) hour, COUNT(*) orders FROM orders {DONE} GROUP BY hour ORDER BY hour"))
dump("category", q("""SELECT c.category_name name, SUM(o.total_amount) revenue FROM orders o
    JOIN menu m ON m.menu_id=o.menu_id JOIN category c ON c.category_id=m.category_id
    WHERE o.status_id=1 GROUP BY c.category_name ORDER BY revenue DESC"""))
dump("payment", q("""SELECT pm.mode_name name, COUNT(*) orders FROM orders o
    JOIN payment_mode pm ON pm.payment_mode_id=o.payment_mode_id
    WHERE o.status_id=1 GROUP BY pm.mode_name ORDER BY orders DESC"""))
dump("top_items", q("""SELECT m.item_name name, SUM(o.total_amount) revenue, SUM(o.quantity) units
    FROM orders o JOIN menu m ON m.menu_id=o.menu_id WHERE o.status_id=1
    GROUP BY m.menu_id ORDER BY revenue DESC LIMIT 10"""))
dump("ratings", q("SELECT rating, COUNT(*) n FROM orders WHERE rating IS NOT NULL GROUP BY rating ORDER BY rating"))
dump("weekday", q("""SELECT strftime('%w', order_date) d, ROUND(AVG(revenue)) revenue
    FROM vw_daily_sales GROUP BY d ORDER BY d"""))
dump("status", q("SELECT s.status_name name, COUNT(*) orders FROM orders o JOIN order_status s ON s.status_id=o.status_id GROUP BY s.status_name"))
dump("menu", q("""SELECT m.menu_id, m.item_name, c.category_name category, m.price,
    CASE m.is_veg WHEN 1 THEN 'Veg' ELSE 'Non-veg' END type,
    CASE m.available WHEN 1 THEN 'Yes' ELSE 'No' END available
    FROM menu m JOIN category c ON c.category_id=m.category_id ORDER BY m.menu_id"""))
dump("inventory", q("""SELECT item_name, category_name category, closing_stock, reorder_level,
    supplier_name supplier, stock_status status FROM vw_stock_status ORDER BY item_name"""))

# --- every query in queries.sql (Q1-Q20) with its first rows of output ---
queries, buf, label = [], "", ""
for line in (HERE / "queries.sql").read_text().splitlines():
    if line.strip() == "BEGIN;":
        break
    if line.startswith("-- Q") and not buf.strip():
        label = line[3:].strip()
    if line.startswith("--") and not buf.strip():
        continue
    buf += line + "\n"
    if sqlite3.complete_statement(buf):
        cur = con.execute(buf)
        queries.append({"title": label, "sql": buf.strip(),
                        "cols": [d[0] for d in cur.description],
                        "rows": [list(r) for r in cur.fetchmany(12)]})
        buf = ""
dump("queries", queries)
shutil.copy(HERE / "er_diagram.mmd", OUT / "er.mmd")
print("Exported", len(list(OUT.iterdir())), "files to", OUT)
