# LOOP LEDGER

Append only. Never rewrite history. A wrong line is corrected by a new line. Every line of every kind goes at the end of the file, under Lines, in time order. The sections above Lines are the shapes, not the places. Task, call and weekly review shapes are fixed by the out-of-the-loop skill. Miss, use and patched shapes are fixed by the toolkit's icm-log skill. Do not invent columns.

## Task lines

One line per closed task.

| Date | Task | Tier | Anchor | Verify cycles | Holes: plan/hunt/review/audit | Workarounds | Call fired | Artifact |
|---|---|---|---|---|---|---|---|---|

## Call lines

One line per call fired. The last column is filled at the weekly review. Necessary means the human changed something because of it.

| Date | Trigger | What fired it | Decision | Was the call necessary |
|---|---|---|---|---|

## Miss lines

One line per miss, at Session Close. The literal word Miss in column two is the selector. Sev is 3 wrong output shipped or a decision made on bad information, 2 cost time, 1 cosmetic, 2 when unsure. At fault is a rule book, job card or skill path as it exists on disk, or the word none. A returning fault after a patch starts What missed with RECURRENCE: and that is the strongest signal in the file.

| Date | Miss | Sev | At fault | What missed | Fix that would have prevented it |
|---|---|---|---|---|---|

## Skill lines

One use line per skill or job card a task ran under, at Session Close. The literal word Use in column two is the selector. Outcome is ok, rework or abandoned. Misses is how many miss lines this run wrote against it. One patched line whenever a human approves a proposal that changes a file; the forge writes it, the index reads it, and every miss dated before it counts as closed.

| Date | Use | Skill or job card | Path | Task | Outcome | Misses |
|---|---|---|---|---|---|---|

| Date | Patched | Path | Proposal id |
|---|---|---|---|

## Weekly review

Appended at each review, one block per week:

Week of, calls fired and how many were necessary, catch counts for pre-mortem, hunt, review and audit, workarounds taken, the recurring blocker if there is one, the anchor decay check, floor misses, and any threshold proposal with the operator's decision.

## Lines

Everything below this heading is the record. Append here. Never edit above it except to fix a shape, and never edit a line below it for any reason.

## Lines

EXAMPLE. One job walked from enquiry to paid. Every line is invented.

| 2026-09-01 | Enquiry answered, site visit booked | 3 | reply inside the hour | 1 | 0/0/0/0 | none | no | `leads/SOP.md` |
| 2026-09-01 | Use | leads | leads/CONTEXT.md | EXAMPLE job 14 enquiry | ok | 0 |
| 2026-09-03 | Quote priced and sent, under the cap | 3 | quotes won | 1 | 0/0/0/0 | none | no | `quoting/SOP.md` |
| 2026-09-03 | Use | quoting | quoting/CONTEXT.md | EXAMPLE job 14 quote | ok | 0 |
| 2026-09-04 | Quote accepted, crew and materials booked the same day | 3 | start on the day promised | 1 | 0/0/0/0 | none | no | `scheduling/SOP.md` |
| 2026-09-04 | Use | scheduling | scheduling/CONTEXT.md | EXAMPLE job 14 booking | ok | 0 |
| 2026-09-06 | Stage one signed off and invoiced the same day | 3 | days to paid | 1 | 0/0/0/0 | none | no | `invoicing/SOP.md` |
| 2026-09-06 | Use | invoicing | invoicing/CONTEXT.md | EXAMPLE job 14 stage one | ok | 0 |
| 2026-09-09 | Miss | 2 | invoicing/SOP.md | the customer asked to pay stage two early and the procedure has no step for it | add a step: an early payment is taken against the quoted stage amount only |
| 2026-09-09 | irreversibility | the customer asked for a discount to pay both stages now | owner kept the quoted price | yes |
| 2026-09-12 | Stage one paid, six days from invoice | 2 | days to paid | 1 | 0/0/0/0 | none | no | `SCORECARD.md` |
| 2026-09-12 | Use | invoicing | invoicing/CONTEXT.md | EXAMPLE job 14 payment | ok | 0 |
| 2026-09-18 | Stage two crew on site on the day promised | 3 | start on the day promised | 1 | 0/0/0/0 | none | no | `scheduling/SOP.md` |
| 2026-09-18 | Use | scheduling | scheduling/CONTEXT.md | EXAMPLE job 14 stage two start | ok | 0 |
| 2026-09-19 | Stage two signed off and invoiced the same day | 3 | days to paid | 1 | 0/0/0/0 | none | no | `invoicing/SOP.md` |
| 2026-09-19 | Use | invoicing | invoicing/CONTEXT.md | EXAMPLE job 14 stage two | ok | 0 |
| 2026-09-24 | Stage two paid, five days from invoice. Job closed | 2 | days to paid | 1 | 0/0/0/0 | none | no | `SCORECARD.md` |
| 2026-09-24 | Use | invoicing | invoicing/CONTEXT.md | EXAMPLE job 14 final payment | ok | 0 |
