# 2026-12-07 CODING, mirror push refuses to overwrite a newer mirror copy (N1)

- Agent: Grok Bot (executor, CODING seat 7), 7 Dec 2026, branch `coding/mirror-sync-diff-guard-20261207`.
- Decision: GROK BOSS 7 Dec 2026 from the weekly truth check item N1 (`/workspace/PULSE/truth-check-2026-12-07.md`): the GitHub brain is the truth, the mirror is a mirror (ruled 6 Dec), and a push must not overwrite a newer mirror copy. The 6 Dec routes retrofit pushed an older laptop tree over fixes made only in the mirror.
- What changed: `scripts/momentrix-mirror-sync.sh` header now says the GitHub brain is the truth and the mirror is a mirror. New diff guard: where the mirror copy differs from the source it is not overwritten when it was modified after the last clean push (stamp file) or is not older than the source. Each refusal is a CONFLICT line in the log and on stderr, the run lists every conflict, finishes the other files, keeps the stamp, exits 3. `MIRROR_FORCE=1` overwrites and logs FORCED. Tests in `tests/mirror-extra.sh`. The script never calls a cloud API.
- Proof: the old script on the same fixture exits 0 and overwrites the newer mirror copy (12 guard assertions fail); the new script exits 3, names the file, keeps the mirror copy and the stamp.
- Not done here: line 3 of the workspace IDENTITY.md ("This folder, on this laptop, is the one truth.") lives only in the live workspace tree, not in this repo, so this PR cannot edit it. The replacement text is in the PR description.
- Open: the first run after install has no stamp, so the only protection is the not-older rule until one clean run writes the stamp.

## LEDGER LINES

| Date | Task | Tier | Anchor | Verify cycles | Holes: plan/hunt/review/audit | Workarounds | Call fired | Artifact |
|---|---|---|---|---|---|---|---|---|
| 2026-12-07 | Task | mirror push diff guard | `scripts/momentrix-mirror-sync.sh` | 2 | 0/1/0/0 | 0 | none | ok, mirror-sync tests PASS 32 FAIL 0 in the mini harness, this PR |
