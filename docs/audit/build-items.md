# Audit: the BUILD items in the CLI contract

Run 2026-12-05 against `main` after pull request 31. `spec/CLI-CONTRACT.md` carries 45 paragraphs that open with the word BUILD. Each was read against the code in `scripts/` and, where cheap, proven by running plan, apply, check and rollback on quick, full and wiki fixtures.

## Result

| Verdict | Count |
|---|---|
| Built | 42 |
| Partial, closed in the same pull request as this file | 3 |
| Not built | 0 |

## The three that were partial

| Contract item | What was missing | Fix |
|---|---|---|
| Signals stop the script | `scripts/icm-check.sh` still set one trap for EXIT, INT and TERM, so an interrupt cleaned up and carried on | Both call sites use `icm_trap_default`, which exits 130 or 143 |
| Routing closure test | The test rendered the quick archetype only and compared it with every archetype's manifest, so a route to another archetype's path could pass | The test renders quick, full and wiki, each against its own manifest |
| The harness list | The same routing closure row | Closed by the same change |

## Built and untested at the audit, asserted since

The audit found five behaviours that existed with no assertion in `tests/run-tests.sh`. All five are held now: the survey table, apply's closing check summary, rollback's hint, apply refusing a backup stamp that already exists, and rollback stopping at the first FAIL for a path. The last two are reached by a forced collision: a pinned date with a shared pid, and a manifest with a repeated row.

## Drift in the contract's own text, closed

Three places where the contract disagreed with the code or with itself were fixed on 2026-12-05 to match the code: the managed path table now lists `raw/incoming/.gitkeep`, the COLLIDE header example is the line plan prints, and the template rename no longer asks for a checker arm that the template demotion test forbids.
