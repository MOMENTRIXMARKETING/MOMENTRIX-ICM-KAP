# raw - Job Card

Layer 2. The evidence floor.

## Purpose

Hold every incoming document exactly as it arrived. If a fact is not in this folder, it is not a fact.

## Inputs

| Source | File | Scope | Why |
|---|---|---|---|
| Grounding rule | `_config/grounding.md` | full file | immutable evidence rules |
| Source document | - | full file | supplied during filing |

## Process

1. Save the document under `raw/incoming/`, named by date first, then a short slug.
2. Put a header on it: what it is, where it came from, the date collected.
3. Paste the body word for word. Do not summarise, tidy, translate or truncate.
4. Append an ingest line to `wiki/log.md`.
5. If it carried nothing usable, still file it, and log the ingest as no material.

## Outputs

| Artifact | Location | Format |
|---|---|---|
| Immutable source | raw/incoming/ | directory |
| Ingest record | `wiki/log.md` | Markdown |

## Routing

| When | Go to | Edge |
|---|---|---|
| Turn this evidence into knowledge | `wiki/index.md` | NEXT |
| Check the grounding rule | `_config/grounding.md` | NEXT |

## Preflight

| Kind | Reference | Version |
|---|---|---|
| None | - | - |
