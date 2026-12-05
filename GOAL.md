# Goal

The one contract every task in this repo inherits. Read it before `ROADMAP.md`. An agent may narrow it for a task, never widen it. Moving a locked line is a call to the owner.

## Goal

Any business plugs in its connections and agents run it from these folders, with the owner called only for the big decisions.

Definition of done, locked 2026-12-05. Each line names the command that proves it.

| # | Line | Kind | Proof |
|---|---|---|---|
| 1 | Any agent on any harness enters cold, finds where the work stands, and leaves a checked handoff | FLOOR, met | `sh "$ICM_HOME/scripts/icm-check.sh" .` prints FAIL 0; the one front door assertions in `tests/run-tests.sh` pass |
| 2 | No folder is invisible: routed folders hold a job card, job cards are routed | FLOOR, met | the closed graph assertions in `tests/run-tests.sh` pass |
| 3 | A skill used by one department lives in that department, one used by two or more lives at the root, and the check fails a missing, unlisted, misplaced or duplicated skill | FLOOR, met | skill placement assertions in `tests/run-tests.sh` pass |
| 4 | The setup interview generates the function folders for a business with no fixed list: two unlike businesses get unlike folders and both check clean | FLOOR, met | a bakery fixture and a builder fixture in `tests/run-tests.sh`, each `icm-check.sh` FAIL 0 |
| 5 | One money loop runs enquiry to paid across seven dated days in the worked example, with the owner called at most twice a day. A real business runs in its own private workspace, never in this public repo | FLOOR, met | the seven day assertions on `examples/trade-business/_log/LOOP-LEDGER.md` in `tests/run-tests.sh` |
| 6 | A new business goes from interview to first running routine inside one day | STRETCH | timestamps on the first and last ledger line of the setup |
| 7 | Every approval point the owner ruled GO runs with no human, every STAY is enforced by the check | STRETCH | one approvals rule book and its assertions in `tests/run-tests.sh` |

## Purpose

Prove that a business can be run from plain folders by agents, so Momentrix sells the outcome: one real business running one money loop on this by 2027-01-16.

## Anchors

| Anchor | Band |
|---|---|
| Customer result | lines 1 to 4 green on all three CI shells before line 5 starts |
| Ship date | lines 3 and 4 by 2026-12-19; line 5 by 2027-01-16 |
| Cash | no spend. Line 5 is the demo that sells |

The dates were set by the agent from the work left. The owner moves them by saying so.

## Budget ceiling

Zero dollars. Any paid tool, service or connector is a call to the owner first.

## Lanes

| Who | Owns | Never touches |
|---|---|---|
| The building agent | branch `claude/brave-maxwell-87ptz7`, pull request 29, every file in this repo | a red merge, a force push to `main`, pull requests 1, 19 and 21, any real customer, staff, price or email data |
| The owner | merges, the rulings below, sign-in and connections on the real business | - |

## Standing approvals

| Class | Signed | Cap | Sunset |
|---|---|---|---|
| The forge creates or edits a skill with no approval, under the five conditions in `spec/authority-model.md` | owner, 2026-12-05 | a `SKILL.md` only | 2027-03-05 |
| Merge a pull request the building agent opened, once every CI shell is green | owner, 2026-12-05 | this repo, squash, never a force push | 2027-03-05 |
| Fix as you go and run to the goal with no approval stop, inside the lanes above | owner, 2026-12-05 | this repo and its branch | 2027-01-16 |

## Waiting on the owner

Nothing. The owner ruled on 2026-12-05 that the building agent decides by one test: is it fast, is it accurate, does it stop drift. The rulings taken that day are call lines in `_log/LOOP-LEDGER.md`. A new question goes in `STATE.md` under Decisions Waiting with its default and a date.

## Calls

The only doors to the owner. Every call is a decision: the situation, two options, a recommendation, what happens on silence.

| Call | Fires when | On silence |
|---|---|---|
| Irreversible | a merge, a push outside the branch, a delete, paid spend, a rule book change with no standing approval | never proceeds |
| Anchor breach | an anchor above leaves its band | proceeds, flagged in the ledger |
| Two strikes | the same line fails review twice, or one blocker beats two workarounds | that work stops, the rest continues |
| Target doubt | evidence that a locked line is wrong | that line pauses, the rest continues |
| Scope fork | two valid routes far apart in cost, or a risk to the name | the default the call names |

Anything else: decide, act, log it. Blocked is not failed: two other routes to the same line before a call. A line is never weakened to pass.

## Use check

2026-12-19: are lines 3, 4 and 5 green, and has a real business been scaffolded from the interview in its own private workspace. Unused by 2027-01-16, fix it or retire the goal.

## Sunset

2027-01-16. Re-gate or stop.
