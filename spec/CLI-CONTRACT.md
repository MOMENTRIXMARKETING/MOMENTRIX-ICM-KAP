# CLI Contract

The single source of truth for what the toolkit's scripts are, what they take, what they
write, and what every skill and every document is allowed to say about them.

This file exists because the repo currently ships three descriptions of one program. The
scripts do one thing, `skills/icm-retrofit/SKILL.md` describes a second thing, and
`docs/retrofit.md` describes a third. Every name in this file is now the only name. Where a
script, a skill or a doc disagrees with this file, that file is the bug.

## Precedence

1. `icm.defaults.json` owns every number, every glob and every required-section list.
2. This file owns every command name, flag, argument, exit code, artifact path, artifact
   format and vocabulary word.
3. `BUILD-CONTRACT.md` owns how the source is written.
4. The rest of `spec/` owns the methodology.

If a number appears here, it is wrong. Cite `icm.defaults.json`. If a command shape appears
in `README.md`, `docs/`, or a `SKILL.md` and differs from this file, this file wins.

## Status of every decision below

Every section is a decision, not a proposal. Sections marked **BUILD** name work that does not
exist yet and must be implemented. Sections marked **DELETE** name text that must be removed.
Sections marked **KEEP** name behaviour that already ships correctly and must not be changed.

---

## 1. The one program

Say this, and nothing else, when describing what the toolkit does to a project.

> The toolkit installs a fixed set of context files into a project and keeps them honest.
> `icm-plan.sh` decides what installing would do and writes one plan file. It also walks your
> tree and reports which folders look like they want a job card. `icm-apply.sh` executes the
> plan and nothing else. `icm-rollback.sh` undoes one apply run. `icm-check.sh` verifies a
> workspace and never writes to it. `icm-loop.sh` counts the ledger into one index file and
> writes nothing else. Job cards for your existing folders are written by `/icm-context`, which
> is a conversation, not a script.

Three consequences that every document must respect.

- **Apply installs a fixed set of paths.** It never invents a path from the tree.
- **Plan surveys the tree.** It scores folders and proposes a mapping. It does not turn that
  survey into writes.
- **The model does the naming.** The script decides what exists. You decide what it means.

---

## 2. Install layout and how a skill finds the scripts

This resolves blocker F1.

### Where the toolkit lives

`scripts/` stays at `<toolkit-root>/scripts/`. It is never copied anywhere else. Neither
install method moves it, and no skill directory ever holds a copy of it.

| Install method | Where the toolkit root is |
|---|---|
| Plugin marketplace | The plugin root. `.claude-plugin/marketplace.json` sets `"source": "./"`, so the whole repo lands and the plugin root is the repo root. `CLAUDE_PLUGIN_ROOT` points at it. |
| Manual copy | The clone directory. `README.md`'s install block already clones the whole repo; only `skills/icm-*` is copied into `~/.claude/skills/`. The scripts stay in the clone. |

**DELETE.** Any suggestion to copy `scripts/`, `spec/`, `interview-templates/` or
`icm.defaults.json` alongside the skills. That produces one drifting copy per skill and breaks
the scripts' own root resolution, because `ICM_HOME=$(cd "$ICM_SELF/.." && pwd)` would then
resolve to the skills directory.

### The resolution preamble

**BUILD.** Every `SKILL.md` that invokes a script or reads a `spec/` file opens its first
command block with this preamble, byte for byte identical across every skill so a test can
assert it:

```sh
# Resolve the toolkit root once, before any icm command.
ICM_HOME="${ICM_HOME:-${CLAUDE_PLUGIN_ROOT:-$HOME/src/momentrix-icm-kap-toolkit}}"
[ -f "$ICM_HOME/scripts/icm_lib.sh" ] || {
    printf 'FAIL cannot find the ICM toolkit. Set ICM_HOME to the toolkit root.\n' >&2
    exit 2
}
```

Precedence is deliberate: an operator override wins, then the plugin root, then the documented
clone path.

After the preamble, every invocation is absolute and every path is quoted:

```sh
sh "$ICM_HOME/scripts/icm-plan.sh" .
sh "$ICM_HOME/scripts/icm-apply.sh" .
sh "$ICM_HOME/scripts/icm-rollback.sh" .
sh "$ICM_HOME/scripts/icm-check.sh" .
```

Reads of toolkit material use the same variable: `$ICM_HOME/spec/layers.md`,
`$ICM_HOME/icm.defaults.json`. A bare `spec/budgets.md` in a skill's read table is a defect,
because the model's working directory is the user's project.

**DELETE.** Every bare `sh scripts/icm-*.sh` in `README.md`, `docs/`, and every skill.

**BUILD.** `README.md` gains one sentence that exists nowhere today, immediately after the
install section: where the scripts live after each install method, and the `ICM_HOME` line.

There is no `bin/icm`, no PATH install, and no wrapper. One resolution mechanism, not two.

---

## 3. The scripts

Five scripts. No others. `scripts/icm_lib.sh` is dot-sourced, never executed.
`scripts/check_evidence.py` is optional and is only ever invoked by `icm-check.sh`.

### 3.0 Rules common to all five

- POSIX `sh`. Verified with both `sh -n` and `dash -n`.
- Flags and the positional target may appear in any order. More than one positional target is
  a usage error.
- `-h` and `--help` print usage to stdout and exit 0.
- An unknown `--flag` prints `FAIL unknown flag: <flag>` plus usage to stderr and exits 2.
- The target directory defaults to `.`.
- Every refusal names a command that does work. A refusal that only says no is a defect.
- **BUILD.** Target resolution must fail loudly. `icm_abspath` uses `( cd -- "$1" && pwd -P )`,
  checks the status, and calls `icm_die` (exit 2, `FAIL` line) when it fails. A directory whose
  name starts with `-`, or that cannot be traversed, exits 2 with a named message, never a raw
  shell error and never exit 1.
- **BUILD.** `[ -e "$TARGET/.icm" ] && [ ! -d "$TARGET/.icm" ]` is a preflight refusal, exit 2.
- **KEEP.** Config is data. No value read from any `icm.defaults.json` reaches `eval`, a
  command position or a `find` expression string. Every `excluded_globs` and `never_write`
  entry is checked at load against the alphabet in `spec/excluded-folders.md`. An entry outside
  it is a preflight refusal, exit 2, with a `FAIL` line naming the key, before any walk or write.
  The walk passes each entry to `find` as one quoted argument, the operand of `-name`, and
  never tests the target's own name. Every `path_budgets` rule is also validated before any walk:
  known fields, correct container and scalar types, no empty rules, a safe relative pattern,
  a positive ceiling in the exact portable integer range, no duplicates, and a target no higher
  than its ceiling. An invalid rule exits 2 and executes no payload text.
- **KEEP.** Path keys stay inside the workspace. A script joins the value of a path key to
  the target and reads or writes there, so every such value is checked at load. The path keys
  are every key under `log.`, and `ICM_PATH_KEYS` in `scripts/icm_lib.sh` holds their names; a
  later key read as a path, such as an `archive` path list, joins it. A value is relative: it
  starts with neither `/` nor `-`, no part of it is `..`, it holds no newline, and it uses only
  the glob alphabet in `spec/excluded-folders.md` plus `/`, with `<task>` as its one
  placeholder. A value that fails is a preflight refusal, exit 2, with a `FAIL` line naming the
  key, the file and the reason, before any walk, read or write. The value itself is never
  printed. Each file, the toolkit's and the workspace's, is held to this on its own. At use,
  `icm_key_path` holds the tree under the value too: a folder on the way that is a symlink is
  refused, and so is a path the script writes that lies under a `never_write` entry, each with
  exit 2 naming the key. That `never_write` match ignores case on both sides, since a
  case-insensitive filesystem, macOS's default, reads `.GIT/hooks/pre-commit` as
  `.git/hooks/pre-commit`. The last part of the path is held too: one that is a symlink is
  refused for a read or a write, and one that is a folder is refused for a write, because the
  atomic write ends in `mv` and `mv` onto a link to a folder lands inside it.
- **KEEP.** Defaults merge. The toolkit's `icm.defaults.json` loads first. A workspace's own
  `icm.defaults.json` overlays it key by key, so a key the workspace file lacks comes from the
  toolkit, and a workspace file written at an older version still sees every newer key. A list
  the workspace sets replaces the toolkit's list whole, an empty list included. Four kinds of
  key are the exceptions, and `scripts/icm_lib.sh` holds their names. `toolkit`, `slug` and
  `version` always come from the toolkit, and a workspace copy is dropped without a word. Every
  list under `secrets`, `archive.immutable`, `archive.append_only` and `never_write` is a union:
  a workspace may add an entry, never remove one. `checks.warn_first` is an intersection: a workspace may
  drop an id, which enforces that rule sooner, and an id it adds is dropped, so it never relaxes
  one. A workspace that sets `checks.warn_first` at all enforces every rule the toolkit adds
  there later; leave the key out to follow the toolkit. `share` and `who` are per person: a
  workspace's committed file never sets them, and they come from the environment or the
  gitignored `.icm/local.json`.
  Any other workspace value under one of these keys is dropped too. Each drop, except a copy of
  the toolkit's own keys, prints one line on stderr: `warn key <key> in <file> is ignored`, or
  for `checks.warn_first`, `warn key checks.warn_first in <file> lists <id>, which the toolkit
  enforces`. A warn is never a refusal; the run goes on. Lists are read one entry per line, never
  with `for x in $(...)`, so the shell never splits an entry or expands it against the cwd.
  Each file, the toolkit's and the workspace's, must be one JSON object. One that cannot be
  read, or that is empty, cut off or otherwise not valid JSON, would merge as nothing or as
  junk, so it is a preflight refusal, exit 2, with a `FAIL` line naming the file and its first
  fault: `FAIL <file> is not valid JSON (<fault>)`.

### 3.1 Exit codes

One scheme, all five scripts, documented in `README.md` next to the command list.

| Code | Meaning |
|---|---|
| 0 | Clean. Nothing is waiting on you. |
| 1 | Finished, and a human decision is waiting. Collisions parked, or rollback kept a file you edited. |
| 2 | Refused before anything was written. Usage error, bad target, missing plan, dirty repo, a glob entry in `icm.defaults.json` outside its alphabet, a path key in `icm.defaults.json` that leaves the workspace, an `icm.defaults.json` it cannot read or that is not valid JSON. |
| 3 | **BUILD.** Aborted part way through. The target may be half changed. `icm-apply.sh` only. |

Exit 3 exists because a crashed apply currently exits 1, which is indistinguishable from the
ordinary collision outcome, so a wrapper cannot tell a normal day from a half-applied target.

`set -e` alone does not produce exit 3. **BUILD.** `icm-apply.sh` installs an error trap that
prints `FAIL apply aborted after <n> write(s). run: scripts/icm-rollback.sh --stamp <STAMP>`
and exits 3.

### 3.2 `icm-check.sh`

```
usage: icm-check.sh [--only ID]... [--<check>]... [--all] [-h|--help] [target-dir]
       icm-check.sh --only orchestra [target-dir]
       icm-check.sh --orchestra [target-dir]
       icm-check.sh --orchestra --job CARD [--input NAME=PATH]...
                    [--tool-version NAME=VERSION]... [target-dir]
       icm-check.sh --orchestra-view [target-dir]
```

Report only. Never writes inside the target. **KEEP.** This includes every Orchestra mode: no `.icm`, graph, backlink index, cache, ledger, or other target file is created. `spec/ORCHESTRA.md` owns the parsed card, graph, capability, scope, numbering, and generated-body semantics.

**Check ids. This is the complete list. There are no others.**

| id | Flag | What it checks |
|---|---|---|
| `self` | `--self` | `sh -n`, the bashism sweep, defaults parse, banned frontmatter keys |
| `frontmatter` | `--frontmatter` | `skills/<name>/SKILL.md` keys and name-equals-dirname; skill lint: a mode offered in `argument-hint` that the body never names in a heading or in backticks warns, and a skill with no heading after its frontmatter warns. A mode is a hint part, split on ` \| `, whose first word is a plain lowercase word |
| `budgets` | `--budgets` | legacy character and line ceilings plus ordered `path_budgets` rules from `icm.defaults.json`; first path match wins |
| `adapters` | `--adapters` | `CLAUDE.md` aliases `IDENTITY.md` and is not a copy of it. Every file in `adapters.files` that exists mentions `IDENTITY.md` and the Session Close and stays under `adapters.ceiling_chars`, else FAIL. No such file at all is a WARN |
| `drift` | `--drift` | the workspace map in `IDENTITY.md` against the real tree. Then the state section: `GOAL.md`, when present, has its required sections and its done lines are counted (none is a note), and every row under Standing approvals carries an end date in its last column (none is a FAIL, a passed one a WARN); `STATE.md` has its required sections, its Updated date is not older than the newest ledger or close line (WARN), every line under Decisions Waiting carries a `Default:` and a `By:` date (a missing one is a WARN, a passed date a WARN that the default applies now, or that the owner is asked again when the default is `none`), and no file's `review_by` frontmatter date has passed (WARN). Every patched line whose id starts `AP-` names a `SKILL.md` under a skills folder and has `<id>.prev` under `forge.auto_patch.versions`, else FAIL; any `AP-` line is a FAIL when `forge.auto_patch.enabled` is not `true` |
| `sections` | `--sections` | required sections from `icm.defaults.json` |
| `routes` | `--routes` | every routing target inside a `CONTEXT.md` exists on disk, plus the non-failing depth note. Then the graph is closed: a folder a Routing row names holds a `CONTEXT.md`, `IDENTITY.md` or `index.md`, else FAIL; a job card no other `CONTEXT.md` in its workspace names is a FAIL; a top-level folder with no route is a WARN, or a FAIL when `routes.unrouted_folder` is `fail`. Names that start with `_` or `.` are plumbing and exempt. Then skill placement: a `SKILL.md` under `<dept>/skills/` is named on a job card inside that department and on none outside it, a root skill that exactly one department's cards name is a FAIL, and one skill name in two places is a FAIL |
| `links` | `--links` | every relative Markdown and wiki target resolves; missing, ambiguous, and workspace-escape wiki targets fail; a relative Markdown link that climbs out of the workspace and lands under another folder holding `IDENTITY.md` or `BUSINESS.md` fails as a link into another workspace, unless that folder is one this workspace sits inside |
| `fences` | `--fences` | markdown code fences balanced |
| `placeholders` | `--placeholders` | no unfilled double-brace placeholder survives in live prose |
| `evidence` | `--evidence` | the deep grounding sweep, needs `python3` and `wiki/` |
| `orchestra` | `--orchestra` | explicit structural cards, typed workflow graph, capabilities, numbering, scope, and knowledge projections |

**Default selection stays at eleven.** No arguments and explicit `--all` select only `self`, `frontmatter`, `budgets`, `adapters`, `drift`, `sections`, `routes`, `links`, `fences`, `placeholders`, and `evidence`. They do not select Orchestra and emit no Orchestra section. Adding the twelfth id does not make structural Orchestra part of a generic run.

`--only` takes exactly one id, may be repeated, and selects that check. An unrecognised id prints `FAIL unknown check id: <id>` followed by the twelve valid ids, and exits 2. The error names the id, not the flag.

`--orchestra` without `--job` is exactly equivalent to `--only orchestra`: same validation, output bytes, and exit status. Structural Orchestra is explicit only. `--orchestra --job CARD` selects strict preflight for one full workspace-relative job card after structural validation. The strict spelling is literal: `--only orchestra --job` is not an alternate strict form.

`--orchestra-view` is a separate deterministic Markdown mode. It is not a check id and has no `--only orchestra-view` form. It never creates a stored graph or backlink index.

#### Orchestra mode refusals

Flags and the positional target may appear in any order. The target still defaults to `.` and more than one target is a usage error. The following are usage errors with exit 2 and a `FAIL` line naming the rule:

- duplicate `--job`, including two identical values;
- `--job`, `--input`, or `--tool-version` outside literal `--orchestra --job` strict mode;
- any generic check selection mixed with an Orchestra mode, including `--all`, a generic flag, or a generic `--only` id;
- `--orchestra-view` mixed with `--orchestra`, `--job`, `--input`, `--tool-version`, or any generic selection;
- duplicate `--input` names or duplicate `--tool-version` names, even when the values match;
- a malformed binding: missing `=`, an empty name, path, or version, or a name outside `[A-Za-z][A-Za-z0-9_-]*`;
- a tab or newline in a CLI machine field, including CARD, a binding name, a binding value, or an attestation;
- more than one positional target, an unknown flag, a bad target, or an environment failure under the existing rules.

For `--input NAME=PATH`, split on the first `=` so PATH may itself contain `=`. PATH is workspace-relative input material, not inline content. For `--tool-version NAME=VERSION`, split on the first `=` and compare the complete remaining string exactly. Empty and duplicate bindings are never silently ignored.

#### Structural output and exits

Structural mode has its own envelope, not the generic absolute `target:` and `defaults:` headers:

```
# icm-orchestra-structural-v1
FAIL<TAB>CODE<TAB>PATH<TAB>DETAIL
NOTE<TAB>CODE<TAB>PATH<TAB>DETAIL
INFO<TAB>CODE<TAB>PATH<TAB>DETAIL
result: clean
```

The header and result line are literal envelope lines. Every finding is a four-field TSV record. FAIL records come first, then NOTE records, then INFO records. Records within each class are sorted by CODE, PATH, and DETAIL under `LC_ALL=C`. No record class is emitted merely as a placeholder. `result: FAIL` replaces `result: clean` when any FAIL record exists.

Structural exit is 0 with no FAIL records, 1 with at least one FAIL record, and 2 on usage or environment refusal. NOTE and INFO records, including DEPTH and knowledge information, do not change the exit status.

#### Deterministic Markdown view

`--orchestra-view` emits this fixed section order:

1. `# ICM Orchestra`
2. `## Findings`
3. `## Pipelines`
4. `## Cards`
5. `## Workflow Edges`
6. `## Workflow Backlinks`
7. `## Knowledge Edges`
8. `## Knowledge Backlinks`
9. `## Notes`
10. `result: clean` or `result: FAIL`

The tables have these columns, in order:

| Section | Columns |
|---|---|
| Findings | `Type | Path | Detail` |
| Pipelines | `Pipeline | Routing card | Stage container` |
| Cards | `Card | Pipeline | Prefix | Depth` |
| Workflow Edges | `Type | From | To` |
| Workflow Backlinks | `Card | Incoming type | From` |
| Knowledge Edges | `From | To` |
| Knowledge Backlinks | `Target | Linked from` |
| Notes | `Type | Path | Detail` |

Every row is sorted by its fields from left to right under `LC_ALL=C`. Paths are full workspace-relative paths in backticks. Empty sections keep their header and column rows and have no invented placeholder row. Knowledge information is in Notes and never makes the result FAIL. View exits 0 for clean, 1 for structural findings, and 2 for usage or environment refusal.

#### Strict preflight TSV and exits

Strict mode emits only this envelope after doing structural validation:

```
# icm-orchestra-preflight-v1
job: 00-intake/CONTEXT.md
MISSING<TAB>TYPE<TAB>PATH<TAB>DETAIL
result: MISSING
```

The first two lines and final result line are envelope lines. Each missing item is one four-field TSV record. TYPE is exactly `INPUT`, `CAPABILITY`, `ROUTE`, `SCOPE`, or `AMBIGUOUS`. Records are sorted by TYPE, PATH, and DETAIL under `LC_ALL=C`. Structural CARD, NUMBERING, LOAD, NEXT, and REWORK findings map to ROUTE as `spec/ORCHESTRA.md` specifies.

With no missing records, there are no placeholder rows and the final line is `result: RUN`. RUN exits 0. Any missing record produces `result: MISSING` and exit 1. Usage or environment refusal exits 2. Structural findings are reported through this strict TSV envelope rather than by mixing the structural envelope into strict output.

RUN means ready to start, never successful completion or approval for an external action. Preflight is report-only and is not a sandbox around later agent writes.

#### Determinism and machine fields

All three Orchestra envelopes use workspace-relative paths. They contain no absolute target path, absolute toolkit or defaults path, temporary path, timestamp, or mirror-specific default. Repeated runs and mirrored clones produce byte-identical output without normalising local paths.

Tabs and newlines in CLI machine fields are usage errors. Name them exactly as `FAIL tab in a CLI machine field` or `FAIL newline in a CLI machine field`. A tab or newline inside a card field is a malformed card, not a way to inject extra TSV columns or records. Details are single-line text; machine output never emits raw field tabs or newlines as data.

#### Legacy parser boundary

Legacy `c_routes` extraction remains intact except that it skips the new `## Preflight` section. It is not replaced with the Orchestra parser. A separate fence-aware Orchestra parser handles Inputs, Outputs, Routing, Load first, and Preflight.

These compatibility cases are contractual:

- An invalid legacy Input path still fails default generic checks.
- Untyped legacy routes still pass generic checks.
- Backticked No touch paths in Preflight do not enter generic route scanning, even when those paths do not exist.
- Generic `routes` adds only the non-failing depth note defined in `spec/ORCHESTRA.md`; it does not adopt Orchestra edge typing or cycle rules.

**The `links` check.** `routes` only walks files literally named `CONTEXT.md` and only extracts its legacy route tokens. `links` walks every `.md` under the target, honours `excluded_globs`, and extracts Markdown and wiki targets outside variable-length code spans and fences. URI schemes and anchors are skipped. Markdown targets lose titles, query strings, and fragments before resolution; `%20` still decodes to a space. Wiki targets support aliases, fragments, workspace paths, and embeds. A basename must resolve to exactly one walked file, path targets are normalised inside the workspace, and missing, ambiguous, or escaping targets fail. Wiki targets behind symlinks are not indexed and fail as unresolved; ordinary Markdown resolution is unchanged. The file index is built once only when wiki targets exist, never once per target.

**DELETE from every skill and doc: the check ids `map`, `paths`, `index`, and the id `links` as a synonym for `routes`.**

| Phantom id | Ruling |
|---|---|
| `map` | Rename every mention to `drift`. It is the same check. |
| `links` | Now real, and it is **not** `routes`. Keep both rows. `routes` is CONTEXT.md routing tables. `links` is every relative link everywhere. |
| `paths` | Delete from every check table. `never_write` and excluded folders are enforced by `icm-plan.sh` and `icm-apply.sh`, never by the checker, which is report-only by contract and never proposes a write. Attribute it to plan and apply, the way `skills/icm-retrofit/SKILL.md` already does. |
| `index` | Delete from every machine-enforced table. Nothing in `scripts/` reads `wiki/index.md`. Move it to the model-performed safe-fix list in `skills/icm-sync/SKILL.md`, citing `spec/authority-model.md`. |

**DELETE: the hedge "if that build of the script does not take `--only`, run the whole thing".** There is no such build. Once `--only` exists the hedge is noise; until it exists the hedge is fiction.

### 3.3 `icm-plan.sh`

```
usage: icm-plan.sh [--archetype quick|full|wiki] [--allow-dirty] [--quiet]
                   [-h|--help] [target-dir]
```

Writes exactly one file: `<target>/.icm/plan.txt`. Nothing else in the target is created,
modified or deleted, under any circumstances.

| Flag | Meaning |
|---|---|
| `--archetype ID` | **DONE.** Which install manifest to plan: `quick` (Layers 0/1/3), `full` (adds `output/`), `wiki` (adds `raw/` and `wiki/`). Default `quick`. |
| `--allow-dirty` | **KEEP.** Plan anyway when the target is a git repo with uncommitted work. |
| `--quiet` | **KEEP.** Write the plan, print only the counts. |

Exit: 0 plan written and nothing collides. 1 plan written with collisions to decide. 2 refused.

**BUILD.** Plan's stdout gains a closing note, because the dry run is not as invisible as the
docs claim: `.icm/` is only added to `.gitignore` at apply, so a first plan leaves `?? .icm/`
in `git status`.

```
note plan wrote only .icm/plan.txt. until you run apply, .icm/ is not in your .gitignore,
note so git status will show it as untracked. nothing else in your project changed.
```

**DELETE.** `docs/retrofit.md`'s claim that "a dry run leaves your working tree clean and your
diff empty". Plan must not write `.gitignore`. One file, no exceptions.

### 3.4 `icm-apply.sh`

```
usage: icm-apply.sh [--plan FILE] [--dry-run] [--no-check] [-h|--help] [target-dir]
```

| Flag | Meaning |
|---|---|
| `--plan FILE` | **KEEP.** Use this plan instead of `<target>/.icm/plan.txt`. |
| `--dry-run` | **KEEP.** Say what would happen, write nothing. |
| `--no-check` | **BUILD.** Skip the closing `icm-check.sh` run. |

**There is no `--rollback` flag and there never was.** Rollback is a separate script.

**BUILD.** `--rollback` gets its own case ahead of the unknown-flag catch-all:

```sh
--rollback)
    printf 'FAIL --rollback is not a flag on apply.\n' >&2
    printf 'note to undo an apply, run: scripts/icm-rollback.sh [--stamp STAMP] [target-dir]\n' >&2
    printf 'note run scripts/icm-rollback.sh --help for the options.\n' >&2
    exit 2
    ;;
```

Do not print `"$TARGET"` in that message. The flag loop runs before any positional argument is
consumed and before `icm_abspath`, so `$TARGET` is empty or unresolved at that point.

**BUILD.** `icm-rollback.sh` gets the mirror treatment for `--plan` and `--dry-run`, naming
`icm-apply.sh`.

**BUILD.** Apply's usage block gains one line: `To undo an apply, run scripts/icm-rollback.sh.`

**BUILD.** Apply runs `icm-check.sh` on the result and prints its summary, because two
documents already promise it and the run currently ends with the rollback hint as the only
forward pointer. Rules:

- The check runs after all writes, unless `--no-check`.
- The check's exit status does **not** change apply's exit status.
- Apply prints the check's `-- summary --` line, then a next-steps block, then its own
  `result:` line last:

```
note read IDENTITY.md, then CONTEXT.md. they are the map.
note folders that do real work still have no job card. run /icm-context to write them.
note review the new files, then commit them: git add -A && git status
note undo this exact run with: scripts/icm-rollback.sh --stamp <STAMP> <TARGET>
```

The rollback hint comes last, not first. Undoing itself must not be the only next step the
tool suggests.

**Apply is not a stale-plan gate.** **DELETE** every claim that apply "refuses a plan older
than the tree". There is no mtime comparison and there must not be one, because the model
legitimately writes file bodies between plan and apply. Apply refuses on exactly two things:
no plan file, and a plan whose `# target:` header names a different directory. Everything else
is handled by re-classification: apply re-derives every row's live disposition before writing
and prints `warn <path> changed since the plan was written: plan said X, disk says Y`.

**BUILD: the CR fix.** Read the header with `sed -n 's/^# target: //p' | head -n 1 | tr -d '\r'`
and print both operands bracketed, so an invisible difference is visible:
`FAIL the plan was written for [%s], not [%s]`.

### 3.5 `icm-rollback.sh`

```
usage: icm-rollback.sh [--stamp STAMP] [--list] [--force] [-h|--help] [target-dir]
```

**These are the flag names. `--stamp`, `--list`, `--force`. KEEP all three.** Every skill that
documents rollback must name all three; today `skills/icm-retrofit/SKILL.md` names none of
them while relying on the "newest run" behaviour they control.

| Flag | Meaning |
|---|---|
| `--stamp STAMP` | Roll back this run. `STAMP` is a directory name under `.icm/backup/`. |
| `--list` | List the runs available to roll back, then stop. |
| `--force` | Roll back a run already marked rolled back. |

Exit: 0 fully undone or nothing to undo. 1 something was left alone because you changed it
after apply. 2 refused.

**BUILD.** `--list` must not print `ok <stamp>` for a run with no `manifest.txt`. Print
`warn <stamp> (incomplete run, no manifest, cannot be rolled back)`. Today it advertises
exactly the runs that `--stamp` then refuses with exit 2.

**BUILD.** Distinguish "no runs recorded" from "runs recorded but unusable". The second case is
a `FAIL` with exit 1, never `result: clean`.

**BUILD: the git note.** Only list paths rollback actually removed or restored. Today every
`CREATED` row is appended to the suggestion list before the checksum test, so a file rollback
deliberately kept lands in a `git clean -f --` line printed under the words "verify this
rollback with". Copy-pasting it deletes the edit the tool just protected. Move the appends
inside the success branches, and relabel the block: `git clean` is not verification.

**BUILD.** When a file is kept, name the decision. `note <path> was kept because you edited it.
keep it, or delete it by hand and rerun to close the run.` The current message says "rerun
after you decide" without naming a decision, and rerunning changes nothing.

### 3.5a `icm-exit-gate.sh`

```
usage: icm-exit-gate.sh <base-ref> [target-dir]
```

Report only. Needs git. Fails, exit 1, when the commits since the base ref change files under
the target and add no line to `log.ledger` and no file under `log.closes`. Exit 0 when the close
is on record or nothing changed, 2 on usage or environment. CI runs it on every pull request.

### 3.5c `icm-secrets.sh`

```
usage: icm-secrets.sh [--staged] [--install-hook] [target-dir]
```

Report only. Scans the files git tracks under the target, or every file where there is no git,
against `secrets.patterns` in `icm.defaults.json`. Each pattern is `name::extended regex`. A
path matching `secrets.allow_paths` is skipped; a line carrying a `secrets.allow_markers` string
is cleared. A finding prints the file, the line number and the pattern name and never the line.
`--staged` scans only what is staged. `--install-hook` writes a pre-commit hook that runs the
staged scan; an existing hook is kept and nothing is written. Exit 0 clean, 1 a finding, 2 usage
or environment. CI runs it on every pull request.

### 3.5b `icm-business.sh`

```
usage: icm-business.sh [--dry-run] [--pack NAME] [--packs] [--sops] [--sop FOLDER] [target-dir]
```

Reads the `## Functions` table in `BUSINESS.md` at the target and creates, for every row, the
function folder with a job card and a `SOP.md`. A row written as a department then a function
also gets a department card. The toolkit holds no list of functions: the rows are the list. It
creates only; a file that exists is kept and reported `note kept`. A row more than two folders
deep, or with a folder name that is not lowercase letters, digits and dashes starting with a
letter, is refused. Exit 0 built or nothing to build, 1 a row was refused, 2 usage or no
`BUSINESS.md`. Run it before `icm-plan.sh`, so the map and the root route to `BUSINESS.md` are
written around the folders it made. `BUSINESS.md` is a router: the routes check reads its
Functions table the way it reads a Routing section. Where `IDENTITY.md` exists it adds the new
folders to the fenced workspace map, moves no other byte, and keeps the old copy under
`.icm/map-backup`: a folder on disk and missing from the map is a mechanical fix under
`spec/authority-model.md`. It also writes `SCORECARD.md`, one row per
function, and on a later run appends the rows that are missing and rewrites nothing. The routes
check then holds the index to its word: a listed function with no job card or `SOP.md` fails, a
row under `## Connections` or `## Roles` naming a function the Functions table does not list
fails, an Owner with no row in Roles fails when Roles exists, and a function with no scorecard
row fails when `SCORECARD.md` exists.

**Rehearsal.** `--sops` reads every function's `SOP.md` as a run sheet and prints, per
function, its trigger, its owner, its scorecard row and each numbered step under `## Steps` as
written, prefixed `would`. `--sop FOLDER` does one function; a folder the sheet does not list is
refused, exit 2. A procedure can run when its trigger is set, it has at least one numbered step,
no step says `Not written yet`, and every backticked token in a step that holds a slash or ends
in `.md` is on disk under the function folder or the workspace root. Exit 0 every procedure can
run, 1 at least one cannot. It writes nothing and does no step.

**Industry packs.** A pack is a folder under `examples/packs` holding `BUSINESS.md.tmpl`, a
filled answer sheet for one kind of business. `--packs` lists them from the disk and exits 0:
the toolkit holds no list of industries. `--pack NAME` copies that sheet to `BUSINESS.md` at the
target and then builds from it. A target that already holds a `BUSINESS.md` is refused, exit 2,
and the sheet is kept. A name with a slash, a leading dot or a leading dash, or naming no pack,
is refused, exit 2. With `--dry-run` nothing is copied. A pack is a start: every row is the
owner's to change, and a row the pack does not hold is added the same way as any other.

### 3.5d `icm-init.sh`

```
usage: icm-init.sh [--pack NAME] [--archetype quick|full|wiki] [-h|--help] [target-dir]
```

One command from an empty folder to a checked workspace. It holds no logic of its own: it runs
`icm-business.sh` when `--pack` is given or the target holds a `BUSINESS.md`, then
`icm-plan.sh --quiet`, then `icm-apply.sh`, then `icm-check.sh`, and every write is made by the
script that owns it. A target that does not exist is created. When the plan exits 1 it stops
before the apply, writes nothing but the plan, and names `.icm/plan.txt`: a live project is a
decision. Exit 0 installed and the check is clean, 1 the plan or the check is waiting on the
user, 2 a usage error, a target that is not a directory, or a step that refused.

### 3.6 `icm-loop.sh`

```
usage: icm-loop.sh [--index] [--starve] [--block] [--consolidate] [--replay] [--synthesise] [--today YYYY-MM-DD] [-h|--help] [target-dir]
```

The librarian. It counts, it never judges, and it is the half of the weekly cron that needs no
model. **These are the flag names. `--index`, `--starve`, `--block`, `--consolidate`,
`--replay`, `--synthesise`, `--today`. KEEP all seven.** One mode flag per invocation; two is a usage error, exit 2. No mode flag means
`--index`.

| Flag | Meaning |
|---|---|
| `--index` | Read `log.ledger` and every close file under `log.closes`, walk the tree for `skills/*/SKILL.md`, `_config/*.md` and every non-root `CONTEXT.md`, write `log.skill_index`, print it. One of the two modes that write, and it writes that one file, atomically. |
| `--starve` | Print the starvation check for the `loop.starve_days` window and stop. Writes nothing. |
| `--block` | Print `icm_body_session_close` between `<!-- ICM-LOOP:START -->` and `<!-- ICM-LOOP:END -->` and stop. Needs no target. The only way the block leaves the toolkit. |
| `--consolidate` | Read every article under `wiki/` but `index.md` and `log.md`, and the record. Print one forge proposal block for each pair of table rows whose cells before the last match, case folded, and whose last cells differ, and one for each `Status: Outdated` block with no `Superseded by` line. A header row is not a fact, and a section holding an `Outdated` or `Disputed` block is retired and its rows are skipped. Then print the roll up: one count row for each month whose newest line is older than `loop.archive_days`. Ids continue from the highest `FP-` id of that day in `log.forge_proposals`. Every evidence line is quoted with its path and line number. Writes nothing. |
| `--replay` | Walk the record a day at a time and print one count row per day. A break, each printed as `FAIL`: a date that is not a calendar date, a line dated after today, a `Miss` line without six columns or with a sev other than 1, 2 or 3, a `Use` line without seven columns or with an outcome other than `ok`, `rework` or `abandoned`, a `Patched` line without four columns, and a `SCORECARD.md` row whose As of date has no line in the record that day. A ledger line dated before the line above it is printed as `warn` and is not a break, because it cannot be fixed without rewriting the record. Writes nothing. |
| `--synthesise` | Read the record, `STATE.md` and `wiki/index.md` when it is there, and write `log.synthesis`, atomically: a derived page of at most `loop.synthesis_max_lines` lines. Its third line starts `DERIVED`, names its sources and the record it was built from as a line count and a newest date. Sections, in order: Where things stand, What is owed, What keeps going wrong (paths holding two or more `Miss` lines), What the business actually uses (the three paths with the most `Use` lines), First move, STATE CHECK. Every line quotes a line it read with its path and line number; it states no fact of its own and is never evidence. STATE CHECK marks every In Flight and Next Action line of `STATE.md` `HELD` or `STALE`. `STALE` has three causes: a version the line names is a tag under the nearest `.git` at or above the workspace, read off disk with no git binary; a thing the line names by a word and a number was last seen in the record on a line, or on a `Use` line under a task line of the same date, that holds a word from `loop.closed_words`; the `Updated` date is older than the newest record line. `HELD` means the record does not contradict the line, not that it proves it. A `STALE` line makes First move the rewrite of `STATE.md`. Refuses, exit 2, with no `STATE.md`, and when the file at `log.synthesis` exists without a `DERIVED` line, because then a person wrote it. `--synthesize` is the same flag. |
| `--today DATE` | Count windows back from `DATE`. For tests and replays. Refused unless it is a calendar date. |

Exit: 0 clean. 1 at least one index row carries a verdict other than `ok` or `unlogged`, the
window is starved, `--consolidate` printed a proposal, `--replay` found a break, or `--synthesise` marked a line `STALE`. 2 refused: no ledger at `log.ledger`, bad target, usage error, a glob entry in
`icm.defaults.json` outside its alphabet, a path key in `icm.defaults.json` that leaves the
workspace or runs through a symlinked folder, an index path under a `never_write` entry, an
`icm.defaults.json` it cannot read or that is not valid JSON, a `log.closes` that is empty,
absolute or steps out of the workspace.

**The line shapes it reads** are the ones `skills/icm-log/SKILL.md` and out-of-the-loop's
`references/ledger.md` define. It selects on the literal in column two: `Miss`, `Use`,
`Patched`. Any other line whose column one is a date counts as work done. It never redefines a
shape and a line in a private shape is silently not counted, which is the enforcement.

**The closes folder.** `log.closes` names a folder of close files. A close file is a regular
file under it whose name starts with a date, `YYYY-MM-DD-<who>-<what>.md`, holding the same
line shapes and any prose beside them. `--index` and `--starve` read the ledger first, then
every close file in name order, as one record, and the index says how many it read. A file
whose name does not start with a date is not read, a link is never followed, and no mode
writes to the folder. It exists for a workspace more than one agent writes to through pull
requests: two pull requests that append to one ledger file both change its last line and the
second one conflicts, and two that each add their own file never touch the same path. A
workspace with no such folder reads exactly as it did before.

**The verdict words. This is the complete list. There are no others.** `revert`, `rewrite`, `hole`,
`ghost`, `uncovered`, `archive`, `check-write-back`, `unlogged`, `ok`. Each is a count over the
ledger against a threshold in the `loop` section of `icm.defaults.json`, and the index it
writes states the count next to the word. Prose never restates the thresholds as literals.

**What it never does.** Read `_log/FORGE-PROPOSALS.md`. Write a proposal. Write to the ledger.
Touch `_config/`, a job card, a skill, or any file other than `log.skill_index`. Move its own
thresholds.

---

## 4. The plan artifact

**One name. `<target>/.icm/plan.txt`.**

**DELETE, everywhere, with no replacement:** `.icm/plan.md`, `.icm/plan.tsv`, `.icm/plan`,
`.icm/applied-<timestamp>.tsv`. No script writes any of them and none will.

There is no separate human-readable plan file. The human-readable diff is the script's stdout.
A skill that wants to show a user the plan shows them the stdout it just captured.

### 4.1 Format

Tab separated. Five columns. A tab is forbidden inside any field.

```
# icm plan
# toolkit: <toolkit name> <version>
# defaults: <absolute path to icm.defaults.json>
# target: <absolute path>
# archetype: quick|full|wiki
# generated: <UTC, YYYY-MM-DDTHH:MM:SSZ>
# format: STATUS<TAB>ROLE<TAB>RELPATH<TAB>CANDIDATE-SHA<TAB>REASON
```

Rows follow. A line whose first field starts with `#` is a comment. A blank line is ignored.

| Column | Values |
|---|---|
| `STATUS` | `CREATE`, `ADOPT`, `COLLIDE`, `SKIP`, `REFUSE`, `SURVEY` |
| `ROLE` | `create`, `adopt`, or `-` for a `SURVEY` row |
| `RELPATH` | Path relative to the target. May contain spaces. A folder ends with `/`. |
| `CANDIDATE-SHA` | Fingerprint of the body apply would write, or `-` where there is none |
| `REASON` | Non-empty. Never `-`. See section 6.2. |

Tab separation is not cosmetic. Space separation cannot carry a reason column and cannot carry
a folder named `01 - research notes/`, and the toolkit's headline case is exactly the tree that
has both.

**BUILD.** Readers set the separator once and read five fields:

```sh
ICM_TAB=$(printf '\t')
while IFS="$ICM_TAB" read -r P_STATUS P_ROLE P_RP P_SHA P_REASON; do
```

**DELETE.** The claim that the format is `ACTION<TAB>TARGET<TAB>SOURCE<TAB>NOTE`. There is no
`SOURCE` column, because after section 9 there is no source other than the built-in body.

---

## 5. The apply manifest, backup and lock

**One name. `<target>/.icm/backup/<STAMP>/manifest.txt`.**

### 5.1 Layout

```
<target>/.icm/
  plan.txt                          the plan, one file, section 4
  lock/                             held for the duration of an apply run
  proposed/<relpath>                a parked collision candidate
  proposed/<relpath>.diff           the unified diff against your file
  backup/<STAMP>/manifest.txt       what this run did
  backup/<STAMP>/COMPLETE           written only after the last row is durable
  backup/<STAMP>/ROLLED-BACK        written when a rollback finishes with nothing left alone
  backup/<STAMP>/files/<relpath>    the pre-image of every file this run modified
```

### 5.2 STAMP

**BUILD.** `STAMP` is `<UTC %Y%m%dT%H%M%SZ>-<pid>`. A whole-second stamp is not unique: two
applies in the same second share one backup directory, and the second run stores the first
run's output as the "pre-image", producing a manifest row whose pre and post hashes are equal.
Rollback then passes every integrity gate, restores the toolkit's own output, and prints
`result: clean` while the user's original bytes exist nowhere.

**BUILD.** Apply refuses if `.icm/backup/$STAMP` already exists. It never merges into one.

### 5.3 The lock

**BUILD.** Apply takes `mkdir "$TARGET/.icm/lock"` as a mutex immediately after the plan-target
check and before `STAMP` is taken, which is before pass 1. A mutex scoped to pass 2 does not
close the race, because pass 2 dispatches on pass 1's verdicts and never re-checks the disk;
the race is between one run's pass 1 and another run's pass 2.

- `mkdir` alone is not the mutex. A `mkdir` that checks for the folder and then creates it
  reports success to both runs of a race, and uutils coreutils 0.10.0, the userland on Ubuntu
  26.04, does: two bare `mkdir` calls on one path both exited 0 in 681 of 2000 races on a hosted
  runner. So after `mkdir` succeeds the run claims the lock by creating the `pid` file with
  noclobber on, `( set -C; ... > "$TARGET/.icm/lock/pid" )`. The shell opens that file with
  `O_EXCL` itself, no utility is asked, and exactly one run gets it.
- If the lock exists, or the claim is lost, exit 2 with `FAIL another apply is running in this
  target`. A run that lost the claim releases nothing: the lock is the winner's.
- The lock directory holds a `pid` file with the pid and the UTC start time.
- Release it in the existing trap, not a second bare `trap`, which would replace the cleanup
  handler and leak the work directory:
  `trap 'rmdir "$TARGET/.icm/lock" 2>/dev/null; icm_cleanup' EXIT INT TERM`
- **BUILD.** `--force-unlock` on apply removes a stale lock and says whose pid it was. Without
  it, a killed CI job bricks every future apply.

### 5.4 Signals

**BUILD.** `trap 'icm_cleanup' INT TERM` does not stop the script. A POSIX trap handler that
does not exit returns to the script, so Ctrl-C deletes the work directory and apply keeps
running into a loop iteration whose candidate body has been removed underneath it. Use:

```sh
trap 'icm_cleanup' EXIT
trap 'icm_cleanup; exit 130' INT
trap 'icm_cleanup; exit 143' TERM
```

### 5.5 Manifest format

Tab separated. Five columns. Written durably as the run proceeds, never assembled in the
temporary directory and copied at the end.

```
# icm apply manifest
# stamp: <STAMP>
# applied: <UTC ISO>
# target: <absolute path>
# toolkit: <toolkit name> <version>
# sha-mode: shasum|sha256sum|degraded
# format: ACTION<TAB>RELPATH<TAB>PRE-SHA<TAB>POST-SHA<TAB>MODE
```

| ACTION | Meaning |
|---|---|
| `MKDIR` | This run created this directory. `PRE-SHA`, `POST-SHA`, `MODE` are `-`. |
| `CREATED` | This run wrote a file where nothing existed. `PRE-SHA` is `-`. |
| `MODIFIED` | This run rewrote the managed block of an existing file. The pre-image is under `files/`. |
| `PARKED` | This run wrote a candidate and its diff into `proposed/`. Your file was not touched. |
| `SKIPPED` | Already identical. Nothing happened. |

The manifest action words are deliberately different from the plan disposition words. A plan
row says what apply intends. A manifest row says what apply did. Reusing `COLLIDE` for both
was one of the ways the three programs blurred together.

**BUILD: durability.** Create `backup/$STAMP/manifest.txt` with its header before the write
loop. Append each row immediately after the write it describes. Write `backup/$STAMP/COMPLETE`
after the last row. Delete the temporary-manifest path entirely. Today the manifest is copied
into place only after the loop, so any error, Ctrl-C or full disk destroys the only index that
makes the pre-images reachable, and rollback then reports `every recorded run is already rolled
back / result: clean` while every change is still on disk.

**BUILD: rollback reads COMPLETE.** A run directory with a manifest and no `COMPLETE` is an
interrupted run. Rollback replays it and says so. It is never treated as a run that does not
exist.

**BUILD: MODE.** Record the destination's mode. `icm_atomic_write` writes a fresh temp file
under the caller's umask and renames over the destination, so a mode 600 file is silently
widened to 644 and a mode 444 file is rewritten without a word. Capture the existing mode
before the write, `chmod` the temp file to it before the rename, record it, and have rollback
restore it.

**BUILD: no clobber.** Refuse when `backup/$STAMP/files/$RELPATH` already exists. A duplicated
`ADOPT` row in a hand-edited plan currently overwrites the true pre-image with the post-apply
file.

**BUILD: reject duplicate paths.** Before pass 2, refuse a plan that names the same `RELPATH`
twice: `FAIL the plan lists the same path twice: <path>`, exit 2.

**BUILD: rollback refuses PRE == POST.** A `MODIFIED` row whose pre and post hashes are equal
can never be produced by a correct single run. Refuse it, do not restore from it. This is the
highest-value single guard in this section and it is unconditionally safe: `icm_classify`
returns `SKIP` whenever the candidate equals the file, so `ADOPT` is only reachable when the
content differs.

**BUILD: rollback aborts on the first FAIL for a path.** It must not go on to process a later
row for the same path. A manifest with two rows for one path is corrupt.

**BUILD: prune only what you made.** Rollback removes a directory only when a `MKDIR` row names
it, in reverse order. Delete the blind parent `rmdir`, which currently deletes a user's own
pre-existing empty `wiki/`, `raw/` or `output/` and reports `result: clean`.

---

## 6. The disposition vocabulary

**Five words. There are no others.**

`CREATE` `ADOPT` `COLLIDE` `SKIP` `REFUSE`

`SURVEY` is a sixth `STATUS` value in the plan file. It is **not** a disposition. It carries
the tree walk's findings, apply ignores it entirely, and it never causes a write. It is
defined in section 11.

**DELETE `PRESENT` from every file in the repo.** It appears in `docs/retrofit.md` and
`docs/deck-boards.md` and in no script. The word for "the file exists and already does the job"
is `ADOPT` when the toolkit owns a block inside it, and `SKIP` when the file already holds
exactly what apply would write.

### 6.1 What each word means

| Word | Condition | What apply does |
|---|---|---|
| `CREATE` | Nothing exists at the path. Not a file, not a directory, not a symlink, not a broken symlink. | Writes the whole file. Records a `CREATED` row and a `MKDIR` row for each directory it had to make. |
| `ADOPT` | The path is a regular file, its role is `adopt`, it carries a well-formed managed block or none, and its content differs from the candidate. | Backs up the pre-image, then rewrites **only** the text between the markers. Records `MODIFIED`. |
| `COLLIDE` | The path exists and apply must not write it. See the four sub-cases below. | Writes the candidate to `.icm/proposed/<relpath>` and a unified diff to `.icm/proposed/<relpath>.diff`. Your file is not read-modify-written, not renamed, not moved. Records `PARKED`. |
| `SKIP` | The path already holds exactly what apply would write, byte for byte. | Nothing. Records `SKIPPED`. |
| `REFUSE` | The path matches a `never_write` glob from `icm.defaults.json`, or resolves outside the target. | Nothing at all. No candidate, no proposal, no diff, no suggestion of how it could be done. |

`SKIP` means **already installed and identical**. It has never meant "excluded folder" and it
never will. An excluded folder is never a candidate, so it can never be a `SKIP` row.

**DELETE.** `docs/retrofit.md`'s `SKIP node_modules/ excluded glob`, `SKIP dist/`, `SKIP .git/`
and `SKIP assets/ no candidate files` example rows, and
`skills/icm-retrofit/SKILL.md`'s definition of `SKIP` as "Excluded folder, a `never_write` glob,
an empty or asset-only folder, or a target whose content already matches".

### 6.2 The four COLLIDE sub-cases

**BUILD.** `icm_classify` must return `COLLIDE` for all four. Today only the first is handled.

1. **Different content, create role.** The path is a regular file, its role is `create`, and it
   differs from the candidate. This ships correctly today.
2. **Not a regular file.** Anything at a managed path that is a symlink, a directory, a FIFO, a
   socket or a device. The guard must sit **ahead of** the create test and ahead of the adopt
   test, and it must test `-L` in its own right, because `-e` is false for a dangling symlink:

   ```sh
   if [ -L "$_cl_file" ] || { [ -e "$_cl_file" ] && [ ! -f "$_cl_file" ]; }; then
       printf 'COLLIDE\n'
       return 0
   fi
   ```

   Without this a broken symlink is classified `CREATE`, replaced with no backup at all, and
   then deleted outright by rollback. A live symlink is converted to a regular file and the
   link is never restored. A directory or a FIFO at a managed path aborts apply part way
   through, and a FIFO blocks forever.
3. **Malformed managed block.** An adopt-role file whose marker set is not exactly one
   `<!-- icm:begin -->` followed by exactly one `<!-- icm:end -->`, both outside any code
   fence. Count the markers before splicing. `icm_splice` starts skipping at the begin marker
   and only stops at the end marker, so a missing end marker silently deletes the rest of the
   user's file, and a lone end marker in prose is silently deleted.
4. **Existing rule book.** Any `_config/*.md` that already exists is a `COLLIDE`, always, even
   when it looks stale. Rule books are the human's pen.

**BUILD: containment.** Before every write, resolve the destination's parent physically and
refuse unless it is the target or below it:

```sh
_dest_dir=$(cd "$(dirname "$DEST")" 2>/dev/null && pwd -P) || _dest_dir=""
```

The current guard is textual only (`case "$P_RP" in /*|*..*)`), so a managed folder that is a
symlink to a shared docs tree makes apply write outside the target while the plan names the
path as `wiki/index.md`. Refuse a managed directory that is a symlink and report it as a
`REFUSE` row in the plan, so the operator sees it before apply.

### 6.3 The REASON column is mandatory

Every plan row carries a non-empty reason. This is the whole point of the diff. Today plan
prints `awk '{ print "  " $3 }'` and a user facing a collision is shown one bare filename and
must work out unaided why their file collided and what to do about it.

Reason strings are short, lowercase, and start with a fixed prefix so they can be tested.

| Prefix | Used for | Example |
|---|---|---|
| `layer 0` … `layer 4b` | An install path, naming its layer | `layer 3 rule book, absent` |
| `adapter` | `CLAUDE.md` and friends | `adapter, icm block will be appended` |
| `gitignore` | `.gitignore` | `gitignore, icm block will be appended` |
| `exists and differs` | Collide case 1 | `exists and differs, candidate parked` |
| `not a regular file` | Collide case 2 | `not a regular file (symlink), candidate parked` |
| `malformed icm block` | Collide case 3 | `malformed icm block (no end marker), candidate parked` |
| `rule book exists` | Collide case 4 | `rule book exists, candidate parked` |
| `identical` | Skip | `identical, nothing to do` |
| `never_write` | Refuse | `never_write glob in icm.defaults.json` |
| `outside target` | Refuse | `outside target after resolving symlinks` |
| `survey` | Survey rows | `survey: 34 files, no job card, numeric prefix` |

**BUILD.** Plan's report prints the reason on the same line as the path, and prints one line
under the `COLLIDE` section naming the command that resolves it:

```
COLLIDE - apply parks a candidate and touches nothing
  IDENTITY.md                       exists and differs, candidate parked
  _config/voice.md                  rule book exists, candidate parked
note diff each one with: diff -u <path> .icm/proposed/<path>
note or read the prepared diff at: .icm/proposed/<path>.diff
```

**BUILD: the diff file.** `skills/icm-retrofit/SKILL.md` already tells the model to announce
`.icm/proposed/<relpath>.diff` to the user. It has never been written. Write it in apply's
collide branch. `diff` exits 1 on a difference, so guard it under `set -e`:

```sh
diff -u "$DEST" "$PROPOSED/$P_RP" > "$PROPOSED/$P_RP.diff" 2>/dev/null || true
```

Rollback's collide branch removes the `.diff` alongside the candidate.

---

## 7. The managed path set and archetypes

**BUILD.** `icm_manifest` takes an archetype and emits the rows for it. Installing an empty
knowledge-base scaffold into every project, including a project that will never compile
knowledge, is the fastest way to convince a first-time user the tool did not read their
project.

The archetype names match `skills/icm-scaffold/SKILL.md` exactly. There are three.

| Path | Role | quick | full | wiki |
|---|---|---|---|---|
| `IDENTITY.md` | create | yes | yes | yes |
| `CONTEXT.md` | create | yes | yes | yes |
| `STATE.md` | create | yes | yes | yes |
| `GOAL.md` | create | yes | yes | yes |
| `AGENTS.md` | create | yes | yes | yes |
| `GEMINI.md` | create | yes | yes | yes |
| `.cursorrules` | create | yes | yes | yes |
| `.github/copilot-instructions.md` | create | yes | yes | yes |
| `_config/conventions.md` | create | yes | yes | yes |
| `_config/glossary.md` | create | yes | yes | yes |
| `_config/voice.md` | create | yes | yes | yes |
| `_config/style.md` | create | yes | yes | yes |
| `_log/LOOP-LEDGER.md` | create | yes | yes | yes |
| `_log/FORGE-PROPOSALS.md` | create | yes | yes | yes |
| `CLAUDE.md` | adopt | yes | yes | yes |
| `.gitignore` | adopt | yes | yes | yes |
| `output/CONTEXT.md` | create | no | yes | yes |
| `raw/CONTEXT.md` | create | no | no | yes |
| `raw/incoming/.gitkeep` | create | no | no | yes |
| `wiki/index.md` | create | no | no | yes |
| `wiki/log.md` | create | no | no | yes |
| `_config/grounding.md` | create | no | no | yes |

Numbered stage folders are **not** an install row. They are created by `/icm-stage <stage-name>`.

**BUILD.** The root `CONTEXT.md` routing table contains only rows whose destination exists in
the chosen archetype. A routing table that points at `raw/CONTEXT.md` in a `quick` install is a
route-check failure on a tree the toolkit generated seconds earlier.

**DELETE.** `README.md`'s "What lands in your project" block is wrong twice: it omits `output/`
and it promises a `01_.../` stage folder that never appears. Rewrite it against this table and
mark stage folders as "only via `/icm-stage <stage-name>`".

---

## 8. Rule book filenames

**Five names. There are no others.** `templates/config/` and the built-in bodies currently
install disjoint sets, and the two names the scripts install
(`_config/writing-rules.md`, `_config/grounding-rules.md`) appear in zero markdown files
anywhere in the repo.

| Canonical path | Archetype | Binds |
|---|---|---|
| `_config/conventions.md` | all | naming, folder shapes, layer discipline |
| `_config/glossary.md` | all | this project's terms and the one meaning each carries |
| `_config/voice.md` | all | audience, tone, vocabulary, evidence standard |
| `_config/style.md` | all | formatting mechanics: headings, tables, links, dates, numbers |
| `_config/grounding.md` | wiki | anything written into `wiki/`; the grounding invariant applied |

**Decision and rationale.** The four-name set wins over the two-name set because it is the set
the entire documentation surface already teaches: `spec/layers.md`, `spec/CONVENTIONS.md`,
`skills/icm-scaffold/SKILL.md`, `skills/icm-stage/SKILL.md`, `skills/icm-log/SKILL.md`,
`skills/icm-forge/SKILL.md` and `interview-templates/config/`. `_config/voice.md` is the worked
example in six places. Renaming the docs to match two shell functions would be renaming the
teaching to match the implementation, which is backwards. `grounding.md` is added as a fifth
because the grounding rule book is real content the wiki archetype needs and folding it into
`conventions.md` would bury the one invariant the toolkit is built on.

**BUILD.** Write five `icm_body_*` functions and five `icm_render` case arms:
`icm_body_conventions`, `icm_body_glossary`, `icm_body_voice`, `icm_body_style`,
`icm_body_grounding`.

**BUILD.** Migrate the existing prose rather than throwing it away:

| Existing body | Section | Goes to |
|---|---|---|
| `icm_body_writing_rules` | Voice | `_config/voice.md` |
| `icm_body_writing_rules` | Structure | `_config/style.md` |
| `icm_body_writing_rules` | Honesty | `_config/voice.md`, except rule 14 which goes to `_config/conventions.md` |
| `icm_body_grounding_rules` | all | `_config/grounding.md` |

`_config/conventions.md` and `_config/glossary.md` are new bodies. Seed their prose from
`interview-templates/config/conventions.md.tmpl` and
`interview-templates/config/glossary.md.tmpl`, with every double-brace placeholder replaced by
a workspace-neutral sentence. A body must never carry a placeholder.

**DELETE `_config/article-template.md`** from `skills/icm-scaffold/SKILL.md`. It is a sixth
name, it puts the word "template" inside `_config/`, and the article shape belongs in
`interview-templates/wiki/article.md.tmpl` for the interview and in `_config/grounding.md`'s
"Article shape" section for the workspace.

**BUILD: settle the "no script writes to `_config/`" contradiction.** `spec/layers.md` and
`spec/CONVENTIONS.md` both say no script writes to `_config/`, while the install manifest
creates files there. Both files adopt this exact wording:

> A script may create a rule book that does not exist, once, as part of an install. No script
> and no agent ever edits a rule book that exists. An existing rule book is always a `COLLIDE`:
> the toolkit's version goes to `.icm/proposed/` and a human decides.

---

## 9. Template policy

**Decision: adopt REC-UNIFY. The built-in shell bodies in `scripts/icm_lib.sh` are the single
source of truth for every byte any script writes. The template directory is demoted to
interview reference, renamed, and never read by any script.**

### 9.1 What is deleted

**DELETE.** `icm_template_for` in `scripts/icm_lib.sh`, in full.

**DELETE.** The template branch of `icm_render`. `icm_render` becomes a pure `case` dispatch
over the managed relpaths, with the existing `*) icm_die "no renderer for $1"` arm kept as the
closed-set guard.

**DELETE.** The three template assertions and the synthetic fixture in `tests/run-tests.sh`.

This is behaviour-preserving. Applying with the template directory present and with it deleted
produces byte-identical workspaces today, because the lookup is blind to the `.tmpl` suffix and
every shipped template carries it, so the branch has never fired once in any shipped
configuration.

### 9.2 What is renamed

**BUILD.** `templates/` becomes `interview-templates/`.

The rename is the point. A directory called `templates/` sitting next to a renderer invites
exactly the precedence mechanism that produced this defect class, and a code comment saying
"scripts do not read this" is a comment nobody opens. The name now states the contract. Update
`IDENTITY.md`'s workspace map, `CONTEXT.md`'s routing row, `spec/placeholder-syntax.md`,
`skills/icm-scaffold/SKILL.md`, `skills/icm-context/SKILL.md`, `skills/icm-stage/SKILL.md`,
and `skills/icm-wiki/SKILL.md`. No script names the folder: the checker skips it through the
skip list in `icm.defaults.json`, and the template demotion test in section 13 holds that.

`interview-templates/` holds material a skill fills in **in conversation with a human** and
then writes into the workspace itself. It carries `{{SCREAMING_SNAKE}}` onboarding
placeholders, single-brace model-fill instructions, and leading HTML authoring comments. None
of that is safe for a script to stamp out, and no script will be able to.

### 9.3 Why this kills TPL-1

TPL-1 is an empty or truncated template winning the precedence contest and shipping a
zero-byte file that plan, apply and check all call clean. With no precedence contest there is
no winner. The only body any script can write is a heredoc compiled into `icm_lib.sh`, which
cannot be empty without the file failing `sh -n`.

**BUILD: belt and braces anyway.** `icm_render` validates before it emits. It refuses, with
exit 2 and a `FAIL` line naming the relpath, when the rendered body:

- is empty, or
- contains a double-brace placeholder, or
- is missing any section listed for its kind under `required_sections` in
  `icm.defaults.json`.

**BUILD.** Add `required_sections` entries for the managed files that have none today, so the
third test has something to check on more than three files. Without an entry, an eighteen-byte
body passes every gate. The files needing entries are `wiki/index.md`, `wiki/log.md`,
`_log/LOOP-LEDGER.md`, `_log/FORGE-PROPOSALS.md`, and each of the five rule books. The section
names go in `icm.defaults.json`; do not restate them here.

### 9.4 Why this kills the "two sources" class entirely

The class is "the same fact is authoritative in two files". After this change:

- One renderer, one body per managed path, compiled into one file.
- The interview directory is a different kind of artifact with a different consumer, a
  different name, and no code path connecting it to a script.
- The single-brace hole, the `templates/log/` directory that never existed, the unreadable
  template that aborted plan with a bare awk error, and the never-firing `_config/*` lookup
  branch all disappear with the mechanism rather than needing four separate fixes.

**BUILD: two closure tests**, which are the durable part:

1. No file under `scripts/` mentions `interview-templates`. This makes the demotion
   self-enforcing.
2. Every routing target emitted by `icm_body_context_root` for a given archetype appears as a
   `RELPATH` in that archetype's manifest, or exists on disk. This is the real agreement check:
   it does not compare two sources, it asserts the one remaining source is internally closed.

### 9.5 What the skills may say

**DELETE.** `skills/icm-retrofit/SKILL.md`'s `CREATE` row saying apply "Writes the file from
`templates/`". It writes from the built-in body. Say so.

**DELETE.** `docs/retrofit.md`'s example row `CREATE _config/voice.md layer 3 rule book, from
template`.

**BUILD.** `skills/icm-scaffold/SKILL.md`'s rule "Every emitted file comes from a template. If
a template file is missing, stop and say which one. Do not improvise a body." stays true, and
is now unambiguous, because scaffold is an interview: it fills
`interview-templates/` by hand and writes the result. It no longer contradicts a renderer that
falls back silently, because that renderer no longer exists.

---

## 10. What "never overwrites" means

The current wording is false and it is the promise the whole toolkit is sold on. Apply modifies
`CLAUDE.md` and `.gitignore` in place and reports `modified 2`.

### 10.1 The mandated wording

This paragraph, or a faithful shortening of it, is the only form the promise may take. It goes
in `README.md`, `docs/retrofit.md`, `skills/icm-retrofit/SKILL.md` and
`skills/icm-scaffold/SKILL.md`.

> Nothing you wrote is ever deleted or rewritten. Most managed paths are only written when
> nothing exists there. Two of them, `CLAUDE.md` and `.gitignore`, are edited in place, and
> only between `<!-- icm:begin -->` and `<!-- icm:end -->`. Every byte outside those markers is
> unchanged, and the pre-image is copied to `.icm/backup/<stamp>/files/` before the edit.
> Anything else that already exists is a collision: the toolkit's version goes to
> `.icm/proposed/` with a diff beside it, and your file is not touched.

The one-line form, for a table cell or a bullet:

> Your files are never rewritten. `CLAUDE.md` and `.gitignore` get a marked block appended,
> backed up first. Everything else that exists is parked in `.icm/proposed/` for you.

### 10.2 Banned sentences

These must not appear anywhere in the repo. Each is false.

- "Never overwrites a file."
- "it never overwrites a file you wrote"
- "apply only creates files that did not exist"
- "Since `apply` only creates files that did not exist, the backup is usually small."
- "In normal operation this backup is empty, because apply only creates."
- "An existing file is never modified and never replaced."
- "ADOPT ... Nothing. The file is registered in the routing and left exactly as it is."
- "Leaves every ADOPT and SKIP row alone."
- "The backup holds a copy of every file the plan touches in any way, plus the plan itself."

### 10.3 The plan section header

**BUILD.** Rename the plan's `ADOPT` section header so the diff cannot be misread as a no-op.
"Adopt" is a passive word and the skill uses it for "left exactly as it is".

```
ADOPT - your file is kept, apply appends a marked icm block and backs up the original first
```

### 10.4 The backup's real contents

**BUILD.** State it accurately wherever it is described: the backup holds the pre-image of
every `MODIFIED` row, plus `manifest.txt`, plus `COMPLETE`. `CREATED` rows get no pre-image,
because there was nothing there. The plan is not copied into the backup.

---

## 11. The TRANSFER contract

This resolves blockers F3 and `plan-does-not-walk-the-tree`.

### 11.1 What is true today and what is false

Plan iterates a fixed twelve-row manifest and classifies each row. It does walk and prune the
tree, but only as a side effect of building the workspace map inside `IDENTITY.md`. It scores
nothing, proposes nothing, and prints nothing about the user's folders. On a ten-year shared
drive it prints the same rows it prints on an empty directory.

`README.md` and `docs/retrofit.md` are already correct about the workflow: plan, then
`/icm-context`, then `/icm-sync lint`. Do not delete those sections.
`skills/icm-retrofit/SKILL.md` is the file that folds step two into the script and then
misdescribes the script.

### 11.2 The decision

**Plan walks and proposes. Apply installs and nothing more.**

- **BUILD.** Plan performs a real survey walk and emits `SURVEY` rows into `plan.txt` and a
  survey section plus a proposed-mapping table on stdout.
- **KEEP.** Apply executes only the five dispositions. It never writes a job card. There is no
  renderer for `<folder>/CONTEXT.md` and one must not be added, because naming a folder
  honestly is judgment, not classification.
- **KEEP.** Job cards are written by `/icm-context`, from `interview-templates/`, one at a
  time, with a human.

### 11.3 The walk

- Root is the target. Depth is fixed at two: top-level entries and one level of subfolders.
  There is no depth flag.
- Prune every directory whose basename matches an `excluded_globs` entry in
  `icm.defaults.json`.
- Skip directories that the install manifest owns: `_config/`, `_log/`, `raw/`, `wiki/`,
  `output/`, `.icm/`.
- For each surviving directory, record: direct file count, subdirectory count, whether it
  already holds a `CONTEXT.md`, whether its name carries a leading number, and whether it holds
  a child named `output`, `out`, `final`, `exports` or `dist`.

### 11.4 The verdict

Exactly four verdicts. The script assigns them. The model reads them.

| Verdict | Condition |
|---|---|
| `has-card` | The folder already holds a `CONTEXT.md`. |
| `staged` | Warrants a card, and carries a stage signal: a leading number in the name, or an output-like child. |
| `card` | Warrants a card: two or more direct files, no `CONTEXT.md`, not asset-only. |
| `none` | Empty, one file, asset-only, or a vendor drop. |

Asset-only means every direct file's extension is in a fixed asset list held in
`icm.defaults.json` under a new `asset_extensions` key. Do not restate the list in prose.

The verdict is evidence, never a conclusion. `staged` means the folder looks like a pipeline
stage. It does not mean it is one. Numbers in folder names are a signal, not a fact, and a set
of date-ordered folders under one parent is usually runs rather than stages.

### 11.5 The SURVEY row

```
SURVEY<TAB>-<TAB><relpath>/<TAB>-<TAB>survey: <verdict>; files=<n> subfolders=<n> stage-signal=<yes|no>
```

Apply ignores every `SURVEY` row. **BUILD.** Apply counts them and prints one line:
`note the plan also carries <n> survey row(s). apply does not act on them; run /icm-context.`

### 11.6 The proposed mapping table

**BUILD.** Plan prints this from the survey rows. It is real output, not an invented example.

```
SURVEY - folders in your tree, and whether they look like they want a job card

| Folder                | Verdict  | Files | Stage signal | Suggested next step |
|-----------------------|----------|-------|--------------|---------------------|
| 01 - research notes/  | staged   | 34    | yes          | /icm-context one "01 - research notes" |
| drafts/               | card     | 12    | no           | /icm-context one drafts |
| FINAL FINAL v3/       | card     | 6     | no           | /icm-context one "FINAL FINAL v3" |
| misc/                 | none     | 41    | no           | needs classification, ask the user |
| assets/               | none     | 210   | no           | asset-only, nothing to route |

note nothing above is written by apply. job cards are written one at a time with /icm-context.
```

Three rules govern the model's use of this table, and they stay in
`skills/icm-retrofit/SKILL.md` where they belong, attributed to the model rather than to the
script.

1. **Nothing moves by default.** The default action is a job card in place. The folder keeps
   its name, its path and its history. The tree stops being messy because it becomes legible,
   not because it was rearranged.
2. **Moving is opt-in, per row, and needs its own yes** after the plan is already approved.
   Check the working tree is clean under version control first, and say plainly that moving
   files rewrites paths other things may point at.
3. **Unclear stays unclear.** A folder the survey called `none` and you cannot classify is
   listed as "needs classification". Ask. Never guess it into a stage.

### 11.7 What must be deleted from the retrofit skill

**DELETE** from `skills/icm-retrofit/SKILL.md`: every sentence attributing the walk, the
scoring, the mapping table or the job cards to `scripts/icm-plan.sh` writing them. After this
change the script does walk and does score, so those sentences become true only if they say
the script **reports** and the model **decides**. Rewrite, do not just re-point.

**DELETE** the `CREATE stages/02-compile/CONTEXT.md` example row. No renderer can produce it.

**DELETE** "what a messy-tree retrofit produces" as a description of apply's output. Attribute
each item to the step that produces it: the map to apply, the job cards to `/icm-context`, the
needs-classification list to the survey.

---

## 12. Settled ambiguities

Short rulings on facts that two files currently claim differently.

| Question | Ruling |
|---|---|
| How is a character counted for a budget? | `wc -c`. It is byte exact and locale independent. `spec/budgets.md` and `spec/authority-model.md` already say so. **BUILD:** change `icm_chars` from `wc -m` to `wc -c` and delete the code comment claiming `wc -m` is the conservative direction. In a UTF-8 locale it is the permissive one, and every generated `IDENTITY.md` contains multibyte box-drawing characters. |
| Where does the exclusion list come from at runtime? | `icm.defaults.json`, keys `excluded_globs` and `never_write`. `spec/excluded-folders.md` is the human rendering of those keys. **DELETE** every claim that a script reads `spec/excluded-folders.md`; no script does. |
| Does `never_write` match at any depth? | Yes. **BUILD:** `icm_never_write_hit` walks each component of the candidate and tests it with `case "$_wh_c" in $_wh_g)`, so an entry is a pattern at any depth. It reads the entries one per line from the JSON, never with `for x in $(...)`. `icm_never_write_ok` is true when it prints nothing. It matched only the first component once, so `docs/sub/node_modules/x.md` passed. |
| Does any script auto-apply a lint finding? | No. There is no `icm-sync.sh` and there will not be one. **BUILD:** rename `spec/authority-model.md`'s "Auto applied" column to "Applied by", with values `script` and `model, then reported`, and mark every safe-fix row `model, then reported`. Change the four skill headings from "Safe fix, applied without asking" to "Safe fix, applied by you, then reported". An unwatched model wearing a script's authority is exactly what that spec warns against. |
| What does `scripts/check_evidence.py` need? | `python3` 3.10 or newer. It is optional. Its own tests are stdlib `unittest`, run with `python3 tests/test_check_evidence.py`. **DELETE** `spec/grounding-invariant.md`'s claim that they need `pytest`. |
| What is the real tool list? | Three tiers, not one flat list. **BUILD** in `README.md` and `BUILD-CONTRACT.md`: (1) always required and POSIX, which must add `basename`, `dirname`, `tr`, `rmdir`, `cmp` and `ls` to the current list; (2) hashing, first found of `shasum` then `sha256sum` then a size-plus-mtime fallback, neither hasher POSIX, and say plainly that the fallback weakens rollback's tamper detection only and not apply's never-overwrite, which is a byte compare; (3) optional and guarded, `git` and `python3`. |
| How many patterns are in `spec/CONVENTIONS.md`? | Twenty-three. **BUILD:** fix `README.md` and `CONTEXT.md`, which both say fifteen. Leave the attribution lines alone; "the fifteen conventions" is correct as an upstream boundary. |
| Does the retrofit walkthrough's drift triage stand? | No. **DELETE** "If it flags drift on a tree that was generated ninety seconds ago, your skip list is wrong." A drift warning on a freshly generated tree is a checker bug, not a skip-list problem, and no amount of editing the skip list clears it. **BUILD:** widen the documented-path capture in `icm-check.sh` while keeping the top-level anchor, using space-only strip patterns and never a bracket expression, which would trip the toolkit's own bashism sweep. |

---

## 13. Conformance

### 13.1 What every document must now agree on

Before any doc, skill or script is called done, these must all be true.

1. Every script invocation in prose is `sh "$ICM_HOME/scripts/<name>.sh"`, preceded by the
   resolution preamble in section 2.
2. The only plan path named anywhere is `.icm/plan.txt`.
3. The only manifest path named anywhere is `.icm/backup/<STAMP>/manifest.txt`.
4. The only disposition words used are `CREATE`, `ADOPT`, `COLLIDE`, `SKIP`, `REFUSE`, plus
   `SURVEY` as a non-disposition row kind.
5. The only rule book filenames used are the five in section 8.
6. The only check ids used are the twelve in section 3.2. Default and `--all` still select only the original eleven.
7. The only flags named per script are the ones in section 3.
8. The only verdict words used for the index are the eight in section 3.6, and the only
   proposal kinds are `edit`, `new`, `archive` and `rewrite`.
9. The never-overwrite promise uses the wording in section 10.1, and none of the banned
   sentences in section 10.2 appear.
10. No prose says a script writes from `templates/`, and no prose says `templates/` exists.
11. The Session Close body exists once, in `icm_body_session_close` in `scripts/icm_lib.sh`.
    Every generated root `CONTEXT.md` carries it under `## Session Close`, `icm-loop.sh --block`
    prints it, and no `.md` or `.tmpl` restates it.

### 13.2 Tests that enforce it

**BUILD** these in `tests/run-tests.sh`. They are what stop the three programs from growing
back.

| Test | Asserts |
|---|---|
| plan artifact name | No `.md`, `.tmpl` or `.sh` file in the repo names `.icm/plan.` followed by anything other than `txt`. |
| manifest path | No file names `.icm/applied-`. |
| disposition vocabulary | Every uppercase status token in `docs/retrofit.md`, `docs/deck-boards.md` and every `SKILL.md` is one of the six in section 6. |
| check ids | Every backticked check id in every `SKILL.md` is accepted by `icm-check.sh --only <id>` with an exit status of 0 or 1, never 2. |
| flag existence | Every `--flag` shown for an icm script in any `.md` file is accepted by that script, tested by running it with `--help` and grepping the usage block. |
| rollback redirect | `icm-apply.sh --rollback` exits 2 and its stderr contains `icm-rollback.sh`. |
| script resolution | Every `SKILL.md` that names a `scripts/icm-` path also contains the `ICM_HOME=` preamble line, byte for byte. |
| no bare invocation | No `.md` file contains `sh scripts/icm-` without a `$ICM_HOME` prefix. |
| template demotion | No file under `scripts/` contains the string `interview-templates`. |
| routing closure | Every routing target in each archetype's generated root `CONTEXT.md` is a `RELPATH` in that archetype's manifest, or exists on disk. |
| rule book agreement | Every `create _config/...` row in every archetype's manifest has an `icm_render` case arm and an `icm_body_*` function. |
| spaces inside the workspace | A fixture containing a folder named `01 - research notes` **inside** the workspace produces zero drift warns, a top-level `notes.txt` is not reported, and no nested tree row is reported as a top-level path. The existing spaces test only puts a space in the fixture root. |
| non-regular files | A dangling symlink, a live symlink, a directory and a FIFO at a managed path each classify `COLLIDE`, leave the inode untouched, produce a manifest, and park a candidate. |
| malformed block | A `CLAUDE.md` missing its end marker classifies `COLLIDE` and loses no lines. |
| never_write depth | `docs/sub/node_modules/x.md` and `a/.git/config` are both refused. |
| byte count | The checker's reported count for a multibyte fixture equals `wc -c`. |
| adapter shape | The adapter that `skills/icm-scaffold/SKILL.md` documents passes `icm-check.sh --adapters`. |
| the loop | A fresh apply installs a ledger with `## Lines` and a `CONTEXT.md` with `## Session Close` that passes `--sections`. A fixture ledger produces the pinned verdict words `hole`, `rewrite`, `uncovered`, `ghost`, `unlogged`, `ok` and `archive`, the index run changes no file but the index, `--starve` exits 1 on work with no misses and 0 otherwise, `--block` prints the same bytes as the installed Session Close, no ledger exits 2, two modes exit 2, a non-date `--today` exits 2. |
| config is data | Three workspace `excluded_globs` entries, two that break out of quoting and one holding `$(...)`, each make check, plan, loop, apply and rollback exit 2 naming the key, and no payload runs. An entry split by an escaped newline and a `never_write` entry outside the alphabet are refused the same way. A wildcard entry still prunes, an entry spelled `-delete` deletes nothing, a target named `build` and an entry `.*` still walk the tree, and no file under `scripts/` calls `eval`. Run from a cwd holding a matching name, the plan survey still drops `.*` and `drafts*` folders, and a `never_write` entry `IDENT?TY.md` refuses `IDENTITY.md`. |
| CI and line endings | `.github/workflows/ci.yml` runs on every push and pull request with a read-only token and three jobs: ubuntu with dash as `sh`, macos with the BSD userland, and ubuntu with every busybox applet first on `PATH`. Each job runs `sh -n`, and `dash -n` where dash exists, on every script and example shell body, then `sh tests/run-tests.sh`, then `python3 tests/test_check_evidence.py` when python3 3.10 or newer exists, then the checker on the repo. The workflow holds no tab. `.gitattributes` holds `* text=auto eol=lf` and `*.pdf binary`, and `git check-attr` reads both back when git exists. Run as root, the two unlistable-target tests are skipped with a note line, never failed, so the harness can reach FAIL 0 as root. |
| defaults merge | A workspace holding the 1.0.0 `icm.defaults.json` verbatim runs every mode of every script with exit 0 or 1, reads `log.skill_index` and `loop.starve_days` from the toolkit, and keeps its own lists whole. A stub toolkit beside it proves the toolkit layer through real scripts: the loop writes the index where the toolkit's newer key says, and the check reports the toolkit's version, never the workspace copy's. A workspace list replaces the toolkit list whole, an empty one included, and the walk follows it. Against a second stub toolkit holding only stub protected keys, a workspace cannot remove a `secrets` or `archive` list entry, cannot add a `checks.warn_first` id, cannot set a scalar under a protected key, and a committed `share.dest` or `who` is ignored with a warn line; against the real toolkit a workspace `checks.warn_first` id is never added. Run as a normal user, an unreadable workspace `icm.defaults.json` exits 2 naming the file. A workspace `icm.defaults.json` that is not valid JSON (a bare word, empty, cut off, text after its last brace, a missing or trailing comma) exits 2 naming the file and the line of its first fault, and so does a toolkit file cut off, with or without a workspace file; valid JSON of every value shape still loads. An `asset_extensions` entry `*` is a word, never a glob on the cwd. Section 3.0 names every key in the four lists in `scripts/icm_lib.sh`. |
| forget and consolidate | A copy of `examples/trade-business` with a second article giving one price a new value: `--consolidate` exits 1, prints a proposal quoting both rows with path and line number, names the article with the older `Updated` date as the one to mark, and every quoted row is found in the file it names. An `Outdated` block with no pointer is a second proposal. No file in the workspace changes. With a Status block in the older section the run exits 0 and prints `none`. Two articles with no `Updated` dates are sent to `Disputed`. A proposals file already holding id 03 for the day makes the next id 04. A month older than `loop.archive_days` is one roll up row and a month inside it is not. The example itself exits 0. |
| industry packs | `--packs` lists every folder under `examples/packs` holding a sheet. Each pack, copied by `--pack` into an empty folder and run through plan and apply, passes the full check with no FAIL. The trades pack holds a procedure for leads, quoting, scheduling, delivery and invoicing; the bakery pack makes no quoting folder. A target with a sheet refuses a pack and keeps its sheet, a name with a slash and an unknown name exit 2, `--dry-run` copies nothing. A link from one built pack into another fails `--links` naming the other workspace, and a link to a loose file outside any workspace does not. |
| skill lint | A skill offering `plan \| ship` with a heading for `plan` alone warns naming `ship`. A skill with no heading after its frontmatter warns. A skill naming its modes in backticks, one of them taking an argument, is clean. Every toolkit skill and every skill in the worked trade example passes with no warn. |
| init | `icm-init.sh --pack trades` on a folder that does not exist creates it, exits 0, ends on a check with no FAIL, and takes well under ten minutes. A second run exits 0. `--archetype wiki` with no sheet installs the wiki index. A folder holding its own `CONTEXT.md` exits 1 before the apply, with no `IDENTITY.md` written and the user's file byte for byte. An unknown pack and an unknown flag exit 2. |
| self running | `--sops` on `examples/trade-business` exits 0 with four procedures that can run, each run sheet naming its trigger, its number with the last reading, and its steps as written. `--replay` on the same example exits 0 counting 18 lines across 9 days with 4 scorecard readings checked, and neither changes a file. A step naming a missing path and an unwritten procedure each exit 1 by name; an unlisted folder exits 2. A scorecard reading with no line that day, a `Use` line with an unknown outcome, a date that is not a day, a `Miss` line with sev 9 and a line dated after today are each a break; a line out of time order is a warn. |
| closes folder | A fixture with a ledger and a `log.closes` folder holding two close files by two agents, a README, a file with no date in its name and a link out of the folder: `--starve` counts both close files in the window, `--index` prints the Closes line, calls the sev 3 miss in a close file a hole on its rule book, never reads the README, the undated name or the link, and leaves the ledger byte identical. A workspace `log.closes` of `../outside` exits 2 naming the key. A workspace with no folder prints no Closes line. |
| path keys confined | A workspace `log.skill_index` of `../outside.md`, `/tmp/x.md` or `a/../../x.md` makes `icm-loop.sh --index`, `icm-check.sh`, `icm-plan.sh`, `icm-apply.sh` and `icm-rollback.sh` exit 2 naming the key, and no file appears beside the workspace or at `/tmp/x.md`. A `log.ledger` of `../ledger.md` makes `--starve` exit 2 before it reads. A value starting with `-`, holding a newline, a space or a `..` part, an empty one, a `<` `>` pair other than `<task>`, a home folder, a new key under `log` and an entry of a list there are each refused at load naming the full key. `<task>` and a deeper relative path still load, and the loop writes the index where a confined key says. A toolkit file with a bad path key is refused naming that file. At use, a committed `_log` that is a symlink and a `log.skill_index` through a symlinked folder each make `--index` exit 2 naming the key with no index written outside, and a `log.skill_index` of `.git/hooks/pre-commit` exits 2 naming the `never_write` entry and leaves the hook byte for byte, while `--starve`, which writes nothing, still runs. `.GIT/hooks/pre-commit` and `.Git/hooks/pre-commit` exit 2 naming `.git` the same way, and a workspace `never_write` entry `Keep*` refuses an index under `keepme`, named as written. A `log.skill_index` whose last part is a symlink to a folder outside, a committed `_log/SKILL-INDEX.md` that is such a symlink, and a last part linking to `.git/hooks` each exit 2 with nothing written where the link points; a `log.skill_index` naming a folder exits 2 with nothing written inside it; a `_log/LOOP-LEDGER.md` that is a symlink makes `--starve` exit 2 before it reads. Section 3.0 names every entry of `ICM_PATH_KEYS` in `scripts/icm_lib.sh`. |

### 13.3 The scaffold adapter rule

**BUILD.** `skills/icm-scaffold/SKILL.md` currently tells the model to copy `IDENTITY.md` into
the adapter file. `icm-check.sh --adapters` fails exactly that shape twice, in a skill whose
frontmatter promises it refuses to report success while the check fails. Rewrite the rule to
match `icm_body_claude_block`: `CLAUDE.md` is an alias, not a copy. It carries `@IDENTITY.md`
and `@CONTEXT.md` inside the icm markers and nothing else. Every other adapter is the pointer
`icm_body_adapter` writes: it names `IDENTITY.md`, `CONTEXT.md`, `STATE.md` and the Session
Close, holds no rule, and is installed by default. The check fails one that grows past
`adapters.ceiling_chars`.

---

## 14. Summary of everything deleted

For the agent doing the doc pass, in one list.

| Deleted | From |
|---|---|
| `.icm/plan.md`, `.icm/plan.tsv`, `.icm/plan` | `skills/icm-retrofit/SKILL.md`, `README.md` |
| `.icm/applied-<timestamp>.tsv` | `skills/icm-retrofit/SKILL.md` |
| `ACTION<TAB>TARGET<TAB>SOURCE<TAB>NOTE` | `skills/icm-retrofit/SKILL.md` |
| `sh scripts/icm-apply.sh --rollback` | `skills/icm-retrofit/SKILL.md` |
| The staleness guarantee | `skills/icm-retrofit/SKILL.md` |
| `PRESENT` | `docs/retrofit.md`, `docs/deck-boards.md` |
| `SKIP` meaning excluded or asset-only | `docs/retrofit.md`, `skills/icm-retrofit/SKILL.md` |
| Check ids `map`, `paths`, `index`, and `links` as a synonym for `routes` | four `SKILL.md` files |
| The "that build of the script" hedge | `skills/icm-sync/SKILL.md`, `skills/icm-scaffold/SKILL.md` |
| `_config/writing-rules.md`, `_config/grounding-rules.md`, `_config/article-template.md` | `scripts/icm_lib.sh`, `skills/icm-scaffold/SKILL.md` |
| "Writes the file from `templates/`", "from template" | `skills/icm-retrofit/SKILL.md`, `docs/retrofit.md` |
| `icm_template_for` and the template branch of `icm_render` | `scripts/icm_lib.sh` |
| The nine banned never-overwrite sentences | `README.md`, `docs/retrofit.md`, `skills/icm-retrofit/SKILL.md` |
| "a dry run leaves your working tree clean" | `docs/retrofit.md` |
| "your skip list is wrong" as drift triage | `docs/retrofit.md` |
| "plan walks the tree and scores every folder" as a claim about what the script decides | `README.md`, `skills/icm-retrofit/SKILL.md`, `docs/retrofit.md` |
| The `01_.../` stage folder in "What lands in your project" | `README.md` |
| "patterns 1 to 15", "the fifteen patterns" | `README.md`, `CONTEXT.md` |
| The `pytest` claim | `spec/grounding-invariant.md` |
| The hand-written `case` fragment presented as the one place `never_write` names live in shell logic | `spec/excluded-folders.md` |
