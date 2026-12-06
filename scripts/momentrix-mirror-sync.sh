#!/bin/sh
# MOMENTRIX MIRROR SYNC
# Workspace -> mirror folder. Additive. Set ICM_WORKSPACE (the source) and
# ICM_MIRROR_DIR (the destination). MIRROR_SRC and MIRROR_DEST still win when
# set. Additive. Never deletes on
# the mirror side. The GitHub brain is the truth (ruled 2026-12-06). The mirror
# folder is a mirror of it, never the truth. This only pushes, it never pulls
# back.
#
# DIFF GUARD. A push never overwrites a mirror file that is newer than what it
# last wrote. Where the mirror copy differs from the source, the push is
# REFUSED for that file when either of these holds:
#   - the mirror copy was modified after the last clean push (the stamp file
#     ICM_MIRROR_STAMP, default $L/_log/mirror-sync.stamp, touched only by a
#     run with no conflict and no failed copy), or
#   - the mirror copy is not older than the source (it used to be skipped
#     without a word).
# Each refusal is a CONFLICT line in the log and on stderr, the run lists every
# conflicting file at the end, finishes the other files, leaves the stamp where
# it was, and exits 3. A human then keeps one side. MIRROR_FORCE=1 overwrites
# anyway and logs FORCED for each file. The test is content (cmp) plus
# modified time on the mirror copy, which is what the cloud sync client sets on
# a server side edit. No run calls any cloud API.
# rsync is not used: a cloud storage provider can break its temp
# file rename.
# POSIX sh only: the scheduled task and this toolkit both invoke these
# scripts with sh. Newline list, not null delimited: IFS= read -r keeps
# the spaces in folder names, and no filename in this tree carries a
# literal newline.
#
# On copy failure the exact cp error and a classified errno (EPERM,
# EACCES, EROFS, or unknown) are logged. A read-only destination is
# chmod u+w and retried. A cloud online-only (dataless) destination
# that still will not accept the write is reported clearly so a human
# can make it available offline.
#
# Install on the Mac (one line; Desktop is the live copy):
#   cp scripts/momentrix-mirror-sync.sh ~/Desktop/MOMENTRIX/16-TOOLS/momentrix-mirror-sync.sh && chmod +x ~/Desktop/MOMENTRIX/16-TOOLS/momentrix-mirror-sync.sh

L="${MIRROR_SRC:-${ICM_WORKSPACE:-$HOME/Desktop/MOMENTRIX}}"
M="${MIRROR_DEST:-${ICM_MIRROR_DIR:-$HOME/icm-mirror}}"
LOG="${MIRROR_LOG:-$L/_log/mirror-sync.log}"
STAMP="${MIRROR_STAMP:-${ICM_MIRROR_STAMP:-$L/_log/mirror-sync.stamp}}"
TS=$(date "+%Y-%m-%d %H:%M")

log_line() {
    mkdir -p "$(dirname "$LOG")" 2>/dev/null || true
    printf '%s\n' "$TS  $1" >> "$LOG"
}

classify_errno() {
    # Classify from cp's stderr text. POSIX sh has no access to errno itself.
    _ce_msg=$1
    case "$_ce_msg" in
        *"Operation not permitted"*) printf '%s' EPERM ;;
        *"Permission denied"*)       printf '%s' EACCES ;;
        *"Read-only file system"*)   printf '%s' EROFS ;;
        *"is a directory"*)          printf '%s' EISDIR ;;
        *"No such file"*)            printf '%s' ENOENT ;;
        *)                           printf '%s' unknown ;;
    esac
}

dest_flags() {
    if [ ! -e "$1" ]; then
        printf '%s' ""
        return 0
    fi
    # BSD/macOS stat. Linux GNU stat has no %Sf; ignore and return empty.
    stat -f '%Sf' "$1" 2>/dev/null || printf '%s' ""
}

dest_mode() {
    if [ ! -e "$1" ]; then
        printf '%s' ""
        return 0
    fi
    # BSD first, GNU fallback.
    stat -f '%Lp' "$1" 2>/dev/null || stat -c '%a' "$1" 2>/dev/null || printf '%s' ""
}

is_dataless() {
    case "$(dest_flags "$1")" in
        *dataless*) return 0 ;;
        *)          return 1 ;;
    esac
}

# Try cp -p, then plain cp. stdout/stderr of the successful form are discarded.
# On failure, _CP_ERR and _CP_RC are set from the last attempt.
try_cp() {
    _CP_ERR=""
    _CP_RC=0
    if cp -p "$1" "$2" 2>/dev/null; then
        return 0
    fi
    _CP_ERR=$(cp -p "$1" "$2" 2>&1)
    _CP_RC=$?
    if [ "$_CP_RC" -eq 0 ]; then
        return 0
    fi
    if cp "$1" "$2" 2>/dev/null; then
        return 0
    fi
    _CP_ERR=$(cp "$1" "$2" 2>&1)
    _CP_RC=$?
    if [ "$_CP_RC" -eq 0 ]; then
        return 0
    fi
    return 1
}

[ -d "$M" ] || { log_line "FAIL mirror path not found"; echo "FAIL mirror path not found" >&2; exit 1; }

LIST=$(mktemp "${TMPDIR:-/tmp}/mirror-sync.XXXXXX") || exit 1
trap 'rm -f "$LIST"' EXIT
COPIED=0
FAILED=0
CONFLICTS=0
CONFLICT_LIST=$(mktemp "${TMPDIR:-/tmp}/mirror-conflicts.XXXXXX") || exit 1
trap 'rm -f "$LIST" "$CONFLICT_LIST"' EXIT
cd "$L" || exit 1
find . -type f ! -name ".DS_Store" ! -name "._*" ! -path "./_to_delete/*" ! -path "*/node_modules/*" ! -path "*/.git/*" > "$LIST"
while IFS= read -r f; do
    t="$M/${f#./}"
    _forced=0
    if [ -f "$t" ] && ! cmp -s "$f" "$t"; then
        # The mirror copy differs from the source: decide before any write.
        _why=""
        if [ -f "$STAMP" ] && [ "$t" -nt "$STAMP" ]; then
            _why="mirror copy was modified after the last clean push"
        elif [ ! "$f" -nt "$t" ]; then
            _why="mirror copy is not older than the source"
        fi
        if [ -n "$_why" ]; then
            if [ "${MIRROR_FORCE:-0}" = "1" ]; then
                _forced=1
                log_line "FORCED ${f#./}  overwriting a mirror copy that differs ($_why)"
                printf '%s\n' "$TS  FORCED ${f#./}  overwriting a mirror copy that differs ($_why)" >&2
            else
                CONFLICTS=$((CONFLICTS+1))
                printf '%s\n' "${f#./}" >> "$CONFLICT_LIST"
                log_line "CONFLICT ${f#./}  NOT overwritten: $_why"
                printf '%s\n' "$TS  CONFLICT ${f#./}  NOT overwritten: $_why" >&2
                continue
            fi
        fi
    fi
    if [ ! -f "$t" ] || [ "$f" -nt "$t" ] || [ "$_forced" = "1" ]; then
        mkdir -p "$(dirname "$t")" 2>/dev/null
        if try_cp "$f" "$t"; then
            COPIED=$((COPIED+1))
            continue
        fi
        # Dest may be read-only or a cloud dataless stub. chmod and retry.
        if [ -e "$t" ]; then
            chmod u+w "$t" 2>/dev/null || true
            if try_cp "$f" "$t"; then
                COPIED=$((COPIED+1))
                continue
            fi
        fi
        FAILED=$((FAILED+1))
        _eno=$(classify_errno "$_CP_ERR")
        _flags=$(dest_flags "$t")
        _mode=$(dest_mode "$t")
        _msg="FAILCOPY ${f#./}  exit=${_CP_RC:-?} errno=$_eno mode=${_mode:-?} flags=${_flags:-none}  ${_CP_ERR}"
        if is_dataless "$t"; then
            _msg="FAILCOPY ${f#./}  still dataless after chmod u+w; make the mirror copy available offline. exit=${_CP_RC:-?} errno=$_eno mode=${_mode:-?} flags=$_flags  ${_CP_ERR}"
        fi
        log_line "$_msg"
        printf '%s\n' "$TS  $_msg" >&2
    fi
done < "$LIST"

LC=$(find "$L" -type f ! -name "._*" ! -path "*/_to_delete/*" | wc -l | tr -d " ")
MC=$(find "$M" -type f ! -name "._*" | wc -l | tr -d " ")
log_line "synced $COPIED, failed $FAILED, conflicts $CONFLICTS, tree $LC, mirror $MC"
echo "synced $COPIED, failed $FAILED, conflicts $CONFLICTS, tree $LC, mirror $MC"
if [ "$CONFLICTS" -gt 0 ]; then
    _msg="MIRROR CONFLICTS $CONFLICTS: the mirror copy of each file below changed after the last push and was NOT overwritten. Keep one side, then run again."
    log_line "$_msg"
    printf '%s\n' "$TS  $_msg" >&2
    while IFS= read -r _cf; do
        log_line "  conflict: $_cf"
        printf '%s\n' "  conflict: $_cf" >&2
    done < "$CONFLICT_LIST"
fi
[ "$FAILED" -gt 0 ] && exit 2
[ "$CONFLICTS" -gt 0 ] && exit 3
# A clean run moves the stamp. A run with a conflict or a failed copy leaves it,
# so a mirror edit made before the next clean run is still caught.
mkdir -p "$(dirname "$STAMP")" 2>/dev/null || true
touch "$STAMP" 2>/dev/null || true
exit 0
