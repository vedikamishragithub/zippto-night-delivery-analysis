# Zippto Night Owl

**Finding:** night orders lose ₹21.52 each; day orders earn ₹97.17. Free delivery's order lift faded to zero by week 8.

- Report and CFO memo: `report.pdf`
- Dashboard: `app.py` (Streamlit; run `streamlit run app.py`)
- SQL: `sql/` (MySQL 8 syntax, tested on MariaDB). Notebooks: `notebooks/` (start with `full_analysis.ipynb`)

## Reproduce
Put the competition data files in `data/`, run `sql/01_load_and_clean.sql` with `--local-infile=1`, then `02` and `03`. Set `ZIPPTO_DB` and run the notebook from `notebooks/`.

`app_data.csv.gz` is an order-level extract used by the dashboard, with customer IDs replaced by numbers.
