# Why do cash-on-delivery orders fail in Pakistan, and what does it cost?

**Answer:** COD orders are returned after dispatch **2.55× as often** as prepaid orders (**25.8% vs 10.1%**). Over Jul 2016 – Aug 2018, COD returns cost an estimated **PKR 35M–93M**, of which **PKR 21M–57M** (about **PKR 10M–26M a year**) is the part above the prepaid rate.

> **Caveat:** the data is from **2016–2018**. These are patterns, not today's numbers.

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

## Cost estimate (Jul 2016 – Aug 2018, PKR)
| | Low | Mid | High |
|---|---|---|---|
| Total cost of 43,268 COD returns | 34.5M | 60.4M | 93.3M |
| Avoidable (above prepaid rate) | 21.0M | 36.7M | 56.6M |
| Avoidable per year | 9.7M | 17.0M | 26.2M |

Cost = courier both ways + handling + written-off stock + lost margin on sales not recovered (12.8% were re-bought within 30 days). All assumptions and the sensitivity analysis: [docs/cost_assumptions.md](docs/cost_assumptions.md).

## Recommendations
1. **Use the customer's own COD history.** Require prepayment or an advance for customers with a previous COD return, since their return rate is 2× (43.5% vs 21.3%).
2. **Gate high-value COD.** Above PKR 25,000, and in Mobiles & Tablets, Computing and Entertainment, add a confirmation call or a partial advance and a prepaid discount. That band returns 58% on COD and holds most of the money. Increase confirmation effort during Ramadan and around 11.11.
3. **Fix prepaid checkout before pushing prepaid.** Most prepaid "cancellations" look like failed payment attempts that customers retry, often switching to COD. More payment success means more orders that can't be refused at the door.

One-page write-up: [writeup/writeup.md](writeup/writeup.md).

## Method
1. Load the raw CSV untouched (all text) → profile every column → clean into item and order tables. 12 rules, all logged: [docs/cleaning_log.md](docs/cleaning_log.md).
2. Validate raw vs clean: 11/11 checks pass ([sql/04_validate_clean.sql](sql/04_validate_clean.sql)).
3. Numbered analysis queries: [sql/](sql/).
4. Independent re-computation of every headline number in Python straight from the CSV: [docs/verification_log.md](docs/verification_log.md).
5. Excel quality checks and pivot ([excel/](excel/)), one-page Tableau dashboard ([dashboard/](dashboard/)).

**Stack:** SQLite · Excel · Tableau · Python (verification only)

**Reproduce:** put the CSV in `data/raw/`, then run `./run_all.sh` (about 20 seconds) and `python3 verify/verify_headline.py`.

## Limits
- **Old data (2016–18).** Payment options, courier networks and customer behaviour have changed.
- **No delivery-failure field.** "Returned/refunded" mixes refusals at the door with returns after delivery, and the data can't separate them.
- **Single retailer** (dataset owner not named), so this isn't all Pakistani e-commerce.
- **Association, not cause.** COD and prepaid customers differ, and the "avoidable" cost assumes COD customers would behave like prepaid ones, which is an upper bound.
- **First-time customers:** buyers from before Jul 2016 look new. `Customer Since` can't fix this because it's derived from the same data. A 2017+ cohort check is included.
- **Very heavy accounts:** 209 ids with 100+ orders (one with 2,107) may be resellers or test accounts. The headline is robust to removing them.
- **High-value orders:** 58% of returned COD value is from orders over PKR 25,000. Some may be fake or test orders, which would overstate cost.
- **Event dates** (Eid, Ramadan) are fixed Pakistan dates and depend on moon sighting. The Mar 2018 sale was found from a volume spike, not a known calendar event.
- **Cost inputs are assumptions** (courier fees, margin, write-offs), not observed costs.
- **Last month** (Aug 2018) has 6% of orders still open, so its return rate is understated.

## Repo layout
```
data/raw, data/clean   not committed (Kaggle CSV, generated clean_orders.csv)
sql/                   00–10, run in order by run_all.sh
verify/                independent Python check of headline numbers
excel/                 data quality checks + pivot summary
dashboard/             Tableau build guide, exported summary tables (dashboard/data), web dashboard (dashboard/web), optional Power BI guide + DAX
writeup/               1-page write-up
portfolio/             portfolio page + LinkedIn post
docs/                  cleaning log, cost assumptions, verification log, data dictionary
```

## Links
- Web dashboard: https://claude.ai/artifact/PjdVirsTRKcYupcmSfzpVJ (stand-in until the Tableau version is published; screenshot in [dashboard/dashboard.png](dashboard/dashboard.png))
- Tableau dashboard: *add after saving to Tableau Public*
- Portfolio page: https://claude.ai/artifact/YWhYYuqAkprRL5sBPRRgXi
- LinkedIn post: *add after posting*
