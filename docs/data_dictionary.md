# Data dictionary

Fill this in from your own profiling (`02_profile_raw.sql`). Don't rely on memory or other people's notebooks.

| Column | Type | Meaning | Nulls | Distinct values / range | Notes |
|---|---|---|---|---|---|
| | | | | | |

## Things to confirm while profiling
- Is one row an order or an order item? Which column identifies the order?
- Full list of `status` values and row count for each
- Full list of payment methods and row count for each
- Which column identifies a customer, and is it blank for some rows?
- Date range and any impossible dates
- Is there a column that marks delivery failure or return, apart from cancellation?
