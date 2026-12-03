"""Run every statement in queries.sql and save the output to query_results.txt,
then test that the constraints and the trigger really reject bad data.

Run:  python run_queries.py
"""
import sqlite3
from pathlib import Path

HERE = Path(__file__).resolve().parent
con = sqlite3.connect(HERE / "canteen.db", isolation_level=None)  # manual BEGIN/ROLLBACK
con.execute("PRAGMA foreign_keys = ON")

out = []


def table(cols, rows):
    data = [cols] + [["" if v is None else str(v) for v in r] for r in rows]
    w = [max(len(str(r[i])) for r in data) for i in range(len(cols))]
    lines = [" | ".join(str(c).ljust(w[i]) for i, c in enumerate(r)) for r in data]
    lines.insert(1, "-+-".join("-" * x for x in w))
    return "\n".join(lines)


buf, label = "", ""
for line in (HERE / "queries.sql").read_text().splitlines():
    if line.startswith("-- Q") and not buf.strip():
        label = line[3:].strip()
    if line.startswith("--") and not buf.strip():
        continue
    buf += line + "\n"
    if sqlite3.complete_statement(buf):
        cur = con.execute(buf)
        if cur.description:
            out.append(f"### {label}\n" + table([d[0] for d in cur.description], cur.fetchall()) + "\n")
        buf = ""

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
        con.execute(sql)
        out.append(f"FAIL  {name}: was accepted!")
    except sqlite3.Error as e:
        out.append(f"PASS  {name}: rejected -> {e}")

con.execute("BEGIN")
con.execute("UPDATE menu SET available = 0 WHERE menu_id = 'M022'")
try:
    con.execute("INSERT INTO orders(order_id,order_date,order_time,menu_id,quantity,unit_price,payment_mode_id,status_id)"
                " VALUES ('T4','2026-12-01','10:00:00','M022',1,15,1,1)")
    out.append("FAIL  Trigger: unavailable item was accepted!")
except sqlite3.Error as e:
    out.append(f"PASS  Trigger on unavailable item: rejected -> {e}")
con.execute("ROLLBACK")

text = "\n".join(out)
(HERE / "query_results.txt").write_text(text)
print(text)
