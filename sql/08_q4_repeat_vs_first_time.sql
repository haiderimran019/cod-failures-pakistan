-- 08_q4_repeat_vs_first_time.sql
-- QUESTION 4: Do repeat customers fail less than first-time customers?
-- Input   : clean_orders (customer_order_seq built in 03)
-- Output  : q4_repeat, q4_summary, q4_history (tables used by the dashboards), result sets
-- Run     : /usr/bin/sqlite3 -header -column data/cod.db < sql/08_q4_repeat_vs_first_time.sql
--
-- customer_order_seq = 1 means the customer's first order IN THIS DATA.
-- Caveat: customers who bought before Jul 2016 look "first-time" here.
-- The raw customer_since column can't fix this: it equals the first order month
-- in 100% of customers, i.e. it was derived from the same data.
-- Sensitivity check (Q4b): only customers first seen on/after 2017-01-01,
-- giving a 6-month burn-in so most older customers have already shown up.
-- 9 orders with unknown customer are excluded. Internal payments excluded.

DROP VIEW IF EXISTS v_cust_orders;
CREATE VIEW v_cust_orders AS
SELECT o.*,
       CASE WHEN o.payment_group = 'COD' THEN 'COD' ELSE 'Prepaid' END AS payment_type,
       CASE
           WHEN o.customer_order_seq = 1  THEN '1. First order'
           WHEN o.customer_order_seq = 2  THEN '2. Second order'
           WHEN o.customer_order_seq <= 5 THEN '3. Orders 3-5'
           WHEN o.customer_order_seq <= 20 THEN '4. Orders 6-20'
           ELSE                                '5. Order 21+'
       END AS order_seq_band,
       f.first_date
FROM clean_orders o
JOIN (SELECT customer_id, MIN(order_date) AS first_date
      FROM clean_orders WHERE customer_id IS NOT NULL GROUP BY customer_id) f
  ON f.customer_id = o.customer_id
WHERE o.payment_group <> 'Internal';

-- Q4a. All customers -----------------------------------------------------------------
DROP TABLE IF EXISTS q4_repeat;
CREATE TABLE q4_repeat AS
SELECT
    'All customers' AS cohort,
    order_seq_band,
    payment_type,
    COUNT(*)                                                              AS orders,
    ROUND(1.0 * SUM(outcome = 'Returned/refunded')
          / SUM(outcome IN ('Delivered', 'Returned/refunded')), 4)        AS return_rate,
    ROUND(1.0 * SUM(outcome = 'Cancelled') / COUNT(*), 4)                 AS cancel_rate
FROM v_cust_orders
GROUP BY order_seq_band, payment_type
UNION ALL
-- Q4b. Sensitivity: customers first seen from 2017-01-01 --------------------------------
SELECT
    'First seen 2017+',
    order_seq_band,
    payment_type,
    COUNT(*),
    ROUND(1.0 * SUM(outcome = 'Returned/refunded')
          / SUM(outcome IN ('Delivered', 'Returned/refunded')), 4),
    ROUND(1.0 * SUM(outcome = 'Cancelled') / COUNT(*), 4)
FROM v_cust_orders
WHERE first_date >= '2017-01-01'
GROUP BY order_seq_band, payment_type;

SELECT * FROM q4_repeat ORDER BY cohort, payment_type, order_seq_band;

-- Q4c. First vs repeat COD return rate, both cohorts ----------------------------------
DROP TABLE IF EXISTS q4_summary;
CREATE TABLE q4_summary AS
SELECT 'All customers' AS cohort,
       CASE WHEN customer_order_seq = 1 THEN 'First order' ELSE 'Repeat order' END AS customer_type,
       SUM(outcome IN ('Delivered', 'Returned/refunded')) AS settled_cod_orders,
       ROUND(1.0 * SUM(outcome = 'Returned/refunded')
             / SUM(outcome IN ('Delivered', 'Returned/refunded')), 4) AS cod_return_rate
FROM v_cust_orders
WHERE payment_type = 'COD'
GROUP BY 1, 2
UNION ALL
SELECT 'First seen 2017+',
       CASE WHEN customer_order_seq = 1 THEN 'First order' ELSE 'Repeat order' END,
       SUM(outcome IN ('Delivered', 'Returned/refunded')),
       ROUND(1.0 * SUM(outcome = 'Returned/refunded')
             / SUM(outcome IN ('Delivered', 'Returned/refunded')), 4)
FROM v_cust_orders
WHERE payment_type = 'COD' AND first_date >= '2017-01-01'
GROUP BY 1, 2;

SELECT * FROM q4_summary ORDER BY 1, 2;

-- Q4d. Does a returned COD first order predict the customer's next COD order?
DROP TABLE IF EXISTS q4_history;
CREATE TABLE q4_history AS
WITH firsts AS (
    SELECT customer_id, outcome AS first_outcome
    FROM v_cust_orders
    WHERE customer_order_seq = 1 AND payment_type = 'COD'
      AND outcome IN ('Delivered', 'Returned/refunded')
),
seconds AS (
    SELECT customer_id, outcome AS second_outcome
    FROM v_cust_orders
    WHERE customer_order_seq = 2 AND payment_type = 'COD'
      AND outcome IN ('Delivered', 'Returned/refunded')
)
SELECT f.first_outcome,
       COUNT(*) AS customers_with_2nd_cod_order,
       ROUND(AVG(s.second_outcome = 'Returned/refunded'), 4) AS second_order_return_rate
FROM firsts f JOIN seconds s USING (customer_id)
GROUP BY 1;

SELECT * FROM q4_history;
