# Why do cash-on-delivery orders fail in Pakistan, and what does it cost?

**Answer:** COD orders are returned after dispatch **2.55× as often** as prepaid orders (**25.8% vs 10.1%**). Over Jul 2016 – Aug 2018, COD returns cost an estimated **PKR 35M–93M**, of which **PKR 21M–57M** (about **PKR 10M–26M a year**) is the part above the prepaid rate.

Part of that gap is what people buy, not how they pay. With category, price band and quarter held equal, COD still comes back **1.71× as often**, and the avoidable cost falls to **PKR 7M–18M a year**.

**[Open the dashboard](https://haiderimran019.github.io/cod-failures-pakistan/)** · **[Check your own shop's orders](https://haiderimran019.github.io/cod-failures-pakistan/check/)**

![CI](https://github.com/haiderimran019/cod-failures-pakistan/actions/workflows/ci.yml/badge.svg)

> **Caveat:** the data is from **2016–2018**. These are patterns, not today's numbers.

## Check your own orders

[This page](https://haiderimran019.github.io/cod-failures-pakistan/check/) runs the same analysis on any shop's orders. Drop in a CSV from Shopify, WooCommerce, a courier or a spreadsheet, and it shows:

- how often COD and prepaid orders come back, with 95% intervals, and what the returns cost at your courier rates
- which price ranges and categories come back most
- what asking for an advance on the most expensive orders would have saved
- which open COD orders to confirm first

**The file never leaves the browser.** The page's own security policy blocks every network request.

**It doesn't use this study's model.** One retailer's orders from 2016–18 say little about another shop's customers. The page trains a small model on the shop's own older orders and tests it on the newest ones. If that doesn't clearly beat chance and beat sorting by price, it says so and sorts by price.

The calculations are in [site/engine.js](site/engine.js). Tests check them against the SQL, the Python policy code and scikit-learn on the same orders.

## Questions
**Main:** How much more often do COD orders fail than prepaid ones?
1. Which categories and price ranges fail most?
2. Is there a season or event pattern (Eid, Ramadan, sales, 11.11)?
3. Do repeat customers fail less than first-time customers?

**Cost:** lost money as a low / mid / high range with stated assumptions.

## Data
[Pakistan's Largest E-Commerce Dataset](https://www.kaggle.com/datasets/zusmani/pakistans-largest-ecommerce-dataset) (Kaggle), Jul 2016 – Aug 2018: **584,524 item rows → 408,782 orders** from 115,326 customers.
Download the CSV into `data/raw/` (not committed). Column notes: [docs/data_dictionary.md](docs/data_dictionary.md).

## The key methodological finding: "cancelled" doesn't mean the same thing for COD and prepaid
Taken at face value, the `canceled` status says the opposite of the expected story:

| Payment | Orders | Cancel rate | Return rate (after dispatch) |
|---|---|---|---|
| **COD** | 183,093 | 7.9% | **25.8%** |
| **Prepaid (all)** | 220,417 | 60.9% | **10.1%** |
| ↳ Prepaid online (card, wallet, bank) | 180,103 | 64.9% | 12.3% |
| ↳ Prepaid voucher (paid at a shop) | 40,314 | 42.8% | 4.3% |

The 61% prepaid "cancellations" are mostly **failed or abandoned payments at checkout**, not failed deliveries. After a cancelled prepaid-online order, the same customer orders the same SKU within a day **54% of the time**, against 23% after a delivered order. The real, costly COD failure is the **return after dispatch** (refused at the door or sent back), so that is the like-for-like measure used here:

`return rate = returned or refunded / (delivered + returned or refunded)`

## Findings
**Main: COD returns 2.55× as often as prepaid (25.8% vs 10.1%, +15.7 points).** The ratio holds at 2.64× after removing 209 very heavy accounts (100+ orders each).

**Q2. Categories and price.**
- Highest COD return rates among large categories: Entertainment 36%, Computing 32%, **Mobiles & Tablets 31%** (prepaid in the same categories: 8–13%). Only the small "Others" group is higher (49%, 1,469 COD orders).
- Mobiles & Tablets alone is **50% of the value** of returned COD orders.
- **COD orders over PKR 25,000 come back 58% of the time** (prepaid: 12%). They are 5.6% of COD returns but 58% of returned value, and many sit just under PKR 100,000.
- Low-value COD orders return at 21–27%.

**Q3. Season and events** (COD return rate vs 26.1% on normal days):
- **11.11 (Nov 10–12): 44.2%**, the highest of any period, on 1,956 settled COD orders, even though 11.11 showed no sales spike
- **Ramadan: 34.0%**, the highest of the longer periods (prepaid also rises to 16.5%)
- Mar 2018 sale: 31.7%
- **White Friday: 21.2%**, which is lower despite 8× normal daily volume
- Pre-Eid ul-Adha: 23.5%
- COD returns drift up over time: ~21% in 2016 to ~30% in 2018.

**Q4. Repeat customers do *not* return less.**
- COD first orders: 24.6%. Repeat orders: 26.5%. Among customers first seen in 2017 or later: 26.8% vs 30.5%.
- **What predicts a return is the customer's own history:** if a first COD order was returned, the second COD order is returned **43.5%** of the time, against **21.3%** if the first was delivered.

**Q5. How much of the gap is really about COD?** ([sql/11](sql/11_adjusted_gap.sql)) Prepaid orders were re-weighted to match the COD order mix:

| Held equal | COD | Prepaid at COD mix | Ratio |
|---|---|---|---|
| Nothing | 25.4% | 9.9% | 2.55× |
| Category | 25.4% | 14.3% | 1.77× |
| Price band | 25.4% | 10.7% | 2.36× |
| Quarter | 25.4% | 12.6% | 2.01× |
| All three (78% of COD orders) | 25.2% | 14.8% | **1.71×** |

Among the 6,724 customers who used both payment types the ratio is 1.84×. This table leaves out 1,661 orders worth PKR 10 or less: they include SKUs named `test-product` and 75% of the COD ones are marked returned. They don't move the headline ratio, but without them "Others" falls from 49% to 43%.

**Q6. Could a shop have used the customer's history?** ([sql/13](sql/13_history_by_gap.sql)) Less than Q4 suggests. The 43.5% vs 21.3% gap is widest when both orders were placed on the same day (53.2% vs 17.3%), before the first result was known. For orders at least 30 days apart it is **30.9%** vs 23.4%.

**Q7. Can returns be predicted at checkout?** ([sql/12](sql/12_risk_features.sql), [model/return_risk.py](model/return_risk.py)) Only partly. Trained on orders up to January 2018 and tested on 17,447 orders from March to July 2018, where 29.3% came back:

| Flag 5% of COD orders by | AUC (95% interval) | Flagged orders that came back | Returned value caught | Break-even |
|---|---|---|---|---|
| Highest value | 0.49 (0.48–0.51) | 46% | **63%** | 40% |
| Worst history | 0.57 (0.55–0.59) | 47% | 14% | 100% |
| Logistic model | 0.62 (0.61–0.64) | 53% | 45% | 59% |
| Boosted trees | **0.64** (0.62–0.65) | **56%** | 44% | 73% |

Break-even is the share of good customers who could walk away when asked to prepay before the rule loses money, using the Mid cost assumptions and assuming every flagged return is avoided. An AUC of 0.64 is modest. The model is good enough to choose who gets a phone call, not to refuse an order.

## Cost estimate (Jul 2016 – Aug 2018, PKR)
| | Low | Mid | High |
|---|---|---|---|
| Total cost of 43,268 COD returns | 34.5M | 60.4M | 93.3M |
| Avoidable (above prepaid rate) | 21.0M | 36.7M | 56.6M |
| Avoidable per year | 9.7M | 17.0M | 26.2M |
| Avoidable per year, against matching prepaid orders | 6.6M | 11.6M | 17.9M |

Cost = courier both ways + handling + written-off stock + lost margin on sales not recovered (12.8% were re-bought within 30 days). All assumptions and the sensitivity analysis: [docs/cost_assumptions.md](docs/cost_assumptions.md).

## Recommendations
1. **Start with a simple value rule.** Confirm by phone, or ask for an advance on, the most expensive 5% of COD orders. In the test period that covered 63% of returned value with no model.
2. **Gate high-value COD.** Above PKR 25,000, and in Mobiles & Tablets, Computing and Entertainment, add a confirmation call or a partial advance and a prepaid discount. That band returns 58% on COD and holds most of the money. Increase confirmation effort during Ramadan and around 11.11.
3. **Use customer history as a supporting signal.** Once the first result is known, a past return raises the next return rate from 23% to 31%, not from 21% to 44%. That supports a call, not a ban.
4. **Fix prepaid checkout before pushing prepaid.** Most prepaid "cancellations" look like failed payment attempts that customers retry, often switching to COD. More payment success means more orders that can't be refused at the door.

One-page write-up: [writeup/writeup.md](writeup/writeup.md).

## Method
1. Load the raw CSV untouched (all text) → profile every column → clean into item and order tables. 12 rules, all logged: [docs/cleaning_log.md](docs/cleaning_log.md).
2. Validate raw vs clean: 11/11 checks pass ([sql/04_validate_clean.sql](sql/04_validate_clean.sql)).
3. Numbered analysis queries: [sql/](sql/).
4. Independent re-computation of every headline number in Python straight from the CSV: [docs/verification_log.md](docs/verification_log.md).
5. Leakage control: the data has no return date, so an earlier order's outcome counts as known only 30 days after it was placed. A test rebuilds these features in plain Python and compares every row.
6. Tests and CI: `pytest` runs the whole pipeline on a synthetic file with planted dirt and checks exact counts, so it works without the Kaggle download.
7. Excel quality checks and pivot ([excel/](excel/)), one-page Tableau dashboard ([dashboard/](dashboard/)).

**Stack:** SQL (SQLite) · Python (pandas, scikit-learn, pytest) · JavaScript · GitHub Actions · Excel · Tableau

**Reproduce:** put the CSV in `data/raw/`, then run `./run_all.sh` (about 40 seconds) and `python3 verify/verify_headline.py`. For the model and dashboard: `pip install -r requirements.txt`, `python model/return_risk.py`, `python site/build.py`. Tests: `python -m pytest tests` and `npm test`. `make help` lists these as short commands. The tests run the whole pipeline on made-up data, so they work without the download.

## Limits
- **Old data (2016–18).** Payment options, courier networks and customer behaviour have changed.
- **No delivery-failure field.** "Returned/refunded" mixes refusals at the door with returns after delivery, and the data can't separate them.
- **Single retailer** (dataset owner not named), so this isn't all Pakistani e-commerce.
- **Association, not cause.** COD and prepaid customers differ, and the raw "avoidable" cost assumes COD customers would behave like prepaid ones. Q5 removes differences in category, price and quarter, but a customer may still pick COD because they are less sure.
- **First-time customers:** buyers from before Jul 2016 look new. `Customer Since` can't fix this because it's derived from the same data. A 2017+ cohort check is included.
- **Very heavy accounts:** 209 ids with 100+ orders (one with 2,107) may be resellers or test accounts. The headline is robust to removing them.
- **High-value orders:** 58% of returned COD value is from orders over PKR 25,000. Some may be fake or test orders, which would overstate cost.
- **Event dates** (Eid, Ramadan) are fixed Pakistan dates and depend on moon sighting. The Mar 2018 sale was found from a volume spike, not a known calendar event.
- **Cost inputs are assumptions** (courier fees, margin, write-offs), not observed costs.
- **Last month** (Aug 2018) has 6% of orders still open, so its return rate is understated.

## Repo layout
```
data/raw, data/clean   not committed (Kaggle CSV, generated clean_orders.csv)
sql/                   00–13, run in order by run_all.sh
model/                 return-risk model and prepayment policy test
tests/                 synthetic data generator and pipeline tests
site/                  the web dashboard, the order checker and its engine, and the build script
verify/                independent Python check of headline numbers
excel/                 data quality checks + pivot summary
dashboard/             Tableau build guide, exported summary tables (dashboard/data), web dashboard (dashboard/web), optional Power BI guide + DAX
writeup/               1-page write-up
portfolio/             portfolio page + LinkedIn post
docs/                  cleaning log, cost assumptions, verification log, data dictionary
```

## Links
- Dashboard: https://haiderimran019.github.io/cod-failures-pakistan/ (earlier version: [dashboard/dashboard.png](dashboard/dashboard.png))
- Tableau build guide: [dashboard/README.md](dashboard/README.md)
- Portfolio page source: [portfolio/site/](portfolio/site/)

## License

Code: [MIT](LICENSE). The dataset belongs to its owner and is not included.
