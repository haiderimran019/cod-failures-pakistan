"""Write a small synthetic CSV with the same columns and the same mess as the Kaggle file.

The real file is 100 MB and can't be redistributed, so CI runs the whole pipeline on this instead.
Every kind of dirt that sql/03 cleans is planted here on purpose, in known amounts, so the tests can
check exact counts. The numbers are invented: never quote results from this file.

Usage: python tests/make_sample.py [output.csv]
"""
from __future__ import annotations

import csv
import random
import sys
from datetime import date, timedelta
from pathlib import Path

HEADER = ["item_id", "status", "created_at", "sku", "price", "qty_ordered", "grand_total", "increment_id",
          "category_name_1", "sales_commission_code", "discount_amount", "payment_method", "Working Date",
          "BI Status", " MV ", "Year", "Month", "Customer Since", "M-Y", "FY", "Customer ID", "", "", "", "", ""]
CATEGORIES = {"Mobiles & Tablets": (15000, 0.34), "Men's Fashion": (900, 0.20), "Superstore": (400, 0.15),
              "Entertainment": (30000, 0.36), "Beauty & Grooming": (600, 0.18)}
PLANTED = {"orders": 6000, "padding_rows": 250, "blank_status": 3, "null_category": 40,
           "unknown_customer": 5, "reissued_orders": 4, "excel_error_bi_status": 1}


def rows(seed: int = 7):
    rng = random.Random(seed)
    item_id, start = 1000, date(2016, 7, 1)
    names = list(CATEGORIES)
    for n in range(PLANTED["orders"]):
        day = start + timedelta(days=int(n / PLANTED["orders"] * 780))
        customer = rng.randint(1, 1500)
        cod = rng.random() < 0.5
        pay = "cod" if cod else rng.choice(["Payaxis", "Easypay", "jazzvoucher"])
        cat = rng.choices(names, weights=[3, 3, 2, 1, 2])[0]
        base, risk = CATEGORIES[cat]
        risk = risk + (0.15 if customer % 7 == 0 else 0) if cod else risk * 0.5
        u = rng.random()
        status = "canceled" if u < (0.08 if cod else 0.5) else ("order_refunded" if rng.random() < risk else "complete")
        oid = str(100000000 + n) + ("-1" if n < PLANTED["reissued_orders"] else "")
        if n < PLANTED["reissued_orders"]:
            oid = f"{100000000 + PLANTED['orders'] - 1 - n}-1"      # same number as a later order, plus a suffix
        cust = "#N/A" if 100 <= n < 100 + PLANTED["unknown_customer"] else str(customer)
        lines = [(rng.randint(1, 3), round(base * rng.uniform(0.4, 1.8))) for _ in range(rng.choice([1, 1, 1, 2, 3]))]
        total = sum(q * p for q, p in lines)
        for k, (qty, price) in enumerate(lines):
            item_id += 1
            s = r"\N" if 200 <= n < 200 + PLANTED["blank_status"] else status
            c = r"\N" if 300 <= n < 300 + PLANTED["null_category"] else cat
            bi = {"canceled": "Gross", "complete": "Net"}.get(status, "Valid")
            if n == 5 and k == 0:
                bi = "#REF!"
            d = f"{day.month}/{day.day}/{day.year}"
            yield [item_id, s, d, f"SKU-{cat[:3]}-{rng.randint(1, 60)}", price, qty, total, oid, c, r"\N",
                   0, pay, d, bi, f" {qty * price:,} ", day.year, day.month, "2016-7", f"{day.month}-{day.year}",
                   "FY17", cust, "", "", "", "", ""]
    for _ in range(PLANTED["padding_rows"]):
        yield [""] * len(HEADER)


def main(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(HEADER)
        w.writerows(rows())


if __name__ == "__main__":
    main(Path(sys.argv[1] if len(sys.argv) > 1 else "data/raw/Pakistan Largest Ecommerce Dataset.csv"))
