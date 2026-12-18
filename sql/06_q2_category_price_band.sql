-- 06_q2_category_price_band.sql
-- QUESTION 2: Which categories and price ranges fail most?
-- Input   : clean_orders
-- Output  : q2_category, q2_price_band (tables used by the dashboard), result sets
-- Run     : /usr/bin/sqlite3 -header -column data/cod.db < sql/06_q2_category_price_band.sql
--
-- Measure: return_rate = Returned-refunded / (Delivered + Returned-refunded),
-- split COD vs Prepaid (all). Same definition as 05_q1.
-- 'excess_cod_returns' = COD returns above what COD would have had at the
-- prepaid return rate for the SAME segment: a rough size of the COD problem
-- per segment, not a causal estimate.
-- Segments with fewer than 500 settled COD orders are flagged (small_sample = 1).

DROP VIEW IF EXISTS v_settled;
CREATE VIEW v_settled AS
SELECT order_id, main_category, price_band, order_value, order_month,
       CASE WHEN payment_group = 'COD' THEN 'COD' ELSE 'Prepaid' END AS payment_type,
       (outcome = 'Returned/refunded') AS is_returned
FROM clean_orders
WHERE payment_group <> 'Internal'
  AND outcome IN ('Delivered', 'Returned/refunded');

-- Q2a. By main category ---------------------------------------------------------
DROP TABLE IF EXISTS q2_category;
CREATE TABLE q2_category AS
WITH s AS (
    SELECT main_category AS segment,
           SUM(payment_type = 'COD')                          AS cod_orders,
           SUM(payment_type = 'COD' AND is_returned)          AS cod_returned,
           SUM(payment_type = 'Prepaid')                      AS prepaid_orders,
           SUM(payment_type = 'Prepaid' AND is_returned)      AS prepaid_returned,
           SUM(CASE WHEN payment_type = 'COD' AND is_returned THEN order_value END) AS cod_returned_value_pkr
    FROM v_settled
    GROUP BY main_category
)
SELECT segment,
       cod_orders,
       ROUND(1.0 * cod_orders / (cod_orders + prepaid_orders), 3)   AS cod_share,
       ROUND(1.0 * cod_returned / NULLIF(cod_orders, 0), 4)          AS cod_return_rate,
       ROUND(1.0 * prepaid_returned / NULLIF(prepaid_orders, 0), 4)  AS prepaid_return_rate,
       ROUND(cod_returned - cod_orders * (1.0 * prepaid_returned / NULLIF(prepaid_orders, 0))) AS excess_cod_returns,
       cod_returned,
       ROUND(cod_returned_value_pkr)                                 AS cod_returned_value_pkr,
       (cod_orders < 500)                                            AS small_sample
FROM s;

SELECT * FROM q2_category ORDER BY cod_return_rate DESC;

-- Q2b. By order-value band ------------------------------------------------------
DROP TABLE IF EXISTS q2_price_band;
CREATE TABLE q2_price_band AS
WITH s AS (
    SELECT price_band AS segment,
           SUM(payment_type = 'COD')                          AS cod_orders,
           SUM(payment_type = 'COD' AND is_returned)          AS cod_returned,
           SUM(payment_type = 'Prepaid')                      AS prepaid_orders,
           SUM(payment_type = 'Prepaid' AND is_returned)      AS prepaid_returned,
           SUM(CASE WHEN payment_type = 'COD' AND is_returned THEN order_value END) AS cod_returned_value_pkr
    FROM v_settled
    GROUP BY price_band
)
SELECT segment,
       cod_orders,
       ROUND(1.0 * cod_orders / (cod_orders + prepaid_orders), 3)   AS cod_share,
       ROUND(1.0 * cod_returned / NULLIF(cod_orders, 0), 4)          AS cod_return_rate,
       ROUND(1.0 * prepaid_returned / NULLIF(prepaid_orders, 0), 4)  AS prepaid_return_rate,
       ROUND(cod_returned - cod_orders * (1.0 * prepaid_returned / NULLIF(prepaid_orders, 0))) AS excess_cod_returns,
       cod_returned,
       ROUND(cod_returned_value_pkr)                                 AS cod_returned_value_pkr,
       (cod_orders < 500)                                            AS small_sample
FROM s;

SELECT * FROM q2_price_band ORDER BY segment;

-- Q2c. Where is the money? Top 5 categories by COD returned value
SELECT segment, cod_returned, cod_returned_value_pkr,
       ROUND(100.0 * cod_returned_value_pkr / (SELECT SUM(cod_returned_value_pkr) FROM q2_category), 1) AS pct_of_cod_returned_value
FROM q2_category
ORDER BY cod_returned_value_pkr DESC
LIMIT 5;
