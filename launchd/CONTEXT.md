# launchd - Job Card

Layer 2.

## Purpose

The Mac job wrappers. Bash, not POSIX sh, installed onto a Mac and never run by the toolkit.

## Inputs

| Source | File | Scope | Why |
|---|---|---|---|
| Install notes | `README.md` | full file | paths and the two variables |
| Identity rule | `../IDENTITY.md` | rule 1 | why these are bash |

## Process

1. No personal path, name or machine name in any default. Read `ICM_WORKSPACE` and `ICM_MIRROR_DIR`.
2. A failed step exits non-zero. Never swallow an error to stay green.
3. Add the case to `../tests/nightly-extra.sh` in the same change.
4. On the way out, rewrite the root `STATE.md` and run the Session Close in the root `CONTEXT.md`.

## Outputs

| Artifact | Location | Format |
|---|---|---|
| Wrapper | this folder | bash |

## Routing

| When | Go to |
|---|---|
| The mirror sync itself | `../scripts/momentrix-mirror-sync.sh` |
| Not a wrapper job | `../CONTEXT.md` |
