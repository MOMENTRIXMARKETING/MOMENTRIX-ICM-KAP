# Security

## Reporting a hole

Open a private security advisory on this repository through the Security tab on GitHub. Do not open a public issue for a hole that can be used against someone. Say what you ran, what you expected and what happened.

## What the toolkit holds to

- No script reads or writes outside the target workspace. Path keys in `icm.defaults.json` are confined at load and at use; `spec/CLI-CONTRACT.md` section 3.0 lists them.
- A user's file is never rewritten. `scripts/icm-rollback.sh` undoes an apply run.
- `scripts/icm-secrets.sh` scans for key, token and password shaped lines, with a staged mode and a pre-commit hook installer. CI runs it on every pull request.
- A link from one workspace into another fails `scripts/icm-check.sh`.

## What it does not do

It is not a sandbox. An agent working in a workspace has whatever access its host gives it. `GOAL.md` states what an agent may do without asking; nothing in this toolkit enforces that against an agent that ignores it.
