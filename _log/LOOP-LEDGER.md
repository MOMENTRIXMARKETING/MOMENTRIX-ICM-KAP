# LOOP LEDGER

Append only. Never rewrite history. A wrong line is corrected by a new line. Every line of every kind goes at the end of the file, under Lines, in time order. The sections above Lines are the shapes, not the places. Task, call and weekly review shapes are fixed by the out-of-the-loop skill. Miss, use and patched shapes are fixed by the toolkit's icm-log skill. Do not invent columns.

## Task lines

One line per closed task.

| Date | Task | Tier | Anchor | Verify cycles | Holes: plan/hunt/review/audit | Workarounds | Call fired | Artifact |
|---|---|---|---|---|---|---|---|---|

## Call lines

One line per call fired. The last column is filled at the weekly review. Necessary means the human changed something because of it.

| Date | Trigger | What fired it | Decision | Was the call necessary |
|---|---|---|---|---|

## Miss lines

One line per miss, at Session Close. The literal word Miss in column two is the selector. Sev is 3 wrong output shipped or a decision made on bad information, 2 cost time, 1 cosmetic, 2 when unsure. At fault is a rule book, job card or skill path as it exists on disk, or the word none. A returning fault after a patch starts What missed with RECURRENCE: and that is the strongest signal in the file.

| Date | Miss | Sev | At fault | What missed | Fix that would have prevented it |
|---|---|---|---|---|---|

## Skill lines

One use line per skill or job card a task ran under, at Session Close. The literal word Use in column two is the selector. Outcome is ok, rework or abandoned. Misses is how many miss lines this run wrote against it. One patched line whenever a human approves a proposal that changes a file; the forge writes it, the index reads it, and every miss dated before it counts as closed.

| Date | Use | Skill or job card | Path | Task | Outcome | Misses |
|---|---|---|---|---|---|---|

| Date | Patched | Path | Proposal id |
|---|---|---|---|

## Weekly review

Appended at each review, one block per week:

Week of, calls fired and how many were necessary, catch counts for pre-mortem, hunt, review and audit, workarounds taken, the recurring blocker if there is one, the anchor decay check, floor misses, and any threshold proposal with the operator's decision.

## Lines

Everything below this heading is the record. Append here. Never edit above it except to fix a shape, and never edit a line below it for any reason.
| 2026-09-04 | Miss | 3 | spec/layers.md | no layer owned the write back, so a generated workspace had no session close and nothing obliged an agent to log a miss | a Session Close section in layer 1, required by icm.defaults.json |
| 2026-09-04 | Miss | 2 | skills/icm-log/SKILL.md | said the miss line shape lived in out-of-the-loop references/ledger.md, which holds no miss shape at all, so three files each defined their own | the toolkit owns the miss, use and patched shapes, the skill says so |
| 2026-09-04 | Miss | 2 | scripts/icm_lib.sh | icm_body_forge_proposals emitted a six column table while icm-forge wrote FP blocks, two shapes for one file | one shape, the block, stated in the body |
| 2026-09-04 | Miss | 2 | scripts/icm_lib.sh | the ledger body had no section for miss lines, so an appended miss landed under Weekly review | Miss lines, Skill lines and a Lines section to append under |
| 2026-09-04 | Miss | 2 | skills/icm-forge/SKILL.md | counted misses with no severity, so one shipped wrong output weighed the same as a cosmetic slip | a Sev column and thresholds in icm.defaults.json |
| 2026-09-04 | Patched | spec/layers.md | commit the-loop-librarian, human edit, no proposal |
| 2026-09-04 | Patched | skills/icm-log/SKILL.md | commit the-loop-librarian, human edit, no proposal |
| 2026-09-04 | Patched | scripts/icm_lib.sh | commit the-loop-librarian, human edit, no proposal |
| 2026-09-04 | Patched | skills/icm-forge/SKILL.md | commit the-loop-librarian, human edit, no proposal |
| 2026-09-10 | Miss | 3 | scripts/icm-loop.sh | ghost ranked below hole and rewrite, so a sev 3 miss on a mistyped path was reported as a hole and the forge would edit a file that does not exist | rank ghost first in the verdict chain |
| 2026-09-10 | Miss | 2 | scripts/icm-loop.sh | a miss dated the patch day and appended after the patch counted as closed, so a same day recurrence was invisible | count a miss open when its date is on or after the patch |
| 2026-09-10 | Miss | 2 | scripts/icm_lib.sh | icm_today stamped UTC while every skill stamps local date, so windows counted a day behind before 10am AEST | one clock, local date, in icm_today |
| 2026-09-10 | Miss | 1 | .claude-plugin/plugin.json | homepage and repository pointed at the old repo name after the GitHub rename | update to MOMENTRIX-ICM-KAP |
| 2026-09-10 | Patched | scripts/icm-loop.sh | commit ghost-first-same-day-open, human directed edit, no proposal |
| 2026-09-10 | Patched | scripts/icm_lib.sh | commit ghost-first-same-day-open, human directed edit, no proposal |
| 2026-09-10 | Patched | .claude-plugin/plugin.json | commit ghost-first-same-day-open, human directed edit, no proposal |
| 2026-09-10 | Use | icm-loop | skills/icm-loop/SKILL.md | audit the loop and fix the index | ok | 3 |
| 2026-09-10 | loop audit and index fixes | 2 | Date | 0 | 0/4/0/0 | 0 | none | scripts/icm-loop.sh |
| 2026-10-24 | Miss | 3 | spec/excluded-folders.md | told scripts to build a find expression string from excluded_globs at run time, and the walker passed it to eval, so a committed workspace icm.defaults.json could run code on check | each entry one quoted find argument after a load time alphabet check, and a rule that config is data |
| 2026-10-24 | Patched | spec/excluded-folders.md | FP-2026-10-24-01 |
| 2026-10-24 | Patched | spec/CLI-CONTRACT.md | FP-2026-10-24-01 |
| 2026-10-24 | Patched | BUILD-CONTRACT.md | FP-2026-10-24-01 |
| 2026-10-24 | S00 config is data, no eval of globs | 2 | ship date | 3 | 0/6/0/0 | 0 | none | scripts/icm_lib.sh |
| 2026-10-24 | S00 fix round, never_write patterns and safe list reads | 2 | ship date | 1 | 0/0/4/0 | 0 | none | scripts/icm_lib.sh |
| 2026-10-24 | Patched | spec/CLI-CONTRACT.md | FP-2026-10-24-02 |
| 2026-10-24 | S01 CI on three userlands, LF line endings | 2 | ship date | 4 | 0/2/0/0 | 0 | none | .github/workflows/ci.yml |
| 2026-10-24 | Patched | spec/CLI-CONTRACT.md | FP-2026-10-24-03 |
| 2026-10-24 | Patched | spec/excluded-folders.md | FP-2026-10-24-03 |
| 2026-10-24 | S02 defaults merge, the toolkit under the workspace | 2 | ship date | 4 | 0/6/0/0 | 0 | none | scripts/icm_lib.sh |
| 2026-10-24 | S02 fix round, a defaults file that is not valid JSON is refused | 2 | ship date | 1 | 0/0/1/0 | 0 | none | scripts/icm_lib.sh |
| 2026-10-24 | Patched | spec/CLI-CONTRACT.md | FP-2026-10-24-04 |
| 2026-10-24 | S02 follow-up, never_write union only, macOS physical temp path | 2 | ship date | 1 | 0/0/1/0 | 0 | none | scripts/icm_lib.sh |
| 2026-10-26 | Miss | 2 | scripts/icm_lib.sh | generated wiki duplicated grounding loads and made the raw output ambiguous while the incoming directory was unmanaged | one grounding load and a managed raw/incoming output with a generated-workspace gate |
| 2026-10-26 | Miss | 2 | scripts/icm_lib.sh | skill fallback tested existence before every symlink component, so parent and dangling links bypassed scope | check workspace and selected-home symlinks before fallback and existence |
| 2026-10-26 | Miss | 2 | scripts/icm_lib.sh | one root NEXT traversal accepted department stages without a route from their nearest pipeline router | traverse NEXT independently from each pipeline router |
| 2026-10-26 | Miss | 1 | CONTEXT.md | pointed the Orchestra view at the legacy untyped toolkit root | point at the typed Orchestra example and name the legacy boundary |
| 2026-10-26 | Miss | 1 | skills/icm-retrofit/SKILL.md | denied every checker never_write check after Orchestra added Output scope enforcement | separate the write guard from Orchestra reporting and excluded walks |
| 2026-10-26 | Miss | 1 | spec/authority-model.md | the tier table said mechanical reports were model applied while the rule said never auto applied | assign mechanical remedies to human review |
| 2026-10-26 | Use | icm-orchestra | skills/icm-orchestra/SKILL.md | ICM Orchestra review repair and release | ok | 0 |
| 2026-10-26 | Use | icm-log | skills/icm-log/SKILL.md | ICM Orchestra review repair and release | ok | 0 |
| 2026-10-26 | ICM Orchestra review repair and release | 3 | customer result | 1 | 0/0/6/0 | 0 | none | tests/orchestra-tests.sh |
| 2026-10-26 | Bug | icm-generator | 2 | scripts/icm_lib.sh:1516,1600 duplicate load and ambiguous raw output | 0 | 0 | 3/3 | 1 (generated-workspace gate) | GENERATED-wiki-ORCHESTRA | tests/orchestra-tests.sh |
| 2026-10-26 | Bug | icm-skill-scope | 2 | scripts/icm_lib.sh:3226 fallback preceded component safety | 0 | 0 | 4/4 | 1 (symlink fixtures) | CAP-SKILL-PARENT-SYMLINK-REFUSED | tests/orchestra-tests.sh |
| 2026-10-26 | Bug | icm-pipeline-router | 2 | scripts/icm_lib.sh:2852 global NEXT traversal | 0 | 0 | 4/4 | 1 (nearest-router fixture) | ROUTE-NEAREST-PIPELINE-ROUTER | tests/orchestra-tests.sh |
| 2026-10-27 | Miss | 2 | tests/run-tests.sh | fixture used literal wiki delimiters and the banned word local, tripping the self scan | generate delimiters at runtime and keep test descriptions free of shell keywords |
| 2026-10-27 | Miss | 2 | scripts/icm-check.sh | typed token case patterns used an unescaped pipe, routing every token through the wiki path | escape type separators and exercise the direct repro before the full suite |
| 2026-10-27 | Miss | 2 | scripts/icm-check.sh | single-backtick scanning leaked nested code targets into wiki checks | handle variable-length code spans and fences with direct token probes |
| 2026-10-27 | Miss | 2 | scripts/icm_lib.sh | validation covered emitted fields and AWK numbers, missing empty containers and integer precision | validate every typed key and compare exact decimal strings |
| 2026-10-27 | Miss | 2 | tests/run-tests.sh | red evidence referenced mutable harnesses and fixtures, so historical counts could not be replayed | pin harness snapshots and separate original and fixed fixtures with hashes |
| 2026-10-27 | Use | icm-log | skills/icm-log/SKILL.md | ICM existing-collections upgrade | rework | 0 |
| 2026-10-27 | ICM existing-collections upgrade | 3 | customer result | 2 | 0/2/6/0 | 2 (fresh builder recovery, immutable replay) | T3 (Matty selected fresh builder) | https://github.com/MOMENTRIXMARKETING/MOMENTRIX-ICM-KAP/pull/23 |
| 2026-10-27 | T3 | two independent review failures | fresh builder repair and independent PASS |  |
| 2026-10-27 | Bug | icm-links | 2 | scripts/icm-check.sh Markdown-only extraction and incomplete target normalization | 0 | 2 | 0/0 | 0 | hunt wiki links and residual URL forms | https://github.com/MOMENTRIXMARKETING/MOMENTRIX-ICM-KAP/pull/23 |
| 2026-10-27 | Bug | icm-path-budgets | 2 | scripts/icm_lib.sh emitted-field validation and AWK numeric conversion | 0 | 2 | 0/0 | 0 | hunt path budgets and config refusals | https://github.com/MOMENTRIXMARKETING/MOMENTRIX-ICM-KAP/pull/23 |
| 2026-11-25 | Miss | 3 | skills/icm-log/SKILL.md | every close was an append to the last line of one ledger file, so with many agents each closing through a pull request the second one conflicted and the close was the step that got dropped | a closes folder, one new file per pull request, read with the ledger as one record |
| 2026-11-25 | Patched | skills/icm-log/SKILL.md | FP-2026-11-25-01 |
| 2026-11-25 | Patched | scripts/icm-loop.sh | FP-2026-11-25-01 |
| 2026-11-25 | Patched | spec/CLI-CONTRACT.md | FP-2026-11-25-01 |
| 2026-11-25 | Patched | BUILD-CONTRACT.md | FP-2026-11-25-01 |
| 2026-11-25 | Use | icm-log | skills/icm-log/SKILL.md | closes folder, one close file per pull request | ok | 1 |
| 2026-11-25 | closes folder: one close file per pull request, read with the ledger as one record | 2 | customer result | 1 | 0/0/0/0 | 0 | none | scripts/icm-loop.sh |
| 2026-12-05 | Miss | 3 | CONTEXT.md | Session Close logged misses and uses but nothing said where the work stood, so each new agent restarted cold and three pull requests sat open and overlapping | a STATE.md handoff, read at Session Start and rewritten at Session Close step 0, checked against the ledger |
| 2026-12-05 | Miss | 2 | skills/icm-scaffold/SKILL.md | adapters defaulted to none and the check only warned, so an agent on any harness but one had no front door and an adapter could grow rules unseen | adapters on by default as pointers, the check fails one that holds rules or skips the Session Close |
| 2026-12-05 | Miss | 2 | launchd/README.md | the Mac wrappers and the mirror sync shipped one person's cloud path, name and machine name as defaults in a public repo | ICM_WORKSPACE and ICM_MIRROR_DIR, and a test that greps the repo for the three words |
| 2026-12-05 | Miss | 2 | .github/workflows/ci.yml | nothing failed a pull request that changed files and never closed, so the close was the step that got dropped | scripts/icm-exit-gate.sh, run by CI on every pull request |
| 2026-12-05 | Patched | CONTEXT.md | human directed edit, phase 0 one front door, no proposal |
| 2026-12-05 | Patched | skills/icm-scaffold/SKILL.md | human directed edit, phase 0 one front door, no proposal |
| 2026-12-05 | Patched | launchd/README.md | human directed edit, phase 0 one front door, no proposal |
| 2026-12-05 | Patched | .github/workflows/ci.yml | human directed edit, phase 0 one front door, no proposal |
| 2026-12-05 | Use | icm-log | skills/icm-log/SKILL.md | phase 0 one front door | ok | 0 |
| 2026-12-05 | phase 0 one front door: STATE.md, default adapters, strict adapter check, state and review_by checks, exit gate, personal paths removed | 2 | customer result | 2 | 0/1/0/0 | 0 | none | scripts/icm-exit-gate.sh |
| 2026-12-05 | Miss | 2 | scripts/icm-check.sh | the routes check proved a target existed and nothing more, so a routed folder with no job card, a job card nothing routed to and a folder no route named all passed | close the graph in both directions inside the routes check |
| 2026-12-05 | Miss | 2 | tests/run-tests.sh | a job card was written into the interview templates folder, which a standing test reserves for .tmpl files, and only the full harness caught it | route to the folder's README instead of carding a folder whose contents are constrained |
| 2026-12-05 | Patched | scripts/icm-check.sh | human directed edit, closed routing graph, no proposal |
| 2026-12-05 | Use | icm-context | skills/icm-context/SKILL.md | job cards for the toolkit's routed folders | rework | 1 |
| 2026-12-05 | closed routing graph: cardless, unrouted and stray folders caught by the routes check; five job cards for the toolkit itself | 2 | customer result | 2 | 0/2/0/0 | 0 | none | scripts/icm-check.sh |
| 2026-12-05 | Patched | spec/authority-model.md | human directed edit, the owner approved the auto patch grant for skills in session, no proposal |
| 2026-12-05 | Patched | skills/icm-forge/SKILL.md | human directed edit, auto mode and revert, no proposal |
| 2026-12-05 | Use | icm-forge | skills/icm-forge/SKILL.md | auto patch grant: fence, undo copy, revert verdict | ok | 0 |
| 2026-12-05 | auto patch: the forge may create or edit a skill with no approval, fenced and undoable by check, reverted by the index on a later miss | 3 | customer result | 2 | 0/1/0/0 | 0 | T3 (owner approved less human approval on skills) | spec/authority-model.md |
| 2026-12-05 | T3 | a change to who may edit without approval | owner said yes to self updating skills |  |
| 2026-12-05 | Miss | 2 | GOAL.md | a new root document invoked a script by a bare relative path and was pushed before the full harness ran, so CI went red on a docs commit | run the full harness before every push, a docs only change included |
| 2026-12-05 | Use | icm-log | skills/icm-log/SKILL.md | skill placement check and the goal contract | rework | 1 |
| 2026-12-05 | skill placement: department skills in the department, shared at the root, four placement failures caught by the routes check; GOAL.md locked | 2 | customer result | 2 | 0/1/0/0 | 0 | none | scripts/icm-check.sh |
| 2026-12-05 | Use | icm-log | skills/icm-log/SKILL.md | business interview: answer sheet, generator, bakery and builder fixtures | ok | 0 |
| 2026-12-05 | business interview: BUSINESS.md rows decide the function folders, no fixed list; department skills now frontmatter checked | 2 | customer result | 2 | 0/1/0/0 | 0 | none | scripts/icm-business.sh |
| 2026-12-05 | Use | icm-log | skills/icm-log/SKILL.md | goal contract installed in every workspace with the five calls | ok | 0 |
| 2026-12-05 | goal contract: GOAL.md installs everywhere, Session Start says run to done and call only on a listed call, function folders point at it | 2 | customer result | 2 | 0/0/0/0 | 0 | none | scripts/icm_lib.sh |
| 2026-12-05 | Miss | 2 | scripts/icm-business.sh | a backticked file name inside an unquoted heredoc ran as a command, so the procedure lost its pointer to the goal contract, and the harness passed because stderr was never asserted | assert that generator output never contains "not found"; escape every backtick in an unquoted heredoc |
| 2026-12-05 | Miss | 2 | scripts/icm-business.sh | a business that added a function after install failed the map check with no script able to fix it | the generator adds new folders to the fenced map, with a backup |
| 2026-12-05 | Use | icm-log | skills/icm-log/SKILL.md | business index checks, scorecard, expiring approvals, map growth | rework | 2 |
| 2026-12-05 | business index held to its word: connections, roles, scorecard, approvals with end dates, map grows with the business | 2 | customer result | 2 | 0/2/0/0 | 0 | none | scripts/icm-check.sh |
| 2026-12-05 | T1 | merging needs a human yes | owner signed: auto merge once green, squash | yes |
| 2026-12-05 | Miss | 2 | scripts/icm-check.sh | a nested workspace's business index was not read as a router, so its function cards failed the toolkit's own check | every BUSINESS.md in the walk is a router, not only the root one |
| 2026-12-05 | Use | icm-log | skills/icm-log/SKILL.md | worked trade business example | rework | 1 |
| 2026-12-05 | worked example: a trade business built by the generator from its answer sheet, one job walked from enquiry to paid on invented data | 2 | customer result | 2 | 0/1/0/0 | 0 | none | examples/trade-business/BUSINESS.md |
| 2026-12-05 | Use | icm-log | skills/icm-log/SKILL.md | secrets scan | ok | 0 |
| 2026-12-05 | secrets scan: named patterns and an allowlist in the defaults file, staged mode, hook installer, CI step | 2 | customer result | 1 | 0/0/0/0 | 0 | none | scripts/icm-secrets.sh |
| 2026-12-05 | Use | scripts | scripts/CONTEXT.md | contract audit and three fixes | ok | 0 |
| 2026-12-05 | contract audit: 45 BUILD items read against the code, 42 built, 3 partial closed | 2 | customer result | 1 | 0/0/0/1 | 0 | none | docs/audit/build-items.md |
| 2026-12-05 | Use | tests | tests/run-tests.sh | assertions for three built and unasserted behaviours | ok | 0 |
| 2026-12-05 | three unasserted behaviours now held by the harness: survey table, apply's check summary, rollback's hint | 2 | customer result | 1 | 0/0/0/0 | 0 | none | tests/run-tests.sh |
| 2026-12-05 | Use | tests | tests/run-tests.sh | assertions for the last two unasserted behaviours | ok | 0 |
| 2026-12-05 | last two unasserted behaviours held: apply refuses an existing backup stamp, rollback stops on a path after its first FAIL | 2 | customer result | 1 | 0/0/0/0 | 0 | none | tests/run-tests.sh |
| 2026-12-05 | Use | docs | docs/CONTEXT.md | example depth | ok | 0 |
| 2026-12-05 | example depth: a cited raw and wiki layer in the trade, architect and content examples, held by the harness | 2 | customer result | 1 | 0/0/0/0 | 0 | none | examples/README.md |
| 2026-12-05 | Use | scripts | scripts/CONTEXT.md | decisions queue | ok | 0 |
| 2026-12-05 | decisions queue: a decision waiting in STATE.md carries a default and a date, the drift check holds it, the goal contract says queue it and carry on | 2 | customer result | 1 | 0/0/0/0 | 0 | none | scripts/icm-check.sh |
| 2026-12-05 | Miss | 2 | tests/run-tests.sh | the concurrent apply test failed once on the dash runner and passed on the same commit in the sibling run; 130 local runs did not reproduce it, and the test printed nothing about the two applies or the rollbacks, so the cause is not known | the test prints both apply logs, every rollback log and the run folders when it fails |
| 2026-12-05 | handoff: STATE.md says what merged and that nothing is in flight | 2 | ship date | 1 | 0/0/0/0 | 0 | none | STATE.md |
| 2026-10-24 | Patched | spec/CLI-CONTRACT.md | FP-2026-10-24-05 |
| 2026-10-24 | Patched | BUILD-CONTRACT.md | FP-2026-10-24-05 |
| 2026-10-24 | S02c path keys are confined to the workspace | 2 | ship date | 3 | 0/2/0/0 | 0 | none | scripts/icm_lib.sh |
| 2026-10-24 | S02c fix round, never_write match at use ignores case, the task placeholder in non-negotiable 5 | 2 | ship date | 1 | 0/0/2/0 | 0 | none | scripts/icm_lib.sh |
| 2026-10-24 | S02c second fix round, a last part that is a symlink or a folder is refused | 2 | ship date | 1 | 0/0/1/0 | 0 | none | scripts/icm_lib.sh |
| 2026-12-05 | Use | scripts | scripts/CONTEXT.md | path keys confined, ported from pull request 21 | ok | 0 |
| 2026-12-05 | path keys confined: a workspace config can no longer point the loop's ledger or index outside the workspace or over a git hook; ported from pull request 21 onto main | 2 | customer result | 1 | 0/0/0/0 | 0 | none | scripts/icm_lib.sh |
| 2026-12-05 | scope fork | the owner ruled the building agent decides by fast, accurate, no drift | goal line 5 proven on the public example, real businesses stay in private workspaces; ledger reshape, prefix removal and library split dropped; pull requests 1, 19, 21 closed, 21's security step ported; three contract text drifts fixed to match the code; approval points keep their default | yes |
| 2026-12-05 | Use | docs | docs/CONTEXT.md | owner rulings applied | ok | 0 |
| 2026-12-05 | rulings applied: goal line 5 met on a seven day example, roadmap cut, contract text matches the code, decisions queue empty | 2 | ship date | 1 | 0/0/0/0 | 1 | none | GOAL.md |
| 2026-12-05 | Use | scripts | scripts/CONTEXT.md | forget and consolidate | ok | 0 |
| 2026-12-05 | Use | skills | skills/CONTEXT.md | forget and consolidate | ok | 0 |
| 2026-12-05 | forget and consolidate: icm-loop.sh --consolidate turns a wiki contradiction into a quoted proposal, flags an Outdated block with no pointer and rolls old ledger months up to a count, writing nothing | 2 | customer result | 1 | 0/0/0/0 | 0 | none | scripts/icm-loop.sh |
| 2026-12-05 | Use | scripts | scripts/CONTEXT.md | industry packs | ok | 0 |
| 2026-12-05 | industry packs: four starting answer sheets copied by icm-business.sh --pack, and a link into another company's workspace fails the links check | 2 | customer result | 1 | 0/0/0/0 | 0 | none | scripts/icm-business.sh |
| 2026-12-05 | Use | scripts | scripts/CONTEXT.md | skill lint | ok | 0 |
| 2026-12-05 | skill lint: a mode a skill offers and never writes warns, and a skill that is all frontmatter warns; every toolkit skill passes | 2 | customer result | 1 | 0/0/0/0 | 0 | none | scripts/icm-check.sh |
| 2026-12-06 | Use | scripts | scripts/CONTEXT.md | init command | ok | 0 |
| 2026-12-06 | Use | docs | docs/CONTEXT.md | front page and contributor files | ok | 0 |
| 2026-12-06 | adoption: icm-init.sh takes an empty folder to a checked workspace in one command, the front page opens with it, contributor and security files added | 2 | customer result | 1 | 0/0/0/0 | 0 | none | scripts/icm-init.sh |
| 2026-12-06 | Use | scripts | scripts/CONTEXT.md | self running | ok | 0 |
| 2026-12-06 | self running: icm-business.sh --sops rehearses every procedure as a run sheet, icm-loop.sh --replay walks the record and fails a scorecard number with no logged work behind it | 2 | customer result | 1 | 0/0/0/0 | 0 | none | scripts/icm-loop.sh |
| 2026-12-06 | Use | docs | docs/CONTEXT.md | release 2.0.0 | ok | 0 |
| 2026-12-06 | release 2.0.0: version set in the plugin files and the defaults, changelog cut, roadmap emptied | 2 | ship date | 1 | 0/0/0/0 | 0 | none | CHANGELOG.md |
| 2026-12-06 | Miss | 3 | CONTEXT.md | STATE.md shipped stale in 2.0.0: it named the release pull request as in flight and the tag as the next action after both were done. Session Close step 0 asks for a rewrite and nothing held the rewrite to the record or the tags | a derived check on every In Flight and Next Action line, run at Session Close: icm-loop.sh --synthesise |
| 2026-12-06 | Use | scripts | scripts/CONTEXT.md | synthesise | ok | 1 |
| 2026-12-06 | synthesise: icm-loop.sh --synthesise writes SYNTHESIS.md and marks every handoff line HELD or STALE against the record and the tags on disk; the planted stale line on the trade example is caught; the check warns on a synthesis older than the record | 2 | customer result | 1 | 0/0/1/0 | 0 | none | scripts/icm-loop.sh |
| 2026-12-06 | Miss | 3 | scripts/icm-apply.sh | RECURRENCE: the concurrent apply test failed on the dash runner because two applies both took the lock: mkdir was the whole mutex and the runner's mkdir, uutils coreutils 0.10.0, tells both runs of a race they made the folder, 681 of 2000 bare races | claim the lock with a noclobber create by the shell, O_EXCL, after mkdir; a shim test plays the lying mkdir |
| 2026-12-06 | Patched | scripts/icm-apply.sh | lock-claim |
| 2026-12-06 | Use | scripts | scripts/CONTEXT.md | lock claim | ok | 1 |
| 2026-12-06 | lock claim: root cause of the concurrent apply failure found by replaying it on the hosted runner with the lock traced, both runs took the lock 20 nanoseconds apart; apply now claims the lock with an exclusive create and a test fails without it | 2 | customer result | 2 | 0/1/0/0 | 1 | none | scripts/icm-apply.sh |
