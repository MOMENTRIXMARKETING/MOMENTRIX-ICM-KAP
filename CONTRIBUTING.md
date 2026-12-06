# Contributing

How a change gets into this repo. Short, because the gates do the arguing.

## Before you write

1. Read `IDENTITY.md`, then `CONTEXT.md`, and pick one routing row.
2. Read `BUILD-CONTRACT.md`. It binds every file here.
3. Search first. If the thing exists, extend it in place.

## The rules that fail a pull request

- Every script under `scripts/` is POSIX `sh`. No bashisms, no new runtime.
- Numbers live in `icm.defaults.json`. Prose cites the key.
- Every path written into a document exists on disk.
- Example data is invented and labelled EXAMPLE. No real client, staff, price or email data. No secrets.
- One concern per commit. A behaviour change ships with its assertion in `tests/run-tests.sh`.

## The gates

Run all three from the repo root. CI runs them on dash, BSD and busybox.

```sh
ICM_HOME=$(pwd)
sh tests/run-tests.sh
sh "$ICM_HOME/scripts/icm-check.sh" .
sh "$ICM_HOME/scripts/icm-secrets.sh" .
```

A passed harness, no FAIL from the check and a clean scan. Three `mirror-sync` cases fail when the harness runs as root and pass on CI; `docs/audit/baseline.md` names them.

## Closing a change

Run the Session Close in `CONTEXT.md`: rewrite `STATE.md`, then append the use line and the task line to `_log/LOOP-LEDGER.md`. `scripts/icm-exit-gate.sh` fails a branch that changed files and logged nothing.

## Rule books

Files under `spec/` and `BUILD-CONTRACT.md` change by a human decision. Propose the change in `_log/FORGE-PROPOSALS.md` with its evidence, or open a pull request that names the proposal id.
