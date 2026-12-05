# Knowledge Index

Layer 4b. One row per compiled article. If an article is not in this table, it does not exist.

| Article | Summary | Updated |
|---|---|---|
| [Supplier prices](supplier-prices.md) | What materials cost, how long the prices hold, ordering and returns | 2026-11-03 |

## How a row gets here

1. A document is filed in `raw/` and logged in `wiki/log.md`.
2. The article is written against that document under the grounding rule.
3. The row is added here on the same pass.

## Article shape

Each article opens with a metadata block: what it covers, the date it was updated, and a Raw field listing the `raw/` files it stands on. Everything load-bearing in the body traces to one of those files.
