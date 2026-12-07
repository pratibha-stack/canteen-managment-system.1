"""Interactive SQLite shell for canteen.db (uses Python's SQLite 3.53+).

Usage inside VS Code terminal (from dbms/ folder):
    python sql_shell.py
    python sql_shell.py Q14
    python sql_shell.py "SELECT * FROM vw_daily_sales LIMIT 5;"

Dot commands supported:
    .tables          List tables and views
    .schema [name]   Show CREATE SQL for all objects or one table/view
    .q <Q1..Q24>     Run a named query from queries.sql (e.g. .q Q14)
    .quit / .exit    Exit the shell
"""
import re
import sqlite3
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
DB = HERE / "canteen.db"
QUERIES_FILE = HERE / "queries.sql"


def format_table(cols, rows):
    if not cols:
        return ""
    data = [cols] + [["" if v is None else str(v) for v in r] for r in rows]
    widths = [max(len(str(row[i])) for row in data) for i in range(len(cols))]
    lines = [" | ".join(str(val).ljust(widths[i]) for i, val in enumerate(row)) for row in data]
    lines.insert(1, "-+-".join("-" * w for w in widths))
    return "\n".join(lines)


def load_named_queries() -> dict[str, tuple[str, str]]:
    """Parse -- Q<n>. <title> statements from queries.sql."""
    queries: dict[str, tuple[str, str]] = {}
    buf, qid, title = "", "", ""
    for line in QUERIES_FILE.read_text(encoding="utf-8").splitlines():
        m = re.match(r"^--\s+(Q\d+)\.\s*(.+)$", line)
        if m and not buf.strip():
            qid, title = m.group(1).upper(), m.group(2).strip()
            continue
        if line.startswith("--") and not buf.strip():
            continue
        buf += line + "\n"
        if sqlite3.complete_statement(buf):
            stmt = buf.strip()
            if qid and stmt and not stmt.upper().startswith(("BEGIN", "ROLLBACK")):
                queries[qid] = (title, stmt)
                qid, title = "", ""
            buf = ""
    return queries


def run_named_query(con: sqlite3.Connection, qid: str):
    queries = load_named_queries()
    key = qid.upper()
    if key not in queries:
        print(f"Unknown query '{qid}'. Available: {', '.join(queries.keys())}")
        return
    title, sql = queries[key]
    print(f"### {key}. {title}")
    if key in {"Q21", "Q22", "Q23", "Q24"}:
        print("(Note: Q21-Q24 are DML demos; run `python run_queries.py` to execute them inside ROLLBACK.)")
        return
    run_statement(con, sql)


def run_statement(con: sqlite3.Connection, sql: str):
    stripped = sql.strip()
    if not stripped:
        return
    if stripped.startswith(".q "):
        run_named_query(con, stripped.split(maxsplit=1)[1].strip())
        return
    if stripped == ".tables":
        cur = con.execute(
            "SELECT type, name FROM sqlite_master "
            "WHERE type IN ('table', 'view') AND name NOT LIKE 'sqlite_%' "
            "ORDER BY type, name"
        )
        print(format_table(["type", "name"], cur.fetchall()))
        return
    if stripped.startswith(".schema"):
        parts = stripped.split(maxsplit=1)
        if len(parts) == 2:
            cur = con.execute("SELECT sql FROM sqlite_master WHERE name = ?", (parts[1],))
        else:
            cur = con.execute(
                "SELECT sql FROM sqlite_master WHERE sql IS NOT NULL AND name NOT LIKE 'sqlite_%'"
            )
        for (ddl,) in cur.fetchall():
            print(ddl + ";\n")
        return

    cur = con.execute(stripped)
    if cur.description:
        cols = [d[0] for d in cur.description]
        rows = cur.fetchall()
        print(format_table(cols, rows))
        print(f"({len(rows)} row{'s' if len(rows) != 1 else ''})")
    else:
        con.commit()
        print(f"OK (rows affected: {cur.rowcount})")


def main():
    con = sqlite3.connect(DB)
    con.execute("PRAGMA foreign_keys = ON")

    if len(sys.argv) > 1:
        arg = " ".join(sys.argv[1:]).strip()
        if re.fullmatch(r"Q\d+", arg, re.IGNORECASE):
            run_named_query(con, arg)
        else:
            run_statement(con, arg)
        con.close()
        return

    print(f"Connected to {DB.name} (SQLite {sqlite3.sqlite_version}). Type SQL ending with ';' or .q Q14 / .tables / .schema / .quit")
    buf = ""
    while True:
        try:
            prompt = "sqlite> " if not buf else "   ...> "
            line = input(prompt)
        except (EOFError, KeyboardInterrupt):
            print()
            break

        cmd = line.strip()
        if not buf and cmd in (".quit", ".exit", "exit", "quit"):
            break
        if not buf and cmd.startswith("."):
            try:
                run_statement(con, cmd)
            except sqlite3.Error as e:
                print(f"Error: {e}")
            continue

        buf += line + "\n"
        if sqlite3.complete_statement(buf):
            try:
                run_statement(con, buf)
            except sqlite3.Error as e:
                print(f"Error: {e}")
            buf = ""

    con.close()


if __name__ == "__main__":
    main()
