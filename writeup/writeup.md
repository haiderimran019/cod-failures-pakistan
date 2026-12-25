# Cash-on-delivery returns in Pakistani e-commerce: what they cost and where to act

*Haider Imran · Analysis of 408,782 orders from a Pakistani online retailer, Jul 2016 – Aug 2018. The data is old: read the numbers as patterns, not current figures.*

## The answer
Cash-on-delivery (COD) orders were **returned after dispatch 2.55 times as often as prepaid orders: 25.8% vs 10.1%.** Each returned COD order cost an estimated PKR 800–2,150 in courier fees both ways, handling, written-off stock and lost margin. Over the 26 months that adds up to **PKR 35M–93M**. **PKR 21M–57M** of it (PKR 10M–26M a year) is the excess over the prepaid return rate, which is the part a retailer could aim to remove.

One trap matters here. On the raw `canceled` status, prepaid looks *worse* (61% vs 8%). Most prepaid "cancellations" are failed payments at checkout: 54% are followed within a day by the same customer ordering the same item again. Returns after dispatch are the like-for-like measure.

Part of the gap is what people buy on COD. With category, price band and quarter held equal, the ratio falls from 2.55 to **1.71**, and the avoidable cost to PKR 7M–18M a year.

## What drives it
- **Price and category.** COD orders over PKR 25,000 come back **58%** of the time (prepaid: 12%), and that 5.6% of returns carries 58% of the returned value. Mobiles & Tablets alone is half the returned value. Among large categories, Entertainment (36%), Computing (32%) and Mobiles (31%) have the highest COD return rates; only the small "Others" group is higher (49%).
- **Timing.** COD returns peak around 11.11 (44% over three days) and in Ramadan (34%, against 26% on normal days). White Friday is *lower* (21%) despite 8× normal volume.
- **Loyalty doesn't help, and history helps a little.** Repeat customers don't return less (26.5% vs 24.6% for first orders). A customer whose first COD order was returned returns the next one 43.5% of the time, against 21.3% otherwise. Much of that gap comes from orders placed close together, before the first result was known. For orders at least 30 days apart it is **30.9%** against 23.4%.

## Three recommendations
1. **Confirm the most expensive COD orders first.** A phone call or an advance on the top 5% by value would have covered 63% of returned value in the test period, with no model. For COD over PKR 25,000, and in Mobiles & Tablets, Computing and Entertainment, also offer a prepaid discount. Add confirmation capacity during Ramadan and around 11.11.
2. **Use customer history only as a supporting signal.** Once the first result is known, a past return raises the next return rate from 23% to 31%. That supports a confirmation call, not a ban.
3. **Fix prepaid checkout first.** Many shoppers try to pay online, fail, and retry, often switching to COD. Raising payment success converts would-be COD orders into prepaid ones that can't be refused at the door.

## Limits
Single retailer, 2016–18 data. "Returned" mixes doorstep refusals with post-delivery returns. Results are associations, not causes, and the "avoidable" figure assumes COD buyers would behave like prepaid buyers, which makes it an upper bound (the 1.71 comparison removes category, price and season only). Cost inputs are assumptions, with the biggest uncertainty in margin and write-offs. 

Method, checks and code: https://github.com/haiderimran019/cod-failures-pakistan. A shop can run the same checks on its own orders at https://haiderimran019.github.io/cod-failures-pakistan/check/.
