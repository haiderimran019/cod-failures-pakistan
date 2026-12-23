# SQL scripts

Run in numeric order. Each file starts with a header comment: purpose, input table, output table, and what you checked.

| File | Purpose |
|---|---|
| 00_create_schema.sql | Create `raw_orders` (all columns as text) and `clean_orders` |
| 01_load_raw.sql | Load the CSV untouched |
| 02_profile_raw.sql | Row counts, nulls, distinct values, duplicates, date range |
| 03_clean_orders.sql | Cleaning into `clean_orders` (one logged step per change) |
| 04_validate_clean.sql | Row reconciliation raw vs clean; sanity checks |
| 05_q1_cod_vs_prepaid.sql | Main question: cancellation rate COD vs prepaid |
| 06_q2_category_price_band.sql | Category and price-band failure rates |
| 07_q3_seasonality.sql | Month / Eid / sale-event pattern |
| 08_q4_repeat_vs_first_time.sql | Repeat vs first-time customers |
| 09_cost_scenarios.sql | Low / mid / high lost-revenue estimate |
| 10_export_for_dashboard.sql | Tables/views for the dashboard |
| 11_adjusted_gap.sql | COD vs prepaid with category, price and quarter held equal; test-order check |
| 12_risk_features.sql | Point-in-time features for the return-risk model |
| 13_history_by_gap.sql | Does the customer-history effect survive a 30-day gap? |

**Interview rule:** for every file, be able to say what each clause does and what the result means.
