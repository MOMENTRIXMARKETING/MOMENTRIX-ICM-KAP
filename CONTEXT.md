# momentrix-icm-kap-toolkit - Routing

> Layer 1. Find the job, go to the destination, load what the row names.

## Routing

| What you are doing | Go to | Load first |
|---|---|---|
| Changing a script or the shared library | `scripts/` | `spec/CLI-CONTRACT.md`, then `BUILD-CONTRACT.md` |
| Changing a Mac launchd job wrapper | `launchd/` | `launchd/README.md`, then `IDENTITY.md` |
| Writing or editing a skill | `skills/` | `docs/skill-authoring.md` |
| Orchestra | `skills/icm-orchestra/SKILL.md` | `docs/orchestra.md`, `spec/ORCHESTRA.md`, `examples/orchestra-pipeline/` |
| Changing a budget, skip glob or required section | `icm.defaults.json` | `spec/budgets.md` |
| Editing interview material | `interview-templates/README.md` | `spec/placeholder-syntax.md` |
| Changing the layer model or conventions | `spec/` | `spec/layers.md` |
| Changing what counts as evidence | `scripts/check_evidence.py` | `spec/grounding-invariant.md` |
| Explaining the method to a human | `docs/` | `docs/methodology.md` |
| Proving the repo tells the truth | `tests/run-tests.sh` | `BUILD-CONTRACT.md` |
| Logging a miss or a use, closing a task | `_log/LOOP-LEDGER.md` | `skills/icm-log/SKILL.md` |
| Picking up or handing off work | `STATE.md` | `GOAL.md` |
| Seeing what is built and what is left | `ROADMAP.md` | `CHANGELOG.md` |
| Running the forge, placing a learned thing | `_log/FORGE-PROPOSALS.md` | `spec/placement.md` |
| Understanding the workspace | `IDENTITY.md` | - |

Unknown job: say so before improvising a row.

For the Orchestra view, run `sh "$ICM_HOME/scripts/icm-check.sh" --orchestra-view examples/orchestra-pipeline` from the repo root. The toolkit root itself keeps legacy untyped routes.

## Session Start

1. Read `IDENTITY.md`, the map.
2. Pick one Routing row.
3. Read `SYNTHESIS.md`, the derived check on the handoff, then `STATE.md`: where the last agent left the work. Read `GOAL.md`: run to its done lines, call the owner only on its Calls.
4. Before writing, read `BUILD-CONTRACT.md`; it binds every path here.
5. Load only the row's Load first material.
6. Do the work.
7. Run both gates from the repo root: `ICM_HOME=$(pwd)`, `sh tests/run-tests.sh`, `sh "$ICM_HOME/scripts/icm-check.sh" .`. Require a passed harness and no FAIL.
8. Run Session Close below; this repo logs under `_log/`.

## Session Close

Before your last reply of any task, do step 0, then these four, in order. Skipping one is itself a miss, sev 2. Log it.

0. **State.** Rewrite `STATE.md`: what is in flight, the next action, blockers, decisions waiting, who you are and today's date. The next agent, on any model, starts from that file. Then run `sh "$ICM_HOME/scripts/icm-loop.sh" --synthesise .` and fix every line it marks STALE.
1. **Miss check.** Did you ask for something already available, get corrected by hand, skip a step in your instructions, ship output that needed rework, or run when you should not have (or not run when you should)? Each one is one miss line in `_log/LOOP-LEDGER.md`, shape in that file. Name the rule book, job card or skill at fault, never a person. Name the mechanism, not the feeling. Grep first: a fault already open on that path is not logged twice. A fault that returns after a patch is logged with `RECURRENCE:` in front. Log it even when you recovered. No misses, write nothing.
2. **Use line.** One per skill or job card this task ran under.
3. **Placement question.** Did this task produce a procedure, rule or fact that nothing on disk holds? Do not create it. Append a proposal of kind `new` to `_log/FORGE-PROPOSALS.md` at the path `spec/placement.md` gives it, and stop. A human naming the id is what creates it.
4. **Task line.** Close against the job card, then append the task line and any call lines.

Sub agents carry these steps too. One that cannot write files reports its lines in its final message and the caller appends them. One ledger per workspace, never one per agent.

## Rule Books

Rule books bind as references, never as skills. These books govern this repo.

| Rule book | Binds | Pulled when |
|---|---|---|
| `BUILD-CONTRACT.md` | every file in this repo | before writing or editing anything |
| `spec/CLI-CONTRACT.md` | commands, flags, exits, artifacts, dispositions | changing commands or prose |
| `spec/ORCHESTRA.md` | typed graph and scope | Orchestra changes |
| `spec/CONVENTIONS.md` | naming, folder shapes, the patterns | creating, moving or renaming a file |
| `spec/layers.md` | the five layers and how they recurse | any change to what a layer means |
| `spec/budgets.md` | ceilings, read from `icm.defaults.json` | writing or growing a layer file |
| `spec/grounding-invariant.md` | the evidence half | changing `check_evidence.py` |
| `spec/authority-model.md` | what a script may fix, what a human must decide | changing a check or a lint |
| `spec/excluded-folders.md` | the one skip list | changing what a walk sees |
| `spec/placeholder-syntax.md` | the `{{PLACEHOLDER}}` contract | editing `interview-templates/` |
| `spec/placement.md` | where a learned thing lives | the placement question at Session Close |

Human edits only. Approved forge changes ship by pull request with the proposal id.
