# Canteen Management System: DBMS + EDA + FSD

```
data/      3 CSV files (source)
dbms/      schema.sql, load_data.py, queries.sql, run_queries.py, export_for_web.py, canteen.db
eda/       put Canteen_EDA_Project_50000.ipynb here (read from canteen.db)
website/   index.html, database.html, analysis.html, team.html, app.js, data/*.json
```

Data flow: CSV -> `load_data.py` -> canteen.db -> `export_for_web.py` -> website/data/*.json -> website pages.

Re-run after any change to the database:
    cd dbms && python load_data.py && python run_queries.py && python export_for_web.py

Preview locally (needed because pages fetch JSON):
    cd website && python -m http.server 8000     # open http://localhost:8000

Deploy: push the repo to GitHub, Settings -> Pages -> deploy from branch, folder /(root) or /docs.
If Pages only offers root or /docs, copy the contents of website/ into /docs (or the repo root).
