# docs - Job Card

Layer 2.

## Purpose

What a human reads to understand the method: methodology, Orchestra, retrofit, the audit, the paper and the deck.

## Inputs

| Source | File | Scope | Why |
|---|---|---|---|
| Method | `methodology.md` | full file | the claims every doc must match |
| Build rules | `../BUILD-CONTRACT.md` | voice and paths | plain declaratives, real paths |

## Process

1. Explain what the scripts do today. A plan belongs in `../ROADMAP.md`, not here.
2. Every path written here exists on disk.
3. Run `--links` on the repo after any edit.
4. On the way out, rewrite the root `STATE.md` and run the Session Close in the root `CONTEXT.md`.

## Outputs

| Artifact | Location | Format |
|---|---|---|
| Document | this folder | Markdown |

## Routing

| When | Go to |
|---|---|
| Recording a baseline | `audit/baseline.md` |
| Explaining Orchestra | `orchestra.md` |
| Not a docs job | `../CONTEXT.md` |
