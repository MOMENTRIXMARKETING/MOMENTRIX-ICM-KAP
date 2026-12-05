#!/bin/sh
# icm-secrets.sh - no key, token or password reaches a commit.
#
# Reads the secrets block of icm.defaults.json: named patterns, and an
# allowlist of path globs and line markers. It prints the file, the line
# number and the pattern name. It never prints the line, so a found secret is
# not copied into a log. Report only, unless asked to install the hook.
#
#   icm-secrets.sh [--staged] [--install-hook] [target-dir]
#
# Exit 0 clean, 1 a secret shaped line was found, 2 usage or environment.

set -u

ICM_HOME=${ICM_HOME:-$(cd -- "$(dirname -- "$0")/.." && pwd -P)}
export ICM_HOME
# shellcheck source=scripts/icm_lib.sh
. "$ICM_HOME/scripts/icm_lib.sh"

usage() {
    cat <<'ICM_EOF'
usage: icm-secrets.sh [--staged] [--install-hook] [target-dir]

Scans the files git tracks under target-dir (every file, where there is no
git) for lines shaped like a key, a token or a password. Patterns and the
allowlist are the secrets block of icm.defaults.json. A finding names the
file, the line number and the pattern, never the line itself.

  --staged        scan only the files staged for the next commit
  --install-hook  write a pre-commit hook that runs this scan with --staged.
                  An existing hook is kept and nothing is written
  -h, --help      this text

target-dir defaults to the current directory.

Exit 0 clean, 1 a secret shaped line was found, 2 usage or environment.
ICM_EOF
}

STAGED=0
HOOK=0
TARGET=""
while [ $# -gt 0 ]; do
    case "$1" in
        --staged) STAGED=1 ;;
        --install-hook) HOOK=1 ;;
        -h|--help) usage; exit 0 ;;
        -*) printf 'FAIL unknown flag: %s\n' "$1" >&2; usage >&2; exit 2 ;;
        *)  [ -z "$TARGET" ] || { printf 'FAIL more than one target-dir\n' >&2; exit 2; }
            TARGET="$1" ;;
    esac
    shift
done
[ -n "$TARGET" ] || TARGET="."
[ -d "$TARGET" ] || { printf 'FAIL not a directory: %s\n' "$TARGET" >&2; exit 2; }
TARGET=$(icm_abspath "$TARGET")
icm_init "$TARGET"
trap 'icm_cleanup' EXIT
cd "$TARGET" || exit 2

IN_GIT=0
if command -v git >/dev/null 2>&1 && git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    IN_GIT=1
fi

if [ "$HOOK" -eq 1 ]; then
    [ "$IN_GIT" -eq 1 ] || { printf 'FAIL %s is not inside a git work tree, there is no hook to install\n' "$TARGET" >&2; exit 2; }
    HOOKDIR=$(git rev-parse --git-path hooks)
    HOOKFILE="$HOOKDIR/pre-commit"
    if [ -e "$HOOKFILE" ]; then
        printf 'note a pre-commit hook already exists and was kept: %s\n' "$HOOKFILE"
        printf 'note add this line to it by hand: sh "%s/scripts/icm-secrets.sh" --staged\n' "$ICM_HOME"
        exit 0
    fi
    mkdir -p "$HOOKDIR"
    {
        printf '#!/bin/sh\n'
        printf '# Installed by icm-secrets.sh. Blocks a commit that stages a secret shaped line.\n'
        printf 'exec sh "%s/scripts/icm-secrets.sh" --staged\n' "$ICM_HOME"
    } > "$HOOKFILE"
    chmod +x "$HOOKFILE"
    printf 'ok   pre-commit hook installed: %s\n' "$HOOKFILE"
    exit 0
fi

printf '%s\n' '-- secrets --'
PATS="$ICM_TMPDIR/sec.pats"
SKIPP="$ICM_TMPDIR/sec.paths"
SKIPL="$ICM_TMPDIR/sec.lines"
icm_json_list "$ICM_DEFAULTS" secrets.patterns > "$PATS" 2>/dev/null || : > "$PATS"
icm_json_list "$ICM_DEFAULTS" secrets.allow_paths > "$SKIPP" 2>/dev/null || : > "$SKIPP"
icm_json_list "$ICM_DEFAULTS" secrets.allow_markers > "$SKIPL" 2>/dev/null || : > "$SKIPL"
if [ ! -s "$PATS" ]; then
    printf 'note icm.defaults.json holds no secrets.patterns, nothing to scan for\n'
    exit 0
fi

FILES="$ICM_TMPDIR/sec.files"
if [ "$IN_GIT" -eq 1 ] && [ "$STAGED" -eq 1 ]; then
    git diff --cached --name-only --diff-filter=ACMR -- . > "$FILES"
elif [ "$IN_GIT" -eq 1 ]; then
    git ls-files -- . > "$FILES"
else
    [ "$STAGED" -eq 0 ] || { printf 'FAIL --staged needs git\n' >&2; exit 2; }
    find . -type f ! -path './.git/*' ! -path './.icm/*' | sed 's|^\./||' > "$FILES"
fi

allowed_path() {
    while IFS= read -r _ap_g; do
        [ -n "$_ap_g" ] || continue
        # shellcheck disable=SC2254
        case "$1" in $_ap_g) return 0 ;; esac
    done < "$SKIPP"
    return 1
}

HITS="$ICM_TMPDIR/sec.hits"
: > "$HITS"
N=0
while IFS= read -r S_F; do
    [ -n "$S_F" ] || continue
    [ -f "$S_F" ] || continue
    allowed_path "$S_F" && continue
    N=$((N + 1))
    while IFS= read -r S_P; do
        [ -n "$S_P" ] || continue
        S_NAME=${S_P%%::*}
        S_RE=${S_P#*::}
        LC_ALL=C grep -n -I -E -e "$S_RE" -- "$S_F" 2>/dev/null > "$ICM_TMPDIR/sec.m" || continue
        if [ -s "$SKIPL" ]; then
            LC_ALL=C grep -v -F -f "$SKIPL" "$ICM_TMPDIR/sec.m" > "$ICM_TMPDIR/sec.m2" || true
        else
            cat "$ICM_TMPDIR/sec.m" > "$ICM_TMPDIR/sec.m2"
        fi
        sed 's/:.*//' "$ICM_TMPDIR/sec.m2" | while IFS= read -r S_L; do
            [ -n "$S_L" ] || continue
            printf 'FAIL %s line %s looks like a secret (%s)\n' "$S_F" "$S_L" "$S_NAME"
        done >> "$HITS"
    done < "$PATS"
done < "$FILES"

if [ -s "$HITS" ]; then
    cat "$HITS"
    printf 'note move the value to the place the system keeps secrets, rotate it if it was ever pushed, then rerun\n'
    printf 'note a line that only looks like a secret is cleared by a marker from secrets.allow_markers on that line\n'
    printf 'result: FAIL, %s line(s) in %s file(s) scanned\n' "$(awk 'END { print NR + 0 }' "$HITS")" "$N"
    exit 1
fi
printf 'ok   %s file(s) scanned, no secret shaped line\n' "$N"
printf 'result: clean\n'
exit 0
