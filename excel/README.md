# Excel: data quality checks and pivot summary

**File:** [cod_quality_and_pivot.xlsx](cod_quality_and_pivot.xlsx)

| Sheet | What it does |
|---|---|
| README | Purpose, legend, how to add a native PivotTable |
| Quality_Checks | 14 checks: expected value (from SQL/Python, in blue), actual (Excel formula), PASS/FAIL. Plus a table of raw-file facts found in profiling |
| Pivot_Summary | Outcomes by payment type, COD vs prepaid return rate by category, price band and first/repeat customer, plus a chart |
| Data | 23,176 aggregated rows (payment × outcome × category × price band × month × customer type) = all 408,782 orders |

Every number on Quality_Checks and Pivot_Summary is a formula (SUMIFS/COUNTIFS) over the Data sheet. The file is set to recalculate when Excel opens it, so previews (GitHub, Quick Look) show empty cells until it's opened in Excel.

**Verified:** all 248 formulas were evaluated outside Excel (with `pycel`): 0 errors, 14/14 checks PASS, and every category return rate equals the SQL result in `q2_category`.

**Rebuild:**
```bash
./run_all.sh                                   # writes data/clean/orders_agg.csv
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
.venv/bin/python excel/build_workbook.py
```

**Interview tip:** open Data → Insert → PivotTable (Rows: payment_type, Columns: outcome, Values: Sum of orders). Its totals must match Pivot_Summary table A. This shows the formulas and a native pivot agree.
