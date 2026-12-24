"""Build the site: the dashboard, made from the tables in dashboard/data, and the page where a shop
checks its own orders. Each is one self-contained HTML file.

Usage: python site/build.py      (writes site/public/index.html and site/public/check/index.html)
"""
import csv
import json
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
DATA = HERE.parent / "dashboard" / "data"
TABLES = {"q1": "q1_summary", "gap": "q6_adjusted_gap", "band": "q2_price_band", "hist": "q7_history_by_gap",
          "month": "q3_monthly", "policy": "model_policy", "avoidable": "q6_avoidable"}


def text(name: str) -> str:
    return (HERE / name).read_text(encoding="utf-8")


def value(cell: str):
    try:
        return float(cell)
    except ValueError:
        return cell or None


def read(name: str) -> list[dict]:
    with open(DATA / f"{name}.csv", newline="", encoding="utf-8") as f:
        return [{k: value(v) for k, v in row.items()} for row in csv.DictReader(f)]


def main() -> None:
    data = json.dumps({k: read(v) for k, v in TABLES.items()}, separators=(",", ":")).replace("</", "<\\/")
    # The engine is a module so the tests can import it. In the page it is pasted in, so exports go.
    engine = re.sub(r"^export ", "", text("engine.js"), flags=re.M)
    pages = {"index.html": text("template.html").replace("/*DATA*/null", data), "check/index.html": text("check.html").replace("/*ENGINE*/", engine)}
    for name, html in pages.items():
        out = HERE / "public" / name
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(html.replace("/*CSS*/", text("style.css")), encoding="utf-8")
        print(f"Wrote {out.relative_to(HERE.parent)} ({out.stat().st_size / 1024:.0f} KB)")


if __name__ == "__main__":
    main()
