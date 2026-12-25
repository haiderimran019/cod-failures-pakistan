# COD returns in Pakistan

Why cash-on-delivery (COD) orders come back in Pakistan, what that costs, and a free page where any online shop can check its own orders.

**[Open the dashboard](https://haiderimran019.github.io/cod-failures-pakistan/)** · **[Check your own orders](https://haiderimran019.github.io/cod-failures-pakistan/check/)**

![Dashboard with the main COD return figures](docs/screenshot.png)

## Main result
I analysed 408,782 orders from one Pakistani online shop.

- **COD orders came back 2.55× as often as prepaid ones** (25.8% against 10.1%).
- Part of that is what people buy, not how they pay. With category, price and quarter held equal, the gap is **1.71×**.
- COD orders over PKR 25,000 came back 58% of the time.
- The part of the cost above matching prepaid orders is about PKR 7M to 18M a year. Courier fees and margins are my assumptions.

All results: [docs/findings.md](docs/findings.md). One page: [writeup/writeup.md](writeup/writeup.md).

## What you can do in the order checker
Drop in a CSV of your orders. The file never leaves your browser.

- See how often COD and prepaid orders come back, and what it costs you
- Find the price ranges and categories that come back most
- See which open COD orders to confirm first
- Test a rule, such as asking for an advance on expensive orders
- **Did your change work?** Pick the day you started something new, such as phone confirmation. It compares returns before and after, and says so when it can't tell

How it works and how often it is fooled: [docs/order_checker.md](docs/order_checker.md).

## How it works
```mermaid
flowchart LR
  A[Kaggle CSV] --> B[SQL: clean, check, analyse]
  B --> C[Python: return-risk model]
  B --> D[Result tables]
  C --> D
  D --> E[Dashboard]
  F[Your CSV] --> G[Order checker, in your browser]
```

The main numbers were worked out twice, in SQL and again in Python from the raw file ([log](docs/verification_log.md)).

## Run it
You need Python 3.12, Node 22 and SQLite. The tests use made-up data, so no download is needed.

```bash
make setup
make test
make site     # then open site/public/index.html
```

For the full analysis, put the [Kaggle CSV](https://www.kaggle.com/datasets/zusmani/pakistans-largest-ecommerce-dataset) in `data/raw/` and run `make all`.

## Limits
- The data is from 2016 to 2018 and one shop. Read it as patterns, not today's numbers.
- It can't separate a parcel refused at the door from one sent back later.
- It shows what goes together, not what causes what.

## Licence
Code: [MIT](LICENSE). The dataset belongs to its owner and is not included.
