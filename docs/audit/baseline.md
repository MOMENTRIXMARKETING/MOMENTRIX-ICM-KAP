# Baseline audit

Recorded 2026-12-05 against commit 7dbf862, before and after Phase 0. Every number below was read off a real run in a Linux container, as root, under dash.

## Before

| Gate | Result |
|---|---|
| `sh tests/run-tests.sh` | PASS 581, FAIL 3 |
| `scripts/icm-check.sh .` | ok 73, warn 2, FAIL 0 |
| Personal path grep (three words: the cloud drive brand, the laptop model, the owner surname) | 20 or more hits in 4 files |
| Adapters installed by default | `CLAUDE.md` only |
| Handoff file | none |
| Exit enforced | no |

## The three failing cases

All three are in `tests/mirror-extra.sh` and test that a copy into a read-only folder fails. Root ignores folder modes, so the copy succeeds and the assertion fails. They fail the same way before and after this change, and pass for a normal user. They are an environment artifact, not a defect in the sync script.

## After

| Gate | Result |
|---|---|
| `sh tests/run-tests.sh` | PASS 625, FAIL 3, the same three root-only cases |
| `scripts/icm-check.sh .` | 0 FAIL |
| Each of the three examples | 0 FAIL |
| Personal path grep | 0 hits |
| Adapters installed by default | five, each a pointer |
| Handoff file | `STATE.md`, checked against the ledger |
| Exit enforced | `scripts/icm-exit-gate.sh` in CI on every pull request |

## Not verified

- CI on macOS and busybox runs on GitHub, not in the container this was written in. Read the checks on the pull request.
- No agent on another harness has entered cold through `AGENTS.md` yet. The file is installed and checked; the cold entry test is a roadmap item.
