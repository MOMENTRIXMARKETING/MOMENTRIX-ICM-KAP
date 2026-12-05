# Rule Book - Conventions

Binds naming, folder shapes and layer discipline. Not a skill, not documentation.

## Quick Reference

| Thing | Convention |
|---|---|
| Folders and files | lowercase-with-hyphens, no spaces |
| Stage folders | zero-padded prefix, `01-`, `02-`, `03-` |
| Output artifacts | topic slug, then artifact type |
| Raw files | `YYYY-MM-DD-descriptive-slug.md` |
| Routing files | `CONTEXT.md`, one per folder that routes |
| Rule books | `_config/*.md`, reference only |
| Never edited | anything under `raw/` |

## Layer Discipline

Layers 1 to 3 recurse: a folder with sub-areas repeats the shape inside itself. A folder that does real work has a job card; one that only holds files does not.

## File Shapes

Required sections and size ceilings per file kind live in `icm.defaults.json`; the skip list lives in the spec. Cite them, never restate them.

## One Home Per Fact

Every fact has exactly one home; other files link to it. Two authoritative copies means one becomes a pointer.

## Where A Learned Thing Lives

The kind of thing decides the layer, the layer decides the path. Nothing is created at close: the Session Close proposes the path and a human creates it.

| What was learned | Kind | Lives at |
|---|---|---|
| A rule, a do or a never | Rule book | `_config/<book>.md`, the nearest existing book; a new one only when none fits |
| How this folder does its job | Job card | that folder's `CONTEXT.md`, its Process section |
| A procedure invoked by name, reused across folders | Skill | `skills/<name>/SKILL.md` in the harness that runs it |
| A fact about the world | Source and article | `raw/` first, then `wiki/`. Never a rule book |
| A fact about this workspace | Map or route | `IDENTITY.md` or the routing `CONTEXT.md` it belongs to |

Depth: the lowest folder covering every place it applies; two siblings need it, it moves up a level, never sideways.

## When a rule is wrong

Append the case to `_log/FORGE-PROPOSALS.md`; never edit this file.
