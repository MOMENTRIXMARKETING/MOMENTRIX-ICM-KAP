# Changelog

What changed, newest first. Dates are the day the change merged or, for Unreleased, the day it was written.

## Unreleased

### Fixed

- `STATE.md` shipped stale in 2.0.0: it named the release pull request as in flight and the tag as the next action after both were done. The check held the handoff to its shape and its date, never to its claims.

- Two applies could both take the lock. `mkdir` was the whole mutex, and on a userland whose `mkdir` checks and then creates (uutils coreutils 0.10.0, Ubuntu 26.04) both runs of a race are told they made the folder. The second run then stored the first run's output as the pre-image of `CLAUDE.md` and rollback could not give the original back. Apply now claims the lock with an exclusive create made by the shell itself. Replayed on a hosted runner, both applies got through in about one run in seven before the fix.
- `icm_role_of` reads the whole manifest instead of stopping at the first match, so a host that ignores SIGPIPE no longer prints `printf: I/O error` lines during plan and apply.

### Added

- `icm-loop.sh --synthesise`: the handoff held to account. It reads the record, `STATE.md` and `wiki/index.md` and writes `SYNTHESIS.md`, a derived page inside the `loop.synthesis_max_lines` ceiling: where things stand, what is owed, what keeps going wrong, what the business uses, the first move, and a STATE CHECK that marks every In Flight and Next Action line HELD or STALE with the evidence quoted. STALE has three causes: a version the line names is a tag on disk, a numbered thing the line names was last seen on a closed line of the record, or the handoff is dated before the newest record line. Every line quotes a line it read. A page a person wrote at that path is never replaced.
- `icm-check.sh --drift` warns when `SYNTHESIS.md` was built from an older record than the one on disk, and when it marks the handoff STALE.
- Session Start reads `SYNTHESIS.md` before `STATE.md`. Session Close step 0 regenerates it.

## 2.0.0

Released 2026-12-06. One front door, one handoff, an exit that is checked, a business built from its own answers, and a loop that forgets by pointer, rehearses its procedures and replays its record.

### Fixed

- `spec/CLI-CONTRACT.md` matches the code in the three places the audit found it did not.
- Path keys are confined: every `log.` value in a workspace `icm.defaults.json` is held inside the workspace at load and at use. Before this a committed config could make `icm-loop.sh` read or write outside the workspace, or over a git hook.
- `icm-check.sh` now stops on an interrupt instead of cleaning up and carrying on.
- The rollback hint quotes the target path, so it survives a path with a space.
- The routing closure test holds each archetype to its own manifest.

### Added

- `icm-business.sh --sops` and `--sop FOLDER`: a dry run of the procedures. Each `SOP.md` is printed as a run sheet and held to three things: a trigger, a written step, every named path on disk.
- `icm-loop.sh --replay`: the audit trail walked a day at a time. A malformed `Miss`, `Use` or `Patched` line, a date that is not a day and a scorecard reading with no line in the record that day each fail.
- `scripts/icm-init.sh`: one command from an empty folder to a checked workspace. It runs the business build, the plan, the apply and the check in order and stops before the apply when the plan needs a decision.
- `CONTRIBUTING.md` and `SECURITY.md`.
- Skill lint, under `icm-check.sh --frontmatter`: a mode a skill offers in `argument-hint` and never names in its body warns, and so does a skill with no heading after its frontmatter.
- Industry packs: `examples/packs` holds a filled answer sheet for trades, a bakery, professional services and an online store. `icm-business.sh --packs` lists them from the disk and `--pack NAME` copies one into a folder with no sheet and builds it. A sheet that exists is never replaced.
- One company, one workspace: a relative Markdown link that lands inside another workspace fails `icm-check.sh --links`, naming it.
- `icm-loop.sh --consolidate`, forgetting by pointer: a forge proposal for every pair of wiki table rows that give one fact two values and for every `Status: Outdated` block with no `Superseded by` line, then a roll up count of the ledger months past `loop.archive_days`. Evidence is quoted with path and line number, nothing is written, and a section that carries a Status block is retired. `skills/icm-forge/SKILL.md` gains the `consolidate` mode.
- Every worked example now carries layers 4a and 4b: `raw/` with a dated capture, `wiki/` with an article that cites it, and the grounding rule book. The trade example prices materials from its cited article. Invented data, labelled EXAMPLE.
- The decisions queue, under `--drift`: a line under Decisions Waiting in `STATE.md` names its `Default:` on silence and a `By:` date. No default warns that it waits forever; a passed date warns that the default applies now. `GOAL.md` tells the agent to queue a call that can wait and carry on.
- The worked trade example runs its job to the last payment across seven dated days, held by the harness. Floor line 5 of `GOAL.md` is met on it.
- `docs/audit/build-items.md`: all 45 BUILD items in the CLI contract read against the code.
- Assertions for every built behaviour the audit found unheld, including a forced backup stamp collision and a manifest with a repeated row.
- `scripts/icm-secrets.sh` and the `secrets` block in `icm.defaults.json`: a failing scan for key, token and password shaped lines, with an allowlist, a staged mode and a pre-commit hook installer. It names the file, line and pattern and never prints the value. CI runs it on every pull request.
- `STATE.md`, the handoff. Installed by every archetype. Session Start reads it, Session Close step 0 rewrites it. Required sections live in `icm.defaults.json`.
- Adapters on by default: `AGENTS.md`, `GEMINI.md`, `.cursorrules` and `.github/copilot-instructions.md` install beside `CLAUDE.md`. Each is the same two line pointer in plain markdown, no import syntax.
- `scripts/icm-exit-gate.sh`. Fails a branch that changes files and adds no ledger line and no close file. CI runs it on every pull request.
- The state check, run with `--drift`: warns when `STATE.md` is older than the newest ledger line, and when any file's `review_by` frontmatter date has passed.
- The closed routing graph, run with `--routes`: a routed folder with no job card fails, a job card nothing routes to fails, a top-level folder nothing routes to warns (or fails when `routes.unrouted_folder` is `fail`).
- Job cards for the toolkit's own routed folders: `scripts/`, `skills/`, `spec/`, `docs/`, `launchd/`.
- Skill placement, run with `--routes`: a department's own skills live in `<dept>/skills/`, shared ones at the root. The check fails a department skill no job card there lists, a department using another department's skill, a root skill only one department uses, and one name in two places.
- `scripts/icm-business.sh` and the `BUSINESS.md` answer sheet. One row per function the business runs, in its own words; the script creates each function folder with a job card and a `SOP.md`, and a department card where a row names a department. No fixed list of functions ships. The root routes to `BUSINESS.md`, the routes check reads its Functions table, and the map lists the functions inside a department.
- The business index is held to its word, under `--routes`: a listed function that is not built fails, a connection or role naming a function the index does not list fails, an owner with no row in Roles fails, a function with no `SCORECARD.md` row fails. `icm-business.sh` writes `SCORECARD.md` and appends a row per new function.
- `examples/trade-business/`: a business built by `icm-business.sh` from its own answer sheet, one job walked from enquiry to paid on invented data.
- `icm-business.sh` adds any top level entry missing from the workspace map, with a backup.
- Standing approvals in `GOAL.md` carry an end date: none fails, a passed one warns that the action is a call to the owner again.
- The frontmatter check reads a department's own skills as well as the root ones.
- `GOAL.md` installs in every workspace: done lines, purpose, ceiling, lanes, standing approvals and the five calls to the owner. Session Start reads it and tells the agent to run to done and call only on a listed call. The check requires its sections and counts its done lines. Function folders point at it instead of stopping for approval.
- `GOAL.md` at the toolkit root, the locked contract every task here inherits.
- The auto patch: the forge may create or edit a skill with no approval under five conditions in `spec/authority-model.md`. The check fences every `AP-` patched line and requires a saved prior version; the index gives `revert` when a miss follows an auto patch. `forge.auto_patch.enabled` turns it off.
- `ROADMAP.md`, this file, and `docs/audit/baseline.md`.
- `STATE.md` and `AGENTS.md` in all three worked examples.
- Secret file patterns in `.gitignore`.

### Changed

- The adapters check is strict. An adapter that never mentions `IDENTITY.md`, skips the Session Close pointer, or runs over `adapters.ceiling_chars` now fails. It used to warn on the first and ignore the rest.
- The Session Close gains step 0, state. The four that follow are unchanged.
- The `CLAUDE.md` block names `STATE.md` in the read order.

### Fixed

- No personal path, owner name or machine name is left in the repo. The Mac job wrappers and the mirror sync read `ICM_WORKSPACE` and `ICM_MIRROR_DIR`.

### Upgrade note

A Mac that re-copies the wrappers under `launchd/` must set `ICM_MIRROR_DIR` first. The old default pointed at one person's cloud folder and is gone.

## 1.0.0

The toolkit as it stood at commit 7dbf862: check, plan, apply, rollback, the loop, the forge, Orchestra.
