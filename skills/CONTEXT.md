# skills - Job Card

Layer 2.

## Purpose

The ten SKILL.md files an agent loads to run a job: scaffold, retrofit, context, stage, wiki, sync, log, loop, forge, orchestra.

## Inputs

| Source | File | Scope | Why |
|---|---|---|---|
| Authoring guide | `../docs/skill-authoring.md` | full file | shape and frontmatter |
| Build rules | `../BUILD-CONTRACT.md` | the frontmatter section | banned keys, name equals folder |

## Process

1. One skill per folder, the folder name equal to the frontmatter name.
2. Say what the scripts do, never more. A claim the checker cannot back is a defect.
3. Run `--frontmatter` on the repo after any edit.
4. On the way out, rewrite the root `STATE.md` and run the Session Close in the root `CONTEXT.md`.

## Outputs

| Artifact | Location | Format |
|---|---|---|
| Skill | `<name>/SKILL.md` in this folder | Markdown with frontmatter |

## Routing

| When | Go to |
|---|---|
| Orchestra work | `icm-orchestra/SKILL.md` |
| Logging a miss or a use | `icm-log/SKILL.md` |
| Not a skill job | `../CONTEXT.md` |
