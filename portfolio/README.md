# Portfolio page and LinkedIn post

- LinkedIn post draft: [linkedin_post.md](linkedin_post.md). Add the dashboard link before posting.
- Portfolio page: https://haiderimran019.github.io/cod-failures-pakistan/ (source in [site/](site/)). The copy below is the same content for pasting into another site builder.

---

## Why do cash-on-delivery orders fail in Pakistan, and what does it cost?

**COD orders were returned 2.55× as often as prepaid orders, costing an estimated PKR 35M–93M over 26 months.**

*SQL (SQLite) · Excel · Tableau · 408,782 orders · 2016–2018 data*

![Dashboard](../dashboard/dashboard.png)

### The problem
Cash on delivery dominates Pakistani e-commerce, and a COD parcel can be refused at the door after the seller has already paid to ship it. I wanted to size that problem and find where to act.

### What I did
- Loaded 1M+ raw CSV rows untouched, then profiled and cleaned them in 12 logged steps. Along the way I found 464k empty padding rows, a revenue column that double-counts if summed, and order IDs that break integer casting.
- Built an order-level table and validated it against the raw data with 11 checks, all passing.
- Answered four questions in numbered SQL files, then re-computed every headline number independently in Python.
- Modelled cost as low/mid/high scenarios with every assumption written down.

### The twist
The obvious metric, the "cancelled" status, said prepaid was 8× worse. That turned out to be failed online payments being retried. Switching to returns after dispatch flipped the answer.

### Findings
- COD return rate 25.8% vs prepaid 10.1% (2.55×)
- COD orders over PKR 25,000: 58% returned; phones = half the returned value
- COD returns peak around 11.11 and in Ramadan; White Friday is lower than normal
- A customer's past COD return doubles the chance of the next one (43.5% vs 21.3%), but only 30.9% vs 23.4% once the first result could be known
- With category, price and quarter held equal, the 2.55× gap falls to 1.71×

### Recommendations
1. Use COD history as a supporting signal for confirmation calls
2. Confirmation call or advance for high-value COD and high-risk categories
3. Fix prepaid payment failures before pushing prepaid

### Limits
2016–18 data from one retailer; associations, not causes; cost inputs are assumptions.

[View dashboard](https://haiderimran019.github.io/cod-failures-pakistan/) · [Code on GitHub](https://github.com/haiderimran019/cod-failures-pakistan) · [1-page write-up](https://github.com/haiderimran019/cod-failures-pakistan/blob/main/writeup/writeup.md)
