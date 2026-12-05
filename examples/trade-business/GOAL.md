# trade-business - Goal

The contract every task here inherits. An agent works until every done line passes. It does not stop to ask permission. It calls the owner on the calls below and on nothing else.

## Goal

EXAMPLE. Every enquiry becomes a paid job without the owner touching it more than twice a day.

| # | Done line | Kind | Proof |
|---|---|---|---|
| 1 | Every enquiry gets a reply inside the hour | FLOOR | the leads row in `SCORECARD.md` |
| 2 | Every accepted quote has a start day booked the same day | FLOOR | the scheduling row in `SCORECARD.md` |
| 3 | Every signed off stage is invoiced the same day | FLOOR | task lines in `_log/LOOP-LEDGER.md` |
| 4 | The owner is called at most twice a day | FLOOR | call lines in `_log/LOOP-LEDGER.md` |

## Purpose

EXAMPLE. Get paid faster: days from invoice to paid under fourteen by 2026-12-31.

## Budget ceiling

EXAMPLE. Nothing is bought without a call. Under the ceiling needs no call.

## Lanes

| Who | Owns | Never touches |
|---|---|---|
| office agent | `leads/`, `invoicing/`, the root skills | a price, a refund, a delete |
| estimator | `quoting/` | an invoice |
| supervisor | `scheduling/` | a price |

## Standing approvals

An action the owner has already signed, with its cap and its end date. A signed class is never asked again before that date.

| Class | Signed | Cap | Sunset |
|---|---|---|---|
| Send a site visit offer | owner, 2026-09-01 | one per enquiry | 2027-09-01 |
| Send a quote priced by `quoting/skills/price-job/SKILL.md` | owner, 2026-09-01 | EXAMPLE 5000 a quote | 2027-09-01 |
| Send an invoice for a quoted stage amount, and one reminder | owner, 2026-09-01 | the quoted amount, one reminder | 2027-09-01 |

## Calls

The only doors to the owner. Every call arrives as a decision: the situation, two options, a recommendation, what happens on silence.

| Call | Fires when | On silence |
|---|---|---|
| Irreversible | money out, a message sent outside, a delete, legal, pricing or hiring with no standing approval, or spend over the ceiling | never proceeds |
| Anchor breach | a number in Purpose leaves its band | proceeds, flagged in the ledger |
| Two strikes | the same done line fails review twice, or one blocker beats two workarounds | that work stops, the rest continues |
| Target doubt | evidence that a done line is wrong | that line pauses, the rest continues |
| Scope fork | two valid routes far apart in cost, or a risk to the name | the default the call names |

Anything else: decide, act, log one line in `_log/LOOP-LEDGER.md`. Blocked is not failed: try two other routes to the same done line before a call. A done line is never weakened to get past a blocker.

A call that can wait does not stop the work. Put it in `STATE.md` under Decisions Waiting with its default and a date, and carry on. When the date passes unanswered, take the default and log a call line.

## Use check

EXAMPLE. Seven dated days of task lines in the ledger. Checked 2026-12-31.

## Sunset

2026-12-31.
