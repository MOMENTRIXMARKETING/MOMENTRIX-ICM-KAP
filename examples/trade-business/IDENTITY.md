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
│   ├── style.md
│   └── voice.md
├── _log/                   # ledger and forge proposals
│   ├── FORGE-PROPOSALS.md
│   └── LOOP-LEDGER.md
├── invoicing/
├── leads/
├── quoting/
├── skills/
└── scheduling/
```

## Layers

| Layer | Where | Question it answers |
|---|---|---|
| 0 | `IDENTITY.md` | Where am I? |
| 1 | `CONTEXT.md` | Where do I go? |
| 2 | a folder `CONTEXT.md`, the job card | What do I do here? |
| 3 | `_config/` rule books | What rules apply? |

Layers 1 to 3 recurse. A folder that holds folders repeats the same pattern inside.

## Rules

- Read this file, then `CONTEXT.md`, then the job card for the folder you are working in. Nothing else loads by default.
- `_config/` holds rule books. They are not skills and they are not documentation. A rule book binds.
- Nothing overwrites a file you did not write. Collisions land in `.icm/proposed/`.
- Every task ends with the Session Close in `CONTEXT.md`: miss lines, use lines, the placement question, the task line, all appended to `_log/LOOP-LEDGER.md`. Never rewrite history there.
- An agent proposes a rule change, it never makes one. Proposals go to `_log/FORGE-PROPOSALS.md`.
- When the map above stops matching the disk, the map is wrong. Fix the map.
- This workspace is the `quick` archetype. Add `raw/` and `wiki/` by re-planning with `--archetype wiki`.
