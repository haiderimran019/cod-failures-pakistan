# Cleaning log

One row per change. If it altered row counts, record before and after.

| # | Step | Why | SQL file | Rows before | Rows after | Checked how |
|---|---|---|---|---|---|---|
| 0 | Inspect the CSV file before loading (no changes made) | Know what the loader will meet | none (file inspection) | 1,048,575 records | n/a | Python `csv` parser + `wc`, `shasum`; see "Step 0 facts" below |
| 1 | Load raw CSV unchanged | Keep an untouched copy | 01_load_raw.sql | | | |
| 2 | | | | | | |

## Step 0 facts (raw file, 2026-12-17)
- File: `Pakistan Largest Ecommerce Dataset.csv`, 106,513,675 bytes
- SHA-256: `aa1344e8dde4f2ea9038eaafeaf908acbb54e6eee7783837d567be093bdd528e` (re-check this if you re-download)
- Encoding: UTF-8, no BOM
- 1,048,588 text lines, but 1,048,575 CSV records + 1 header row. The 12 extra lines come from line breaks inside 11 quoted `sku` values (e.g. `peekaboo_Smurfs-Grey\nBlue-2-4 years`)
- **584,524 data rows** (lines 2–584,525), then **464,051 fully empty rows** (`,,,,,…`) to the end of the file. That is the Excel 1,048,576-row limit, so the file was likely saved from Excel. No data appears after the first empty row
- 26 columns: 21 named + **5 unnamed trailing columns that are empty in every row**
- One header has spaces around it: `" MV "`
- Values seen in row 2 worth checking in profiling: `\N` (MySQL-style null) in `sales_commission_code`, `#REF!` (Excel error) in `BI Status`, `MV` stored as text with thousands separator (`" 1,950 "`), US-style dates (`7/1/2016`)

**To handle in your SQL:** skip or delete empty rows; drop or ignore the 5 unnamed columns; treat `\N` and `#REF!` as nulls/flags; parse dates and numbers explicitly. Note: the brief says "about 500k orders", but the file has 584,524 *rows*. Whether a row is an order or an item is still to be checked (`increment_id`).

**Tooling note:** two `sqlite3` binaries are on PATH. `sqlite3` resolves to the Android SDK copy (3.50.6), and `/usr/bin/sqlite3` is 3.54.0. Either supports `.import --csv`, but use one consistently.

## Decisions to record
- Which `status` values count as cancelled / failed / successful, and why
- Which payment methods count as COD vs prepaid
- Order vs order-item unit
- How duplicates, nulls and bad dates were handled
- Rows dropped, with the reason and count
