-- 02_profile_raw.sql
-- Purpose : Profile raw_orders before cleaning. Every cleaning rule in
--           03_clean_orders.sql traces back to a result here.
-- Input   : raw_orders
-- Output  : result sets only (no tables changed)
-- Run     : /usr/bin/sqlite3 -header -column data/cod.db < sql/02_profile_raw.sql

-- Work only on non-empty rows (the CSV is padded with 464,051 empty rows)
DROP VIEW IF EXISTS v_raw_nonempty;
CREATE VIEW v_raw_nonempty AS
SELECT * FROM raw_orders WHERE TRIM(item_id) <> '' OR TRIM(status) <> '';

-- P1. Size and grain: is a row an order or an item?
--     Result: 584,524 rows = 584,524 distinct item_id, but 408,782 distinct
--     increment_id -> rows are ITEMS; an order (increment_id) has 1+ items.
SELECT COUNT(*)                     AS rows_,
       COUNT(DISTINCT item_id)      AS distinct_items,
       COUNT(DISTINCT increment_id) AS distinct_orders,
       COUNT(DISTINCT customer_id)  AS distinct_customers
FROM v_raw_nonempty;

-- P2. Blanks and placeholder values per column
SELECT SUM(TRIM(status) = '')                       AS blank_status,          -- 15
       SUM(TRIM(status) = '\N')                     AS null_marker_status,    -- 4
       SUM(TRIM(category_name_1) IN ('', '\N'))     AS blank_category,        -- 8,014
       SUM(TRIM(customer_id) = '#N/A')              AS na_customer,           -- 11
       SUM(TRIM(sales_commission_code) = '\N')      AS null_marker_commission,
       SUM(TRIM(bi_status) = '#REF!')               AS ref_error_bi_status,   -- 1
       SUM(TRIM(mv) = '-')                          AS dash_mv
FROM v_raw_nonempty;

-- P3. Non-integer IDs. Result: 6 orders have a '-1' suffix (e.g. 100264290-1)
SELECT DISTINCT increment_id
FROM v_raw_nonempty
WHERE increment_id GLOB '*[^0-9]*';

-- P4. Value lists that drive the mapping tables in 03
SELECT status, COUNT(*) AS n FROM v_raw_nonempty GROUP BY 1 ORDER BY 2 DESC;
SELECT payment_method, COUNT(*) AS n FROM v_raw_nonempty GROUP BY 1 ORDER BY 2 DESC;
SELECT category_name_1, COUNT(*) AS n FROM v_raw_nonempty GROUP BY 1 ORDER BY 2 DESC;

-- P5. bi_status vs status: the dataset's own grouping
--     Gross = canceled + unfinished, Net = complete/closed,
--     Valid = received/refunded/open. Used to sanity-check the outcome map.
SELECT bi_status, status, COUNT(*) AS n
FROM v_raw_nonempty GROUP BY 1, 2 ORDER BY 1, 3 DESC;

-- P6. Order-level consistency: does anything vary within one order?
--     Result: 0 / 0 / 0 -> status, payment method and customer are constant per order.
SELECT SUM(n_status > 1) AS orders_mixed_status,
       SUM(n_pay    > 1) AS orders_mixed_payment,
       SUM(n_cust   > 1) AS orders_mixed_customer
FROM (SELECT increment_id,
             COUNT(DISTINCT status)         AS n_status,
             COUNT(DISTINCT payment_method) AS n_pay,
             COUNT(DISTINCT customer_id)    AS n_cust
      FROM v_raw_nonempty GROUP BY increment_id);

-- P7. Is grand_total per item or per order?
--     Result: in all 81,854 multi-item orders every row carries the SAME grand_total
--     -> it is the order total repeated on each item. Never sum it across items.
SELECT SUM(n_items > 1)                     AS multi_item_orders,
       SUM(n_items > 1 AND n_grand_total = 1) AS multi_item_same_grand_total
FROM (SELECT increment_id, COUNT(*) AS n_items, COUNT(DISTINCT grand_total) AS n_grand_total
      FROM v_raw_nonempty GROUP BY increment_id);

-- P8. MV column = price x qty? Result: 100% -> MV is redundant
SELECT ROUND(100.0 * AVG(ABS(CAST(REPLACE(REPLACE(TRIM(mv), ',', ''), '-', '0') AS REAL)
                         - CAST(price AS REAL) * CAST(qty_ordered AS REAL)) < 1), 1) AS pct_mv_equals_price_x_qty
FROM v_raw_nonempty;

-- P9. Numeric ranges (all price/qty/grand_total/discount values parse as numbers)
SELECT MIN(CAST(price AS REAL)) AS min_price, MAX(CAST(price AS REAL)) AS max_price,
       SUM(CAST(price AS REAL) = 0) AS zero_price_rows,
       MIN(CAST(qty_ordered AS INTEGER)) AS min_qty, MAX(CAST(qty_ordered AS INTEGER)) AS max_qty,
       SUM(CAST(grand_total AS REAL) < 0) AS negative_grand_total_rows
FROM v_raw_nonempty;

-- P10. Dates: format and range. working_date is identical to created_at in every row.
SELECT SUM(created_at NOT GLOB '[0-9]*/[0-9]*/[0-9][0-9][0-9][0-9]') AS bad_format,
       SUM(created_at <> working_date) AS created_ne_working,
       MIN(CAST(year AS INTEGER)) AS min_year, MAX(CAST(year AS INTEGER)) AS max_year
FROM v_raw_nonempty;

-- P11. Outcome mix by payment method (the finding that shaped the method):
--      prepaid methods show ~50-70% 'canceled', COD ~8%; COD instead shows
--      ~20% 'order_refunded'. See 05_q1 for why "canceled" means different
--      things for different payment types.
SELECT payment_method, COUNT(*) AS item_rows,
       ROUND(100.0 * SUM(status = 'canceled') / COUNT(*), 1)                     AS pct_canceled,
       ROUND(100.0 * SUM(status IN ('order_refunded', 'refund')) / COUNT(*), 1)  AS pct_refunded
FROM v_raw_nonempty GROUP BY 1 ORDER BY 2 DESC;
