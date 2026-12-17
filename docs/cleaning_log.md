# Cleaning log

One row per change. If it altered row counts, record before and after.

| # | Step | Why | SQL file | Rows before | Rows after | Checked how |
|---|---|---|---|---|---|---|
| 0 | Inspect the CSV file before loading (no changes made) | Know what the loader will meet | none (file inspection) | 1,048,575 records | n/a | Python `csv` parser + `wc`, `shasum`; see "Step 0 facts" below |
| 1 | Load raw CSV unchanged (all TEXT) | Keep an untouched copy | 00, 01 | 1,048,575 CSV records | 1,048,575 | Count = Python count; non-empty = 584,524 |
| 2 | Profile every column | Base cleaning rules on evidence | 02_profile_raw.sql | 584,524 | 584,524 | Results quoted in comments of 02 |
| C1 | Drop fully empty rows | Excel padding, no data | 03 | 1,048,575 | 584,524 | No data row after first empty row (step 0) |
| C2 | `created_at` M/D/YYYY → ISO date | Sortable, date functions work | 03 | 584,524 | 584,524 | V8: 0 invalid dates; range 2016-07-01..2018-08-28 |
| C2a | Keep order id as TEXT | 6 ids have `-1` suffix; INTEGER cast merged them into originals (408,776 vs 408,782) | 03 | — | — | V2: 408,782 = 408,782 |
| C2b | `customer_id` `#N/A` → NULL | Excel error in 11 rows (9 orders) | 03 | 11 rows | NULL | 9 orders excluded from Q4 only |
| C3 | Status blank / `\N` → `unknown` | 19 rows have no status | 03 | 19 rows | outcome `Other` | V6 |
| C4 | Category blank / `\N` → `Unknown` | 8,014 rows | 03 | 8,014 | `Unknown` | Shown as its own category |
| C5 | Payment method → group (COD / Prepaid online / Prepaid voucher / Internal) | Compare like with like | 03 `payment_map` | 18 methods | 4 groups | V7: 0 unmapped |
| C6 | Status → outcome (Delivered / Cancelled / Returned-refunded / Open / Other) | Collapse 17 statuses | 03 `status_map` | 17 statuses | 5 outcomes | V11: all Cancelled = bi_status Gross |
| C7 | `item_value = price × qty` | Main value measure | 03 | — | — | Equals MV column in 100% of rows (P8); V5 total preserved |
| C8 | `grand_total` renamed `order_grand_total`, never summed across items | It is the order total repeated per item (P7) | 03 | — | — | Used once per order via MAX() |
| C9 | `sales_commission_code` `\N` → NULL | MySQL null marker | 03 | 339,001 | NULL | not used in analysis |
| C10 | `bi_status` `#REF!` → NULL | 1 Excel error | 03 | 1 | NULL | not used in analysis |
| C11 | Drop redundant columns (working_date, mv, year, month, m_y, customer_since, unnamed_1..5) | Duplicates of other columns or empty | 03 | 26 cols | 15 cols | P8, P10 |
| C12 | Aggregate items → orders | Rates are per order | 03 | 584,524 items | 408,782 orders | P6: status/payment/customer constant within every order; V1–V5 |
| 4 | Validate raw vs clean | Nothing lost or double-counted | 04_validate_clean.sql | — | — | 11/11 PASS |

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

## Key decisions
- **Unit = order.** 584,524 rows are items in 408,782 orders. Every rate is per order.
- **Date window is Jul 2016 – Aug 2018**, not Mar 2016 as first assumed.
- **Rows dropped:** only the 464,051 empty padding rows. No data rows were removed.
- **"Canceled" is not comparable across payment types.** For prepaid-online orders, 54.4% of
  canceled orders are followed within a day by a same-customer, same-SKU order (vs 22.6% after a
  delivered prepaid order), so most prepaid "cancellations" are failed or abandoned checkout payments.
  The like-for-like failure measure is therefore *returned/refunded after dispatch*. See 05_q1.
- **Internal** payment methods (store credit, write-offs; 5,272 orders) are excluded from COD vs prepaid comparisons.
