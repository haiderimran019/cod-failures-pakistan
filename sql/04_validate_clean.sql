-- 04_validate_clean.sql
-- Purpose : Prove nothing was lost or double-counted between raw and clean.
--           Every row should return status = 'PASS'.
-- Input   : raw_orders, clean_items, clean_orders
-- Output  : one row per check
-- Run     : /usr/bin/sqlite3 -header -column data/cod.db < sql/04_validate_clean.sql

WITH raw AS (
    SELECT * FROM raw_orders WHERE TRIM(item_id) <> '' OR TRIM(status) <> ''
),
checks AS (
    -- V1. item rows: raw non-empty = clean_items
    SELECT 'V1 item rows raw = clean' AS check_name,
           (SELECT COUNT(*) FROM raw) AS expected,
           (SELECT COUNT(*) FROM clean_items) AS actual
    UNION ALL
    -- V2. orders: distinct raw order ids = clean_orders rows
    SELECT 'V2 orders raw = clean',
           (SELECT COUNT(DISTINCT increment_id) FROM raw),
           (SELECT COUNT(*) FROM clean_orders)
    UNION ALL
    -- V3. no order counted twice
    SELECT 'V3 order_id unique',
           (SELECT COUNT(*) FROM clean_orders),
           (SELECT COUNT(DISTINCT order_id) FROM clean_orders)
    UNION ALL
    -- V4. units preserved
    SELECT 'V4 total qty raw = clean',
           (SELECT SUM(CAST(qty_ordered AS INTEGER)) FROM raw),
           (SELECT SUM(n_units) FROM clean_orders)
    UNION ALL
    -- V5. gross value preserved (rounded to whole rupees)
    SELECT 'V5 gross value raw = clean',
           (SELECT ROUND(SUM(CAST(price AS REAL) * CAST(qty_ordered AS INTEGER))) FROM raw),
           (SELECT ROUND(SUM(order_value)) FROM clean_orders)
    UNION ALL
    -- V6. every status mapped to an outcome
    SELECT 'V6 unmapped statuses',
           0,
           (SELECT COUNT(*) FROM clean_items i
             WHERE NOT EXISTS (SELECT 1 FROM status_map s WHERE s.status = i.status))
    UNION ALL
    -- V7. every payment method mapped to a group
    SELECT 'V7 unmapped payment methods',
           0,
           (SELECT COUNT(*) FROM clean_orders WHERE payment_group = 'Unmapped')
    UNION ALL
    -- V8. every date valid and inside the data window
    SELECT 'V8 invalid or out-of-range dates',
           0,
           (SELECT COUNT(*) FROM clean_orders
             WHERE date(order_date) IS NULL
                OR order_date NOT BETWEEN '2016-07-01' AND '2018-08-31')
    UNION ALL
    -- V9. outcome counts add up to all orders
    SELECT 'V9 outcome groups sum to total',
           (SELECT COUNT(*) FROM clean_orders),
           (SELECT SUM(n) FROM (SELECT COUNT(*) AS n FROM clean_orders GROUP BY outcome))
    UNION ALL
    -- V10. each known customer has exactly one first order
    SELECT 'V10 one first order per customer',
           (SELECT COUNT(DISTINCT customer_id) FROM clean_orders WHERE customer_id IS NOT NULL),
           (SELECT COUNT(*) FROM clean_orders WHERE customer_order_seq = 1)
    UNION ALL
    -- V11. cross-check the outcome map with the dataset's own bi_status:
    -- every 'Cancelled' item should be bi_status 'Gross'
    SELECT 'V11 Cancelled items all bi_status Gross',
           0,
           (SELECT COUNT(*) FROM clean_items i JOIN status_map s USING (status)
             WHERE s.outcome = 'Cancelled' AND i.bi_status <> 'Gross')
)
SELECT check_name, expected, actual,
       CASE WHEN expected = actual THEN 'PASS' ELSE 'FAIL' END AS status
FROM checks;

-- Reference: data window and headline sizes
SELECT MIN(order_date) AS first_date, MAX(order_date) AS last_date,
       COUNT(*) AS orders, COUNT(DISTINCT customer_id) AS known_customers
FROM clean_orders;
