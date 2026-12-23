-- 13_history_by_gap.sql
-- QUESTION: Q4d found a returned first COD order doubles the chance the second is returned
-- (43.5% vs 21.3%). Could a shop have USED that, or were the two orders placed so close together
-- that the first result was not known yet?
-- Input   : clean_orders
-- Output  : q7_history_by_gap (also exported to dashboard/data)
-- Run     : /usr/bin/sqlite3 -header -column data/cod.db < sql/13_history_by_gap.sql

DROP TABLE IF EXISTS q7_history_by_gap;
CREATE TABLE q7_history_by_gap AS
WITH pair AS (
    SELECT customer_id,
           MAX(CASE WHEN customer_order_seq = 1 THEN order_date END) AS d1,
           MAX(CASE WHEN customer_order_seq = 2 THEN order_date END) AS d2,
           MAX(CASE WHEN customer_order_seq = 1 THEN outcome = 'Returned/refunded' END) AS r1,
           MAX(CASE WHEN customer_order_seq = 2 THEN outcome = 'Returned/refunded' END) AS r2
    FROM clean_orders
    WHERE customer_order_seq <= 2 AND payment_group = 'COD'
      AND outcome IN ('Delivered', 'Returned/refunded')
    GROUP BY customer_id HAVING COUNT(*) = 2
),
g AS (
    SELECT r1, r2, CASE WHEN d1 = d2                                   THEN '1. Same day'
                        WHEN julianday(d2) - julianday(d1) < 30        THEN '2. 1-29 days'
                        ELSE                                                '3. 30+ days' END AS gap
    FROM pair
)
SELECT gap,
       SUM(r1)                                             AS first_returned,
       ROUND(AVG(CASE WHEN r1 = 1 THEN r2 END), 4)         AS second_return_rate_after_return,
       SUM(1 - r1)                                         AS first_delivered,
       ROUND(AVG(CASE WHEN r1 = 0 THEN r2 END), 4)         AS second_return_rate_after_delivery
FROM (SELECT * FROM g UNION ALL SELECT r1, r2, '0. All pairs' FROM g)
GROUP BY gap;

SELECT * FROM q7_history_by_gap ORDER BY gap;

.headers on
.mode csv
.once dashboard/data/q7_history_by_gap.csv
SELECT * FROM q7_history_by_gap ORDER BY gap;
