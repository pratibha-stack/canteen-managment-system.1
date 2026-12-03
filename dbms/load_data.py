"""Load the three CSV files into canteen.db.

Folder layout expected:
    canteen-project/data/   menu.csv, inventory_50000.csv, canteen_orders_50000.csv
    canteen-project/dbms/   schema.sql, load_data.py

Run:  python load_data.py
"""
import sqlite3
from pathlib import Path

import pandas as pd

HERE = Path(__file__).resolve().parent
DATA = HERE.parent / "data"
DB = HERE / "canteen.db"

menu = pd.read_csv(DATA / "menu.csv")
inv = pd.read_csv(DATA / "inventory_50000.csv")
ords = pd.read_csv(DATA / "canteen_orders_50000.csv")

if DB.exists():
    DB.unlink()
con = sqlite3.connect(DB)
con.executescript((HERE / "schema.sql").read_text())
cur = con.cursor()

# --- lookup tables built from the data ---
cur.executemany("INSERT INTO category(category_name) VALUES (?)",
                [(c,) for c in sorted(menu["category"].unique())])
cur.executemany("INSERT INTO supplier(supplier_name) VALUES (?)",
                [(s,) for s in sorted(inv["supplier"].unique())])

cat_id = dict(cur.execute("SELECT category_name, category_id FROM category"))
sup_id = dict(cur.execute("SELECT supplier_name, supplier_id FROM supplier"))
pay_id = dict(cur.execute("SELECT mode_name, payment_mode_id FROM payment_mode"))
st_id = dict(cur.execute("SELECT status_name, status_id FROM order_status"))
yn = {"Yes": 1, "No": 0}

# --- menu ---
cur.executemany(
    "INSERT INTO menu VALUES (?,?,?,?,?,?)",
    [(r.menu_id, r.item_name, cat_id[r.category], float(r.price),
      yn[r.is_veg], yn[r.available]) for r in menu.itertuples()])

# --- inventory ---
cur.executemany(
    "INSERT INTO inventory VALUES (?,?,?,?,?,?,?,?,?,?)",
    [(r.inventory_id, r.menu_id, sup_id[r.supplier], r.stock_date,
      int(r.opening_stock), int(r.quantity_sold), int(r.wastage),
      int(r.closing_stock), int(r.reorder_level), float(r.unit_cost))
     for r in inv.itertuples()])

# --- orders: map Food_Item -> menu_id (total_amount is a generated column) ---
name_to_id = dict(zip(menu["item_name"], menu["menu_id"]))
rows = [(r.Order_ID, r.Order_Date, r.Order_Time, name_to_id[r.Food_Item],
         int(r.Quantity), float(r.Price), pay_id[r.Payment_Mode],
         st_id[r.Order_Status], None if pd.isna(r.Rating) else int(r.Rating))
        for r in ords.itertuples()]
cur.executemany(
    "INSERT INTO orders(order_id, order_date, order_time, menu_id, quantity, "
    "unit_price, payment_mode_id, status_id, rating) VALUES (?,?,?,?,?,?,?,?,?)",
    rows)
con.commit()

print("Rows loaded")
for t in ["category", "supplier", "payment_mode", "order_status",
          "menu", "inventory", "orders"]:
    print(f"  {t:14s}", con.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0])

# integrity check: database totals must equal the CSV
db_total = con.execute("SELECT SUM(total_amount) FROM orders").fetchone()[0]
assert abs(db_total - ords["Total_Amount"].sum()) < 1e-6, "Total mismatch!"
print("Integrity OK: total_amount matches the CSV (Rs", f"{db_total:,.0f})")
con.close()
