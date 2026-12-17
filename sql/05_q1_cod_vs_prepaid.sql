-- 05_q1_cod_vs_prepaid.sql
-- MAIN QUESTION: How much more often do COD orders fail than prepaid ones?
-- Input   : clean_orders, clean_items
-- Output  : q1_summary, q1_retry (tables used by the dashboards), result sets
-- Run     : /usr/bin/sqlite3 -header -column data/cod.db < sql/05_q1_cod_vs_prepaid.sql
--
-- Definitions (unit = order; 'Internal' payment methods excluded):
--   cancel_rate          = Cancelled / all orders
--   return_rate          = Returned-refunded / (Delivered + Returned-refunded)
--                          i.e. of orders that went out and reached a final state,
--                          how many came back. This is the like-for-like
--                          "failed delivery" measure. Open/Other orders excluded.
--   any_failure_rate     = (Cancelled + Returned-refunded)
--                          / (Delivered + Cancelled + Returned-refunded)

-- Q1a. Outcome counts and rates by payment group --------------------------------
DROP TABLE IF EXISTS q1_summary;
CREATE TABLE q1_summary AS
WITH g AS (
    SELECT
        CASE WHEN payment_group = 'COD' THEN 'COD' ELSE 'Prepaid (all)' END AS payment_type,
        payment_group,
        outcome,
        order_value
    FROM clean_orders
    WHERE payment_group <> 'Internal'
),
by_group AS (
    -- detail rows per payment_group, plus a combined 'Prepaid (all)' row
    SELECT payment_group AS grp, outcome, order_value FROM g
    UNION ALL
    SELECT 'Prepaid (all)', outcome, order_value FROM g WHERE payment_type = 'Prepaid (all)'
)
SELECT
    grp                                                     AS payment_group,
    COUNT(*)                                                AS orders,
    SUM(outcome = 'Delivered')                              AS delivered,
    SUM(outcome = 'Cancelled')                              AS cancelled,
    SUM(outcome = 'Returned/refunded')                      AS returned,
    SUM(outcome IN ('Open', 'Other'))                       AS open_or_other,
    ROUND(1.0 * SUM(outcome = 'Cancelled') / COUNT(*), 4)   AS cancel_rate,
    ROUND(1.0 * SUM(outcome = 'Returned/refunded')
          / SUM(outcome IN ('Delivered', 'Returned/refunded')), 4) AS return_rate,
    ROUND(1.0 * SUM(outcome IN ('Cancelled', 'Returned/refunded'))
          / SUM(outcome IN ('Delivered', 'Cancelled', 'Returned/refunded')), 4) AS any_failure_rate,
    ROUND(SUM(CASE WHEN outcome = 'Returned/refunded' THEN order_value END)) AS returned_value_pkr
FROM by_group
GROUP BY grp;

SELECT * FROM q1_summary
ORDER BY CASE payment_group WHEN 'COD' THEN 1 WHEN 'Prepaid (all)' THEN 2 ELSE 3 END, payment_group;

-- Q1b. Headline ratios: COD vs all prepaid ---------------------------------------
SELECT
    ROUND(c.return_rate / p.return_rate, 2)       AS cod_vs_prepaid_return_ratio,
    ROUND(c.cancel_rate / p.cancel_rate, 2)       AS cod_vs_prepaid_cancel_ratio,
    ROUND(c.any_failure_rate / p.any_failure_rate, 2) AS cod_vs_prepaid_any_failure_ratio,
    ROUND(100 * (c.return_rate - p.return_rate), 1) AS return_gap_pct_points
FROM q1_summary c, q1_summary p
WHERE c.payment_group = 'COD' AND p.payment_group = 'Prepaid (all)';

-- Q1c. Why "Cancelled" can't be compared across payment types -------------------
-- If a cancellation is really a failed/abandoned payment, the customer often
-- tries again: same customer, same SKU, within 1 day. Compare how often that
-- happens after a Cancelled order vs after a Delivered order.
DROP TABLE IF EXISTS tmp_order_sku;
CREATE TEMP TABLE tmp_order_sku AS SELECT DISTINCT order_id, sku FROM clean_items;
CREATE INDEX tmp_ix_order_sku ON tmp_order_sku(order_id, sku);

DROP TABLE IF EXISTS q1_retry;
CREATE TABLE q1_retry AS
WITH base AS (
    SELECT a.order_id, a.payment_group, a.outcome,
           EXISTS (
               SELECT 1
               FROM clean_orders b
               JOIN tmp_order_sku bs ON bs.order_id = b.order_id
               JOIN tmp_order_sku as_ ON as_.order_id = a.order_id AND as_.sku = bs.sku
               WHERE b.customer_id = a.customer_id
                 AND b.order_id   <> a.order_id
                 AND b.order_date BETWEEN a.order_date AND date(a.order_date, '+1 day')
                 AND (b.order_date > a.order_date OR b.order_id > a.order_id)  -- placed after a
           ) AS reordered_same_sku_1d
    FROM clean_orders a
    WHERE a.customer_id IS NOT NULL
      AND a.payment_group <> 'Internal'
      AND a.outcome IN ('Cancelled', 'Delivered', 'Returned/refunded')
)
SELECT payment_group, outcome, COUNT(*) AS orders,
       ROUND(100.0 * AVG(reordered_same_sku_1d), 1) AS pct_reordered_same_sku_within_1_day
FROM base
GROUP BY 1, 2;

SELECT * FROM q1_retry ORDER BY 1, 2;

-- Q1d. Robustness: does the result hold without very heavy accounts? -------------
-- 209 customer ids have 100+ orders each (14% of all orders; one has 2,107).
-- They may be resellers, staff or test accounts. Re-run the return rate with
-- and without them. Result: ratio stays ~2.5-2.6x, so the headline is not
-- driven by these accounts.
WITH cust AS (
    SELECT customer_id, COUNT(*) AS n_orders
    FROM clean_orders WHERE customer_id IS NOT NULL GROUP BY customer_id
),
r AS (
    SELECT CASE WHEN c.n_orders > 100 THEN 'Excl. 100+ order accounts' END AS excl,
           CASE WHEN o.payment_group = 'COD' THEN 'COD' ELSE 'Prepaid' END AS payment_type,
           o.outcome
    FROM clean_orders o JOIN cust c USING (customer_id)
    WHERE o.payment_group <> 'Internal'
      AND o.outcome IN ('Delivered', 'Returned/refunded')
)
SELECT 'Excl. 100+ order accounts' AS sample,
       ROUND(1.0 * SUM(payment_type = 'COD' AND outcome = 'Returned/refunded') / SUM(payment_type = 'COD'), 4) AS cod_return_rate,
       ROUND(1.0 * SUM(payment_type = 'Prepaid' AND outcome = 'Returned/refunded') / SUM(payment_type = 'Prepaid'), 4) AS prepaid_return_rate,
       ROUND((1.0 * SUM(payment_type = 'COD' AND outcome = 'Returned/refunded') / SUM(payment_type = 'COD'))
           / (1.0 * SUM(payment_type = 'Prepaid' AND outcome = 'Returned/refunded') / SUM(payment_type = 'Prepaid')), 2) AS ratio
FROM r WHERE excl IS NULL;
