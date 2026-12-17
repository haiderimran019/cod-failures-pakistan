"""Independent check of the headline numbers.

Reads the raw Kaggle CSV directly with Python's csv module (no SQL, no database)
and recomputes the key figures. Compare the output with the SQL results; matches
are recorded in docs/verification_log.md.

Run from the repo root:
    python3 verify/verify_headline.py
"""
import csv
from collections import defaultdict
from datetime import date

RAW = "data/raw/Pakistan Largest Ecommerce Dataset.csv"

COD = {"cod", "cashatdoorstep"}
INTERNAL = {"customercredit", "productcredit", "marketingexpense", "financesettlement"}
DELIVERED = {"complete", "received", "closed", "exchange"}
RETURNED = {"order_refunded", "refund"}
CANCELLED = {"canceled"}


def parse_date(s):
    m, d, y = (int(x) for x in s.split("/"))
    return date(y, m, d)


# 1. Collapse item rows into orders, written independently of 03_clean_orders.sql
orders = {}
items = 0
with open(RAW, newline="", encoding="utf-8") as f:
    reader = csv.DictReader(f)
    for row in reader:
        if not row["item_id"].strip() and not row["status"].strip():
            continue  # empty padding row
        items += 1
        oid = row["increment_id"].strip()
        value = float(row["price"]) * int(row["qty_ordered"])
        o = orders.get(oid)
        if o is None:
            orders[oid] = {
                "status": row["status"].strip(),
                "pay": row["payment_method"].strip(),
                "cust": row["Customer ID"].strip(),
                "date": parse_date(row["created_at"]),
                "value": value,
            }
        else:
            o["value"] += value

print(f"item rows          : {items:,}")
print(f"orders             : {len(orders):,}")


def ptype(pay):
    if pay in INTERNAL:
        return None
    return "COD" if pay in COD else "Prepaid"


# 2. Q1 rates
c = defaultdict(lambda: defaultdict(int))
returned_value_cod = 0.0
for o in orders.values():
    t = ptype(o["pay"])
    if t is None:
        continue
    c[t]["all"] += 1
    if o["status"] in DELIVERED:
        c[t]["del"] += 1
    elif o["status"] in RETURNED:
        c[t]["ret"] += 1
        if t == "COD":
            returned_value_cod += o["value"]
    elif o["status"] in CANCELLED:
        c[t]["can"] += 1

rr = {}
for t in ("COD", "Prepaid"):
    x = c[t]
    rr[t] = x["ret"] / (x["del"] + x["ret"])
    print(f"{t:8} orders={x['all']:,} cancel_rate={x['can']/x['all']:.4f} "
          f"return_rate={rr[t]:.4f} returned={x['ret']:,}")
print(f"COD/prepaid return ratio : {rr['COD']/rr['Prepaid']:.2f}")
print(f"COD returned value (PKR) : {returned_value_cod:,.0f}")

# 3. Q3: Ramadan COD return rate (same windows as 07_q3_seasonality.sql)
ramadan = [(date(2016, 6, 7), date(2016, 7, 7)),
           (date(2017, 5, 27), date(2017, 6, 26)),
           (date(2018, 5, 17), date(2018, 6, 16))]
d = r = 0
for o in orders.values():
    if ptype(o["pay"]) != "COD":
        continue
    if any(a <= o["date"] <= b for a, b in ramadan):
        if o["status"] in DELIVERED:
            d += 1
        elif o["status"] in RETURNED:
            r += 1
print(f"Ramadan COD return rate  : {r/(d+r):.4f}")

# 4. Q4: first vs repeat COD return rate (first = earliest date, then lowest order id)
by_cust = defaultdict(list)
for oid, o in orders.items():
    if o["cust"] and o["cust"] != "#N/A":
        by_cust[o["cust"]].append((o["date"], oid))
first = {min(v)[1] for v in by_cust.values()}
agg = defaultdict(lambda: [0, 0])
for oid, o in orders.items():
    if ptype(o["pay"]) != "COD" or not o["cust"] or o["cust"] == "#N/A":
        continue
    k = "first" if oid in first else "repeat"
    if o["status"] in DELIVERED:
        agg[k][0] += 1
    elif o["status"] in RETURNED:
        agg[k][1] += 1
for k, (dl, rt) in sorted(agg.items()):
    print(f"COD {k:6} return rate   : {rt/(dl+rt):.4f}")
