#!/bin/sh
# Extra suite for scripts/momentrix-mirror-sync.sh. Sourced from run-tests.sh.

SYNC="$ROOT/scripts/momentrix-mirror-sync.sh"

printf '\n%s\n' '-- momentrix-mirror-sync --'

run sh -n "$SYNC"
assert_rc "mirror-sync passes sh -n" 0
if command -v dash >/dev/null 2>&1; then
    run dash -n "$SYNC"
    assert_rc "mirror-sync passes dash -n" 0
fi

# --- happy path: new file is copied, additive ---
MS=$(fixture t-mirror-ok)
mkdir -p "$MS/src/_log" "$MS/src/09-MARKETING" "$MS/dest"
printf 'hello\n' > "$MS/src/09-MARKETING/NOTE.md"
printf 'keep me\n' > "$MS/dest/already.md"
run env MIRROR_SRC="$MS/src" MIRROR_DEST="$MS/dest" MIRROR_LOG="$MS/src/_log/mirror-sync.log" sh "$SYNC"
assert_rc "mirror-sync exits 0 when every copy succeeds" 0
assert_out "mirror-sync prints a synced summary" "failed 0"
assert_file "mirror-sync copied the new file" "$MS/dest/09-MARKETING/NOTE.md"
assert_file "mirror-sync left an existing dest-only file in place (additive)" "$MS/dest/already.md"

# --- read-only dest: chmod u+w and retry, should succeed ---
MR=$(fixture t-mirror-ro)
mkdir -p "$MR/src/_log" "$MR/src/04-STRUCTURE" "$MR/dest/04-STRUCTURE"
printf 'new content\n' > "$MR/src/04-STRUCTURE/THE_STRUCTURE.txt"
printf 'old content\n' > "$MR/dest/04-STRUCTURE/THE_STRUCTURE.txt"
# Make dest older and read-only.
touch -t 202601010101 "$MR/dest/04-STRUCTURE/THE_STRUCTURE.txt"
chmod 444 "$MR/dest/04-STRUCTURE/THE_STRUCTURE.txt"
run env MIRROR_SRC="$MR/src" MIRROR_DEST="$MR/dest" MIRROR_LOG="$MR/src/_log/mirror-sync.log" sh "$SYNC"
assert_rc "mirror-sync retries a read-only dest after chmod u+w" 0
if grep -q "new content" "$MR/dest/04-STRUCTURE/THE_STRUCTURE.txt"; then
    t_pass "read-only dest was overwritten after chmod u+w"
else
    t_fail "read-only dest was overwritten after chmod u+w" "$(ls -l "$MR/dest/04-STRUCTURE/THE_STRUCTURE.txt"; cat "$MR/src/_log/mirror-sync.log")"
fi

# --- dest tree is not writable: copy fails, error is logged not swallowed ---
MF=$(fixture t-mirror-fail)
mkdir -p "$MF/src/_log" "$MF/src/09-MARKETING" "$MF/dest"
printf 'payload\n' > "$MF/src/09-MARKETING/NOTE.md"
chmod 555 "$MF/dest"
run env MIRROR_SRC="$MF/src" MIRROR_DEST="$MF/dest" MIRROR_LOG="$MF/src/_log/mirror-sync.log" sh "$SYNC"
chmod -R u+rwX "$MF/dest" 2>/dev/null || true
assert_rc "mirror-sync exits 2 when a copy fails" 2
if grep -q "FAILCOPY 09-MARKETING/NOTE.md" "$MF/src/_log/mirror-sync.log" \
    && grep -q "errno=" "$MF/src/_log/mirror-sync.log"; then
    t_pass "failed copy logs FAILCOPY with a classified errno"
else
    t_fail "failed copy logs FAILCOPY with a classified errno" "$(cat "$MF/src/_log/mirror-sync.log")"
fi
if printf '%s\n' "$OUT" | grep -q "FAILCOPY"; then
    t_pass "failed copy is also printed to stderr, not swallowed"
else
    t_fail "failed copy is also printed to stderr, not swallowed" "$OUT"
fi

# --- missing dest tree ---
MM=$(fixture t-mirror-missing)
mkdir -p "$MM/src/_log"
run env MIRROR_SRC="$MM/src" MIRROR_DEST="$MM/no-such-dest" MIRROR_LOG="$MM/src/_log/mirror-sync.log" sh "$SYNC"
assert_rc "mirror-sync exits 1 when the mirror path is missing" 1

# --- diff guard: never overwrite a mirror copy that changed after the last push ---
# The 6 Dec 2026 failure: the source tree was edited and pushed over fixes made
# only in the mirror. The guard refuses, names the file, and exits 3.
printf '\n%s\n' '-- momentrix-mirror-sync diff guard --'
MG=$(fixture t-mirror-guard)
mkdir -p "$MG/src/_log" "$MG/src/09-MARKETING" "$MG/dest"
printf 'identity v1\n' > "$MG/src/IDENTITY.md"
printf 'other v1\n' > "$MG/src/09-MARKETING/OTHER.md"
touch -t 202601010101 "$MG/src/IDENTITY.md" "$MG/src/09-MARKETING/OTHER.md"
run env MIRROR_SRC="$MG/src" MIRROR_DEST="$MG/dest" MIRROR_LOG="$MG/src/_log/mirror-sync.log" MIRROR_STAMP="$MG/src/_log/mirror-sync.stamp" sh "$SYNC"
assert_rc "guard: the first push (no stamp yet) exits 0" 0
assert_file "guard: a clean push writes the stamp" "$MG/src/_log/mirror-sync.stamp"

# The stamp marks the last clean push. Pin it to 3 Jan 2026.
touch -t 202601030000 "$MG/src/_log/mirror-sync.stamp"
touch -t 202601030001 "$MG/stamp.ref"
# Someone edits the mirror copy on 4 Jan, after that push. The source is edited
# on 5 Jan, so the source is newer: only the stamp rule can catch this one.
printf 'identity FIXED IN THE MIRROR\n' > "$MG/dest/IDENTITY.md"
touch -t 202601040000 "$MG/dest/IDENTITY.md"
printf 'identity v2 from the source tree\n' > "$MG/src/IDENTITY.md"
touch -t 202601050000 "$MG/src/IDENTITY.md"
printf 'other v2\n' > "$MG/src/09-MARKETING/OTHER.md"
touch -t 202601050000 "$MG/src/09-MARKETING/OTHER.md"
run env MIRROR_SRC="$MG/src" MIRROR_DEST="$MG/dest" MIRROR_LOG="$MG/src/_log/mirror-sync.log" MIRROR_STAMP="$MG/src/_log/mirror-sync.stamp" sh "$SYNC"
assert_rc "guard: a mirror copy edited after the last push is refused with exit 3" 3
assert_out "guard: the refusal says CONFLICT and names the file" "CONFLICT IDENTITY.md"
assert_out "guard: the run lists the conflicts in one block" "MIRROR CONFLICTS 1"
assert_out "guard: the summary line counts the conflict" "conflicts 1"
if grep -q "FIXED IN THE MIRROR" "$MG/dest/IDENTITY.md"; then
    t_pass "guard: the newer mirror copy is left untouched"
else
    t_fail "guard: the newer mirror copy is left untouched" "$(cat "$MG/dest/IDENTITY.md")"
fi
if grep -q "other v2" "$MG/dest/09-MARKETING/OTHER.md"; then
    t_pass "guard: a file with no conflict is still pushed in the same run"
else
    t_fail "guard: a file with no conflict is still pushed in the same run" "$(cat "$MG/dest/09-MARKETING/OTHER.md")"
fi
if grep -q "CONFLICT IDENTITY.md" "$MG/src/_log/mirror-sync.log"; then
    t_pass "guard: the conflict is written to the log, not only the screen"
else
    t_fail "guard: the conflict is written to the log, not only the screen" "$(cat "$MG/src/_log/mirror-sync.log")"
fi
if [ ! "$MG/src/_log/mirror-sync.stamp" -nt "$MG/stamp.ref" ]; then
    t_pass "guard: a run with a conflict leaves the stamp where it was"
else
    t_fail "guard: a run with a conflict leaves the stamp where it was" "$(ls -l "$MG/src/_log/mirror-sync.stamp")"
fi

# A mirror copy that is newer than the source and differs was silently skipped
# before. It is now a loud conflict, even with no stamp at all.
MN=$(fixture t-mirror-newer)
mkdir -p "$MN/src/_log" "$MN/dest"
printf 'from source\n' > "$MN/src/NOTE.md"
touch -t 202601010101 "$MN/src/NOTE.md"
printf 'from the mirror\n' > "$MN/dest/NOTE.md"
touch -t 202601020101 "$MN/dest/NOTE.md"
run env MIRROR_SRC="$MN/src" MIRROR_DEST="$MN/dest" MIRROR_LOG="$MN/src/_log/mirror-sync.log" MIRROR_STAMP="$MN/src/_log/mirror-sync.stamp" sh "$SYNC"
assert_rc "guard: a differing mirror copy newer than the source is a conflict, exit 3" 3
assert_out "guard: that conflict names the file" "CONFLICT NOTE.md"
assert_nofile "guard: no stamp is written after a conflict" "$MN/src/_log/mirror-sync.stamp"
if grep -q "from the mirror" "$MN/dest/NOTE.md"; then
    t_pass "guard: the newer mirror copy survives"
else
    t_fail "guard: the newer mirror copy survives" "$(cat "$MN/dest/NOTE.md")"
fi

# MIRROR_FORCE=1 is the one way to overwrite, and it says so.
run env MIRROR_FORCE=1 MIRROR_SRC="$MN/src" MIRROR_DEST="$MN/dest" MIRROR_LOG="$MN/src/_log/mirror-sync.log" MIRROR_STAMP="$MN/src/_log/mirror-sync.stamp" sh "$SYNC"
assert_rc "guard: MIRROR_FORCE=1 pushes anyway and exits 0" 0
assert_out "guard: a forced overwrite is logged as FORCED" "FORCED NOTE.md"
if grep -q "from source" "$MN/dest/NOTE.md"; then
    t_pass "guard: MIRROR_FORCE=1 overwrote the mirror copy"
else
    t_fail "guard: MIRROR_FORCE=1 overwrote the mirror copy" "$(cat "$MN/dest/NOTE.md")"
fi
assert_file "guard: a clean forced run writes the stamp" "$MN/src/_log/mirror-sync.stamp"

# An old mirror copy that nobody touched since the last push is still updated.
MO=$(fixture t-mirror-oldcopy)
mkdir -p "$MO/src/_log" "$MO/dest"
printf 'v1\n' > "$MO/dest/NOTE.md"
touch -t 202601010101 "$MO/dest/NOTE.md"
touch "$MO/src/_log/mirror-sync.stamp"
printf 'v2\n' > "$MO/src/NOTE.md"
run env MIRROR_SRC="$MO/src" MIRROR_DEST="$MO/dest" MIRROR_LOG="$MO/src/_log/mirror-sync.log" MIRROR_STAMP="$MO/src/_log/mirror-sync.stamp" sh "$SYNC"
assert_rc "guard: an untouched older mirror copy is updated with exit 0" 0
if grep -q "v2" "$MO/dest/NOTE.md"; then
    t_pass "guard: the older mirror copy now holds the source content"
else
    t_fail "guard: the older mirror copy now holds the source content" "$(cat "$MO/dest/NOTE.md")"
fi
