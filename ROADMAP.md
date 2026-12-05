# Roadmap

What is built, what is left, in the order it ships. One pull request per row. A row is done when its gate passes, not when its files exist.

## Done

| Row | What shipped | Gate that passed |
|---|---|---|
| Phase 0, front door | Adapters default on and strict, `STATE.md`, Session Close step 0, the state and `review_by` checks, the exit gate in CI, personal paths gone | harness green bar the three root-only cases in `docs/audit/baseline.md`, self check 0 FAIL, the personal path grep returns nothing |
| Business interview | `BUSINESS.md` answer sheet and `scripts/icm-business.sh`: the rows decide the folders, no fixed list; flat, a department then a function at most; skills checked where they live | a bakery and a builder built from their own sheets in the harness, both full checks 0 FAIL |
| Business index held | Connections and roles in `BUSINESS.md`, `SCORECARD.md`, standing approvals with end dates in `GOAL.md` | stray connection, ownerless function, unbuilt function, missing scorecard row and dateless approval each caught in the harness |
| Secrets | A `secrets` block in `icm.defaults.json`, `scripts/icm-secrets.sh` with an allowlist, a staged mode and a pre-commit hook installer, run in CI | a planted key fails the scan and the hook blocks the commit, in the harness |
| Contract audit | All 45 BUILD items in `spec/CLI-CONTRACT.md` read against the code: 42 built, 3 partial and closed | `docs/audit/build-items.md`; routing closure proven per archetype in the harness |
| Example depth | A raw and wiki layer in every worked example: a dated capture, an article that cites it, an index row and a log entry. The trade example's pricing skill reads its prices from the article | every example passes `scripts/check_evidence.py` with no evidence error, held in the harness |
| Decisions queue | A decision waiting in `STATE.md` carries its default on silence and the date it takes effect; `GOAL.md` says queue it and carry on | a planted decision with no default, one with no date and one past its date are each caught in the harness |
| Closed routing graph | A routed folder with no job card fails; a job card nothing routes to fails; a stray top-level folder warns or fails by config; exit duties in the job card templates | planted cardless, unrouted and stray folders each caught in the harness |

## Next, in order

| Row | Scope | Gate | Why it is not in the first pull request |
|---|---|---|---|
| One ledger | Typed lines (task, call, miss, use, patched, ingest, decision) in one ledger. `wiki/log.md` and folder learning logs become generated views | `icm-loop.sh` reads every type; no hand written second log passes the check | Changes the ledger shape every installed workspace already holds. Needs a migration and a human yes on the shape |
| One naming system | No numeric folder prefixes; order moves to a table | Orchestra derives order from the table; every example renamed and green | `spec/CONVENTIONS.md` makes the prefix the stage order today. That is a rule book, and only a human edits a rule book |
| Forget and consolidate | Superseded facts archived with a pointer; closed ledger lines roll up; a consolidate mode in the forge that only restates cited lines | A planted contradiction becomes a proposal, no new fact appears | Builds on the one ledger row |
| Contract cleanup, the rest | The library split into modules; version 1.1.0 | The harness proves behaviour did not change | The split touches every script; its own pull request |
| Business layer | Industry packs as optional examples; one real business on floor line 5 of `GOAL.md` | The trades pack walks quote to payment; a planted cross-company reference fails | New surface. Each piece ships with its check or it does not ship |
| Agent patterns and out of the loop | Typed memory, task ledger, skill lint, send rules, scope locks, the decision matrix | Skill lint passes | Depends on the business layer |
| Adoption | A rewritten front page, an init command, a docs site, contributor files | A stranger finishes the quickstart inside ten minutes from a clean clone | Written last, so it describes what exists |
| Self running | Runnable SOP headers, an event spine, replay, closed loop scorecards, an audit trail | A dry run works on three SOPs; replay of the example month passes | Depends on everything above |
| Release 2.0.0 | Tag, notes | Every pull request merged and green | Last |

## Open questions for a human

1. Pull requests 1, 19 and 21 are open and overlap this roadmap. Merge, rebase or close each.
2. The ledger shape change: migrate installed workspaces in place, or read both shapes for one release.
3. Numeric prefixes: confirm the rule book change before any folder is renamed.
4. Three places where `spec/CLI-CONTRACT.md` disagrees with the code or with itself, listed in `docs/audit/build-items.md`. Rule on each.

## What will not be built

- A second learning command. The loop, the log and the forge already are the learning loop.
- Real client, staff, price or email data in any example. Invented data only, labelled EXAMPLE.
