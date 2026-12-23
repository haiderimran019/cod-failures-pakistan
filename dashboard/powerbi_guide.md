# Power BI dashboard: build guide (optional, Windows only)

The main build guide is Tableau: see [README.md](README.md).

One page, with the main question answered at the top. Power BI Desktop runs on **Windows only**. On a Mac, use a Windows machine or VM (Parallels, a university/office PC), or build in the browser at app.powerbi.com. The web editor can build visuals from an uploaded file, but adding DAX measures there may be limited, so Desktop is the safer route.

**Web version (already built):** [web/index.html](web/index.html) is the same one-page layout drawn from the CSVs in [data/](data/), live at https://haiderimran019.github.io/cod-failures-pakistan/. Screenshot: [dashboard.png](dashboard.png). Use it as the visual spec for the Power BI page.

## 1. Load data
Run `./run_all.sh` first. Then in Power BI: **Get data → Text/CSV**:

| Table | File | Notes |
|---|---|---|
| `clean_orders` | `data/clean/clean_orders.csv` | Fact table, 408,782 rows. Set `order_date` to Date, `order_value` to Decimal |
| `q3_events` | `dashboard/data/q3_events.csv` | Event-period rates (pre-computed in SQL) |
| `q5_cost` | `dashboard/data/q5_cost.csv` | Low/mid/high cost scenarios |

No relationships are needed: the event and cost tables are standalone.

**Sort order:** select `price_band` in the Data pane. Its values start with "1.", "2.", … so they sort correctly as text.

## 2. Measures
Paste each measure from [measures.dax](measures.dax). Then **check before designing**: put `COD vs Prepaid Ratio`, `COD Return Rate` and `Prepaid Return Rate` in a table with no filters. They must show **2.55, 25.8%, 10.1%**. If they don't, a column type or filter is wrong.

## 3. Page layout (16:9, 1280 × 720)

```
┌──────────────────────────────────────────────────────────────────────────────┐
│ TITLE (text box): Why do cash-on-delivery orders fail in Pakistan?            │
│ HEADLINE (card, measure [Headline]):                                          │
│   COD orders were returned 2.55× as often as prepaid (25.8% vs 10.1%)          │
│ subtitle: 408,782 orders · Jul 2016–Aug 2018 · old data: patterns, not today   │
├───────────────┬───────────────┬───────────────┬──────────────────────────────┤
│ KPI card      │ KPI card      │ KPI card      │ KPI card                     │
│ COD return    │ Prepaid return│ COD returned  │ Avoidable cost / year        │
│ rate 25.8%    │ rate 10.1%    │ value PKR 237M│ [Cost Range Label]           │
├───────────────┴───────────────┴──────┬────────┴──────────────────────────────┤
│ Q2 Clustered bar: Return Rate by     │ Q2 Column chart: COD Return Rate       │
│ main_category, legend payment_type   │ by price_band (25,000+ = 58% stands    │
│ (sorted by COD rate)                 │ out; highlight that bar)               │
├──────────────────────────────────────┼───────────────────────────────────────┤
│ Q3 Line chart: COD Return Rate and   │ Q4 Clustered column: Return Rate by     │
│ Prepaid Return Rate by order_month   │ customer_type, legend payment_type      │
│ (+ small table from q3_events:       │ + text: "After a returned COD order,    │
│ event, cod_return_rate)              │ the next is returned 43.5% vs 21.3%"     │
├──────────────────────────────────────┴───────────────────────────────────────┤
│ Footer text: Return rate = returned ÷ (delivered + returned). "Cancelled" not │
│ used: for prepaid it mostly means a failed checkout payment. Code: GitHub link │
└──────────────────────────────────────────────────────────────────────────────┘
```

**Slicers** (top right, small): `order_year`, `main_category`. They must not change the headline card. Select the headline card → Format → Edit interactions → set the slicers to *None* for it.

## 4. Visual rules
- Two colours only: **COD = one strong colour**, **Prepaid = grey**. Use the same pair on every chart, so readers learn it once.
- Percent format 0.0% everywhere, and start the y-axis at 0.
- Chart titles state the finding, not the field: "Phones, computing and entertainment have the highest COD return rates", not "Return Rate by main_category".
- On the monthly line, add a note that Aug 2018 is understated (6% of orders still open).

## 5. Check numbers against SQL before publishing
| Visual | Must show | Source |
|---|---|---|
| Headline / KPI | 2.55×, 25.8%, 10.1% | `dashboard/data/q1_summary.csv` |
| Category bar, Mobiles & Tablets | COD 31.1%, prepaid 9.0% | `q2_category.csv` |
| Price band 25,000+ | COD 58.0% | `q2_price_band.csv` |
| Customer type | First 24.6%, repeat 26.5% (COD) | `docs/verification_log.md` |
| Cost card | PKR 10M – 26M a year (mid 17M) | `q5_cost.csv` |

## 6. Publish
1. **File → Publish → My workspace** (needs a free Power BI account with a work or school email).
2. In app.powerbi.com open the report → **File → Embed report → Publish to web (public)**. This makes the report public to anyone with the link, so publish only this project data.
3. Paste the public link into the root README "Links" section, the portfolio page and the LinkedIn post.
4. Save the `.pbix` as `dashboard/cod_dashboard.pbix`, export a PNG as `dashboard/dashboard.png`, and commit both.

If "Publish to web" is disabled by your organisation's admin, use a personal account, or share the PNG plus the `.pbix` file in the repo.
