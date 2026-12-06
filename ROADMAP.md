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
| Forget and consolidate | `icm-loop.sh --consolidate`: two wiki rows that give one fact two values become a forge proposal naming the older article, an Outdated block with no pointer becomes another, months past the archive window roll up to a count. It quotes, it never writes | a planted contradiction becomes a proposal, every quoted row is in the file it names and no file changes, in the harness |
| Industry packs | Four starting answer sheets under `examples/packs`, listed from the disk and copied by `icm-business.sh --pack`. A link from one workspace into another fails the links check | every pack builds and checks clean, the trades pack runs leads to invoicing, a planted cross-company link fails, in the harness |
| Agent patterns | Skill lint in `icm-check.sh --frontmatter`. The decision matrix, lanes, standing approvals and the task ledger were already in the `GOAL.md` and ledger templates, so nothing new was invented for them | skill lint passes on every toolkit skill and catches a planted missing mode, in the harness |
| Adoption | `scripts/icm-init.sh`, one command from an empty folder to a checked workspace; a one command start on the front page; `CONTRIBUTING.md` and `SECURITY.md` | init with a pack builds, installs and checks clean in seconds and stops before the apply on a live folder, in the harness |
| Self running | `icm-business.sh --sops` rehearses every procedure as a run sheet with its trigger, owner, number and steps. `icm-loop.sh --replay` walks the record a day at a time and fails a scorecard reading with no logged line behind it. Both write nothing | the dry run works on four procedures and the replay of the example month passes, in the harness |
| Release 2.0.0 | Version 2.0.0 in the plugin files and `icm.defaults.json`, the changelog cut | every pull request merged and green on dash, BSD and busybox |
| Closed routing graph | A routed folder with no job card fails; a job card nothing routes to fails; a stray top-level folder warns or fails by config; exit duties in the job card templates | planted cardless, unrouted and stray folders each caught in the harness |

## Next, in order

Nothing is queued. Every row above shipped in 2.0.0. The next row is written when a ledger line from a workspace in use asks for it, never from a guess.

## What will not be built

- A second learning command. The loop, the log and the forge already are the learning loop.
- Real client, staff, price or email data in any example. Invented data only, labelled EXAMPLE.
- A ledger reshape. The ledger already types its lines in column two and every installed workspace holds that shape. A migration is the drift it claims to remove.
- Removing numeric stage prefixes. The prefix is the one place a stage's order lives. Moving it to a table makes two places.
- The library split. It changes no behaviour a user sees and touches every script.
- A docs site. A second copy of the docs is a second place to go stale. The markdown in this repo is the site.
- A scheduler or a daemon. The toolkit says which procedure a trigger fires and whether it can run. The host that owns the clock, a cron or an agent, fires it.
- A real business inside this repo. This repo is public. A real business runs in its own private workspace built with this toolkit.
