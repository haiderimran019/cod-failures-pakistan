# Verification log

Every headline number was produced by independent routes:
1. **SQL:** `run_all.sh` (raw CSV → SQLite → `sql/00`–`10`)
2. **Python:** [verify/verify_headline.py](../verify/verify_headline.py), which reads the raw CSV directly with the `csv` module, no database, and re-implements the order grouping and status/payment rules from scratch

3. **Excel:** SUMIFS formulas in [excel/cod_quality_and_pivot.xlsx](../excel/cod_quality_and_pivot.xlsx) over an aggregated extract (14/14 checks PASS, 248 formulas evaluated with 0 errors).

| Number | Value | Where used | SQL file | Python check | Match? | Excel pivot check | Date |
|---|---|---|---|---|---|---|---|
| Item rows (non-empty) | 584,524 | README, cleaning log | 01, 04 (V1) | 584,524 | ✅ | | 2026-12-17 |
| Orders | 408,782 | README | 03, 04 (V2) | 408,782 | ✅ | ✅ Excel formulas | 2026-12-17 |
| COD orders (excl. Internal) | 183,093 | README, dashboard | 05 Q1a | 183,093 | ✅ | ✅ Excel formulas | 2026-12-17 |
| Prepaid orders | 220,417 | README, dashboard | 05 Q1a | 220,417 | ✅ | ✅ Excel formulas | 2026-12-17 |
| COD return rate | 25.78% | headline | 05 Q1a | 0.2578 | ✅ | ✅ Excel formulas | 2026-12-17 |
| Prepaid return rate | 10.12% | headline | 05 Q1a | 0.1012 | ✅ | ✅ Excel formulas | 2026-12-17 |
| COD / prepaid return ratio | 2.55× | headline | 05 Q1b | 2.55 | ✅ | ✅ Excel formulas | 2026-12-17 |
| COD cancel rate | 7.85% | README | 05 Q1a | 0.0785 | ✅ | | 2026-12-17 |
| Prepaid cancel rate | 60.90% | README | 05 Q1a | 0.6090 | ✅ | | 2026-12-17 |
| COD returned orders | 43,268 | cost | 05, 09 | 43,268 | ✅ | | 2026-12-17 |
| COD returned goods value | PKR 237,377,591 | cost | 05, 09 | 237,377,591 | ✅ | | 2026-12-17 |
| Ramadan COD return rate | 33.92% | Q3 finding | 07 Q3a | 0.3392 | ✅ | | 2026-12-17 |
| COD first-order return rate | 24.62% | Q4 finding | 08 Q4c | 0.2462 | ✅ | | 2026-12-17 |
| COD repeat-order return rate | 26.46% | Q4 finding | 08 Q4c | 0.2646 | ✅ | | 2026-12-17 |

## Checked by SQL only (second query, not a second tool)
| Number | Value | Check |
|---|---|---|
| Ratio without 100+ order accounts | 2.64× | 05 Q1d re-computes on a subset; direction and size unchanged |
| Prepaid-online cancelled → same-SKU reorder within 1 day | 54.4% (vs 22.6% after delivered) | Same result in an ad-hoc query and 05 Q1c, written separately |
| Returned COD first order → 2nd COD order return rate | 43.5% (vs 21.3%) | 08 Q4d |
| Recovery within 30 days | 12.82% | 09 and an ad-hoc query, written separately |
| Cost scenarios | see q5_cost | arithmetic is in SQL; spot-check the mid row by hand: 43,268 × (180+150+75) + 237,377,591 × 0.05 = 29,392,420 cash cost ✅ |

## Still to do by you
- [ ] Rebuild once with `./run_all.sh` and compare to this table
- [ ] Open the workbook in Excel and confirm Quality_Checks shows 14 / 14 (and optionally build the native PivotTable described in excel/README.md)
- [ ] Check the Eid/Ramadan dates in `07_q3_seasonality.sql` against a published Pakistan calendar

## Bug caught by verification
The first Excel build showed **408,779** orders instead of 408,782. Cause: the aggregated CSV was exported without a header row (`sqlite3 -header -csv` turns headers off again in this sqlite version), so the first data row (3 orders) was read as column names. Fixed by exporting from `sql/10_export_for_powerbi.sql` with `.headers on`, and adding a header assertion to `excel/build_workbook.py`.
