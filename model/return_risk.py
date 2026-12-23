"""Can a shop tell at checkout which COD orders will come back, and is acting on it worth it?

Train on settled COD orders up to 31 Jan 2018, test on 1 Mar to 31 Jul 2018. The gap matters: the
data has no return date, so February orders' outcomes could still be unknown when the test starts.
August is left out because 6% of its orders are still open. Features come from
sql/12_risk_features.sql, where an earlier order's outcome counts only 30 days after it was placed.

Compared:
  value rule     flag the most expensive orders first (no model needed)
  history rule   flag the customers with the highest known COD return share first
  logistic       a simple, readable model
  boosted trees  a flexible model

Then the policy question. Suppose flagged orders must be prepaid. That avoids the return cost of
bad orders but loses the margin on every good customer who walks away. The break-even walk-away
share says how many good customers can be lost before the rule loses money. It uses the same Mid
cost assumptions as sql/09 and assumes the rule stops every return it flags, which is an upper bound.

Input : data/cod.db (risk_features, cost_assumptions)
Output: dashboard/data/model_scores.csv, model_policy.csv, model_calibration.csv, model_drivers.csv
Usage : .venv/bin/python model/return_risk.py [--db data/cod.db]
"""
from __future__ import annotations

import argparse
import sqlite3
from pathlib import Path

import numpy as np
import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import HistGradientBoostingClassifier
from sklearn.impute import SimpleImputer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import average_precision_score, brier_score_loss, roc_auc_score
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "dashboard" / "data"
TRAIN_END, TEST_START, TEST_END = "2018-01-31", "2018-03-01", "2018-07-31"
SHARES = [0.01, 0.02, 0.05, 0.10, 0.20]
SEED = 42
NUM = ["log_value", "n_items", "n_units", "discount_share", "orders_last_30d", "log_known_orders",
       "has_history", "known_return_share", "known_cancelled", "known_prepaid", "category_rate_180d"]
CAT = ["main_category", "weekday"]


def load(db: Path) -> tuple[pd.DataFrame, pd.Series]:
    with sqlite3.connect(db) as con:
        d = pd.read_sql("SELECT * FROM risk_features ORDER BY order_date, order_id", con)
        costs = pd.read_sql("SELECT * FROM cost_assumptions WHERE scenario = 'Mid'", con).iloc[0]
    return add_features(d), costs


def add_features(d: pd.DataFrame) -> pd.DataFrame:
    d = d.copy()
    d["log_value"] = np.log1p(d.order_value.clip(lower=0))
    d["discount_share"] = (d.discount / d.order_value.where(d.order_value > 0)).clip(0, 1).fillna(0)
    d["log_known_orders"] = np.log1p(d.known_orders)
    d["has_history"] = (d.known_cod_settled > 0).astype(int)
    # Shrink towards 25%: one return in one order is weaker evidence than ten in ten.
    d["known_return_share"] = (d.known_cod_returned + 0.25 * 4) / (d.known_cod_settled + 4)
    d["weekday"] = d.weekday.astype(str)
    return d


def models() -> dict:
    linear = ColumnTransformer([
        ("num", make_pipeline(SimpleImputer(strategy="median"), StandardScaler()), NUM),
        ("cat", OneHotEncoder(handle_unknown="ignore", min_frequency=50), CAT)])
    trees = ColumnTransformer([
        ("num", "passthrough", NUM),
        ("cat", OneHotEncoder(handle_unknown="ignore", min_frequency=50, sparse_output=False), CAT)])
    return {
        "logistic": make_pipeline(linear, LogisticRegression(max_iter=3000)),
        "boosted trees": make_pipeline(trees, HistGradientBoostingClassifier(
            max_iter=250, learning_rate=0.05, max_leaf_nodes=15, min_samples_leaf=200, random_state=SEED)),
    }


def auc_interval(y: np.ndarray, s: np.ndarray, customers: np.ndarray, n: int = 300) -> tuple[float, float]:
    """95% interval from resampling customers, not orders: one customer's orders are not independent."""
    codes, _ = pd.factorize(customers)
    order = np.argsort(codes, kind="stable")
    starts = np.r_[0, np.cumsum(np.bincount(codes))]
    rng, k, out = np.random.default_rng(SEED), len(starts) - 1, []
    for _ in range(n):
        w = np.bincount(rng.integers(0, k, k), minlength=k)
        weight = np.repeat(w, np.diff(starts))
        out.append(roc_auc_score(y[order], s[order], sample_weight=weight))
    return tuple(np.quantile(out, [0.025, 0.975]))


def policy(test: pd.DataFrame, score: np.ndarray, share: float, costs: pd.Series) -> dict:
    flagged = test.iloc[np.argsort(-score, kind="stable")[: int(round(share * len(test)))]]
    bad, good = flagged[flagged.returned == 1], flagged[flagged.returned == 0]
    per_order = costs.forward_ship_pkr + costs.return_ship_pkr + costs.handling_pkr
    saved = len(bad) * per_order + bad.order_value.sum() * costs.unsellable_share
    at_risk = good.order_value.sum() * costs.gross_margin
    return {"flagged_share": share, "flagged": len(flagged), "return_rate_in_flagged": len(bad) / len(flagged),
            "share_of_returns_caught": len(bad) / test.returned.sum(),
            "share_of_returned_value_caught": bad.order_value.sum() / test.loc[test.returned == 1, "order_value"].sum(),
            "return_cost_avoided_pkr": saved, "good_order_margin_pkr": at_risk,
            "break_even_walk_away": min(saved / at_risk, 1.0) if at_risk > 0 else 1.0}


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--db", type=Path, default=ROOT / "data" / "cod.db")
    ap.add_argument("--out", type=Path, default=OUT)
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)

    d, costs = load(args.db)
    train, test = d[d.order_date <= TRAIN_END], d[d.order_date.between(TEST_START, TEST_END)]
    y = test.returned.to_numpy()
    print(f"train {len(train):,} orders ({train.returned.mean():.1%} returned), "
          f"test {len(test):,} orders ({y.mean():.1%} returned)")

    scores = {"value rule": test.order_value.to_numpy(float), "history rule": test.known_return_share.to_numpy(float)}
    fitted = {name: m.fit(train[NUM + CAT], train.returned) for name, m in models().items()}
    scores |= {name: m.predict_proba(test[NUM + CAT])[:, 1] for name, m in fitted.items()}

    rows, pol = [], []
    for name, s in scores.items():
        lo, hi = auc_interval(y, s, test.customer_id.to_numpy())
        is_prob = name in fitted
        rows.append({"model": name, "auc": roc_auc_score(y, s), "auc_lo95": lo, "auc_hi95": hi,
                     "average_precision": average_precision_score(y, s),
                     "brier": brier_score_loss(y, s) if is_prob else None,
                     "mean_predicted": s.mean() if is_prob else None, "actual_rate": y.mean()})
        pol += [{"model": name, **policy(test, s, share, costs)} for share in SHARES]
    res, pol = pd.DataFrame(rows), pd.DataFrame(pol)
    print("\n" + res.round(3).to_string(index=False))
    print("\n" + pol[pol.flagged_share.isin([0.02, 0.05, 0.10])].round(3).to_string(index=False))

    best = res[res.model.isin(fitted)].sort_values("auc").iloc[-1]["model"]
    c = pd.DataFrame({"p": scores[best], "y": y})
    cal = c.groupby(pd.qcut(c.p, 10, labels=False, duplicates="drop")).agg(predicted=("p", "mean"), actual=("y", "mean"), orders=("y", "size"))
    cal.insert(0, "model", best)

    lin = fitted["logistic"]
    names = [n.split("__", 1)[1] for n in lin[0].get_feature_names_out()]
    coef = pd.DataFrame({"feature": names, "odds_ratio": np.exp(lin[-1].coef_[0])})
    coef = coef.reindex((coef.odds_ratio.map(np.log).abs()).sort_values(ascending=False).index)
    print("\nStrongest logistic drivers (numbers: per 1 standard deviation)\n" + coef.head(12).round(2).to_string(index=False))

    res.round(4).to_csv(args.out / "model_scores.csv", index=False)
    pol.round(4).to_csv(args.out / "model_policy.csv", index=False)
    cal.round(4).to_csv(args.out / "model_calibration.csv", index=False)
    coef.round(4).to_csv(args.out / "model_drivers.csv", index=False)


if __name__ == "__main__":
    main()
