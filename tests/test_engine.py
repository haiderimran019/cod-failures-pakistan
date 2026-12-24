"""The browser page and the SQL/Python analysis must give the same answers on the same orders."""
import json
import shutil
import subprocess

import numpy as np
import pandas as pd
import pytest
from sklearn.linear_model import LogisticRegression

from test_pipeline import ROOT, con, project, return_risk  # noqa: F401

pytestmark = pytest.mark.skipif(not shutil.which("node"), reason="Node is not installed")
RUN = """
import { readFileSync } from "node:fs";
import * as E from "%s";
const [head, ...rows] = E.parseCsv(readFileSync(0, "utf8")), { orders } = E.toOrders(rows, E.guessColumns(head), {}, {});
const cod = E.settled(orders, "cod"), costs = { forward: 180, back: 150, handling: 75, unsellable: 0.05, margin: 0.15 };
const X = cod.map((o) => [Math.log1p(o.value) - 7, o.category.length %% 3]), y = cod.map((o) => +(o.status === "returned"));
console.log(JSON.stringify({ cod: E.rate(cod), prepaid: E.rate(E.settled(orders, "prepaid")), policy: E.policy(cod, cod.map((o) => o.value), 0.05, costs),
  history: E.withHistory(cod).map((o) => [o.id, o.known, o.knownReturned]), X, y, w: E.fitLogistic(X, y), auc: E.auc(cod.map((o) => o.value), y) }));
"""


@pytest.fixture(scope="module")
def both(con):  # noqa: F811
    d = pd.read_sql("""SELECT order_id, order_date, customer_id, main_category AS category, order_value,
                              CASE WHEN payment_group = 'COD' THEN 'COD' ELSE 'Card' END AS payment_method, outcome AS status
                       FROM clean_orders WHERE payment_group <> 'Internal' ORDER BY order_date, order_id""", con)
    r = subprocess.run(["node", "--input-type=module", "-e", RUN % (ROOT / "site/engine.js").as_uri()], input=d.to_csv(index=False), capture_output=True, text=True)
    assert r.returncode == 0, r.stderr[-2000:]
    return d, json.loads(r.stdout)


def test_return_rates_match_the_sql(both, con):  # noqa: F811
    sql = pd.read_sql("SELECT payment_group, return_rate FROM q1_summary", con).set_index("payment_group").return_rate
    assert both[1]["cod"]["rate"] == pytest.approx(sql["COD"], abs=1e-4)
    assert both[1]["prepaid"]["rate"] == pytest.approx(sql["Prepaid (all)"], abs=1e-4)


def test_prepayment_rule_matches_python(both):
    d, js = both
    cod = d[(d.payment_method == "COD") & d.status.isin(["Delivered", "Returned/refunded"])].assign(returned=lambda x: (x.status == "Returned/refunded").astype(int))
    costs = pd.Series({"forward_ship_pkr": 180, "return_ship_pkr": 150, "handling_pkr": 75, "unsellable_share": 0.05, "gross_margin": 0.15})
    py = return_risk.policy(cod, cod.order_value.to_numpy(float), 0.05, costs)
    for a, b in {"flagged": "flagged", "rate": "return_rate_in_flagged", "valueCaught": "share_of_returned_value_caught", "saved": "return_cost_avoided_pkr", "breakEven": "break_even_walk_away"}.items():
        assert js["policy"][a] == pytest.approx(py[b])


def test_customer_history_matches_the_sql_features(both, con):  # noqa: F811
    sql = {str(i): (k, r) for i, k, r in con.execute("SELECT order_id, known_cod_settled, known_cod_returned FROM risk_features")}
    js = {i: (k, r) for i, k, r in both[1]["history"]}
    shared = sql.keys() & js.keys()
    assert len(shared) > 2000 and all(sql[i] == js[i] for i in shared)


def test_logistic_regression_and_auc_match_scikit_learn(both):
    js = both[1]
    m = LogisticRegression(tol=1e-10, max_iter=1000).fit(js["X"], js["y"])
    np.testing.assert_allclose(js["w"], [m.intercept_[0], *m.coef_[0]], atol=1e-4)
    from sklearn.metrics import roc_auc_score
    d = both[0]
    cod = d[(d.payment_method == "COD") & d.status.isin(["Delivered", "Returned/refunded"])]
    assert js["auc"] == pytest.approx(roc_auc_score(js["y"], cod.order_value))
