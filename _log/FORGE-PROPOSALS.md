# FORGE PROPOSALS

What the forge proposes, waiting on a human decision. The forge never edits. The logger never judges. The human holds the only pen that touches a rule book.

## Proposals

One block per proposal, appended by icm-forge below the Authority section, body never edited after it is written. The Status line is the only line that changes, and only when a human names the id. The shape, indented here so the example is never counted as a proposal:

    ## FP-<YYYY-MM-DD>-<NN> | <path>
    - Status: proposed | proposed (unattended run) | approved <date> | rejected <date>, <reason>
    - Kind: edit | new | archive | rewrite
    - Hole: <one line>
    - Evidence: <the ledger lines, pasted verbatim, at least two for edit>
    - Smallest edit: <the exact replacement text, or the exact path and shape for new>
    - Test that proves it: <a measurable check, or none possible and why>

A proposal heading starts at column one with two hashes and FP-. No other heading in this file may start with FP-.

## Authority

Authority is one of three, and the word chosen decides who may act.

- **safe fix** - deterministic and reversible, applied by a script, recorded here after the fact.
- **mechanical report** - a script found it and a script must not fix it. A human decides.
- **judgment report** - a model's opinion. Always a proposal, never a change.

A proposal with no evidence column is not a proposal, it is an opinion. Give it the file and the line.

## FP-2026-10-24-01 | spec/excluded-folders.md
- Status: approved 2026-10-24 (build loop, owner directive)
- Kind: edit
- Hole: the skip list rule book told scripts to build a find expression string from excluded_globs at run time, and icm_walk_files passed that string to eval, so a committed workspace icm.defaults.json could run code when anyone ran a check. No rule book said config is data.
- Evidence: scripts/icm_lib.sh icm_prune_expr and icm_walk_files / icm_walk_dirs (the eval of the built find string, before step S00). In tests/run-tests.sh section S00 the excluded_globs entry x'$(touch${IFS}PWNED)'y created PWNED under the old walker ("FAIL no payload created a PWNED file"), and no script refused any of the three payloads. A fixture in a folder named build passed --links with exit 0 over a dead link, because the old walk pruned the root itself.
- Rung: 4 (one new rule in an existing rule book)
- Where: spec/excluded-folders.md, new section What an Entry May Hold, the Copy the prune expression note, and the Refusing a Write example
- Smallest edit: spec/excluded-folders.md gains "What an Entry May Hold" (the alphabet A-Z a-z 0-9 . _ * ? -, a space written ?, exit 2 naming the key, the target's own name never tested) and its prune expression note says each name is a separate quoted find argument, never a built string, never eval. spec/CLI-CONTRACT.md 3.0 gains the KEEP rule "config is data", 3.1 names the refusal under exit 2, and 13.2 gains the "config is data" test row. BUILD-CONTRACT.md non-negotiable 5 gains the same rule. The Refusing a Write example tests each path component against each never_write entry as a case pattern and reads the entries one per line, never with for x in $(...).
- Test that proves it: tests/run-tests.sh section S00. All three payloads make icm-check.sh, icm-plan.sh, icm-loop.sh --index, icm-apply.sh and icm-rollback.sh exit 2 naming the key, and no PWNED file appears. A never_write entry and a newline-split entry are refused too. A wildcard entry still prunes, an entry spelled -delete deletes nothing, a target named build and an entry .* still walk the tree, and no script calls eval. Run from a cwd holding a matching name, the plan survey still drops .* and drafts* folders, and a never_write entry IDENT?TY.md refuses IDENTITY.md.
- Would have prevented: the eval sink and the build-root clean pass

## FP-2026-10-24-02 | spec/CLI-CONTRACT.md
- Status: approved 2026-10-24 (build loop, owner directive)
- Kind: edit
- Hole: section 13.2 lists the tests that stop drift, but nothing ran them except a person on one machine. No gate ran under the macOS BSD userland or busybox, and as root the harness could never pass, so the Session Start rule "harness passed and no FAIL" was out of reach for a root runner.
- Evidence: the harness as root printed PASS 358 / FAIL 2 before step S01, the two failures being "the checker exits 2 on a target it cannot list, never clean" and "the loop exits 2 on a target it cannot list", because root lists a mode 0300 folder anyway. Commit 0963eb0 fixed issue 5 (macOS awk aborting on a byte under a UTF-8 locale) after it shipped; nothing ran its regression test on a macOS awk on each push. The repo held no .github/ and no .gitattributes before step S01.
- Rung: 4 (one new row in an existing rule book's test table)
- Where: spec/CLI-CONTRACT.md, section 13.2, a new row after "config is data"
- Smallest edit: spec/CLI-CONTRACT.md 13.2 gains the row "CI and line endings": .github/workflows/ci.yml runs on every push and pull request with a read-only token and three jobs (ubuntu with dash as sh, macos with the BSD userland, ubuntu with every busybox applet first on PATH), each running sh -n and dash -n where present on every script and example shell body, the harness, the python tests when python3 3.10 or newer exists, and the checker on the repo; .gitattributes holds "* text=auto eol=lf" and "*.pdf binary"; as root the two unlistable-target tests are skipped with a note line.
- Test that proves it: tests/run-tests.sh section S01 reads the workflow for its triggers, token, three jobs, busybox PATH, syntax sweep, harness, python and self check lines and for a tab, reads .gitattributes for both lines, and reads them back with git check-attr. As root the harness reports FAIL 0. CI green on all three jobs is the CI-only half.
- Would have prevented: the root-only FAIL 2 baseline, and a macOS-only defect like issue 5 shipping before any test ran on macOS

## FP-2026-10-24-03 | spec/CLI-CONTRACT.md
- Status: approved 2026-10-24 (build loop, owner directive)
- Kind: edit
- Hole: no rule book said how a workspace icm.defaults.json relates to the toolkit's, and the loader replaced the toolkit file whole with it, so a workspace written at 1.0.0 never saw a key the toolkit added later, could report the toolkit as whatever version it copied, could empty a list the toolkit must keep, and could commit a per person key that every reader then honoured.
- Evidence: scripts/icm_lib.sh before step S02, icm_defaults_for returned the workspace file when one existed and icm_json_load flattened that one file alone, so the toolkit's file was never read. In tests/run-tests.sh section S02 before the change: "FAIL a key 1.0.0 lacks comes from the toolkit: log.skill_index, expected [_log/SKILL-INDEX.md ], got []"; under a stub toolkit at version 9.9.9-stub the check still reported the toolkit version as 1.0.0, the workspace copy's; "FAIL a workspace cannot empty archive.immutable, expected [raw ], got []"; "FAIL a committed share.dest never reaches the merged defaults, expected [], got [shared-folder ]"; and a valid workspace file holding only share and secrets keys failed --self with "icm.defaults.json did not parse". Once the merge supplied the toolkit key, a workspace file holding "not json at all", or an empty one, merged as nothing and --self said "ok icm.defaults.json parses", because icm_json_flatten never reported a fault. icm_asset_only read asset_extensions with a for loop over an unquoted list, so an entry * expanded against the cwd. docs/retrofit.md step 2 told a user to add skip entries to the toolkit's own icm.defaults.json.
- Rung: 4 (one new rule in an existing rule book)
- Where: spec/CLI-CONTRACT.md section 3.0, a new KEEP bullet "Defaults merge" after "Config is data"; 3.1 and 3.6, the exit 2 reasons; 13.2, a new row "defaults merge". spec/excluded-folders.md, a new subsection "One workspace's own list" under Adding to the List.
- Smallest edit: spec/CLI-CONTRACT.md 3.0 gains "Defaults merge": the toolkit's icm.defaults.json loads first and a workspace's own overlays it key by key; a workspace list replaces the toolkit list whole, empty included; toolkit, slug and version stay the toolkit's; every list under secrets, archive.immutable and archive.append_only is a union; checks.warn_first is an intersection; share and who are never set by a workspace's committed file; each drop but an own key prints one "warn key <key> in <file> is ignored" line on stderr, never a refusal; lists are read one entry per line. each file, the toolkit's and the workspace's, must be one JSON object, and one that cannot be read or is not valid JSON is a refusal, exit 2, naming the file. 3.1 and 3.6 add "an icm.defaults.json it cannot read or that is not valid JSON" to the exit 2 reasons. 13.2 gains the "defaults merge" test row. spec/excluded-folders.md says a workspace excluded_globs or never_write list replaces the toolkit's whole, held to the same alphabet, and points at 3.0.
- Test that proves it: tests/run-tests.sh section S02. A workspace holding the 1.0.0 icm.defaults.json verbatim runs every mode of every script with exit 0 or 1 and reads log.skill_index and loop.starve_days from the toolkit; through a stub toolkit the loop writes the index where the toolkit's newer key says and the check reports the toolkit's version. A workspace list replaces the toolkit list whole and the walk follows it. Against a stub toolkit holding only protected keys a workspace cannot remove a secrets or archive entry, cannot add a checks.warn_first id, and a committed share.dest or who is ignored with a warn. An unreadable workspace file exits 2 for a normal user. A workspace file holding not json, an empty file, one cut off, one with text after its last brace, a missing or a trailing comma, or a bare word for a value exits 2 naming the file, and so does a toolkit file cut off; valid JSON of every value shape still loads. An asset_extensions entry * is never a glob. A conformance test checks 3.0 names every key in the four lists in scripts/icm_lib.sh.
- Would have prevented: a 1.0.0 workspace running blind to every newer key, a toolkit version read from a stale workspace copy, and a workspace file quietly dropping a protected entry

## FP-2026-10-24-04 | spec/CLI-CONTRACT.md
- Status: approved 2026-10-24 (build loop, owner directive)
- Kind: edit
- Hole: the defaults merge made secrets and archive lists union only but left never_write a plain list, so a committed workspace icm.defaults.json could empty the list that keeps every write out of .git and node_modules.
- Evidence: the S02 second review: "never_write is not protected by G2, so a committed workspace file can still empty it". scripts/icm_lib.sh ICM_UNION_KEYS held secrets, archive.immutable and archive.append_only only.
- Rung: 4 (one key added to an existing rule)
- Where: spec/CLI-CONTRACT.md section 3.0, the Defaults merge bullet
- Smallest edit: the union sentence names never_write with the other three keys; scripts/icm_lib.sh ICM_UNION_KEYS gains never_write; README names it too.
- Test that proves it: tests/run-tests.sh section S02, "a workspace adds to never_write and keeps the toolkit's .git", and the conformance test that CLI-CONTRACT 3.0 names every protected key.
- Would have prevented: a workspace file switching off the write guard on .git

## FP-2026-11-25-01 | skills/icm-log/SKILL.md
- Status: approved 2026-11-25 (owner directive in chat: fix the collide, no skipping)
- Kind: edit
- Hole: the ledger was one file and every close was an append to its last line. A workspace with one agent never noticed. A workspace with many agents, each closing through its own pull request, had every second pull request conflict on that line, and the close was the step agents dropped to get a clean merge. Nothing in the toolkit gave a close another place to live.
- Evidence: MOMENTRIX-BRAIN main on 2026-11-25, Brisbane date: 27 first parent merges, 5 touched `_log/LOOP-LEDGER.md` and 3 touched `_log/journal/`, counted with git log on that repo. Its `shared/AGENT-LINK/SESSION-PROTOCOL.md` already carries the workaround line "If two open PRs append to the same file, keep both blocks when you resolve it". Six open pull requests there each added the same new log file on six different days and could not all merge.
- Rung: 3 (one new optional folder, read by the one script that reads the ledger)
- Where: scripts/icm-loop.sh, icm.defaults.json `log.closes`, spec/CLI-CONTRACT.md 3.6 and 13.2, BUILD-CONTRACT.md PATHS, skills/icm-log/SKILL.md, README.md
- Smallest edit: `log.closes` names a folder. A close file is a regular file under it named `YYYY-MM-DD-<who>-<what>.md` with the same line shapes. `icm-loop.sh` reads the ledger first, then every close file in name order, as one record, for `--index` and `--starve`. It never writes to the folder, never follows a link and never reads a file whose name does not start with a date. A workspace with no folder reads byte for byte as before.
- Test that proves it: tests/run-tests.sh, the loop section, the fixture "loop closes". Two close files by two agents are one record, a sev 3 miss in a close file is a hole on its rule book, a README, an undated name and a link are not read, the ledger is byte identical after the run, and a `log.closes` of `../outside` exits 2 naming the key.
- Would have prevented: closes dropped to dodge a merge conflict
## FP-2026-10-24-05 | spec/CLI-CONTRACT.md
- Status: approved 2026-10-24 (build loop, owner directive)
- Kind: edit
- Hole: the config is data rule held glob entries to an alphabet but said nothing about values read as paths, so a committed workspace icm.defaults.json could set log.skill_index or log.ledger to a path outside the target, and icm-loop.sh wrote or read there.
- Evidence: scripts/icm-loop.sh read LEDGER from log.ledger and INDEX from log.skill_index with no check, then wrote icm_atomic_write "$TARGET/$INDEX". In tests/run-tests.sh section S02c before the change: "FAIL log.skill_index ../outside.md: icm-loop.sh --index refuses, exit 2, expected exit 2, got 0" and "FAIL log.skill_index ../outside.md: no file appears outside the workspace, expected [ws], got [outside.md ws]"; a/../../x.md landed x.md beside the workspace the same way; "FAIL log.ledger ../ledger.md: icm-loop.sh --starve refuses the read, exit 2, expected exit 2, got 0". With only the load check in place, the old loop still wrote SKILL-INDEX.md outside the workspace through a committed _log symlink, exit 0, and a log.skill_index of .git/hooks/pre-commit replaced an existing hook with the index, mode 755 kept, its third line running the ledger path in backticks. Found by the S00 builder. In review, a log.skill_index of .GIT/hooks/pre-commit passed the never_write check, a case match, so on macOS's case-insensitive filesystem the hook was still replaced. In the second review a last part that was a symlink passed every check: log.skill_index "out" with out -> ../outside, or a committed _log/SKILL-INDEX.md linked to an outside folder, wrote the index outside with exit 0, a last part linking to .git/hooks wrote under .git, and a ledger that was a symlink was read.
- Rung: 4 (one new rule in an existing rule book)
- Where: spec/CLI-CONTRACT.md section 3.0, a new KEEP bullet "Path keys stay inside the workspace" after "Config is data"; 3.1 and 3.6, the exit 2 reasons; 13.2, a new row "path keys confined". BUILD-CONTRACT.md non-negotiable 5.
- Smallest edit: spec/CLI-CONTRACT.md 3.0 gains "Path keys stay inside the workspace": every value under a path key (every key under log., held in ICM_PATH_KEYS in scripts/icm_lib.sh, which later path keys join) is checked at load: relative, never starting with / or -, no .. part, no newline, only the glob alphabet plus /, with <task> its one placeholder; a value that fails is a refusal, exit 2, naming the key, the file and the reason, before any walk, read or write, and the value is never printed. At use, icm_key_path refuses a symlinked folder on the way, a last part that is a symlink, a written path that is a folder, and a written path under a never_write entry, matched without regard to case, exit 2 naming the key. 3.1 and 3.6 add "a path key in icm.defaults.json that leaves the workspace" to the exit 2 reasons, as do README, the icm-retrofit skill and the icm-sync skill. 13.2 gains the "path keys confined" test row. BUILD-CONTRACT.md non-negotiable 5 gains the same rule.
- Test that proves it: tests/run-tests.sh section S02c. A workspace log.skill_index of ../outside.md, /tmp/x.md or a/../../x.md makes icm-loop.sh --index, icm-check.sh, icm-plan.sh, icm-apply.sh and icm-rollback.sh exit 2 naming the key, and no file appears beside the workspace or at /tmp/x.md. A log.ledger of ../ledger.md makes --starve exit 2. A leading -, a newline, a space, an empty value, a < > pair other than <task>, a trailing .. part, a home folder, a new key under log and a list entry there are each refused naming the full key. <task> and a deeper relative path still load and the loop writes there. A toolkit file with a bad path key is refused naming that file. A committed _log symlink and a log.skill_index through a symlinked folder make --index exit 2 with no index outside, and a log.skill_index of .git/hooks/pre-commit, .GIT/hooks/pre-commit or .Git/hooks/pre-commit exits 2 naming .git and leaves the hook byte for byte. A workspace never_write entry Keep* refuses an index under keepme, named as written. A last part that is a symlink (to a folder outside, as the default index path, or to .git/hooks), a write path naming a folder, and a ledger that is a symlink each exit 2 with nothing written or read through them. A conformance test checks 3.0 names every entry of ICM_PATH_KEYS.
- Would have prevented: a committed workspace config making the loop write or read outside the workspace, or over a git hook
