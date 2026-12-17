-- 03_clean_orders.sql
-- Purpose : Turn raw_orders (all text, item level) into two typed tables:
--             clean_items  : one row per order item
--             clean_orders : one row per order (the unit used for every rate)
-- Input   : raw_orders
-- Output  : clean_items, clean_orders
-- Log     : every rule below is numbered C1..C12 (C2a/C2b added after a row-count mismatch) and recorded in docs/cleaning_log.md
-- Run     : /usr/bin/sqlite3 data/cod.db < sql/03_clean_orders.sql

DROP TABLE IF EXISTS clean_items;
DROP TABLE IF EXISTS clean_orders;
DROP TABLE IF EXISTS payment_map;
DROP TABLE IF EXISTS status_map;

-- C5: payment method -> payment group. Decided from what each method is
-- (cash at the door vs paid online/at a shop before dispatch vs internal
-- bookkeeping), not from the results.
CREATE TABLE payment_map (payment_method TEXT PRIMARY KEY, payment_group TEXT NOT NULL);
INSERT INTO payment_map VALUES
  ('cod',               'COD'),
  ('cashatdoorstep',    'COD'),
  ('Payaxis',           'Prepaid online'),   -- card payment gateway
  ('Easypay',           'Prepaid online'),   -- Easypaisa online
  ('Easypay_MA',        'Prepaid online'),   -- Easypaisa mobile account
  ('jazzwallet',        'Prepaid online'),   -- JazzCash wallet
  ('bankalfalah',       'Prepaid online'),   -- bank card gateway
  ('apg',               'Prepaid online'),   -- payment gateway
  ('ublcreditcard',     'Prepaid online'),
  ('mcblite',           'Prepaid online'),   -- MCB Lite wallet
  ('mygateway',         'Prepaid online'),
  ('internetbanking',   'Prepaid online'),
  ('easypay_voucher',   'Prepaid voucher'),  -- voucher paid over the counter before dispatch
  ('jazzvoucher',       'Prepaid voucher'),
  ('customercredit',    'Internal'),         -- store credit / write-offs: excluded from comparisons
  ('productcredit',     'Internal'),
  ('marketingexpense',  'Internal'),
  ('financesettlement', 'Internal');

-- C6: status -> outcome. The dataset's own bi_status column groups the same way:
-- Gross = canceled + unfinished, Net = complete/closed, Valid = received/refunded/open.
CREATE TABLE status_map (status TEXT PRIMARY KEY, outcome TEXT NOT NULL);
INSERT INTO status_map VALUES
  ('complete',       'Delivered'),
  ('received',       'Delivered'),
  ('closed',         'Delivered'),
  ('exchange',       'Delivered'),
  ('canceled',       'Cancelled'),
  ('order_refunded', 'Returned/refunded'),
  ('refund',         'Returned/refunded'),
  ('cod',            'Open'),
  ('paid',           'Open'),
  ('pending',        'Open'),
  ('processing',     'Open'),
  ('payment_review', 'Open'),
  ('holded',         'Open'),
  ('pending_paypal', 'Open'),
  ('fraud',          'Other'),
  ('unknown',        'Other');

CREATE TABLE clean_items AS
WITH base AS (
    SELECT *
    FROM raw_orders
    -- C1: drop the 464,051 fully empty rows that pad the CSV to Excel's row limit
    WHERE TRIM(item_id) <> '' OR TRIM(status) <> ''
),
d AS (
    SELECT *,
        -- C2: created_at is M/D/YYYY text -> ISO 'YYYY-MM-DD'
        INSTR(created_at, '/')                                   AS p1,
        INSTR(SUBSTR(created_at, INSTR(created_at, '/') + 1), '/') AS p2
    FROM base
)
SELECT
    CAST(item_id AS INTEGER)                 AS item_id,
    -- C2a: order id kept as TEXT: 6 orders have a '-1' suffix (re-issued orders,
    -- e.g. 100264290-1); casting to integer would merge them into the original.
    TRIM(increment_id)                       AS order_id,
    -- C2b: 11 rows have customer_id '#N/A' (Excel error) -> NULL
    CAST(NULLIF(TRIM(customer_id), '#N/A') AS INTEGER) AS customer_id,
    printf('%04d-%02d-%02d',
        CAST(SUBSTR(created_at, p1 + p2 + 1) AS INTEGER),
        CAST(SUBSTR(created_at, 1, p1 - 1) AS INTEGER),
        CAST(SUBSTR(created_at, p1 + 1, p2 - 1) AS INTEGER)) AS order_date,
    -- C3: blank and '\N' statuses -> 'unknown' (19 rows)
    CASE WHEN TRIM(status) IN ('', '\N') THEN 'unknown' ELSE TRIM(status) END AS status,
    sku,
    -- C4: blank and '\N' categories -> 'Unknown' (8,014 rows)
    CASE WHEN TRIM(category_name_1) IN ('', '\N') THEN 'Unknown' ELSE TRIM(category_name_1) END AS category,
    CAST(price AS REAL)                      AS price,
    CAST(qty_ordered AS INTEGER)             AS qty,
    -- C7: item value = price x qty. Matches the dataset's MV column in 100% of rows.
    CAST(price AS REAL) * CAST(qty_ordered AS INTEGER) AS item_value,
    CAST(discount_amount AS REAL)            AS discount_amount,
    -- C8: grand_total is the ORDER total repeated on every item row. Kept under a
    -- name that says so; never sum it across items.
    CAST(grand_total AS REAL)                AS order_grand_total,
    TRIM(payment_method)                     AS payment_method,
    -- C9: '\N' (MySQL null marker) -> NULL
    NULLIF(TRIM(sales_commission_code), '\N') AS sales_commission_code,
    -- C10: one '#REF!' (Excel error) -> NULL; column is not used in analysis
    NULLIF(TRIM(bi_status), '#REF!')         AS bi_status,
    fy
    -- C11: dropped columns: working_date (identical to created_at in all rows),
    -- mv (= price x qty), year/month/m_y (derivable from order_date),
    -- customer_since (derivable from customer history), unnamed_1..5 (always empty)
FROM d;

CREATE INDEX ix_items_order ON clean_items(order_id);

-- C12: one row per order. Status, payment method and customer are constant
-- within every order (checked in 02_profile_raw.sql), so MIN() just picks that value.
CREATE TABLE clean_orders AS
WITH o AS (
    SELECT
        i.order_id,
        MIN(i.customer_id)          AS customer_id,
        MIN(i.order_date)           AS order_date,
        MIN(i.status)               AS status,
        MIN(i.payment_method)       AS payment_method,
        COUNT(*)                    AS n_items,
        SUM(i.qty)                  AS n_units,
        SUM(i.item_value)           AS order_value,       -- gross value of goods (PKR)
        MAX(i.order_grand_total)    AS order_grand_total  -- what the customer was charged
    FROM clean_items i
    GROUP BY i.order_id
),
-- main category = category of the order's highest-value item (ties: alphabetical)
cat AS (
    SELECT order_id, category FROM (
        SELECT order_id, category,
               ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY item_value DESC, category) AS rn
        FROM clean_items)
    WHERE rn = 1
)
SELECT
    o.order_id,
    o.customer_id,
    o.order_date,
    CAST(strftime('%Y', o.order_date) AS INTEGER) AS order_year,
    strftime('%Y-%m', o.order_date)               AS order_month,
    o.status,
    COALESCE(s.outcome, 'Other')                  AS outcome,
    o.payment_method,
    COALESCE(p.payment_group, 'Unmapped')         AS payment_group,
    c.category                                    AS main_category,
    o.n_items,
    o.n_units,
    o.order_value,
    o.order_grand_total,
    -- price band on order value (PKR); edges chosen as round numbers before analysis
    CASE
        WHEN o.order_value <   500 THEN '1. <500'
        WHEN o.order_value <  1000 THEN '2. 500-999'
        WHEN o.order_value <  2500 THEN '3. 1,000-2,499'
        WHEN o.order_value <  5000 THEN '4. 2,500-4,999'
        WHEN o.order_value < 10000 THEN '5. 5,000-9,999'
        WHEN o.order_value < 25000 THEN '6. 10,000-24,999'
        ELSE                            '7. 25,000+'
    END                                           AS price_band,
    -- position of this order in the customer's history (1 = first seen in data)
    -- (NULL when customer is unknown, so those 9 orders drop out of Q4)
    CASE WHEN o.customer_id IS NOT NULL THEN
        ROW_NUMBER() OVER (PARTITION BY o.customer_id ORDER BY o.order_date, o.order_id)
    END                                           AS customer_order_seq
FROM o
LEFT JOIN status_map  s ON s.status = o.status
LEFT JOIN payment_map p ON p.payment_method = o.payment_method
LEFT JOIN cat         c ON c.order_id = o.order_id;

CREATE INDEX ix_orders_customer ON clean_orders(customer_id, order_date);
CREATE INDEX ix_orders_group    ON clean_orders(payment_group, outcome);

SELECT 'clean_items rows'  AS check_name, COUNT(*) AS value FROM clean_items
UNION ALL SELECT 'clean_orders rows', COUNT(*) FROM clean_orders;
