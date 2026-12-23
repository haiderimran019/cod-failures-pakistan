I analysed 408,782 orders from a Pakistani online store to answer one question: how much more often do cash-on-delivery orders fail?

My first answer was wrong.

On the "cancelled" label, prepaid orders looked 8× worse than COD (61% vs 8%). Digging in, most of those prepaid "cancellations" were failed payments at checkout: in 54% of cases, the same customer ordered the same item again within a day.

Measured properly, as orders returned after dispatch:
📦 COD came back 2.55× as often as prepaid (25.8% vs 10.1%)
📱 COD orders over PKR 25,000 came back 58% of the time, and phones were half the money
🌙 COD returns peaked around 11.11 (44%) and in Ramadan (34%); White Friday was lower than normal
🔁 Repeat customers didn't return less, but a customer with one COD return returned the next order 43.5% of the time

Estimated cost: PKR 35M–93M over 26 months, with PKR 10M–26M a year above the prepaid rate.

What I'd do: use each customer's COD history at checkout, gate high-value COD with a confirmation call or advance, and fix prepaid payment failures before pushing prepaid harder.

Honest limit: the data is from 2016–18, so these are patterns, not today's numbers.

Built with SQL (SQLite), Excel and Tableau. Every number was checked twice, once in SQL and once in Python straight from the raw file.

Dashboard: https://haiderimran019.github.io/cod-failures-pakistan/
Case study: https://haiderimran019.github.io/cod-failures-pakistan/
Code & method: github.com/haiderimran019/cod-failures-pakistan

#DataAnalytics #SQL #Tableau #Ecommerce #Pakistan
