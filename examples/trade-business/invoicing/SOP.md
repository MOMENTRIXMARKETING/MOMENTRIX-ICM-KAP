# invoicing - Procedure

How this function runs. The job card beside it says what to load; this says what to do.

## Purpose

Bill each stage and chase it until paid

## Trigger

a stage is signed off

## Steps

1. On a signed off stage, raise the invoice in the EXAMPLE accounts package for the quoted stage amount. Never a different amount.
2. Send it the same day with `skills/send-message/SKILL.md`.
3. Day seven unpaid: one reminder. Day fourteen: queue a phone call for the office role.
4. Paid: mark it, update the number in `SCORECARD.md`.

## Owner

office

## Judged On

days from invoice to paid

## Escalation

Call the owner only on a call the root `GOAL.md` lists. Anything else: decide, act, log it. A step this page does not cover is a miss line in the ledger, not a stop.
