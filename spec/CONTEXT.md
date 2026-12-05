# spec - Job Card

Layer 2.

## Purpose

The rule books. They say what is true and allowed. They never say what to do next.

## Inputs

| Source | File | Scope | Why |
|---|---|---|---|
| Layer model | `layers.md` | full file | what each layer means |
| Conventions | `CONVENTIONS.md` | the section you touch | naming and shapes |

## Process

1. Only a human edits a rule book. An agent proposes in `../_log/FORGE-PROPOSALS.md` and stops.
2. With a human yes, change the one book that owns the fact. Never restate it in a second book.
3. Bring every skill and doc that cites the changed rule into line in the same change.
4. On the way out, rewrite the root `STATE.md` and run the Session Close in the root `CONTEXT.md`.

## Outputs

| Artifact | Location | Format |
|---|---|---|
| Rule book | this folder | Markdown |

## Routing

| When | Go to |
|---|---|
| Commands, flags, exits | `CLI-CONTRACT.md` |
| Where a learned thing lives | `placement.md` |
| Not a rule book job | `../CONTEXT.md` |
