# Data dictionary

Built from profiling ([sql/02_profile_raw.sql](../sql/02_profile_raw.sql)). Raw file: 584,524 item rows, Jul 2016 – Aug 2018.

## Raw columns
| Column | Meaning | Nulls / placeholders | Values / range | Used? |
|---|---|---|---|---|
| item_id | Order line id | none | unique per row | key of `clean_items` |
| status | Order status | 15 blank, 4 `\N` | 16 values (complete, canceled, received, order_refunded, refund, cod, paid, closed, …) | → `outcome` |
| created_at | Order date, M/D/YYYY | none | 2016-07-01 … 2018-08-28 | → `order_date` |
| sku | Product code | some contain line breaks | free text | Q1c, cost recovery |
| price | Unit price, PKR | none | 0 … 1,012,626; 2,232 zero rows | → `item_value` |
| qty_ordered | Units | none | 1 … 1,000 | → `item_value` |
| grand_total | **Order** total charged, repeated on each item | none | −1,594 … 17.9M | `order_grand_total` (never summed per item) |
| increment_id | Order number | none | 408,782 values, 6 with `-1` suffix | `order_id` |
| category_name_1 | Category | 8,014 blank / `\N` | 15 categories + Unknown | `main_category` |
| sales_commission_code | Sales agent code | 339,001 `\N` | — | not used |
| discount_amount | Discount on the line | none | can be negative | not used |
| payment_method | Payment method | none | 18 values | → `payment_group` |
| Working Date | Same as created_at in 100% of rows | — | — | dropped |
| BI Status | Dataset's own outcome grouping (Gross/Net/Valid) | 1 `#REF!` | 3 values | cross-check only (V11) |
| MV | price × qty as text ("1,950") in 100% of rows | `-` = 0 | — | dropped |
| Year, Month, M-Y, FY | Derived from created_at | — | — | dropped (FY kept) |
| Customer Since | Equals the customer's first order month in this data (100%) | 1 `#N/A` | — | dropped (not a true signup date) |
| Customer ID | Customer | 11 `#N/A` | 115,326 customers | `customer_id` |
| 5 unnamed | Empty | always empty | — | dropped |

## Answers to the profiling questions
- **Grain:** a row is an order item. 408,782 orders, 1.43 items per order on average.
- **Within an order:** status, payment method and customer never vary (P6).
- **Failure field:** there is no "delivery failed" column. Failure is inferred from status: `order_refunded`/`refund` = returned after dispatch, `canceled` = cancelled before dispatch.

## Clean tables
**clean_orders** (one row per order; dashboard fact table): `order_id`, `customer_id`, `order_date`, `order_year`, `order_month`, `status`, `outcome` (Delivered / Cancelled / Returned/refunded / Open / Other), `payment_method`, `payment_group` (COD / Prepaid online / Prepaid voucher / Internal), `main_category` (category of the highest-value item), `n_items`, `n_units`, `order_value` (Σ price × qty), `order_grand_total`, `price_band`, `customer_order_seq` (1 = first order in data).

**clean_items** (one row per item): same cleaning rules at item level.
