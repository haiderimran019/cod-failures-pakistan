# Why do cash-on-delivery orders fail in Pakistan, and what does it cost?

> **Status:** scaffold. Every `TODO` is yours to fill in after you've run and verified the numbers.

## Important caveat
The data covers **Jul 2016 – Aug 2018**: 584,524 item rows in 408,782 orders from 115,326 customers. Findings here are **patterns, not today's numbers**.

## Question
**Main:** How much more often do cash-on-delivery (COD) orders get cancelled than prepaid ones?

Supporting:
1. Which categories and price ranges fail most?
2. Is there a season or month pattern (Eid, sales, 11.11)?
3. Do repeat customers cancel less than first-time customers?

**Cost:** estimated lost revenue as a low / mid / high range (see [docs/cost_assumptions.md](docs/cost_assumptions.md)).

## Data
Pakistan's Largest E-Commerce Dataset (Kaggle). Download it yourself into `data/raw/` (not committed).
Field notes: [docs/data_dictionary.md](docs/data_dictionary.md).

## Method
1. Load raw CSV untouched into a `raw_orders` table.
2. Profile it, then clean it into `clean_orders`. Every step is logged in [docs/cleaning_log.md](docs/cleaning_log.md).
3. Run numbered analysis queries in [sql/](sql/).
4. Data-quality checks and a pivot summary in Excel ([excel/](excel/)).
5. One-page Power BI dashboard ([dashboard/](dashboard/)).
6. Every reported number is cross-checked: [docs/verification_log.md](docs/verification_log.md).

**Stack:** SQLite · Excel · Power BI

## Findings
TODO. Fill in after verification. Lead with the main answer:

| Payment type | Orders | Cancelled | Cancel rate |
|---|---|---|---|
| COD | TODO | TODO | TODO |
| Prepaid | TODO | TODO | TODO |

## Cost estimate (low / mid / high)
TODO. See assumptions file. State every assumption next to the number.

## Recommendations
TODO (3). Full write-up: [writeup/](writeup/).

## Limits
- Data is 2016–2018; behaviour, payment options and logistics have changed.
- "Cancelled" is not the same as "failed delivery". Say which statuses you counted and why.
- Rows may be **order items**, not orders. Say which unit every rate uses.
- Customer history before Mar 2016 is unseen, so some "first-time" customers are really repeat.
- Observational data shows association, not cause. COD customers may differ from prepaid ones in ways not measured.
- Cost figures rest on assumptions, not observed costs.
- TODO: add limits you find while cleaning.

## Repo layout
```
data/raw, data/clean   not committed
sql/                   numbered scripts, run in order
excel/                 quality checks + pivot summary
dashboard/             Power BI file + screenshot + published link
writeup/               1-page write-up
portfolio/             portfolio page + LinkedIn post drafts
docs/                  cleaning log, assumptions, verification log, data dictionary
```

## Links
- Dashboard: TODO
- Portfolio page: TODO
- LinkedIn post: TODO
