# Cost assumptions (low / mid / high)

The model is in [sql/09_cost_scenarios.sql](../sql/09_cost_scenarios.sql). Assumed values live in its `cost_assumptions` table: change them there and re-run.

## What is measured from the data (not assumed)
| Input | Value | How |
|---|---|---|
| Returned COD orders | 43,268 | 05_q1 |
| Goods value of those orders | PKR 237.4M | sum of price × qty |
| Recovered within 30 days | 12.8% | same customer received the same SKU within 30 days |
| Avoidable share | 60.7% | (COD return rate − prepaid return rate) / COD return rate = (25.78 − 10.12) / 25.78 |
| Data period | 789 days (Jul 2016 – Aug 2018) | used to annualise |

## What is assumed
These are ballpark 2016–18 values in PKR. **They are not observed costs and have no published source.** Replace them with real courier rate cards if you can find some.

| Assumption | Low | Mid | High | Reasoning |
|---|---|---|---|---|
| Forward courier fee per parcel | 120 | 180 | 250 | Typical intercity small-parcel range at the time; bulk e-commerce rates sit at the low end |
| Return (return-to-origin) fee | 60 | 150 | 250 | Couriers often charge returns at 50–100% of the forward fee |
| Handling per return | 30 | 75 | 150 | Receiving, checking and restocking labour |
| Unsellable share of returned goods value | 2% | 5% | 10% | Damaged, opened or out-of-season stock |
| Gross margin on sales not recovered | 10% | 15% | 20% | Electronics run thin margins, fashion higher, and the mix is phone-heavy |

## Formula
```
cash_cost      = returns × (forward + return + handling) + returned_value × unsellable_share
lost_margin    = returned_value × (1 − recovery_30d) × gross_margin
total_cost     = cash_cost + lost_margin
avoidable_cost = total_cost × avoidable_share
per_year       = value × 365 / 789
```
Lost *margin* is used, not lost *revenue*: a sale that doesn't happen loses its profit, not its full price.

## Results (PKR, Jul 2016 – Aug 2018)
| | Low | Mid | High |
|---|---|---|---|
| Total cost of COD returns | 34.5M | 60.4M | 93.3M |
| …per year | 16.0M | 28.0M | 43.1M |
| Avoidable (above prepaid rate) | 21.0M | 36.7M | 56.6M |
| …per year | 9.7M | 17.0M | 26.2M |
| Cost per returned order | 798 | 1,397 | 2,155 |

Revenue not realised (gross, before margin): PKR 206.9M over the period.

## Sensitivity
The two biggest swings in the total (low → high, others at mid) are **gross margin** (20.7M) and **unsellable share** (19.0M). Courier fees matter less (5–8M each). Real margin and write-off data would narrow the range most.

## Caveats
- 58% of returned COD *value* comes from the 5.6% of returned orders above PKR 25,000, of which 56% are phones and tablets. Almost none is above PKR 100,000, which looks like a cap on COD. If some of these are fake or test orders, the margin and write-off parts are overstated.
- 2016–18 price levels, with no inflation adjustment.
- "Avoidable" assumes COD customers would return at the prepaid rate if they paid upfront. That is an upper bound: prepaid customers are self-selected.
