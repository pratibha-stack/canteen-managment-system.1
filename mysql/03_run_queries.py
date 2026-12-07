"""STEP 3: run every statement in 03_queries.sql against MySQL canteen_db,
save output to mysql/query_results.txt, and verify constraints + trigger.

Run (from the mysql folder):
    python 03_run_queries.py
"""
from getpass import getpass
from pathlib import Path

import mysql.connector

HERE = Path(__file__).resolve().parent
HOST, USER, DB = "localhost", "root", "canteen_db"


def table(cols, rows):
    data = [cols] + [["" if v is None else str(v) for v in r] for r in rows]
    w = [max(len(str(r[i])) for r in data) for i in range(len(cols))]
    lines = [" | ".join(str(c).ljust(w[i]) for i, c in enumerate(r)) for r in data]
    lines.insert(1, "-+-".join("-" * x for x in w))
    return "\n".join(lines)


def parse_statements(sql_text: str):
    """Yield (label, statement) pairs from 03_queries.sql."""
    buf, label = "", ""
    for line in sql_text.splitlines():
        if line.startswith("-- Q") and not buf.strip():
            label = line[3:].strip()
        if line.startswith("--") and not buf.strip():
            continue
        buf += line + "\n"
        if line.rstrip().endswith(";"):
            stmt = buf.strip().rstrip(";").strip()
            if stmt:
                yield label, stmt
            buf = ""


con = mysql.connector.connect(
    host=HOST,
    user=USER,
    password=getpass("MySQL password: "),
    database=DB,
    autocommit=True,
)
cur = con.cursor()
out = []

for label, stmt in parse_statements((HERE / "03_queries.sql").read_text(encoding="utf-8")):
    cur.execute(stmt)
    if cur.with_rows:
        cols = [d[0] for d in cur.description]
        rows = cur.fetchall()
        out.append(f"### {label}\n" + table(cols, rows) + "\n")

# ---------- constraint / trigger tests ----------
tests = [
    ("Rating on a Cancelled order",
     "INSERT INTO orders(order_id,order_date,order_time,menu_id,quantity,unit_price,payment_mode_id,status_id,rating)"
     " VALUES ('T1','2026-12-01','10:00:00','M001',1,20,1,2,4)"),
    ("Unknown menu item (foreign key)",
     "INSERT INTO orders(order_id,order_date,order_time,menu_id,quantity,unit_price,payment_mode_id,status_id)"
     " VALUES ('T2','2026-12-01','10:00:00','M999',1,20,1,1)"),
    ("Rating = 9 (CHECK)",
     "INSERT INTO orders(order_id,order_date,order_time,menu_id,quantity,unit_price,payment_mode_id,status_id,rating)"
     " VALUES ('T3','2026-12-01','10:00:00','M001',1,20,1,1,9)"),
    ("Duplicate order_id (primary key)",
     "INSERT INTO orders(order_id,order_date,order_time,menu_id,quantity,unit_price,payment_mode_id,status_id)"
     " VALUES ('ORD00001','2026-12-01','10:00:00','M001',1,20,1,1)"),
]
out.append("### Constraint tests (every one must be REJECTED)")
for name, sql in tests:
    try:
        cur.execute(sql)
        out.append(f"FAIL  {name}: was accepted!")
    except mysql.connector.Error as e:
        out.append(f"PASS  {name}: rejected -> {e.msg}")

cur.execute("START TRANSACTION")
cur.execute("UPDATE menu SET available = 0 WHERE menu_id = 'M022'")
try:
    cur.execute(
        "INSERT INTO orders(order_id,order_date,order_time,menu_id,quantity,unit_price,payment_mode_id,status_id)"
        " VALUES ('T4','2026-12-01','10:00:00','M022',1,15,1,1)"
    )
    out.append("FAIL  Trigger: unavailable item was accepted!")
except mysql.connector.Error as e:
    out.append(f"PASS  Trigger on unavailable item: rejected -> {e.msg}")
cur.execute("ROLLBACK")

con.close()
text = "\n".join(out)
(HERE / "query_results.txt").write_text(text, encoding="utf-8")
print(text)
