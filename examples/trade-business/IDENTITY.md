# trade-business - Identity

Layer 0. You are here. Read this before anything else, every session.

## Workspace Map

```
trade-business/
├── .cursorrules            # adapter - points at IDENTITY.md
├── .github/
├── .gitignore
├── AGENTS.md               # adapter - points at IDENTITY.md
├── BUSINESS.md             # the business index - one row per function
├── CLAUDE.md               # adapter - aliases IDENTITY.md
├── CONTEXT.md              # layer 1 - routing
├── GEMINI.md               # adapter - points at IDENTITY.md
├── GOAL.md                 # the contract - done, purpose, calls
├── IDENTITY.md             # layer 0 - you are here
├── SCORECARD.md
├── STATE.md                # the handoff - where the work stands
├── _config/                # layer 3 - rule books
│   ├── conventions.md
│   ├── glossary.md
│   ├── grounding.md
│   ├── style.md
│   └── voice.md
├── _log/                   # ledger and forge proposals
│   ├── FORGE-PROPOSALS.md
│   └── LOOP-LEDGER.md
├── invoicing/
├── leads/
├── quoting/
├── raw/                    # layer 4a - immutable sources
│   ├── CONTEXT.md
│   └── incoming/
├── skills/
├── scheduling/
└── wiki/                   # layer 4b - compiled knowledge
    ├── index.md
    ├── log.md
    └── supplier-prices.md
```

## Layers

| Layer | Where | Question it answers |
|---|---|---|
| 0 | `IDENTITY.md` | Where am I? |
| 1 | `CONTEXT.md` | Where do I go? |
| 2 | a folder `CONTEXT.md`, the job card | What do I do here? |
| 3 | `_config/` rule books | What rules apply? |
| 4a | `raw/` | What is true? |
| 4b | `wiki/` | What do we know? |

Layers 1 to 3 recurse. A folder that holds folders repeats the same pattern inside.

## Rules

- Read this file, then `CONTEXT.md`, then the job card for the folder you are working in. Nothing else loads by default.
- `_config/` holds rule books. They are not skills and they are not documentation. A rule book binds.
- Every load-bearing fact in `wiki/` exists word for word in a `raw/` file that the article links to. No link, no fact.
- `raw/` is immutable. You add to it. You never edit it.
- Nothing overwrites a file you did not write. Collisions land in `.icm/proposed/`.
- Every task ends with the Session Close in `CONTEXT.md`: miss lines, use lines, the placement question, the task line, all appended to `_log/LOOP-LEDGER.md`. Never rewrite history there.
- An agent proposes a rule change, it never makes one. Proposals go to `_log/FORGE-PROPOSALS.md`.
- When the map above stops matching the disk, the map is wrong. Fix the map.
- This workspace began as the `quick` archetype. `raw/` and `wiki/` were added by re-planning with `--archetype wiki`.
