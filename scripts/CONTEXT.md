# scripts - Job Card

Layer 2.

## Purpose

The POSIX sh that checks, plans, applies, rolls back and counts.

## Inputs

| Source | File | Scope | Why |
|---|---|---|---|
| Command contract | `../spec/CLI-CONTRACT.md` | the section for the script you touch | flags, exits, artifacts |
| Build rules | `../BUILD-CONTRACT.md` | full file | POSIX only, no new tool unlisted |
| Numbers | `../icm.defaults.json` | the key you read | no literal budgets in code |

## Process

1. Read the contract section for the script before editing it.
2. One concern per change. Extend a check id before adding one.
3. Add the assertions to `../tests/run-tests.sh` in the same change.
4. Run both gates from the repo root, as Session Start in the root card says.
5. On the way out, rewrite the root `STATE.md` and run the Session Close in the root `CONTEXT.md`.

## Outputs

| Artifact | Location | Format |
|---|---|---|
| Changed script | this folder | POSIX sh |
| Assertions | `../tests/run-tests.sh` | POSIX sh |

## Routing

| When | Go to |
|---|---|
| The contract disagrees with the code | `../spec/CLI-CONTRACT.md` |
| A number needs to change | `../icm.defaults.json` |
| Not a script job | `../CONTEXT.md` |
