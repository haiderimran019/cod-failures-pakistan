-- 10_export_for_dashboard.sql
-- Purpose : Export the result tables as CSV for the dashboard (Tableau or Power BI) and Excel.
-- Input   : clean_orders, q1_summary, q2_category, q2_price_band, q3_events,
--           q3_monthly, q4_repeat, q4_summary, q4_history, q1_retry, q5_cost, cost_assumptions
-- Output  : dashboard/data/*.csv  (small summary tables, committed to git)
--           data/clean/orders_agg.csv (~23k rows for Excel, not committed)
--           data/clean/clean_orders.csv (order-level fact table, ~409k rows,
--           NOT committed: regenerate with run_all.sh)
-- Notes   : .headers/.mode/.once are sqlite3 CLI commands. Run from repo root.
-- Run     : /usr/bin/sqlite3 data/cod.db < sql/10_export_for_dashboard.sql

.headers on
.mode csv

-- Fact table: one row per order, with the fields the dashboard slices on
.once data/clean/clean_orders.csv
SELECT order_id, customer_id, order_date, order_month, order_year,
       payment_method, payment_group,
       CASE WHEN payment_group = 'COD' THEN 'COD'
            WHEN payment_group = 'Internal' THEN 'Internal'
            ELSE 'Prepaid' END AS payment_type,
       status, outcome, main_category, price_band,
       n_items, n_units, ROUND(order_value, 2) AS order_value,
       ROUND(order_grand_total, 2) AS order_grand_total,
       customer_order_seq,
       CASE WHEN customer_order_seq = 1 THEN 'First order'
            WHEN customer_order_seq > 1 THEN 'Repeat order' END AS customer_type
FROM clean_orders
ORDER BY order_date, order_id;

-- Aggregated extract for the Excel workbook (excel/build_workbook.py):
-- one row per payment / outcome / category / band / month / customer type
.once data/clean/orders_agg.csv
SELECT CASE WHEN payment_group = 'COD' THEN 'COD'
            WHEN payment_group = 'Internal' THEN 'Internal'
            ELSE 'Prepaid' END AS payment_type,
       payment_group, outcome, main_category, price_band, order_month,
       CASE WHEN customer_order_seq = 1 THEN 'First order'
            WHEN customer_order_seq > 1 THEN 'Repeat order'
            ELSE 'Unknown customer' END AS customer_type,
       COUNT(*) AS orders,
       ROUND(SUM(order_value), 2) AS order_value
FROM clean_orders
GROUP BY 1, 2, 3, 4, 5, 6, 7
ORDER BY 1, 2, 3, 4, 5, 6, 7;

.once dashboard/data/q1_summary.csv
SELECT * FROM q1_summary;

.once dashboard/data/q1_retry.csv
SELECT * FROM q1_retry ORDER BY payment_group, outcome;

.once dashboard/data/q2_category.csv
SELECT * FROM q2_category ORDER BY cod_return_rate DESC;

.once dashboard/data/q2_price_band.csv
SELECT * FROM q2_price_band ORDER BY segment;

.once dashboard/data/q3_events.csv
SELECT * FROM q3_events ORDER BY orders_per_day DESC;

.once dashboard/data/q3_monthly.csv
SELECT * FROM q3_monthly ORDER BY order_month;

.once dashboard/data/q4_repeat.csv
SELECT * FROM q4_repeat ORDER BY cohort, payment_type, order_seq_band;

.once dashboard/data/q4_summary.csv
SELECT * FROM q4_summary ORDER BY cohort, customer_type;

.once dashboard/data/q4_history.csv
SELECT * FROM q4_history ORDER BY first_outcome;

.once dashboard/data/q5_cost.csv
SELECT * FROM q5_cost ORDER BY CASE scenario WHEN 'Low' THEN 1 WHEN 'Mid' THEN 2 ELSE 3 END;

.once dashboard/data/cost_assumptions.csv
SELECT * FROM cost_assumptions;

.mode list
SELECT 'export done';
