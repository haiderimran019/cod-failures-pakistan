"""Build the dashboard: one self-contained HTML file made from the tables in dashboard/data.

Usage: python site/build.py      (writes site/public/index.html)
"""
import csv
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
DATA = HERE.parent / "dashboard" / "data"
TABLES = {"q1": "q1_summary", "gap": "q6_adjusted_gap", "band": "q2_price_band", "hist": "q7_history_by_gap",
          "month": "q3_monthly", "policy": "model_policy", "avoidable": "q6_avoidable"}


def value(text: str):
    try:
        return float(text)
    except ValueError:
        return text or None


def read(name: str) -> list[dict]:
    with open(DATA / f"{name}.csv", newline="", encoding="utf-8") as f:
        return [{k: value(v) for k, v in row.items()} for row in csv.DictReader(f)]


def main() -> None:
    data = json.dumps({k: read(v) for k, v in TABLES.items()}, separators=(",", ":")).replace("</", "<\\/")
    out = HERE / "public" / "index.html"
    out.parent.mkdir(exist_ok=True)
    out.write_text((HERE / "template.html").read_text(encoding="utf-8").replace("/*DATA*/null", data), encoding="utf-8")
    print(f"Wrote {out.relative_to(HERE.parent)} ({out.stat().st_size / 1024:.0f} KB)")


if __name__ == "__main__":
    main()
