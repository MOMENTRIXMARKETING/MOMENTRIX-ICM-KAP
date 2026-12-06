# momentrix-icm-kap-toolkit - Identity

> The toolkit that drops an ICM context layer onto someone else's project. It is the tool, not a workspace built with it.

Layer 0. Read this before anything else, every session.

## Workspace Map

```
momentrix-icm-kap-toolkit/
├── IDENTITY.md              # layer 0, you are here
├── CONTEXT.md               # layer 1: where do I go
├── GOAL.md                  # the contract: done, purpose, lanes
├── STATE.md                 # the handoff: where the work stands
├── SYNTHESIS.md             # derived: the handoff checked against the record
├── CLAUDE.md                # adapter, aliases IDENTITY.md
├── AGENTS.md                # adapter, a pointer for every other agent
├── GEMINI.md                # adapter, the same pointer
├── .cursorrules             # adapter, the same pointer
├── BUILD-CONTRACT.md        # layer 3 rule book: the non-negotiables
├── icm.defaults.json        # every budget, glob and section list
├── README.md                # the front door
├── QUICKSTART.md            # the sixty-second path: NEW, OVER, TRANSFER
├── ROADMAP.md               # what is built, what is left, in order
├── CHANGELOG.md             # what changed, release by release
├── CONTRIBUTING.md          # how a change gets in: the gates, one concern per commit
├── SECURITY.md              # how to report a hole, what the scan covers
├── NOTICE.md                # provenance: the three upstreams
├── LICENSE                  # MIT
├── .gitignore               # keeps scratch and caches out of git
├── .gitattributes           # LF only, the PDF binary
├── .github/                 # CI: dash, BSD, busybox; the copilot adapter
├── .claude-plugin/          # the plugin install path
├── scripts/                 # POSIX sh: init, check, plan, apply, business, loop, gate
├── skills/                  # ten skills, with icm-orchestra
├── spec/                    # rule books and Orchestra contracts
├── interview-templates/     # .tmpl a human fills in; no script reads it
├── docs/                    # methodology, Orchestra, retrofit, audit, paper
├── examples/                # raw/wiki pair, four worked workspaces, industry packs
├── _log/                    # this repo's own ledger, proposals, index
├── tests/                   # the POSIX harness, plus the python one
└── launchd/                 # Mac launchd job wrappers; bash, not POSIX sh
```

## Layers

| Layer | Where | Question it answers |
|---|---|---|
| 0 | `IDENTITY.md` | Where am I? |
| 1 | `CONTEXT.md` | Where do I go? |
| 2 | a folder's CONTEXT.md, the job card | What do I do here? |
| 3 | rule books | What rules apply? |
| 4a | immutable sources | What is true? |
| 4b | compiled knowledge and output | What do we know, what did we make? |

## Why layers 4a and 4b are absent

The toolkit runs layers 0 to 3 and the loop on itself: each routed folder holds a job card. It makes a toolkit, not knowledge, so it has no `raw/` or `wiki/`; `examples/` holds worked trees. The checker reports them absent, not failed.

## Rules

1. Every script under `scripts/` is POSIX `sh`. No bashisms, no python, no node. `sh -n`, the bashism sweep and the tests gate every change. The wrappers under `launchd/` are the exception: they are bash, because the Mac plists invoke `/bin/bash`, and they are installed onto the Mac rather than run by the toolkit.
2. Numbers live in one file, `icm.defaults.json`. Prose cites it, and never restates a budget, a ceiling or a skip glob as a literal.
3. Rule books are rule books. "Skill" means a SKILL.md under `skills/` and nothing else. A folder's own CONTEXT.md is a job card.
4. A user's file is never rewritten. `CLAUDE.md` and `.gitignore` get a marked block appended, backed up first. Anything else that exists is parked in `.icm/proposed/`.
5. Every path written into a document exists on disk. A path that does not resolve is a failure, not a typo.
6. Test fixtures carry a space in their path on purpose. Quote every path variable, every time.
7. When the map stops matching the disk, the map is wrong. Fix the map.
