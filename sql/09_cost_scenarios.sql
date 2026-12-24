-- 09_cost_scenarios.sql
-- COST: What do failed (returned) COD orders cost? Low / mid / high.
-- Input   : clean_orders, clean_items, q1_summary (from 05)
-- Output  : cost_assumptions, q5_cost (tables used by the dashboard), result sets
-- Run     : /usr/bin/sqlite3 -header -column data/cod.db < sql/09_cost_scenarios.sql
--
-- What is MEASURED (from data):
--   * returned COD orders and their goods value
--   * recovery: share of returned COD orders where the same customer received
--     the same SKU within 30 days (the sale was not really lost)
--   * avoidable share: returns above the prepaid return rate
--       = (COD return rate - prepaid return rate) / COD return rate
--   * data period length, to annualise
-- What is ASSUMED (cost_assumptions table, justified in docs/cost_assumptions.md):
--   courier cost each way, handling per return, damaged/unsellable share,
--   gross margin on lost sales. These are 2016-18 PKR ballpark values, not
--   observed costs. Change them in the table and re-run.
--
-- Formulas, per scenario:
--   cash_cost      = returns x (forward + return shipping + handling)
--                    + returned_value x unsellable_share
--   lost_margin    = returned_value x (1 - recovery) x gross_margin
--   total_cost     = cash_cost + lost_margin
--   avoidable_cost = total_cost x avoidable_share
--   per_year       = value x 365 / days_in_data

DROP TABLE IF EXISTS cost_assumptions;
CREATE TABLE cost_assumptions (
    scenario            TEXT PRIMARY KEY,
    forward_ship_pkr    REAL,  -- courier fee to deliver one parcel
    return_ship_pkr     REAL,  -- courier fee to bring it back (return-to-origin)
    handling_pkr        REAL,  -- receiving, checking, restocking one return
    unsellable_share    REAL,  -- share of returned goods value written off (damaged, outdated)
    gross_margin        REAL   -- seller margin lost on sales that never happen
);
INSERT INTO cost_assumptions VALUES
  ('Low',  120,  60,  30, 0.02, 0.10),
  ('Mid',  180, 150,  75, 0.05, 0.15),
  ('High', 250, 250, 150, 0.10, 0.20);

DROP TABLE IF EXISTS tmp_order_sku;
CREATE TEMP TABLE tmp_order_sku AS SELECT DISTINCT order_id, sku FROM clean_items;
CREATE INDEX tmp_ix1 ON tmp_order_sku(order_id, sku);

DROP TABLE IF EXISTS q5_cost;
CREATE TABLE q5_cost AS
WITH measured AS (
    SELECT
        (SELECT returned FROM q1_summary WHERE payment_group = 'COD')            AS cod_returns,
        (SELECT returned_value_pkr FROM q1_summary WHERE payment_group = 'COD')  AS cod_returned_value,
        (SELECT (c.return_rate - p.return_rate) / c.return_rate
           FROM q1_summary c, q1_summary p
          WHERE c.payment_group = 'COD' AND p.payment_group = 'Prepaid (all)')   AS avoidable_share,
        (SELECT julianday(MAX(order_date)) - julianday(MIN(order_date)) + 1
           FROM
           clean_orders)                                                     AS days_in_data,
        (SELECT AVG(EXISTS (
                    SELECT 1
                    FROM tmp_order_sku x
                    JOIN tmp_order_sku y ON y.sku = x.sku
                    JOIN clean_orders  b ON b.order_id = y.order_id
                    WHERE x.order_id = a.order_id
                      AND b.customer_id = a.customer_id
                      AND b.order_id <> a.order_id
                      AND b.outcome = 'Delivered'
                      AND b.order_date BETWEEN a.order_date AND date(a.order_date, '+30 day')))
           FROM clean_orders a
          WHERE a.payment_group = 'COD' AND a.outcome = 'Returned/refunded'
            AND a.customer_id IS NOT NULL)                                        AS recovery_30d
),
calc AS (
    SELECT a.scenario, m.*,
           m.cod_returns * (a.forward_ship_pkr + a.return_ship_pkr + a.handling_pkr)
             + m.cod_returned_value * a.unsellable_share                          AS cash_cost,
           m.cod_returned_value * (1 - m.recovery_30d) * a.gross_margin          AS lost_margin
    FROM cost_assumptions a CROSS JOIN measured m
)
SELECT
    scenario,
    cod_returns,
    ROUND(cod_returned_value)                                     AS cod_returned_value_pkr,
    ROUND(cod_returned_value * (1 - recovery_30d))                AS revenue_not_recovered_pkr,
    ROUND(recovery_30d, 4)                                        AS recovery_30d,
    ROUND(avoidable_share, 4)                                     AS avoidable_share,
    ROUND(days_in_data)                                           AS days_in_data,
    ROUND(cash_cost)                                              AS cash_cost_pkr,
    ROUND(lost_margin)                                            AS lost_margin_pkr,
    ROUND(cash_cost + lost_margin)                                AS total_cost_pkr,
    ROUND((cash_cost + lost_margin) * avoidable_share)            AS avoidable_cost_pkr,
    ROUND((cash_cost + lost_margin) * 365 / days_in_data)         AS total_cost_per_year_pkr,
    ROUND((cash_cost + lost_margin) * avoidable_share * 365 / days_in_data) AS avoidable_cost_per_year_pkr,
    ROUND((cash_cost + lost_margin) / cod_returns)                AS cost_per_return_pkr
FROM calc;

SELECT * FROM q5_cost ORDER BY CASE scenario WHEN 'Low' THEN 1 WHEN 'Mid' THEN 2 ELSE 3 END;

-- Sensitivity: which assumption moves the mid total most? Swing each input
-- from its Low to its High value, holding the others at Mid.
WITH m AS (SELECT cod_returns AS n, cod_returned_value_pkr AS v, recovery_30d AS r FROM q5_cost WHERE scenario = 'Mid'),
lo AS (SELECT * FROM cost_assumptions WHERE scenario = 'Low'),
mi AS (SELECT * FROM cost_assumptions WHERE scenario = 'Mid'),
hi AS (SELECT * FROM cost_assumptions WHERE scenario = 'High')
SELECT 'forward_ship' AS input, ROUND(m.n * (hi.forward_ship_pkr - lo.forward_ship_pkr)) AS swing_pkr FROM m, lo, mi, hi
UNION ALL SELECT 'return_ship',      ROUND(m.n * (hi.return_ship_pkr - lo.return_ship_pkr))   FROM m, lo, mi, hi
UNION ALL SELECT 'handling',         ROUND(m.n * (hi.handling_pkr - lo.handling_pkr))         FROM m, lo, mi, hi
UNION ALL SELECT 'unsellable_share', ROUND(m.v * (hi.unsellable_share - lo.unsellable_share)) FROM m, lo, mi, hi
UNION ALL SELECT 'gross_margin',     ROUND(m.v * (1 - m.r) * (hi.gross_margin - lo.gross_margin)) FROM m, lo, mi, hi
ORDER BY swing_pkr DESC;

-- Concentration: share of COD returned value from orders of PKR 25,000+
-- (56% of them are phones and tablets; almost none is above PKR 100,000, a likely COD cap).
SELECT ROUND(100.0 * SUM(CASE WHEN order_value >= 25000 THEN order_value END) / SUM(order_value), 1)
           AS pct_of_returned_value_from_25k_plus,
       ROUND(100.0 * SUM(order_value >= 25000) / COUNT(*), 1) AS pct_of_returned_orders_25k_plus
FROM clean_orders
WHERE payment_group = 'COD' AND outcome = 'Returned/refunded';
