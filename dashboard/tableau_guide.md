# Tableau dashboard: build guide

> **Status:** a guide only. No Tableau workbook has been published yet. The finished dashboard is the [web version](https://haiderimran019.github.io/cod-failures-pakistan/).

A one-page dashboard in **Tableau Desktop Free Edition** (Mac or Windows), saved to Tableau Public. The layout to copy is [dashboard.png](dashboard.png), an earlier web version of this dashboard.

Every chart reads a small summary CSV from [data/](data/). These files are written by `./run_all.sh` (in `sql/10`, `sql/11` and `sql/13`), so the dashboard shows exactly the numbers that were checked in SQL, Python and Excel. Nothing is recalculated in Tableau.

Time: about 1–2 hours the first time.

---

## 0. Before you start (Mac)
1. Open Tableau and choose **Use Tableau for free**. Sign in with, or create, a free Tableau Public account.
2. If macOS shows **"Data Access Blocked"**, go to **System Settings → Privacy & Security → Files & Folders → Tableau** and turn on **Documents Folder**. Then quit and reopen Tableau.
3. Saving to Tableau Public makes the workbook **public**. That is fine here, because the data is a public Kaggle dataset and only summary tables are uploaded.

## 1. Connect the data (one data source per file)
On the start page choose **Connect → To a File → Text file**, and open `dashboard/data/q1_summary.csv`.

Add the other files with **Data → New Data Source → Text file**, one at a time. Use **New Data Source** each time. If you drag a second file onto the same canvas, Tableau will try to relate it to the first file, and the numbers will be wrong.

| Data source | Used for |
|---|---|
| `q1_summary.csv` | KPI cards, cancelled vs returned chart |
| `q2_category.csv` | Return rate by category |
| `q2_price_band.csv` | Return rate by order value |
| `q3_monthly.csv` | Monthly trend |
| `q3_events.csv` | Events table |
| `q7_history_by_gap.csv` | Customer history chart |
| `q4_summary.csv` | First vs repeat orders (text) |
| `q5_cost.csv` | Cost table and cost KPI |

**Check field types once per source.** In the Data pane, rate and number columns must show **#** (number). `order_month` in `q3_monthly` must be a date: click its icon and choose **Date**. Text columns such as `payment_group`, `segment` and `event` should show **Abc**.

**Format rates as percentages.** Columns ending in `_rate` or `_share` hold fractions (0.2578 = 25.8%). Right-click each one → **Default Properties → Number Format → Percentage, 1 decimal**. Do this before you build the charts.

## 2. Build the sheets
Rename each sheet (double-click its tab) with the name in **bold** below. Set the chart title to the heading in quotes. The headings state the finding, so keep them.

### Sheet 1: **KPI COD rate**, **KPI Prepaid rate**, **KPI Returned value**, **KPI Avoidable cost**
Make four small sheets, one per number:
- **KPI COD rate**: source `q1_summary`. Drag `payment_group` to Filters and keep only **COD**. Drag `return_rate` to **Text** on the Marks card and change its aggregation to **Average**. Text size 28.
- **KPI Prepaid rate**: the same, with the filter set to **Prepaid (all)**.
- **KPI Returned value**: source `q1_summary`, filter **COD**, `returned_value_pkr` (Sum) on Text. Format it as Currency (Custom), prefix `PKR `, Display Units **Millions (M)**, 1 decimal. It should read **PKR 237.4M**.
- **KPI Avoidable cost**: source `q5_cost`, filter `scenario` = **Mid**, `avoidable_cost_per_year_pkr` (Sum) on Text, formatted like the previous card. It should read **PKR 17.0M**.

Under each number, add a caption with **Worksheet → Show Caption** or a dashboard text box. For example: "Returned or refunded after dispatch" or "Range PKR 9.7M–26.2M; inputs are assumptions".

### Sheet 2: **Cancelled vs returned**, titled "'Cancelled' hides the real COD problem"
Source `q1_summary`.
1. Filter `payment_group` to **COD, Prepaid online, Prepaid voucher**. Exclude "Prepaid (all)".
2. Drag `payment_group` to **Rows**.
3. Drag **Measure Values** to **Columns**. In the Measure Values card, keep only **cancel_rate** and **return_rate**. Set both to Average.
4. Drag **Measure Names** to **Rows**, to the right of `payment_group`, and also to **Color**. Use grey for cancel_rate and dark orange for return_rate.
5. Turn on labels with the **Label** button on the Marks card.
6. Subtitle (caption): "Most prepaid cancellations are failed payments: 54.4% were re-ordered within a day vs 22.6% after a delivered order."

Check: COD 7.9% / 25.8% (it may show 7.8%, because the file stores the rate rounded to 0.0785), Prepaid online 64.9% / 12.3%, Prepaid voucher 42.8% / 4.3%.

### Sheet 3: **By category**, titled "Among large categories, electronics have the highest COD return rates"
Source `q2_category`.
1. Put `segment` on **Rows**, and **Measure Values** on **Columns**, keeping only `cod_return_rate` and `prepaid_return_rate` (Average).
2. Put **Measure Names** on **Rows**, after `segment`, and on **Color**. Use orange for COD and blue for prepaid.
3. Sort `segment` by `cod_return_rate`, descending. Click `segment` on Rows → **Sort → By Field → cod_return_rate → Descending**.
4. Turn on labels. Caption: "The small 'Others' group tops the list (1,469 COD orders)."

Check: Others 49.3%, Entertainment 36.4%, Computing 32.0%, Mobiles & Tablets 31.1%.

### Sheet 4: **By value**, titled "COD orders over PKR 25,000 come back more than half the time"
Source `q2_price_band`. Build it the same way as Sheet 3, with `segment` on Rows. The bands are numbered ("1. <500" … "7. 25,000+"), so sort `segment` **alphabetically ascending** to keep them in price order. To hide the numbers in front, right-click `segment` → **Edit Aliases**, or leave them.

Check: 25,000+ is COD 58.0% vs prepaid 12.2%.

### Sheet 5: **Monthly**, titled "COD returns drifted up from 2016 to 2018"
Source `q3_monthly`.
1. Drag `order_month` to **Columns**. Click it and choose the green **Month** option (the continuous "May 2015" style).
2. Put **Measure Values** on **Rows**, keeping only `cod_return_rate` and `prepaid_return_rate` (Average). Set the mark type to **Line**.
3. Put **Measure Names** on **Color**.
4. Caption: "Aug 2018 is understated: some of its orders were still open when the data ends."

### Sheet 6: **Events**, titled "COD returns peak around 11.11 and in Ramadan; White Friday is lowest"
Source `q3_events`. This sheet is a table:
1. Drag `event` to **Rows**.
2. Drag **Measure Values** to **Text**, keeping `orders_per_day`, `cod_share`, `cod_return_rate` and `prepaid_return_rate`. Put **Measure Names** on **Columns**.
3. Sort `event` by `cod_return_rate`, descending.
4. Caption: "11.11 is three days a year (two years in the data, 1,956 settled COD orders). Ramadan and Eid use Pakistan's dates."

Check: 11.11 44.2%, Ramadan 34.0%, Normal days 26.1%, White Friday 21.2%.

### Sheet 7: **Customer history**, titled "A past return is a weaker warning than it looks"
Source `q7_history_by_gap`. Put `gap` on **Rows** and **Measure Values** on **Columns**, keeping `second_return_rate_after_return` and `second_return_rate_after_delivery` (Average). Put **Measure Names** on **Color** and turn on labels.
Caption: "Repeat customers did not return less: first orders 24.6%, repeat orders 26.5%." These figures come from `q4_summary`.

Check: all pairs 43.5% vs 21.3%; 30+ days apart 30.9% vs 23.4%. Only the second pair is something a shop could have known in time.

### Sheet 8: **Cost**, titled "What COD returns cost (PKR, Jul 2016 – Aug 2018)"
Source `q5_cost`. Make a table: `scenario` on **Rows**, **Measure Values** on **Text**, keeping `total_cost_pkr`, `avoidable_cost_pkr`, `avoidable_cost_per_year_pkr` and `cost_per_return_pkr` (all Sum), and **Measure Names** on **Columns**. Format the first three as millions with the `PKR ` prefix and 1 decimal. Sort `scenario` as Low, Mid, High: drag the row headers into place, or use **Sort → Manual**.
Caption: "'Avoidable' is the part above the prepaid return rate. Courier fees, margin and write-offs are assumptions; see docs/cost_assumptions.md."

Check: Low 34.5M / 21.0M / 9.7M / 798; Mid 60.4M / 36.7M / 17.0M / 1,397; High 93.3M / 56.6M / 26.2M / 2,155.

## 3. Assemble the dashboard
1. **Dashboard → New Dashboard**. Under **Size**, choose **Fixed size → 1200 × 1800** (or Automatic).
2. Add a **Text** object at the top:
   - Title: **Why do cash-on-delivery orders fail in Pakistan?**
   - Line 2: "COD orders were returned after dispatch 2.55× as often as prepaid orders (25.8% vs 10.1%), or 1.71× with category, price and quarter held equal."
   - Line 3, small and grey: "408,782 orders from one Pakistani online retailer, Jul 2016 – Aug 2018. Old data: read these as patterns, not today's numbers."
3. Drag in a **Horizontal** container and put the four KPI sheets inside it, side by side. Select the container and choose **Distribute contents evenly**.
4. Below it, lay out the charts in two columns, using a Horizontal container per row:
   - Row 1: Cancelled vs returned | By category
   - Row 2: By value | Monthly
   - Row 3: Events | Customer history
   - Row 4: Cost
5. Remove the automatic legends you don't need. Keep one COD/Prepaid colour legend near the top, or write "orange = COD, blue = prepaid" in the subtitle.
6. Use the **same two colours on every sheet**: COD orange `#C4532F`, prepaid blue `#5B7FA6`, cancelled grey `#C9C5BB`. To set them, click Color → Edit Colors.
7. At the bottom, add a text box with the source line: "Data: Pakistan's Largest E-Commerce Dataset (Kaggle). Method and code: github.com/haiderimran019/cod-failures-pakistan".

## 4. Check before saving
Compare every number with [dashboard.png](dashboard.png) and the "Check" lines above. The key ones: **2.55×**, **25.8% vs 10.1%**, **58.0%** above PKR 25,000, **30.9% vs 23.4%** for orders 30 or more days apart, **PKR 34.5M–93.3M** total.

## 5. Save to Tableau Public
1. Use **File → Save to Tableau Public As…** (on some versions it is under **Server → Tableau Public**) and name the workbook "Why COD orders fail in Pakistan".
2. Your browser opens the published page. Copy its link.
3. In the workbook settings on Tableau Public, you can turn off "Allow access" to the workbook download if you only want people to view it.
4. Put the link in the main [README](../README.md) and in the [LinkedIn post](../portfolio/linkedin_post.md).
5. Take a screenshot of the dashboard and save it as `dashboard/tableau.png`.
