#!/bin/sh
# icm-exit-gate.sh - the Session Close, enforced.
#
# A change that leaves no ledger line is a session that walked out without
# closing. This gate fails a branch that changes files against a base ref and
# adds no line to the ledger and no close file. Report only, never writes.
# It needs git; without git it says so and exits 2.
#
#   icm-exit-gate.sh <base-ref> [target-dir]
#
# Exit 0 closed or nothing changed, 1 changed with no close, 2 usage or environment.

set -u

ICM_HOME=${ICM_HOME:-$(cd -- "$(dirname -- "$0")/.." && pwd -P)}
export ICM_HOME
# shellcheck source=scripts/icm_lib.sh
. "$ICM_HOME/scripts/icm_lib.sh"

usage() {
    cat <<'ICM_EOF'
usage: icm-exit-gate.sh <base-ref> [target-dir]

Fails when the commits since <base-ref> change files under target-dir but add
no line to the ledger and no file under the closes folder. Both paths are the
log.ledger and log.closes keys of icm.defaults.json. target-dir defaults to
the current directory. Report only.

Exit 0 closed or nothing changed, 1 changed with no close, 2 usage or environment.
ICM_EOF
}

case "${1:-}" in
    -h|--help) usage; exit 0 ;;
    '') usage >&2; exit 2 ;;
esac
BASE="$1"
TARGET="${2:-.}"
[ -d "$TARGET" ] || { printf 'FAIL not a directory: %s\n' "$TARGET" >&2; exit 2; }
command -v git >/dev/null 2>&1 || { printf 'FAIL git is not installed, the exit gate cannot read a diff\n' >&2; exit 2; }
TARGET=$(icm_abspath "$TARGET")
icm_init "$TARGET"
trap 'icm_cleanup' EXIT

LEDGER=$(icm_json_get "$ICM_DEFAULTS" log.ledger 2>/dev/null) || LEDGER="_log/LOOP-LEDGER.md"
CLOSES=$(icm_json_get "$ICM_DEFAULTS" log.closes 2>/dev/null) || CLOSES="_log/closes"

cd "$TARGET" || exit 2
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { printf 'FAIL %s is not inside a git work tree\n' "$TARGET" >&2; exit 2; }
git rev-parse --verify --quiet "$BASE^{commit}" >/dev/null 2>&1 || { printf 'FAIL base ref does not resolve: %s\n' "$BASE" >&2; exit 2; }

printf '%s\n' '-- exit gate --'
NUM="$ICM_TMPDIR/gate.numstat"
git diff --numstat "$BASE...HEAD" -- . > "$NUM" 2>/dev/null || { printf 'FAIL git could not diff %s...HEAD\n' "$BASE" >&2; exit 2; }
CHANGED=$(awk 'END { print NR + 0 }' "$NUM")
if [ "$CHANGED" -eq 0 ]; then
    printf 'ok   nothing changed since %s, no close owed\n' "$BASE"
    exit 0
fi
TAB=$(printf '\t')
LINES=$(awk -F "$TAB" -v l="$LEDGER" -v c="$CLOSES/" '
    $3 == l && $1 + 0 > 0 { n += $1 }
    index($3, c) == 1 && $1 + 0 > 0 { n += $1 }
    END { print n + 0 }' "$NUM")
if [ "$LINES" -gt 0 ]; then
    printf 'ok   %s file(s) changed since %s and the close is on record (%s line(s) added under %s or %s)\n' "$CHANGED" "$BASE" "$LINES" "$LEDGER" "$CLOSES"
    exit 0
fi
printf 'FAIL %s file(s) changed since %s and nothing was added to %s or %s. Run the Session Close in CONTEXT.md, then push again\n' "$CHANGED" "$BASE" "$LEDGER" "$CLOSES"
exit 1
