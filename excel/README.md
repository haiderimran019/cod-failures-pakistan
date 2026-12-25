# Excel: data quality checks and pivot summary

**File:** [cod_quality_and_pivot.xlsx](cod_quality_and_pivot.xlsx)

| Sheet | What it does |
|---|---|
| README | Purpose, legend, how to add a native PivotTable |
| Quality_Checks | 14 checks: expected value (from SQL/Python, in blue), actual (Excel formula), PASS/FAIL. Plus a table of raw-file facts found in profiling |
| Pivot_Summary | Outcomes by payment type, COD vs prepaid return rate by category, price band and first/repeat customer, plus a chart |
| Data | 23,176 aggregated rows (payment × outcome × category × price band × month × customer type) = all 408,782 orders |

Every number on Quality_Checks and Pivot_Summary is a formula (SUMIFS/COUNTIFS) over the Data sheet. The committed file also stores the calculated values, so previews show numbers, and Excel recalculates on open.

**Verified twice:**
- LibreOffice Calc recalculated all 248 formulas with **0 errors**; Quality_Checks shows **14 / 14 PASS**; COD 25.78% vs prepaid 10.12% = 2.55×.
- `pycel`, a Python formula engine, gave the same results when it was run once by hand (it isn't needed to build the workbook), and every category return rate equals the SQL result in `q2_category`.

**Rebuild:**
```bash
./run_all.sh                                   # writes data/clean/orders_agg.csv
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
.venv/bin/python excel/build_workbook.py
```
A fresh build has formulas but no stored values until Excel (or LibreOffice) recalculates it.

**Try it yourself:** open Data → Insert → PivotTable (Rows: payment_type, Columns: outcome, Values: Sum of orders). Its totals must match Pivot_Summary table A. This shows the formulas and a native pivot agree.
