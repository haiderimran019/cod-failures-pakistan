-- 01_load_raw.sql
-- Purpose : Load the Kaggle CSV into raw_orders without changing anything.
-- Input   : data/raw/Pakistan Largest Ecommerce Dataset.csv
-- Output  : raw_orders (1,048,575 rows incl. 464,051 fully empty rows)
-- Notes   : .import is a sqlite3 CLI command, not SQL. --csv handles quoted
--           fields with commas/line breaks; --skip 1 skips the header row.
--           Run from the repo root so the relative path resolves.
-- Run     : /usr/bin/sqlite3 data/cod.db < sql/01_load_raw.sql

.import --csv --skip 1 "data/raw/Pakistan Largest Ecommerce Dataset.csv" raw_orders

-- Check 1: total records must equal the step-0 Python count (1,048,575)
SELECT 'raw_total_rows' AS check_name, COUNT(*) AS value FROM raw_orders;

-- Check 2: non-empty rows must equal 584,524 (a row is "empty" if item_id
-- and status are both blank; 02_profile_raw.sql confirms this definition)
SELECT 'raw_nonempty_rows', COUNT(*) FROM raw_orders
WHERE TRIM(item_id) <> '' OR TRIM(status) <> '';
