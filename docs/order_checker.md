# How the order checker works

The [order checker](https://haiderimran019.github.io/cod-failures-pakistan/check/) runs the study's analysis on any shop's orders. Drop in a CSV from Shopify, WooCommerce, a courier or a spreadsheet. It needs three columns: order value, payment method and status. A date, a customer and a category unlock more.

All the maths is in [site/engine.js](../site/engine.js), as plain functions with no page code. The page is [site/check.html](../site/check.html).

## Privacy
The file is read inside the browser tab. The page's own security policy (`default-src 'none'`) makes the browser block every network request, so the file has no way out. [A test](../tests/test_site.py) checks that this policy is still in the built page.

## It learns from the shop, not from this study
One retailer's orders from 2016–18 say little about another shop's customers. The page trains a small model on the shop's older orders and tests it on the newest ones. If that doesn't clearly beat chance and beat sorting by price, it says so and sorts by price.

## Did your change work?
![The before and after check, on made-up orders](order_checker.png)

The shop picks the day it changed something, such as confirming orders by phone. The page then:

1. **Leaves out orders that are too recent.** Exports rarely say when a parcel came back. Orders from the last 30 days of the file are ignored, because a return may not be marked yet. The shop can change the 30. Older orders that are still open are left out too, and counted on the page.
2. **Compares equal stretches.** By default the time after the change is compared with the same number of days before it. The shop can choose all earlier orders instead.
3. **Holds the category mix equal.** If people buy fewer phones after the change, returns fall anyway. The earlier rate is recalculated as if people had bought what they bought later. Categories with fewer than 20 earlier orders are left out. If that drops more than half of the later orders, the plain rates are used and the page says so.
4. **Uses prepaid orders as a comparison group** when there are at least 30 on each side and 10 returns. If prepaid moved the same way, something else was going on.
5. **Looks at the usual swing.** It measures how much the rate moved between earlier stretches of the same length, when there are enough of them.

Every rate has a 95% Wilson interval, and differences use Newcombe's method, which works for small groups. The page says returns fell or rose only when the interval is clear of zero, prepaid orders don't explain it, and the move is bigger than the usual swing. With fewer than 30 finished COD orders on a side, or fewer than 10 returns in total, it says there is too little data.

### How often is it fooled?
Return rates move by themselves, so I tried the check on the study's own orders with pretend change dates, every 15 days ([verify/pretend_dates.mjs](../verify/pretend_dates.mjs)). I know of no change on those dates, so I count whatever it reports there as a false alarm.

| Orders used | Interval alone | After all the checks |
|---|---|---|
| Random 2% samples, closer to a small shop | 26% | **6%** |
| All orders | 86% | **23%** |

These are for the default setting. All rows are in [pretend_dates.csv](../dashboard/data/pretend_dates.csv). A large shop has narrow intervals, so ordinary ups and downs look like clear changes. That is why the extra checks matter, and why the page never calls a result proof.

### What it can't tell
- Anything else that changed at the same time, such as a sale or a new courier, is mixed in.
- Confirming by phone cancels some orders before they are sent. Those aren't counted as returns, so a shop should also check that it isn't losing good orders.
- Each order is treated as separate. If a few customers place most orders, the real intervals are wider.
- Trying many dates until one looks good will find a change that isn't there.

## How it is tested
- [tests/engine.test.mjs](../tests/engine.test.mjs) checks the maths, the file reading and the wording guesses in Node.
- [tests/test_engine.py](../tests/test_engine.py) runs the page's engine and the SQL, pandas, SciPy and scikit-learn versions on the same made-up orders. The answers must agree.
