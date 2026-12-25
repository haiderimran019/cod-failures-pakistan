-- 12_risk_features.sql
-- PURPOSE : One row per settled COD order with only what a seller could know at checkout.
-- Input   : clean_orders, clean_items
-- Output  : risk_features (read by model/return_risk.py)
-- Run     : /usr/bin/sqlite3 data/cod.db < sql/12_risk_features.sql
--
-- Leakage rule. The data has the order date but not the date an order was returned, so an earlier
-- order's outcome is treated as known only 30 days after it was placed. Orders younger than that
-- count as "placed", never as "returned". The trailing category rate uses the same 30-day delay.
-- customer_id is NULL for 9 orders; they are left out. So are orders of PKR 10 or less, which
-- look like internal tests (see 11): a model scores very well by spotting them and learns nothing useful.

DROP TABLE IF EXISTS tmp_o;
CREATE TEMP TABLE tmp_o AS
SELECT order_id, customer_id, order_date, CAST(julianday(order_date) AS INTEGER) AS day_no,
       main_category, order_value, n_items, n_units, payment_group,
       payment_group = 'COD'                                              AS is_cod,
       outcome = 'Returned/refunded'                                      AS is_ret,
       outcome IN ('Delivered', 'Returned/refunded')                      AS is_settled,
       outcome = 'Cancelled'                                              AS is_can
FROM clean_orders WHERE customer_id IS NOT NULL AND payment_group <> 'Internal' AND order_value > 10;

DROP TABLE IF EXISTS risk_features;
CREATE TABLE risk_features AS
WITH discount AS (
    SELECT order_id, SUM(discount_amount) AS discount FROM clean_items GROUP BY order_id
),
-- settled COD orders per category and day, for a trailing category return rate
cat_day AS (
    SELECT main_category, day_no, SUM(is_settled) AS n, SUM(is_ret) AS r
    FROM tmp_o WHERE is_cod = 1 GROUP BY 1, 2
),
cat_roll AS (
    SELECT main_category, day_no,
           SUM(r) OVER w AS r, SUM(n) OVER w AS n
    FROM cat_day
    WINDOW w AS (PARTITION BY main_category ORDER BY day_no RANGE BETWEEN 210 PRECEDING AND 30 PRECEDING)
),
hist AS (
    SELECT o.*,
           COUNT(*)                 OVER recent AS orders_last_30d,
           COUNT(*)                 OVER known  AS known_orders,
           SUM(is_cod * is_settled) OVER known  AS known_cod_settled,
           SUM(is_cod * is_ret)     OVER known  AS known_cod_returned,
           SUM(is_can)              OVER known  AS known_cancelled,
           SUM(1 - is_cod)          OVER known  AS known_prepaid
    FROM tmp_o o
    WINDOW recent AS (PARTITION BY customer_id ORDER BY day_no RANGE BETWEEN 29 PRECEDING AND 1 PRECEDING),
           known  AS (PARTITION BY customer_id ORDER BY day_no RANGE BETWEEN UNBOUNDED PRECEDING AND 30 PRECEDING)
)
SELECT h.order_id, h.customer_id, h.order_date, h.is_ret AS returned,
       h.order_value, h.n_items, h.n_units, h.main_category,
       COALESCE(d.discount, 0)                                     AS discount,
       h.orders_last_30d, h.known_orders,
       COALESCE(h.known_cod_settled, 0)                            AS known_cod_settled,
       COALESCE(h.known_cod_returned, 0)                           AS known_cod_returned,
       COALESCE(h.known_cancelled, 0)                              AS known_cancelled,
       COALESCE(h.known_prepaid, 0)                                AS known_prepaid,
       CASE WHEN c.n >= 30 THEN 1.0 * c.r / c.n END                AS category_rate_180d,
       CAST(strftime('%w', h.order_date) AS INTEGER)               AS weekday,
       CAST(strftime('%d', h.order_date) AS INTEGER)               AS day_of_month
FROM hist h
LEFT JOIN discount d USING (order_id)
LEFT JOIN cat_roll c ON c.main_category = h.main_category AND c.day_no = h.day_no
WHERE h.is_cod = 1 AND h.is_settled = 1;

SELECT COUNT(*) AS settled_cod_orders, ROUND(AVG(returned), 4) AS return_rate,
       SUM(known_cod_settled > 0) AS with_known_history, MIN(order_date) AS first, MAX(order_date) AS last
FROM risk_features;
