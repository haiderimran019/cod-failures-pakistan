"""Run the real pipeline (run_all.sh and the model) on synthetic data and check what comes out."""
import csv
import shutil
import sqlite3
import subprocess
import sys
from collections import defaultdict
from datetime import date
from pathlib import Path

import numpy as np
import pandas as pd
import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "tests"), str(ROOT / "model")]
import make_sample  # noqa: E402
import return_risk  # noqa: E402

RAW = "data/raw/Pakistan Largest Ecommerce Dataset.csv"


@pytest.fixture(scope="session")
def project(tmp_path_factory):
    """A copy of the project with synthetic raw data, so real results are never overwritten."""
    p = tmp_path_factory.mktemp("cod")
    shutil.copytree(ROOT / "sql", p / "sql")
    shutil.copy(ROOT / "run_all.sh", p)
    (p / "data" / "clean").mkdir(parents=True)
    (p / "dashboard" / "data").mkdir(parents=True)
    make_sample.main(p / RAW)
    r = subprocess.run(["bash", "run_all.sh"], cwd=p, capture_output=True, text=True)
    assert r.returncode == 0, r.stderr[-2000:]
    return p


@pytest.fixture(scope="session")
def con(project):
    c = sqlite3.connect(project / "data" / "cod.db")
    yield c
    c.close()


def one(con, sql):
    return con.execute(sql).fetchone()[0]


def test_every_validation_check_passes(project):
    out = subprocess.run(["sqlite3", "data/cod.db"], cwd=project, capture_output=True, text=True,
                         input=(project / "sql/04_validate_clean.sql").read_text()).stdout
    assert out.count("PASS") == 11 and "FAIL" not in out


def test_planted_dirt_is_cleaned_in_exact_amounts(con):
    p = make_sample.PLANTED
    assert one(con, "SELECT COUNT(*) FROM clean_orders") == p["orders"]
    assert one(con, "SELECT COUNT(*) FROM raw_orders") - one(con, "SELECT COUNT(*) FROM clean_items") == p["padding_rows"]
    assert one(con, "SELECT COUNT(*) FROM clean_orders WHERE status = 'unknown'") == p["blank_status"]
    assert one(con, "SELECT COUNT(*) FROM clean_orders WHERE main_category = 'Unknown'") == p["null_category"]
    assert one(con, "SELECT COUNT(*) FROM clean_orders WHERE customer_id IS NULL") == p["unknown_customer"]
    assert one(con, "SELECT COUNT(*) FROM clean_orders WHERE order_id LIKE '%-1'") == p["reissued_orders"]
    assert one(con, "SELECT COUNT(*) FROM clean_items WHERE bi_status IS NULL") == p["excel_error_bi_status"]


def test_risk_features_match_a_plain_python_version(con):
    """Rebuild the customer history with a loop and the 30-day rule. If SQL ever looked at an
    outcome that was not known yet, the two would disagree."""
    orders = con.execute("""SELECT customer_id, order_id, order_date, payment_group, outcome FROM clean_orders
                            WHERE customer_id IS NOT NULL AND payment_group <> 'Internal'""").fetchall()
    by_customer = defaultdict(list)
    for c, oid, d, pay, out in orders:
        by_customer[c].append((date.fromisoformat(d), pay, out))
    feats = con.execute("""SELECT customer_id, order_date, known_orders, known_cod_settled, known_cod_returned,
                                  orders_last_30d FROM risk_features""").fetchall()
    assert len(feats) > 2000
    for c, d, known, settled, returned, recent in feats:
        day = date.fromisoformat(d)
        old = [o for o in by_customer[c] if (day - o[0]).days >= 30]
        cod = [o for o in old if o[1] == "COD" and o[2] in ("Delivered", "Returned/refunded")]
        assert known == len(old)
        assert settled == len(cod)
        assert returned == sum(o[2] == "Returned/refunded" for o in cod)
        assert recent == sum(1 <= (day - o[0]).days <= 29 for o in by_customer[c])


def test_standardised_rate_matches_pandas(con):
    d = pd.read_sql("""SELECT payment_group = 'COD' AS cod, outcome = 'Returned/refunded' AS ret, main_category AS k
                       FROM clean_orders WHERE payment_group <> 'Internal'
                       AND outcome IN ('Delivered', 'Returned/refunded')""", con)
    pre = d[d.cod == 0].groupby("k").ret.agg(["mean", "size"]).query("size >= 20")
    cod = d[(d.cod == 1) & d.k.isin(pre.index)]
    expected = cod.k.map(pre["mean"]).mean()
    got = one(con, "SELECT prepaid_rate_at_cod_mix FROM q6_adjusted_gap WHERE held_equal LIKE '2.%'")
    assert got == pytest.approx(expected, abs=1e-4)


def test_adjusted_avoidable_cost_never_exceeds_total(con):
    for total, adj in con.execute("SELECT total_cost_pkr, adjusted_avoidable_pkr FROM q6_avoidable"):
        assert 0 < adj < total


def test_model_runs_and_beats_chance(project):
    out = project / "model_out"
    subprocess.run([sys.executable, str(ROOT / "model/return_risk.py"), "--db", str(project / "data/cod.db"),
                    "--out", str(out)], check=True, capture_output=True)
    s = pd.read_csv(out / "model_scores.csv").set_index("model")
    assert s.loc["logistic", "auc"] > 0.55            # the sample has a planted category effect


def test_policy_arithmetic():
    test = pd.DataFrame({"returned": [1, 0, 0, 1], "order_value": [1000.0, 2000.0, 500.0, 100.0]})
    costs = pd.Series({"forward_ship_pkr": 180, "return_ship_pkr": 150, "handling_pkr": 75,
                       "unsellable_share": 0.05, "gross_margin": 0.15})
    r = return_risk.policy(test, np.array([4, 3, 2, 1]), 0.5, costs)
    assert r["return_cost_avoided_pkr"] == pytest.approx(405 + 50)
    assert r["good_order_margin_pkr"] == pytest.approx(300)
    assert r["share_of_returns_caught"] == 0.5
    assert r["break_even_walk_away"] == 1.0           # avoiding the return is worth more than the good order


def table(name):
    with open(ROOT / f"dashboard/data/{name}.csv", encoding="utf-8") as f:
        return list(csv.DictReader(f))


@pytest.mark.parametrize("page", ["README.md", "docs/findings.md"])
def test_published_headlines_match_the_exported_tables(page):
    """Quoted numbers come from dashboard/data. Guard the ones most likely to be repeated."""
    text = (ROOT / page).read_text(encoding="utf-8")
    gap, q1 = {r["held_equal"][0]: r for r in table("q6_adjusted_gap")}, {r["payment_group"]: r for r in table("q1_summary")}
    year = {r["scenario"]: float(r["adjusted_avoidable_per_year_pkr"]) / 1e6 for r in table("q6_avoidable")}
    for quoted in [f"{float(gap['1']['ratio']):.2f}×", f"{float(gap['5']['ratio']):.2f}×", f"{float(q1['COD']['return_rate']):.1%}",
                   f"{float(q1['Prepaid (all)']['return_rate']):.1%}", f"{float(table('q2_price_band')[-1]['cod_return_rate']):.0%}"]:
        assert quoted in text, quoted
    cost = [f"PKR {year['Low']:.0f}M to {year['High']:.0f}M a year"] if page == "README.md" else [f"{year['Low']:.1f}M", f"{year['High']:.1f}M"]
    assert all(c in text for c in cost)


def test_findings_quote_the_history_and_false_alarm_tables():
    late = [r for r in table("q7_history_by_gap") if r["gap"].startswith("3.")][0]
    assert f"{100 * float(late['second_return_rate_after_return']):.1f}%" in (ROOT / "docs/findings.md").read_text(encoding="utf-8")
    text = (ROOT / "docs/order_checker.md").read_text(encoding="utf-8")
    for r in table("pretend_dates"):
        if r["compared_with"].startswith("same"):
            assert f"| {float(r['cod_interval_alone']):.0%} | **{float(r['after_all_checks']):.0%}** |" in text
