"""STEP 1 (from VS Code): execute 01_create_database.sql against MySQL.

Run (from the mysql folder):
    python 01_setup_database.py
"""
from getpass import getpass
from pathlib import Path
import re

import mysql.connector

HERE = Path(__file__).resolve().parent
HOST, USER = "localhost", "root"
sql_text = (HERE / "01_create_database.sql").read_text(encoding="utf-8")


def split_mysql_script(script: str) -> list[str]:
    """Split a MySQL script that may contain DELIMITER blocks into statements."""
    statements: list[str] = []
    delimiter = ";"
    buf: list[str] = []

    for raw_line in script.splitlines():
        stripped = raw_line.strip()
        if not stripped or stripped.startswith("--"):
            continue
        delim_match = re.match(r"^DELIMITER\s+(\S+)$", stripped, re.IGNORECASE)
        if delim_match:
            delimiter = delim_match.group(1)
            continue

        buf.append(raw_line)
        joined = "\n".join(buf)
        if joined.rstrip().endswith(delimiter):
            stmt = joined.rstrip()[:-len(delimiter)].strip()
            if stmt:
                statements.append(stmt)
            buf = []

    leftover = "\n".join(buf).strip()
    if leftover:
        statements.append(leftover)
    return statements


con = mysql.connector.connect(host=HOST, user=USER, password=getpass("MySQL password: "))
cur = con.cursor()

for stmt in split_mysql_script(sql_text):
    cur.execute(stmt)
    if cur.with_rows:
        rows = cur.fetchall()
        print("Objects in canteen_db:")
        for r in rows:
            print(" ", " | ".join(str(x) for x in r))

con.commit()
con.close()
print("Step 1 complete: canteen_db schema created successfully.")
