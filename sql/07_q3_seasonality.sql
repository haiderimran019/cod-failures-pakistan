-- 07_q3_seasonality.sql
-- QUESTION 3: Is there a season / month pattern (Eid, Ramadan, sales, 11.11)?
-- Input   : clean_orders
-- Output  : event_calendar, q3_monthly, q3_events (tables used by Power BI), result sets
-- Run     : /usr/bin/sqlite3 -header -column data/cod.db < sql/07_q3_seasonality.sql
--
-- Event dates are Pakistan dates and were fixed BEFORE looking at return rates.
-- Eid dates depend on moon sighting: check against a published calendar.
--   Eid ul-Fitr : 2016-07-07, 2017-06-26, 2018-06-16
--   Ramadan     : 2016-06-07..07-06, 2017-05-27..06-25, 2018-05-17..06-15
--   Eid ul-Adha : 2016-09-13, 2017-09-02, 2018-08-22 (window = 14 days before)
--   White Friday (local Black Friday): 2016-11-25, 2017-11-24.
--     Window = Nov 15-30, because the data shows the sale running ~2 weeks
--     (biggest days: 2016-11-25 11,621 orders; 2017-11-24 9,176; 2017-11-17 9,098).
--   11.11       : Nov 10-12. Included because the brief asked; the data shows no 11.11 spike.
--   Mar 2018 sale: 2018-03-14..03-31. Not a known holiday; found as a volume spike
--     (2018-03-27/28 > 5,000 orders/day). Labelled as a data-found sale.
-- Measures are the same as 05_q1 (unit = order, Internal excluded).

DROP TABLE IF EXISTS event_calendar;
CREATE TABLE event_calendar (event TEXT, start_date TEXT, end_date TEXT);
INSERT INTO event_calendar VALUES
  ('Ramadan (to Eid ul-Fitr)', '2016-06-07', '2016-07-07'),
  ('Ramadan (to Eid ul-Fitr)', '2017-05-27', '2017-06-26'),
  ('Ramadan (to Eid ul-Fitr)', '2018-05-17', '2018-06-16'),
  ('Pre-Eid ul-Adha (14 days)', '2016-08-30', '2016-09-13'),
  ('Pre-Eid ul-Adha (14 days)', '2017-08-19', '2017-09-02'),
  ('Pre-Eid ul-Adha (14 days)', '2018-08-08', '2018-08-22'),
  ('11.11',                     '2016-11-10', '2016-11-12'),
  ('11.11',                     '2017-11-10', '2017-11-12'),
  ('White Friday (Nov 15-30)',  '2016-11-15', '2016-11-30'),
  ('White Friday (Nov 15-30)',  '2017-11-15', '2017-11-30'),
  ('Mar 2018 sale (data-found)', '2018-03-14', '2018-03-31');

DROP VIEW IF EXISTS v_orders_event;
CREATE VIEW v_orders_event AS
SELECT o.*,
       CASE WHEN o.payment_group = 'COD' THEN 'COD' ELSE 'Prepaid' END AS payment_type,
       COALESCE((SELECT e.event FROM event_calendar e
                 WHERE o.order_date BETWEEN e.start_date AND e.end_date
                 LIMIT 1), 'Normal days') AS event
FROM clean_orders o
WHERE o.payment_group <> 'Internal';

-- Q3a. By event period ------------------------------------------------------------
DROP TABLE IF EXISTS q3_events;
CREATE TABLE q3_events AS
SELECT
    event,
    COUNT(DISTINCT order_date)                                         AS days,
    COUNT(*)                                                           AS orders,
    ROUND(1.0 * COUNT(*) / COUNT(DISTINCT order_date))                 AS orders_per_day,
    ROUND(AVG(payment_type = 'COD'), 3)                                AS cod_share,
    ROUND(1.0 * SUM(payment_type = 'COD' AND outcome = 'Returned/refunded')
          / SUM(payment_type = 'COD' AND outcome IN ('Delivered', 'Returned/refunded')), 4) AS cod_return_rate,
    ROUND(1.0 * SUM(payment_type = 'Prepaid' AND outcome = 'Returned/refunded')
          / SUM(payment_type = 'Prepaid' AND outcome IN ('Delivered', 'Returned/refunded')), 4) AS prepaid_return_rate,
    ROUND(1.0 * SUM(payment_type = 'COD' AND outcome = 'Cancelled')
          / SUM(payment_type = 'COD'), 4)                              AS cod_cancel_rate
FROM v_orders_event
GROUP BY event;

SELECT * FROM q3_events ORDER BY orders_per_day DESC;

-- Q3b. By month (for the dashboard trend line) --------------------------------------
-- open_share shows orders still unresolved; high values in the last months mean
-- returns may not have been recorded yet (right-censoring).
DROP TABLE IF EXISTS q3_monthly;
CREATE TABLE q3_monthly AS
SELECT
    order_month,
    COUNT(*)                                                           AS orders,
    ROUND(AVG(payment_type = 'COD'), 3)                                AS cod_share,
    ROUND(1.0 * SUM(payment_type = 'COD' AND outcome = 'Returned/refunded')
          / NULLIF(SUM(payment_type = 'COD' AND outcome IN ('Delivered', 'Returned/refunded')), 0), 4) AS cod_return_rate,
    ROUND(1.0 * SUM(payment_type = 'Prepaid' AND outcome = 'Returned/refunded')
          / NULLIF(SUM(payment_type = 'Prepaid' AND outcome IN ('Delivered', 'Returned/refunded')), 0), 4) AS prepaid_return_rate,
    ROUND(AVG(outcome = 'Open'), 4)                                    AS open_share
FROM v_orders_event
GROUP BY order_month;

SELECT * FROM q3_monthly ORDER BY order_month;

-- Q3c. Calendar month across years (is there a seasonal shape, or just events?)
SELECT strftime('%m', order_date) AS month_num,
       COUNT(*) AS orders,
       ROUND(1.0 * SUM(payment_type = 'COD' AND outcome = 'Returned/refunded')
             / SUM(payment_type = 'COD' AND outcome IN ('Delivered', 'Returned/refunded')), 4) AS cod_return_rate
FROM v_orders_event
GROUP BY 1 ORDER BY 1;
