# Portfolio page and LinkedIn post

- LinkedIn post draft: [linkedin_post.md](linkedin_post.md).
- The text below is a short case study to paste into a portfolio site. The live project page is https://haiderimran019.github.io/cod-failures-pakistan/.

---

## Why do cash-on-delivery orders fail in Pakistan, and what does it cost?

**COD orders were returned 2.55× as often as prepaid orders, costing an estimated PKR 35M–93M over 26 months.**

*SQL (SQLite) · Python · JavaScript · Excel · 408,782 orders · 2016–2018 data*

![Dashboard](../docs/screenshot.png)

### The problem
Cash on delivery dominates Pakistani e-commerce, and a COD parcel can be refused at the door after the seller has already paid to ship it. I wanted to size that problem and find where to act.

### What I did
- Loaded 1M+ raw CSV rows untouched, then profiled and cleaned them in 12 logged steps. Along the way I found 464k empty padding rows, a revenue column that double-counts if summed, and order IDs that break integer casting.
- Built an order-level table and validated it against the raw data with 11 checks, all passing.
- Answered the questions in numbered SQL files, then re-computed every headline number independently in Python.
- Tested whether returns can be predicted at checkout, on later orders the model never saw.
- Modelled cost as low/mid/high scenarios with every assumption written down.

### The twist
The obvious metric, the "cancelled" status, said prepaid was 8× worse. That turned out to be failed online payments being retried. Switching to returns after dispatch flipped the answer.

### Findings
- COD return rate 25.8% vs prepaid 10.1% (2.55×)
- COD orders over PKR 25,000: 58% returned; phones = half the returned value
- COD returns peak around 11.11 and in Ramadan; White Friday is lower than normal
- A past COD return is a weak warning: once the first result could be known, the next order came back 30.9% of the time, against 23.4%
- With category, price and quarter held equal, the 2.55× gap falls to 1.71×

### Recommendations
1. Start with a value rule: confirm the most expensive 5% of COD orders, which held 63% of returned value in the test period
2. Use COD history only as a supporting signal
3. Fix prepaid payment failures before pushing prepaid

### The tool
A shop can [check its own orders](https://haiderimran019.github.io/cod-failures-pakistan/check/) in the browser: return rates with 95% intervals, what returns cost, which open orders to confirm first, and whether a change it made worked. The file never leaves the browser.

### Limits
2016–18 data from one retailer; associations, not causes; cost inputs are assumptions.

[View dashboard](https://haiderimran019.github.io/cod-failures-pakistan/) · [Code on GitHub](https://github.com/haiderimran019/cod-failures-pakistan) · [1-page write-up](https://github.com/haiderimran019/cod-failures-pakistan/blob/main/writeup/writeup.md)
