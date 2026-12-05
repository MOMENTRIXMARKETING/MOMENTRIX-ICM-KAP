# SKILL INDEX

Compiled by icm-loop.sh on 2026-12-05 from `_log/LOOP-LEDGER.md`. Overwritten every run. Do not edit: the ledger is the record, this is the count.

Ledger: first line 2026-09-01, 95 days old, 12 dated lines (6 task or call, 5 use, 1 miss).

## Starvation

Quiet. No task or use lines in the last 7 days, 0 miss lines.

## Index

| Name | Kind | Path | Uses 30d | Uses 60d | Last used | Open misses | Max sev | Recurrences | Last patched | Verdict |
|---|---|---|---|---|---|---|---|---|---|---|
| conventions | rule book | `_config/conventions.md` | - | - | - | 0 | 0 | 0 | - | ok |
| glossary | rule book | `_config/glossary.md` | - | - | - | 0 | 0 | 0 | - | ok |
| style | rule book | `_config/style.md` | - | - | - | 0 | 0 | 0 | - | ok |
| voice | rule book | `_config/voice.md` | - | - | - | 0 | 0 | 0 | - | ok |
| invoicing | job card | `invoicing/CONTEXT.md` | 0 | 0 | 2026-09-12 | 0 | 0 | 0 | - | archive |
| leads | job card | `leads/CONTEXT.md` | 0 | 0 | 2026-09-01 | 0 | 0 | 0 | - | archive |
| quoting | job card | `quoting/CONTEXT.md` | 0 | 0 | 2026-09-03 | 0 | 0 | 0 | - | archive |
| price-job | skill | `quoting/skills/price-job/SKILL.md` | 0 | 0 | - | 0 | 0 | 0 | - | archive |
| scheduling | job card | `scheduling/CONTEXT.md` | 0 | 0 | 2026-09-04 | 0 | 0 | 0 | - | archive |
| send-message | skill | `skills/send-message/SKILL.md` | 0 | 0 | - | 0 | 0 | 0 | - | archive |
| invoicing/SOP.md | other | `invoicing/SOP.md` | 0 | 0 | - | 1 | 2 | 0 | - | ok |

## Verdicts

Every verdict is a mechanical report. The count is a fact, the action is a human decision, and the forge writes the proposal.

| Verdict | The count that tripped it | What a human decides |
|---|---|---|
| revert | The last patch was an auto patch, id AP-, and a miss is dated after it | Nothing to decide. The forge restores the saved version, then proposes the fix the slow way |
| rewrite | 2 or more open misses starting RECURRENCE: | The last fix was wrong at the concept level. Rewrite the file, do not patch it |
| hole | 1 open miss at sev 3, or 2 at sev 2 or higher, since the last patch | The forge proposes the smallest edit |
| ghost | The ledger names a path that is not on disk. Ghost wins over hole and rewrite, so the forge never proposes an edit to a file that does not exist | Fix the path in future lines, or the file was moved without a patched line |
| uncovered | Misses logged against none | No file covers this ground. Placement question: what kind, what path |
| archive | Ledger older than 60 days and no use line in that window | It is not part of how you work. Archive it |
| check-write-back | 3 or more uses in 30 days and never one miss | Under logged, not perfect. Fix the Session Close before touching the file |
| unlogged | On disk, no use and no miss yet, ledger younger than 60 days | Nothing yet. Young, not dead |
| ok | None of the above | Nothing |
