-- 00_create_schema.sql
-- Purpose : Create the raw landing table. Every column is TEXT so the CSV loads
--           exactly as-is; types are fixed later in 03_clean_orders.sql.
-- Input   : none
-- Output  : raw_orders (empty)
-- Notes   : Column names are the CSV headers in snake_case. The CSV has 5 unnamed,
--           always-empty trailing columns (see docs/cleaning_log.md step 0); they
--           are kept here as unnamed_1..5 so the import lines up column-for-column.
-- Run     : /usr/bin/sqlite3 data/cod.db < sql/00_create_schema.sql

DROP TABLE IF EXISTS raw_orders;

CREATE TABLE raw_orders (
    item_id               TEXT,
    status                TEXT,
    created_at            TEXT,
    sku                   TEXT,
    price                 TEXT,
    qty_ordered           TEXT,
    grand_total           TEXT,
    increment_id          TEXT,   -- order number (one order can have many items)
    category_name_1       TEXT,
    sales_commission_code TEXT,
    discount_amount       TEXT,
    payment_method        TEXT,
    working_date          TEXT,
    bi_status             TEXT,
    mv                    TEXT,   -- header was " MV " (spaces) in the CSV
    year                  TEXT,
    month                 TEXT,
    customer_since        TEXT,
    m_y                   TEXT,
    fy                    TEXT,
    customer_id           TEXT,
    unnamed_1             TEXT,
    unnamed_2             TEXT,
    unnamed_3             TEXT,
    unnamed_4             TEXT,
    unnamed_5             TEXT
);
