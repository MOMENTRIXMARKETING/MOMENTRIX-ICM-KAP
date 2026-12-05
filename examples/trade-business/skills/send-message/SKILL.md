---
name: send-message
description: "Use when a function has to send a customer a message: a site visit offer, a quote, an invoice, a reminder. Shared by leads and invoicing, so it lives at the root."
user-invocable: false
argument-hint: "customer, purpose, facts to include"
---

# send-message

EXAMPLE. One way to write to a customer, used by every function that does.

## Steps

1. State the one thing the customer has to do, first line.
2. Give the facts they need: the date, the amount, the address. No more.
3. Sign off with the business name and the office phone line.
4. Check the send against the standing approvals in `GOAL.md`. Not covered: it is a call to the owner.

## Never

- Never send a price that is not on a quote or an invoice.
- Never send twice to the same customer about the same thing inside a week.
