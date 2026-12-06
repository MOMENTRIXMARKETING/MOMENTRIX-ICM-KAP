# momentrix-icm-kap-toolkit - State

Where the work stands. Read at Session Start, rewritten at Session Close step 0. History lives in `_log/LOOP-LEDGER.md`, never here.

## In Flight

- The concurrent apply race: it failed once on the dash job and has not been reproduced. A hunt replays it on the runner from a throwaway branch named claude/race-hunt.

## Next Action

- Read the race hunt results, fix the root cause with a test that fails without the fix, and log the Patched line.
- Run the toolkit on a private workspace and let its ledger name the next row.

## Blockers

- none

## Decisions Waiting

One line each: the question, then `Default:` what happens on silence, then `By:` the date that takes effect.

- none

## Last Agent

- Updated: 2026-12-06
- Agent: Claude Code, cloud session
