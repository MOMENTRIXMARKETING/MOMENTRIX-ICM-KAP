# trade-business - Routing

Layer 1. You have read `IDENTITY.md`. Now pick the job.

## Routing

| Job | Where | Load first | Edge |
|---|---|---|---|
| Running a function of the business | `BUSINESS.md` | - | NEXT |
| Filing an incoming document | `raw/CONTEXT.md` | - | NEXT |
| Writing or updating a wiki article | `wiki/index.md` | `_config/grounding.md` | NEXT |
| Checking a naming or folder rule | `_config/conventions.md` | - | NEXT |
| Checking what a word means here | `_config/glossary.md` | - | NEXT |
| Checking how it is allowed to sound | `_config/voice.md` | - | NEXT |
| Checking how a page is formatted | `_config/style.md` | - | NEXT |
| Closing a task | `_log/LOOP-LEDGER.md` | - | NEXT |
| Proposing a rule change | `_log/FORGE-PROPOSALS.md` | - | NEXT |

If the job is not in the table, the table is incomplete. Say so before you improvise.

## Session Start

1. Read `IDENTITY.md`. That is the map.
2. Read this file. Pick the row that matches the job.
3. Read SYNTHESIS.md when it is there: a derived page that marks each handoff line HELD or STALE. Then read `STATE.md`. That is where the last agent left the work.
4. Read `GOAL.md`. Work until its done lines pass. Call the owner only on a call it lists; anything else, decide, act and log it.
5. Read the job card the row points to, and the rule book in the Load first column.
6. Inspect the derived workflow and backlinks with: sh "$ICM_HOME/scripts/icm-check.sh" --orchestra-view .
7. Do the work. Nothing else loads unless the job card says to load it.
8. Run Session Close only after actual execution. Read-only preflight, graph, ambiguity, MISSING, and refusal write nothing and skip it.

For Orchestra, a run permits declared Outputs and close entries in the existing `_log/LOOP-LEDGER.md` only. Placement proposals are reported for separate human handling, never written during the run.
## Session Close

Before your last reply of any task, do step 0, then these four, in order. Skipping one is itself a miss, sev 2. Log it.

0. **State.** Rewrite `STATE.md`: what is in flight, the next action, blockers, decisions waiting, who you are and today's date. The next agent, on any model, starts from that file. A host with no `STATE.md` skips this step. Then run `sh "$ICM_HOME/scripts/icm-loop.sh" --synthesise .` and fix every line it marks STALE.
1. **Miss check.** Did you ask for something already available, get corrected by hand, skip a step in your instructions, ship output that needed rework, or run when you should not have (or not run when you should)? Each one is one miss line in `_log/LOOP-LEDGER.md`, shape in that file. Name the rule book, job card or skill at fault, never a person. Name the mechanism, not the feeling. Grep first: a fault already open on that path is not logged twice. A fault that returns after a patch is logged with `RECURRENCE:` in front. Log it even when you recovered. No misses, write nothing.
2. **Use line.** One per skill or job card this task ran under.
3. **Placement question.** Did this task produce a procedure, rule or fact that nothing on disk holds? Do not create it. Append a proposal of kind `new` to `_log/FORGE-PROPOSALS.md` at the path `_config/conventions.md` gives it under Where A Learned Thing Lives, and stop. A human naming the id is what creates it.
4. **Task line.** Close against the job card, then append the task line and any call lines.

Sub agents carry these steps too. One that cannot write files reports its lines in its final message and the caller appends them. One ledger per workspace, never one per agent.

## Rule Books

Rule books live in `_config/`. They bind. They are not suggestions and they are not skills.

| Rule book | Binds |
|---|---|
| `_config/conventions.md` | Naming, folder shapes, layer discipline |
| `_config/glossary.md` | This project's terms, and the one meaning each carries |
| `_config/voice.md` | Audience, tone, vocabulary, evidence standard |
| `_config/style.md` | Formatting mechanics: headings, tables, links, dates, numbers |
| `_config/grounding.md` | Anything written into `wiki/` |

Only a human edits a rule book. An agent proposes a change by appending to `_log/FORGE-PROPOSALS.md`.
