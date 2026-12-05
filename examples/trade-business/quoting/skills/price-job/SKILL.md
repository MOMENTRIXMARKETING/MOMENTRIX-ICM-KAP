---
name: price-job
description: "Use when quoting has site visit notes and needs a price. Only quoting prices jobs, so this skill lives in quoting."
user-invocable: false
argument-hint: "site visit notes"
---

# price-job

EXAMPLE. Turns site visit notes into a price. Every rate here is invented.

## Steps

1. Labour: crew days times the EXAMPLE day rate on the rate sheet.
2. Materials: the list from the visit, at the price in the root `wiki/supplier-prices.md`. An item not there has no price yet: file the supplier's answer in `raw/` first.
3. Add the EXAMPLE margin from the rate sheet to the sum.
4. Round to the nearest ten. Show labour and materials as two lines on the quote.

## Never

- Never price from memory. A job with no visit notes gets a visit, not a quote.
