"""Build excel/cod_quality_and_pivot.xlsx from the aggregated order extract.

Input : data/clean/orders_agg.csv   (written by sql/10_export_for_dashboard.sql)
Output: excel/cod_quality_and_pivot.xlsx

Every check and summary number in the workbook is an Excel formula over the
Data sheet, so it recalculates if the data is replaced. Reference values that
come from SQL/Python are typed in blue with their source next to them.

Run from the repo root:  python3 excel/build_workbook.py
"""
import csv

from openpyxl import Workbook
from openpyxl.chart import BarChart, Reference
from openpyxl.formatting.rule import CellIsRule, ColorScaleRule
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.table import Table, TableStyleInfo

SRC = "data/clean/orders_agg.csv"
OUT = "excel/cod_quality_and_pivot.xlsx"

FONT = "Arial"
F = Font(name=FONT, size=10)
FB = Font(name=FONT, size=10, bold=True)
FH = Font(name=FONT, size=10, bold=True, color="FFFFFF")
FT = Font(name=FONT, size=14, bold=True)
FBLUE = Font(name=FONT, size=10, color="0000FF")
FGREY = Font(name=FONT, size=9, italic=True, color="595959")
HFILL = PatternFill("solid", fgColor="1F3864")
SUBFILL = PatternFill("solid", fgColor="D9E1F2")
thin = Side(style="thin", color="BFBFBF")
BOX = Border(left=thin, right=thin, top=thin, bottom=thin)
PCT = "0.0%"
NUM = "#,##0"

# ---------------------------------------------------------------- data
with open(SRC, newline="", encoding="utf-8") as f:
    rows = list(csv.reader(f))
header, data = rows[0], rows[1:]
EXPECTED = ["payment_type", "payment_group", "outcome", "main_category", "price_band",
            "order_month", "customer_type", "orders", "order_value"]
# Guard: a missing header row once silently turned the first data row into headers
assert header == EXPECTED, f"unexpected header in {SRC}: {header}"
print(f"input: {len(data)} rows, {sum(int(r[7]) for r in data):,} orders")
N = len(data) + 1  # last data row on the Data sheet

wb = Workbook()

# Data sheet -------------------------------------------------------------
ws_d = wb.active
ws_d.title = "Data"
ws_d.append(header)
for r in data:
    ws_d.append(r[:7] + [int(r[7]), float(r[8])])
for c in ws_d[1]:
    c.font = FH
    c.fill = HFILL
widths = [13, 16, 18, 20, 17, 12, 17, 10, 16]
for i, w in enumerate(widths, 1):
    ws_d.column_dimensions[get_column_letter(i)].width = w
for row in ws_d.iter_rows(min_row=2, max_row=N):
    for c in row:
        c.font = F
    row[7].number_format = NUM
    row[8].number_format = "#,##0.00"
tbl = Table(displayName="OrdersAgg", ref=f"A1:I{N}")
tbl.tableStyleInfo = TableStyleInfo(name="TableStyleLight9", showRowStripes=True)
ws_d.add_table(tbl)
ws_d.freeze_panes = "A2"

# Fixed ranges used by every formula (no whole-column refs: blanks below data
# would be counted as blank categories)
R = {name: f"Data!${col}$2:${col}${N}" for name, col in zip(
    ["ptype", "pgroup", "outcome", "cat", "band", "month", "ctype", "orders", "value"],
    "ABCDEFGHI")}


def sumifs(*crit):
    """SUMIFS on the orders column with (range_name, criterion_formula) pairs."""
    parts = ",".join(f"{R[k]},{v}" for k, v in crit)
    return f"SUMIFS({R['orders']},{parts})"


def header_row(ws, row, labels, col=1):
    for i, lab in enumerate(labels):
        c = ws.cell(row=row, column=col + i, value=lab)
        c.font = FH
        c.fill = HFILL
        c.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)
        c.border = BOX


def style_range(ws, r1, r2, c1, c2):
    for r in range(r1, r2 + 1):
        for c in range(c1, c2 + 1):
            cell = ws.cell(row=r, column=c)
            cell.border = BOX
            if cell.font != FBLUE and cell.font != FB:
                cell.font = F


# ---------------------------------------------------------------- README
ws_r = wb.create_sheet("README", 0)
ws_r.column_dimensions["A"].width = 110
lines = [
    ("COD vs prepaid: data quality checks and pivot summary", FT),
    ("", F),
    ("Purpose", FB),
    ("Excel cross-check of the SQL analysis. Every number on Quality_Checks and Pivot_Summary is a formula over the Data sheet.", F),
    ("", F),
    ("Sheets", FB),
    ("Quality_Checks: data checks with expected value, actual (formula) and PASS/FAIL. Expected values come from SQL/Python (source in column F).", F),
    ("Pivot_Summary: outcome counts and return rates by payment type, category, price band and customer type, plus a chart.", F),
    ("Data: one row per combination of payment / outcome / category / price band / month / customer type, with order count and goods value (PKR).", F),
    ("", F),
    ("Legend", FB),
    ("Blue text = reference value typed in (from SQL or Python; source given). Black text = formula. Edit only blue cells or the Data sheet.", F),
    ("", F),
    ("Key definition", FB),
    ("Return rate = Returned/refunded orders / (Delivered + Returned/refunded orders). Unit = order. 'Internal' payment methods excluded.", F),
    ("Cancel rate is NOT comparable across payment types: prepaid 'cancellations' are mostly failed checkout payments (see README in the repo).", F),
    ("", F),
    ("Native PivotTable (optional, good to show in interviews)", FB),
    ("Click any cell in Data > Insert > PivotTable. Rows: payment_type. Columns: outcome. Values: Sum of orders. The totals must match Pivot_Summary table A.", F),
    ("", F),
    ("Refresh", FB),
    ("Rebuild from the repo root: ./run_all.sh  then  python3 excel/build_workbook.py", F),
    ("Data period: Jul 2016 – Aug 2018 (old data: patterns, not current numbers).", FGREY),
]
for i, (text, font) in enumerate(lines, 1):
    c = ws_r.cell(row=i, column=1, value=text)
    c.font = font
    c.alignment = Alignment(wrap_text=True, vertical="top")

# ---------------------------------------------------------------- Quality_Checks
ws_q = wb.create_sheet("Quality_Checks", 1)
ws_q["A1"] = "Data quality checks"
ws_q["A1"].font = FT
ws_q["A2"] = "Status = PASS when |Actual − Expected| ≤ Tolerance. Blue = typed reference value."
ws_q["A2"].font = FGREY
header_row(ws_q, 4, ["#", "Check", "Expected", "Actual (formula)", "Tolerance", "Source of expected value", "Status"])
total = f"SUM({R['orders']})"
outc = ["Delivered", "Cancelled", "Returned/refunded", "Open", "Other"]
checks = [
    ("Total orders", 408782, f"={total}", 0, "SQL 04 V2; Python verify_headline.py"),
    ("Outcome groups add up to total", "=D5", "=" + "+".join(sumifs(("outcome", f'"{o}"')) for o in outc), 0, "Formula: must equal row 1"),
    ("Payment types add up to total", "=D5", "=" + "+".join(sumifs(("ptype", f'"{p}"')) for p in ["COD", "Prepaid", "Internal"]), 0, "Formula: must equal row 1"),
    ("Unmapped payment methods", 0, f'=COUNTIFS({R["pgroup"]},"Unmapped")', 0, "SQL 04 V7"),
    ("Blank categories (should be 'Unknown')", 0, f'=COUNTIFS({R["cat"]},"")', 0, "Cleaning rule C4"),
    ("Total goods value, PKR", 4195307997, f"=ROUND(SUM({R['value']}),0)", 1, "SQL 04 V5 (raw = clean)"),
    ("COD orders (excl. Internal)", 183093, "=" + sumifs(("ptype", '"COD"')), 0, "SQL 05 Q1a; Python"),
    ("Prepaid orders", 220417, "=" + sumifs(("ptype", '"Prepaid"')), 0, "SQL 05 Q1a; Python"),
    ("COD return rate", 0.2578,
     "=" + sumifs(("ptype", '"COD"'), ("outcome", '"Returned/refunded"'))
     + "/(" + sumifs(("ptype", '"COD"'), ("outcome", '"Returned/refunded"')) + "+" + sumifs(("ptype", '"COD"'), ("outcome", '"Delivered"')) + ")",
     0.00005, "SQL 05 Q1a; Python"),
    ("Prepaid return rate", 0.1012,
     "=" + sumifs(("ptype", '"Prepaid"'), ("outcome", '"Returned/refunded"'))
     + "/(" + sumifs(("ptype", '"Prepaid"'), ("outcome", '"Returned/refunded"')) + "+" + sumifs(("ptype", '"Prepaid"'), ("outcome", '"Delivered"')) + ")",
     0.00005, "SQL 05 Q1a; Python"),
    ("Orders with unknown customer", 9, "=" + sumifs(("ctype", '"Unknown customer"')), 0, "Cleaning rule C2b"),
    ("First orders = known customers", 115326, "=" + sumifs(("ctype", '"First order"')), 0, "SQL 04 V10"),
    ("Orders in first month (2016-07)", 7265, "=" + sumifs(("month", '"2016-07"')), 0, "SQL clean_orders by order_month"),
    ("Orders in last month (2018-08)", 7828, "=" + sumifs(("month", '"2018-08"')), 0, "SQL clean_orders by order_month"),
]
for i, (name, exp, act, tol, src) in enumerate(checks):
    r = 5 + i
    ws_q.cell(row=r, column=1, value=i + 1)
    ws_q.cell(row=r, column=2, value=name)
    e = ws_q.cell(row=r, column=3, value=exp)
    if not (isinstance(exp, str) and exp.startswith("=")):
        e.font = FBLUE
    ws_q.cell(row=r, column=4, value=act)
    t = ws_q.cell(row=r, column=5, value=tol)
    t.font = FBLUE
    ws_q.cell(row=r, column=6, value=src)
    ws_q.cell(row=r, column=7, value=f'=IF(ABS(D{r}-C{r})<=E{r},"PASS","FAIL")')
    fmt = PCT if isinstance(exp, float) and exp < 1 else NUM
    if "rate" in name:
        fmt = "0.00%"
    for col in (3, 4):
        ws_q.cell(row=r, column=col).number_format = fmt
    ws_q.cell(row=r, column=5).number_format = "0.000%" if "rate" in name else NUM
last_check = 4 + len(checks)
style_range(ws_q, 5, last_check, 1, 7)
r_sum = last_check + 2
ws_q.cell(row=r_sum, column=2, value="Checks passed").font = FB
ws_q.cell(row=r_sum, column=4, value=f'=COUNTIF(G5:G{last_check},"PASS")&" / "&(COUNTIF(G5:G{last_check},"PASS")+COUNTIF(G5:G{last_check},"FAIL"))').font = FB

# Raw-file facts (documented, from SQL profiling; not formula-checkable here)
r0 = r_sum + 3
ws_q.cell(row=r0 - 1, column=1, value="Raw file facts (from profiling; the raw file is not in this workbook)").font = FB
header_row(ws_q, r0, ["#", "Fact", "Value", "", "", "Source", "Action taken"])
facts = [
    ("CSV records", 1048575, "Python csv + SQL 01", "Loaded untouched"),
    ("Fully empty padding rows", 464051, "Step 0 / SQL 01", "Dropped (C1)"),
    ("Data rows (items)", 584524, "SQL 01 check 2", "Kept"),
    ("Unnamed always-empty columns", 5, "Step 0", "Dropped (C11)"),
    ("Order ids with '-1' suffix", 6, "SQL 02 P3", "Kept as text ids (C2a)"),
    ("customer_id holding Excel's N/A error text", 11, "SQL 02 P2", "Set to NULL (C2b)"),
    ("Blank or '\\N' status rows", 19, "SQL 02 P2", "'unknown' → outcome Other (C3)"),
    ("Blank or '\\N' category rows", 8014, "SQL 02 P2", "'Unknown' (C4)"),
    ("Multi-item orders with repeated grand_total", 81854, "SQL 02 P7", "Never summed per item (C8)"),
]
for i, (fact, val, src, act) in enumerate(facts):
    r = r0 + 1 + i
    ws_q.cell(row=r, column=1, value=i + 1)
    ws_q.cell(row=r, column=2, value=fact)
    c = ws_q.cell(row=r, column=3, value=val)
    c.font = FBLUE
    c.number_format = NUM
    ws_q.cell(row=r, column=6, value=src)
    ws_q.cell(row=r, column=7, value=act)
style_range(ws_q, r0 + 1, r0 + len(facts), 1, 7)
for r in range(r0 + 1, r0 + len(facts) + 1):
    ws_q.cell(row=r, column=3).font = FBLUE
for r in range(5, last_check + 1):
    if not (isinstance(ws_q.cell(row=r, column=3).value, str)):
        ws_q.cell(row=r, column=3).font = FBLUE
    ws_q.cell(row=r, column=5).font = FBLUE
for col, w in zip("ABCDEFG", [5, 42, 16, 18, 11, 34, 30]):
    ws_q.column_dimensions[col].width = w
ws_q.conditional_formatting.add(
    f"G5:G{last_check}",
    CellIsRule(operator="equal", formula=['"PASS"'], fill=PatternFill("solid", fgColor="C6EFCE")))
ws_q.conditional_formatting.add(
    f"G5:G{last_check}",
    CellIsRule(operator="equal", formula=['"FAIL"'], fill=PatternFill("solid", fgColor="FFC7CE")))
ws_q.freeze_panes = "A5"

# ---------------------------------------------------------------- Pivot_Summary
ws_p = wb.create_sheet("Pivot_Summary", 2)
ws_p["A1"] = "Pivot summary: COD vs prepaid outcomes (unit = order)"
ws_p["A1"].font = FT
ws_p["A2"] = "Return rate = Returned/refunded ÷ (Delivered + Returned/refunded). Internal payments excluded except in the Internal row."
ws_p["A2"].font = FGREY

# Table A: payment type x outcome
ws_p["A4"] = "A. Outcomes by payment type"
ws_p["A4"].font = FB
header_row(ws_p, 5, ["Payment", "Delivered", "Cancelled", "Returned/refunded", "Open", "Other", "Total", "Cancel rate", "Return rate"])
pay_rows = [("COD", "ptype", "COD"), ("Prepaid (all)", "ptype", "Prepaid"),
            ("  Prepaid online", "pgroup", "Prepaid online"), ("  Prepaid voucher", "pgroup", "Prepaid voucher"),
            ("Internal (excluded)", "ptype", "Internal")]
for i, (label, key, val) in enumerate(pay_rows):
    r = 6 + i
    ws_p.cell(row=r, column=1, value=label)
    for j, o in enumerate(outc):
        c = ws_p.cell(row=r, column=2 + j, value="=" + sumifs((key, f'"{val}"'), ("outcome", f'"{o}"')))
        c.number_format = NUM
    ws_p.cell(row=r, column=7, value=f"=SUM(B{r}:F{r})").number_format = NUM
    ws_p.cell(row=r, column=8, value=f"=IFERROR(C{r}/G{r},0)").number_format = PCT
    ws_p.cell(row=r, column=9, value=f"=IFERROR(D{r}/(B{r}+D{r}),0)").number_format = PCT
style_range(ws_p, 6, 10, 1, 9)
ws_p["A12"] = "COD ÷ prepaid return rate"
ws_p["A12"].font = FB
ws_p["B12"] = "=IFERROR(I6/I7,0)"
ws_p["B12"].number_format = '0.00"×"'
ws_p["B12"].font = FB
ws_p["C12"] = "Gap (points)"
ws_p["D12"] = "=I6-I7"
ws_p["D12"].number_format = PCT


def segment_table(top, title, key, segments, label):
    ws_p.cell(row=top, column=1, value=title).font = FB
    header_row(ws_p, top + 1, [label, "COD settled", "COD returned", "COD return rate",
                               "Prepaid settled", "Prepaid returned", "Prepaid return rate", "Gap (points)"])
    for i, seg in enumerate(segments):
        r = top + 2 + i
        ws_p.cell(row=r, column=1, value=seg)
        s = f'$A{r}'
        ws_p.cell(row=r, column=2, value="=" + sumifs(("ptype", '"COD"'), (key, s), ("outcome", '"Delivered"'))
                  + "+" + sumifs(("ptype", '"COD"'), (key, s), ("outcome", '"Returned/refunded"'))).number_format = NUM
        ws_p.cell(row=r, column=3, value="=" + sumifs(("ptype", '"COD"'), (key, s), ("outcome", '"Returned/refunded"'))).number_format = NUM
        ws_p.cell(row=r, column=4, value=f"=IFERROR(C{r}/B{r},0)").number_format = PCT
        ws_p.cell(row=r, column=5, value="=" + sumifs(("ptype", '"Prepaid"'), (key, s), ("outcome", '"Delivered"'))
                  + "+" + sumifs(("ptype", '"Prepaid"'), (key, s), ("outcome", '"Returned/refunded"'))).number_format = NUM
        ws_p.cell(row=r, column=6, value="=" + sumifs(("ptype", '"Prepaid"'), (key, s), ("outcome", '"Returned/refunded"'))).number_format = NUM
        ws_p.cell(row=r, column=7, value=f"=IFERROR(F{r}/E{r},0)").number_format = PCT
        ws_p.cell(row=r, column=8, value=f"=D{r}-G{r}").number_format = PCT
    end = top + 1 + len(segments)
    style_range(ws_p, top + 2, end, 1, 8)
    ws_p.conditional_formatting.add(
        f"D{top + 2}:D{end}",
        ColorScaleRule(start_type="min", start_color="FFFFFF", end_type="max", end_color="F8696B"))
    return top + 2, end


cats = sorted({r[3] for r in data})
bands = sorted({r[4] for r in data})
c_start, c_end = segment_table(14, "B. By main category (sorted A–Z; use Data > Sort to rank)", "cat", cats, "Category")
b_start, b_end = segment_table(c_end + 3, "C. By order value band (PKR)", "band", bands, "Price band")
t_start, t_end = segment_table(b_end + 3, "D. First vs repeat customers", "ctype", ["First order", "Repeat order"], "Customer type")

# Chart: COD vs prepaid return rate by category
ch = BarChart()
ch.type = "bar"
ch.style = 10
ch.title = "Return rate by category: COD vs prepaid"
ch.y_axis.title = "Return rate"
ch.y_axis.number_format = "0%"
ch.add_data(Reference(ws_p, min_col=4, min_row=c_start - 1, max_row=c_end), titles_from_data=True)
ch.add_data(Reference(ws_p, min_col=7, min_row=c_start - 1, max_row=c_end), titles_from_data=True)
ch.set_categories(Reference(ws_p, min_col=1, min_row=c_start, max_row=c_end))
ch.height, ch.width = 11, 18
ch.roundedCorners = False
ch.legend.position = "b"
ch.legend.overlay = False
ch.title.overlay = False
ch.y_axis.title.overlay = False
ch.x_axis.delete = False
ch.y_axis.delete = False
ws_p.add_chart(ch, "K4")

for col, w in zip("ABCDEFGHI", [24, 13, 13, 17, 14, 15, 17, 13, 12]):
    ws_p.column_dimensions[col].width = w
ws_p.freeze_panes = "A4"

# No cached values are stored (openpyxl can't calculate), so ask Excel to
# recalculate everything when the file is opened.
from openpyxl.workbook.properties import CalcProperties
wb.calculation = CalcProperties(fullCalcOnLoad=True)
wb.save(OUT)
print(f"saved {OUT}: {N - 1} data rows, {len(checks)} checks")
