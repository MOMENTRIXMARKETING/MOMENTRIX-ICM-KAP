# momentrix-icm-kap-toolkit - Synthesis

DERIVED 2026-12-06 by icm-loop.sh --synthesise from `_log/LOOP-LEDGER.md`, `STATE.md`. Record: 141 line(s) through 2026-12-06. Not a source of truth, never evidence. Regenerate it, never edit it.

## Where things stand
- `STATE.md` names nothing in flight
- Last closed: 2026-12-06 lock claim: root cause of the concurrent apply failure found by replaying it on the hos... (`_log/LOOP-LEDGER.md:185`)

## What is owed
- Next: Run the toolkit on a private workspace and let its ledger name the next row. (`STATE.md:11`)

## What keeps going wrong
- scripts/icm_lib.sh: 7 misses, last 2026-10-27, validation covered emitted fields and AWK numbers, missing empty containers a... (`_log/LOOP-LEDGER.md:92`)
- tests/run-tests.sh: 4 misses, last 2026-12-05, the concurrent apply test failed once on the dash runner and passed on the sa... (`_log/LOOP-LEDGER.md:153`)
- scripts/icm-check.sh: 4 misses, last 2026-12-05, a nested workspace's business index was not read as a router, so its function... (`_log/LOOP-LEDGER.md:138`)

## What the business actually uses
- skills/icm-log/SKILL.md: 10 use line(s), last 2026-12-05 (`_log/LOOP-LEDGER.md:141`)
- scripts/CONTEXT.md: 10 use line(s), last 2026-12-06 (`_log/LOOP-LEDGER.md:184`)
- docs/CONTEXT.md: 4 use line(s), last 2026-12-06 (`_log/LOOP-LEDGER.md:177`)

## First move
- Run the toolkit on a private workspace and let its ledger name the next row. (`STATE.md:11`)

## STATE CHECK
- HELD `STATE.md:11` Next Action: "Run the toolkit on a private workspace and let its ledger name the next row." <- it names no version and no numbered thing the record could close
- HELD `STATE.md:25` Updated 2026-12-06 <- the newest record line is 2026-12-06
