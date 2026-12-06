# 2026-12-07 CODING, routes check reads paths with spaces (FP-2026-12-06-01)

- Agent: Grok Bot (executor, CODING seat 7), 7 Dec 2026, branch `coding/routes-check-spaced-paths-20261207`.
- Decision: GROK BOSS 7 Dec 2026, weekly truth check item N7: the toolkit 2.0 routes check leaves FAILs on routing rows that name a folder with a space.
- Root cause: `c_routes` in `scripts/icm-check.sh` dropped every backticked token that held a space (`*' '*) continue`), so a row such as `CUSTOMER ONBOARDING/CONTEXT.md` never became a route. The job card inside the folder was then reported as "a job card nothing routes to". A `%20` link target was also checked with the `%20` left in.
- What changed: a token with a space is a route when the path exists, and a dead route when it ends in `/` or `.md` and sits in a folder that exists; `%20` is read as a space; prose in backticks is still ignored. Tests in `tests/run-tests.sh` under "routes through folders with spaces".
- Proof: the 30 Nov copy of the live tree, `icm-check.sh --routes`: FAIL 23 before, FAIL 20 after, and the three removed lines are the job cards in `CUSTOMER ONBOARDING/`, `ONBOARDING DEMO/` and `PRICING STRUCTURE RESEARCH/`. Nothing new fails.

## LEDGER LINES

| Date | Task | Tier | Anchor | Verify cycles | Holes: plan/hunt/review/audit | Workarounds | Call fired | Artifact |
|---|---|---|---|---|---|---|---|---|
| 2026-12-07 | Task | routes check reads paths with spaces | `scripts/icm-check.sh` c_routes | 2 | 0/1/0/0 | 0 | none | ok, harness PASS 1028 FAIL 0, this PR |
