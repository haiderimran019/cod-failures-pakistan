-- 11_adjusted_gap.sql
-- QUESTION: Is the COD vs prepaid gap just a difference in WHAT is bought, WHEN, or BY WHOM?
-- Input   : clean_orders
-- Output  : q6_adjusted_gap, q6_same_customer, q6_avoidable (also exported to dashboard/data)
-- Run     : /usr/bin/sqlite3 -header -column data/cod.db < sql/11_adjusted_gap.sql
--
-- Method 1, direct standardisation. Put settled orders into cells (for example category x price
-- band x quarter). Take the prepaid return rate in each cell and re-weight it to the COD order mix.
-- The result answers: "what would prepaid's return rate be if prepaid orders looked like COD orders?"
-- Only cells with at least 20 settled prepaid orders are used; `cod_coverage` is the share of COD
-- orders in those cells, and the COD rate is recomputed on exactly the same cells.
--
-- Method 2, same customer. Compare COD and prepaid orders from customers who used both, giving
-- every customer one vote. This removes stable differences between people.
--
-- Orders worth PKR 10 or less are left out here and in 12. They include SKUs named 'test-product',
-- and 75% of the COD ones are marked returned: probably internal tests, not customers. See q6_test_orders for
-- what they do to the earlier results (the headline ratio does not move, "Others" does).
--
-- Neither proves cause: a customer may choose COD precisely when they are less sure.

DROP TABLE IF EXISTS tmp_settled;
CREATE TEMP TABLE tmp_settled AS
SELECT customer_id,
       payment_group = 'COD'            AS is_cod,
       outcome = 'Returned/refunded'    AS returned,
       main_category, price_band,
       order_year || '-Q' || ((CAST(substr(order_date, 6, 2) AS INTEGER) + 2) / 3) AS quarter
FROM clean_orders
WHERE payment_group <> 'Internal' AND outcome IN ('Delivered', 'Returned/refunded')
  AND order_value > 10;

DROP TABLE IF EXISTS q6_test_orders;
CREATE TABLE q6_test_orders AS
WITH s AS (
    SELECT payment_group = 'COD' AS is_cod, outcome = 'Returned/refunded' AS returned, order_value <= 10 AS token, main_category
    FROM clean_orders WHERE payment_group <> 'Internal' AND outcome IN ('Delivered', 'Returned/refunded')
)
SELECT 'All categories' AS scope, SUM(is_cod) AS cod_settled, SUM(is_cod * token) AS cod_token_orders,
       ROUND(AVG(CASE WHEN is_cod = 1 THEN returned END), 4)                  AS cod_rate_all,
       ROUND(AVG(CASE WHEN is_cod = 1 AND token = 0 THEN returned END), 4)    AS cod_rate_without,
       ROUND(AVG(CASE WHEN is_cod = 0 THEN returned END), 4)                  AS prepaid_rate_all,
       ROUND(AVG(CASE WHEN is_cod = 0 AND token = 0 THEN returned END), 4)    AS prepaid_rate_without
FROM s
UNION ALL
SELECT 'Others', SUM(is_cod), SUM(is_cod * token), ROUND(AVG(CASE WHEN is_cod = 1 THEN returned END), 4),
       ROUND(AVG(CASE WHEN is_cod = 1 AND token = 0 THEN returned END), 4),
       ROUND(AVG(CASE WHEN is_cod = 0 THEN returned END), 4),
       ROUND(AVG(CASE WHEN is_cod = 0 AND token = 0 THEN returned END), 4)
FROM s WHERE main_category = 'Others';

SELECT * FROM q6_test_orders;

DROP TABLE IF EXISTS q6_adjusted_gap;
CREATE TABLE q6_adjusted_gap AS
WITH keyed AS (
    SELECT '1. Nothing (raw rates)' AS held_equal, 'all' AS cell, is_cod, returned FROM tmp_settled
    UNION ALL SELECT '2. Category',               main_category, is_cod, returned FROM tmp_settled
    UNION ALL SELECT '3. Price band',             price_band, is_cod, returned FROM tmp_settled
    UNION ALL SELECT '4. Quarter',                quarter, is_cod, returned FROM tmp_settled
    UNION ALL SELECT '5. Category, price and quarter',
                     main_category || '|' || price_band || '|' || quarter, is_cod, returned FROM tmp_settled
),
cells AS (
    SELECT held_equal, cell,
           SUM(is_cod)                   AS cod_n,
           SUM(is_cod * returned)        AS cod_ret,
           SUM(1 - is_cod)               AS pre_n,
           SUM((1 - is_cod) * returned)  AS pre_ret
    FROM keyed GROUP BY held_equal, cell
),
totals AS (SELECT held_equal, SUM(cod_n) AS all_cod FROM cells GROUP BY held_equal)
SELECT c.held_equal,
       COUNT(*)                                                        AS cells_used,
       ROUND(1.0 * SUM(cod_n) / t.all_cod, 4)                          AS cod_coverage,
       ROUND(1.0 * SUM(cod_ret) / SUM(cod_n), 4)                       AS cod_return_rate,
       ROUND(SUM(cod_n * 1.0 * pre_ret / pre_n) / SUM(cod_n), 4)       AS prepaid_rate_at_cod_mix,
       ROUND(SUM(cod_ret) / SUM(cod_n * 1.0 * pre_ret / pre_n), 2)     AS ratio
FROM cells c JOIN totals t USING (held_equal)
WHERE pre_n >= 20 AND cod_n > 0
GROUP BY c.held_equal;

SELECT * FROM q6_adjusted_gap ORDER BY held_equal;

DROP TABLE IF EXISTS q6_same_customer;
CREATE TABLE q6_same_customer AS
WITH per AS (
    SELECT customer_id,
           AVG(CASE WHEN is_cod = 1 THEN returned END) AS cod_rate,
           AVG(CASE WHEN is_cod = 0 THEN returned END) AS pre_rate
    FROM tmp_settled WHERE customer_id IS NOT NULL
    GROUP BY customer_id
    HAVING SUM(is_cod) > 0 AND SUM(1 - is_cod) > 0
)
SELECT COUNT(*)                             AS customers_using_both,
       ROUND(AVG(cod_rate), 4)              AS cod_return_rate,
       ROUND(AVG(pre_rate), 4)              AS prepaid_return_rate,
       ROUND(AVG(cod_rate) / AVG(pre_rate), 2) AS ratio
FROM per;

SELECT * FROM q6_same_customer;

-- What this does to the cost estimate. 09 counts every return above the raw prepaid rate as avoidable.
-- Only the part above the mix-adjusted prepaid rate can be put down to paying by COD.
DROP TABLE IF EXISTS q6_avoidable;
CREATE TABLE q6_avoidable AS
SELECT c.scenario, c.total_cost_pkr,
       c.avoidable_share                                                          AS raw_share,
       c.avoidable_cost_pkr                                                       AS raw_avoidable_pkr,
       ROUND(1 - a.prepaid_rate_at_cod_mix / a.cod_return_rate, 4)                AS adjusted_share,
       ROUND(c.total_cost_pkr * (1 - a.prepaid_rate_at_cod_mix / a.cod_return_rate)) AS adjusted_avoidable_pkr,
       ROUND(c.total_cost_pkr * (1 - a.prepaid_rate_at_cod_mix / a.cod_return_rate)
             * 365 / c.days_in_data)                                              AS adjusted_avoidable_per_year_pkr
FROM q5_cost c
CROSS JOIN (SELECT * FROM q6_adjusted_gap WHERE held_equal LIKE '5.%') a;

SELECT * FROM q6_avoidable ORDER BY total_cost_pkr;

.headers on
.mode csv
.once dashboard/data/q6_avoidable.csv
SELECT * FROM q6_avoidable ORDER BY total_cost_pkr;
.once dashboard/data/q6_test_orders.csv
SELECT * FROM q6_test_orders;
.once dashboard/data/q6_adjusted_gap.csv
SELECT * FROM q6_adjusted_gap ORDER BY held_equal;
.once dashboard/data/q6_same_customer.csv
SELECT * FROM q6_same_customer;
