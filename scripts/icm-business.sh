#!/bin/sh
# icm-business.sh - turn the interview's answers into function folders.
#
# BUSINESS.md is the answer sheet: one row per function the business runs, in
# the business's own words. Nothing here knows what a business does. A bakery
# lists baking and counter sales, a builder lists quoting and scheduling, and
# this script builds exactly the rows it is given.
#
# It only ever creates. A file that exists is kept and said so.
#
#   icm-business.sh [--dry-run] [target-dir]
#
# Exit 0 built or nothing to build, 1 a row was refused, 2 usage or environment.

set -u

ICM_HOME=${ICM_HOME:-$(cd -- "$(dirname -- "$0")/.." && pwd -P)}
export ICM_HOME
# shellcheck source=scripts/icm_lib.sh
. "$ICM_HOME/scripts/icm_lib.sh"

usage() {
    cat <<'ICM_EOF'
usage: icm-business.sh [--dry-run] [--pack NAME] [--packs] [--sops]
                       [--sop FOLDER] [target-dir]

Reads the Functions table in target-dir/BUSINESS.md and creates, for every
row, the function folder with its job card (CONTEXT.md) and its procedure
(SOP.md). A row whose folder is dept/function also gets a department card.
SCORECARD.md gets one row per function, appended, never rewritten.
Where IDENTITY.md exists, the new folders are added to its fenced map and
nothing else in it moves; the old copy is kept under .icm/map-backup.
A file that already exists is kept, never rewritten. target-dir defaults to
the current directory.

  --dry-run   print what would be created, write nothing
  --pack NAME start from an industry pack: copy its answer sheet to
              target-dir/BUSINESS.md when no sheet is there, then build.
              A sheet that exists is kept and the pack is refused
  --packs     list the packs under examples/packs and stop
  --sops      rehearse every procedure: print each SOP.md as a run sheet with
              its trigger, owner, number and steps, and say whether it can
              run. Writes nothing and does no step
  --sop FOLDER  rehearse the one function in that folder
  -h, --help  this text

Run it before icm-plan.sh and icm-apply.sh, so the workspace map and the
root routing are written around the folders it made.

Exit 0 built or nothing to build, 1 a row was refused, 2 usage or environment.
ICM_EOF
}

DRY=0
TARGET=""
PACK=""
SOPS=0
SOP_ONE=""
PACKS_DIR="$ICM_HOME/examples/packs"
while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) DRY=1 ;;
        --packs)
            # A pack is a folder holding an answer sheet. The list is the disk.
            for _pk_d in "$PACKS_DIR"/*/; do
                [ -f "${_pk_d}BUSINESS.md.tmpl" ] || continue
                _pk_n=${_pk_d%/}
                printf '%s\n' "${_pk_n##*/}"
            done
            exit 0 ;;
        --sops) SOPS=1 ;;
        --sop)
            [ $# -ge 2 ] || { printf 'FAIL --sop needs a function folder\n' >&2; exit 2; }
            SOPS=1
            SOP_ONE=${2%/}
            shift ;;
        --sop=*) SOPS=1; SOP_ONE=${1#--sop=}; SOP_ONE=${SOP_ONE%/} ;;
        --pack)
            [ $# -ge 2 ] || { printf 'FAIL --pack needs a name. List them with --packs\n' >&2; exit 2; }
            PACK="$2"
            shift ;;
        --pack=*) PACK="${1#--pack=}" ;;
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
SHEET="$TARGET/BUSINESS.md"
if [ -n "$PACK" ]; then
    # A name is one folder under the packs folder: no slash, no dot start.
    case "$PACK" in
        ""|*/*|.*|-*) printf 'FAIL not a pack name: %s. List them with --packs\n' "$PACK" >&2; exit 2 ;;
    esac
    [ -f "$PACKS_DIR/$PACK/BUSINESS.md.tmpl" ] || { printf 'FAIL no pack named %s. List them with --packs\n' "$PACK" >&2; exit 2; }
    if [ -e "$SHEET" ] || [ -L "$SHEET" ]; then
        printf 'FAIL %s already holds a BUSINESS.md, which is kept. Drop --pack to build from it\n' "$TARGET" >&2
        exit 2
    fi
    if [ "$DRY" -eq 1 ]; then
        printf 'would copy the %s pack sheet to BUSINESS.md\n' "$PACK"
        SHEET="$PACKS_DIR/$PACK/BUSINESS.md.tmpl"
    else
        cp "$PACKS_DIR/$PACK/BUSINESS.md.tmpl" "$SHEET"
        printf 'ok   copied the %s pack sheet to BUSINESS.md. Every row is yours to change\n' "$PACK"
    fi
fi
[ -f "$SHEET" ] || { printf 'FAIL no BUSINESS.md in %s. Fill in the business answer sheet and save it there\n' "$TARGET" >&2; exit 2; }

icm_init "$TARGET"
trap 'icm_cleanup' EXIT
ROWS="$ICM_TMPDIR/biz.rows"
TAB=$(printf '\t')

# Folder | Purpose | Trigger | Owner | Judged on, under "## Functions".
awk -F '|' '
    function trim(x) { gsub(/^[ \t]+|[ \t]+$/, "", x); return x }
    /^## / { on = ($0 == "## Functions"); next }
    on != 1 { next }
    /^\|/ {
        f = trim($2); gsub(/`/, "", f); sub(/\/$/, "", f)
        if (f == "" || f == "Folder" || f ~ /^-+$/) next
        printf "%s\t%s\t%s\t%s\t%s\n", f, trim($3), trim($4), trim($5), trim($6)
    }' "$SHEET" > "$ROWS"

printf '%s\n' '# icm-business'
printf 'target:   %s\n\n' "$TARGET"
if [ ! -s "$ROWS" ]; then
    printf 'note BUSINESS.md lists no functions yet, nothing to build\n'
    exit 0
fi

BAD=0
seg_ok() {
    case "$1" in
        ''|[!a-z]*|*[!a-z0-9-]*) return 1 ;;
        skills|raw|wiki|output) return 1 ;;
    esac
    return 0
}

put() {
    # put <relpath> : body on stdin. Creates, or keeps what is there.
    if [ -e "$TARGET/$1" ] || [ -L "$TARGET/$1" ]; then
        cat > /dev/null
        printf 'note kept     %s\n' "$1"
        return 0
    fi
    if [ "$DRY" -eq 1 ]; then
        cat > /dev/null
        printf 'ok   would create %s\n' "$1"
        return 0
    fi
    mkdir -p "$(dirname -- "$TARGET/$1")" && cat > "$TARGET/$1"
    printf 'ok   created  %s\n' "$1"
}

val() {
    if [ -n "$1" ] && [ "$1" != "-" ]; then printf '%s' "$1"; else printf 'not set'; fi
}

# ------------------------------------------------------------ rehearsal ---
# A dry run of the procedures, not of the build. Each SOP.md is read as a run
# sheet: what fires it, who owns it, the number it moves, the steps in order.
# A procedure can run when its trigger is set, it has at least one written
# step, and every path a step names is on disk. Nothing is written and no
# step is done: every step line is printed as it stands in the file.
if [ "$SOPS" -eq 1 ]; then
    R_OK=0
    R_BAD=0
    R_SEEN=0
    R_STEPS="$ICM_TMPDIR/biz.steps"
    R_TOK="$ICM_TMPDIR/biz.tok"
    while IFS="$TAB" read -r B_F B_PURPOSE B_TRIGGER B_OWNER B_JUDGED; do
        [ -n "$B_F" ] || continue
        if [ -n "$SOP_ONE" ] && [ "$B_F" != "$SOP_ONE" ]; then
            continue
        fi
        R_SEEN=1
        printf -- '-- %s --\n' "$B_F"
        R_FILE="$TARGET/$B_F/SOP.md"
        if [ ! -f "$R_FILE" ]; then
            printf 'FAIL %s/SOP.md does not exist. run icm-business.sh, it writes one\n\n' "$B_F"
            R_BAD=$((R_BAD + 1))
            continue
        fi
        R_TRIG=$(awk '/^## / { on = ($0 == "## Trigger"); next } on && NF { print; exit }' "$R_FILE")
        awk '/^## / { on = ($0 == "## Steps"); next } on && /^[0-9]+\. / { print }' "$R_FILE" > "$R_STEPS"
        R_N=$(awk 'END { print NR + 0 }' "$R_STEPS")
        printf 'trigger  %s\n' "$(val "$R_TRIG")"
        printf 'owner    %s\n' "$(val "$B_OWNER")"
        R_SC=""
        if [ -f "$TARGET/SCORECARD.md" ]; then
            R_SC=$(awk -F '|' -v f="\`$B_F/\`" '
                function trim(x) { gsub(/^[ \t]+|[ \t]+$/, "", x); return x }
                trim($2) == f { printf "%s. target %s, last %s, as of %s", trim($3), trim($4), trim($5), trim($6); exit }
            ' "$TARGET/SCORECARD.md")
        fi
        printf 'judged   %s\n' "$(val "$R_SC")"
        R_WHY=""
        case "$R_TRIG" in
            ""|"not set") R_WHY="its trigger is not set" ;;
        esac
        if [ "$R_N" -eq 0 ]; then
            R_WHY="it has no numbered step under Steps"
        elif grep -q -F 'Not written yet' "$R_STEPS"; then
            R_WHY="its steps are not written yet"
        fi
        sed 's/^/would    /' "$R_STEPS"
        # A backticked token with a slash or ending .md is a path claim.
        awk '{
            n = split($0, part, "`")
            for (i = 2; i <= n; i += 2) {
                t = part[i]
                if (t ~ /[ <>{}*$|]/) continue
                if (t ~ /\// || t ~ /\.md$/) print t
            }
        }' "$R_STEPS" | awk '!seen[$0]++' > "$R_TOK"
        R_P=0
        R_MISS=0
        while IFS= read -r R_T; do
            [ -n "$R_T" ] || continue
            R_P=$((R_P + 1))
            R_C=${R_T%/}
            if [ -e "$TARGET/$B_F/$R_C" ] || [ -e "$TARGET/$R_C" ]; then
                :
            else
                printf 'FAIL a step names %s, which is not on disk\n' "$R_T"
                R_MISS=1
            fi
        done < "$R_TOK"
        if [ -n "$R_WHY" ]; then
            printf 'FAIL %s/SOP.md cannot run: %s\n\n' "$B_F" "$R_WHY"
            R_BAD=$((R_BAD + 1))
        elif [ "$R_MISS" -eq 1 ]; then
            printf 'FAIL %s/SOP.md cannot run: a path it names is missing\n\n' "$B_F"
            R_BAD=$((R_BAD + 1))
        else
            printf 'ok   %s/SOP.md can run: %d step(s), %d path(s) on disk\n\n' "$B_F" "$R_N" "$R_P"
            R_OK=$((R_OK + 1))
        fi
    done < "$ROWS"
    if [ "$R_SEEN" -eq 0 ]; then
        printf 'FAIL BUSINESS.md lists no function in the folder %s\n' "$SOP_ONE" >&2
        exit 2
    fi
    printf '%d procedure(s) can run, %d cannot. Nothing was written and no step was done.\n' "$R_OK" "$R_BAD"
    [ "$R_BAD" -eq 0 ] || exit 1
    exit 0
fi

DEPTS="$ICM_TMPDIR/biz.depts"
: > "$DEPTS"
N=0
while IFS="$TAB" read -r B_F B_PURPOSE B_TRIGGER B_OWNER B_JUDGED; do
    [ -n "$B_F" ] || continue
    case "$B_F" in
        */*/*) printf 'FAIL %s is more than two folders deep. A function is one folder, or a department then a function\n' "$B_F"; BAD=1; continue ;;
        */*)   B_DEPT=${B_F%%/*}; B_NAME=${B_F#*/} ;;
        *)     B_DEPT=""; B_NAME="$B_F" ;;
    esac
    if ! seg_ok "$B_NAME" || { [ -n "$B_DEPT" ] && ! seg_ok "$B_DEPT"; }; then
        printf 'FAIL %s is not a usable folder name. Lowercase letters, digits and dashes, starting with a letter, and not skills, raw, wiki or output\n' "$B_F"
        BAD=1
        continue
    fi
    N=$((N + 1))
    [ -z "$B_DEPT" ] || printf '%s\t%s\t%s\n' "$B_DEPT" "$B_NAME" "$(val "$B_PURPOSE")" >> "$DEPTS"
    put "$B_F/SOP.md" <<ICM_EOF
# $B_NAME - Procedure

How this function runs. The job card beside it says what to load; this says what to do.

## Purpose

$(val "$B_PURPOSE")

## Trigger

$(val "$B_TRIGGER")

## Steps

1. Not written yet. Write the steps the way the work is done today, one line each.

## Owner

$(val "$B_OWNER")

## Judged On

$(val "$B_JUDGED")

## Escalation

Call the owner only on a call the root \`GOAL.md\` lists. Anything else: decide, act, log it. A step this page does not cover is a miss line in the ledger, not a stop.
ICM_EOF
    put "$B_F/CONTEXT.md" <<ICM_EOF
# $B_NAME - Job Card

Layer 2.

## Purpose

$(val "$B_PURPOSE")

## Inputs

| Source | File | Scope | Why |
|---|---|---|---|
| Procedure | \`SOP.md\` | full file | the steps, the owner, the number |

## Process

1. Read \`SOP.md\`. Do the steps in order.
2. Use only the skills this card lists. A skill this function alone uses lives in a skills folder here; a shared one lives at the root.
3. Work until the job is done. Call the owner only on a call the root \`GOAL.md\` lists.
4. On the way out, rewrite the root \`STATE.md\` and run the Session Close in the root \`CONTEXT.md\`.

## Outputs

| Artifact | Location | Format |
|---|---|---|
| The work the procedure names | this folder | as the procedure says |

## Routing

| When | Go to |
|---|---|
| Not this job | \`../CONTEXT.md\` |
ICM_EOF
done < "$ROWS"

# One card per department, routing to the functions it holds.
cut -f 1 "$DEPTS" | sort -u > "$ICM_TMPDIR/biz.dnames"
while IFS= read -r B_D; do
    [ -n "$B_D" ] || continue
    {
        printf '# %s - Department\n\nLayer 2. Routing inside the department.\n\n' "$B_D"
        printf '## Purpose\n\nHold the functions below and send each job to the right one.\n\n'
        printf '## Inputs\n\n| Source | File | Scope | Why |\n|---|---|---|---|\n| Business | `../BUSINESS.md` | the rows for this department | what each function is for |\n\n'
        printf '## Process\n\n1. Pick the row that matches the job.\n2. Go to that card and follow it.\n\n'
        printf '## Outputs\n\n| Artifact | Location | Format |\n|---|---|---|\n| Nothing of its own | the function folders | - |\n\n'
        printf '## Routing\n\n| When | Go to |\n|---|---|\n'
        awk -F "$TAB" -v d="$B_D" '$1 == d { printf "| %s | `%s/CONTEXT.md` |\n", $3, $2 }' "$DEPTS"
        printf '| Not this department | `../CONTEXT.md` |\n'
    } | put "$B_D/CONTEXT.md"
done < "$ICM_TMPDIR/biz.dnames"

# The scorecard: one row per function, the number it is judged on. Created
# once, then only ever appended to, so the numbers an agent wrote stay put.
SC="SCORECARD.md"
if [ ! -e "$TARGET/$SC" ]; then
    {
        printf '# %s - Scorecard\n\n' "$(basename "$TARGET")"
        printf 'One row per function in `BUSINESS.md`: the number it is judged on, the target, the last reading. Update Last and As of when the number is read. Never delete a row.\n\n'
        printf '## Numbers\n\n| Function | Judged on | Target | Last | As of |\n|---|---|---|---|---|\n'
    } | put "$SC"
fi
while IFS="$TAB" read -r B_F B_PURPOSE B_TRIGGER B_OWNER B_JUDGED; do
    [ -n "$B_F" ] || continue
    [ -f "$TARGET/$B_F/CONTEXT.md" ] || [ "$DRY" -eq 1 ] || continue
    if [ -f "$TARGET/$SC" ] && grep -q -F -- "| \`$B_F/\` |" "$TARGET/$SC"; then
        continue
    fi
    if [ "$DRY" -eq 1 ]; then
        printf 'ok   would add the scorecard row for %s\n' "$B_F"
    else
        printf '| `%s/` | %s | not set | not read | not yet |\n' "$B_F" "$(val "$B_JUDGED")" >> "$TARGET/$SC"
        printf 'ok   scorecard row added for %s\n' "$B_F"
    fi
done < "$ROWS"

# The map. A folder on disk and missing from the workspace map has one right
# answer, add it, so the script adds it: lines go into the fenced map and no
# other byte of IDENTITY.md moves. The file is copied aside first.
ID="$TARGET/IDENTITY.md"
if [ -f "$ID" ] && [ "$DRY" -eq 0 ]; then
    WANT="$ICM_TMPDIR/biz.want"
    {
        # Every top level entry on disk belongs on the map, a shared skills
        # folder added by hand included.
        icm_top_entries "$TARGET" | while IFS= read -r B_E; do
            [ -n "$B_E" ] || continue
            if [ -d "$TARGET/$B_E" ]; then printf 'T\t%s/\n' "$B_E"; else printf 'T\t%s\n' "$B_E"; fi
        done
        while IFS="$TAB" read -r B_F B_REST; do
            [ -f "$TARGET/$B_F/CONTEXT.md" ] || continue
            case "$B_F" in
                */*) printf 'T\t%s/\n' "${B_F%%/*}"; printf 'N\t%s/\t%s/\n' "${B_F%%/*}" "${B_F#*/}" ;;
                *)   printf 'T\t%s/\n' "$B_F" ;;
            esac
        done < "$ROWS"
    } | awk '!seen[$0]++' > "$WANT"
    awk -F '\t' -v want="$WANT" '
        BEGIN {
            while ((getline l < want) > 0) { n++; split(l, p, "\t"); kind[n] = p[1]; a[n] = p[2]; b[n] = p[3] }
            FS = "\n"
        }
        { line[NR] = $0 }
        END {
            for (i = 1; i <= NR; i++) {
                if (line[i] ~ /^```/) { if (open == 0) { open = i } else if (close_ == 0) { close_ = i } }
            }
            if (open == 0 || close_ == 0) { for (i = 1; i <= NR; i++) print line[i]; exit }
            last = 0
            for (i = open + 1; i < close_; i++) {
                x = line[i]
                if (x ~ /^(├|└)── /) {
                    last = i
                    nm = x; sub(/^(├|└)── /, "", nm); sub(/ +#.*$/, "", nm); sub(/ +$/, "", nm)
                    top[nm] = i; if (nm !~ /\/$/) top[nm "/"] = i
                } else if (x ~ /── /) {
                    nm = x; sub(/^.*── /, "", nm); sub(/ +#.*$/, "", nm); sub(/ +$/, "", nm)
                    sub_[cur_top() SUBSEP nm] = 1
                }
                owner[i] = last
            }
            for (k = 1; k <= n; k++) {
                if (kind[k] == "T" && !(a[k] in top)) { addtop[++nt] = a[k]; top[a[k]] = -nt }
            }
            for (k = 1; k <= n; k++) {
                if (kind[k] != "N") continue
                t = top[a[k]]; have = 0
                if (t > 0) {
                    for (i = t + 1; i < close_ && line[i] !~ /^(├|└)── /; i++) {
                        nm = line[i]; sub(/^.*── /, "", nm); sub(/ +#.*$/, "", nm); sub(/ +$/, "", nm)
                        if (nm == b[k]) have = 1
                    }
                }
                if (!have) { nn++; nsub_top[nn] = a[k]; nsub[nn] = b[k] }
            }
            for (i = 1; i <= NR; i++) {
                if (i == last && nt > 0) {
                    for (k = 1; k <= nt; k++) {
                        print "├── " addtop[k]
                        for (j = 1; j <= nn; j++) if (nsub_top[j] == addtop[k]) print "│   ├── " nsub[j]
                    }
                }
                print line[i]
                for (j = 1; j <= nn; j++) {
                    if (top[nsub_top[j]] == i) print (line[i] ~ /^└/ ? "    " : "│   ") "├── " nsub[j]
                }
            }
        }
        function cur_top() { return last }
    ' "$ID" > "$ICM_TMPDIR/biz.identity"
    if ! cmp -s "$ID" "$ICM_TMPDIR/biz.identity"; then
        mkdir -p "$TARGET/.icm/map-backup"
        cp "$ID" "$TARGET/.icm/map-backup/IDENTITY.md.$(date '+%Y%m%dT%H%M%S')"
        cat "$ICM_TMPDIR/biz.identity" > "$ID"
        printf 'ok   IDENTITY.md map: the new folders were added, the old copy is under .icm/map-backup\n'
    fi
fi

printf '\n'
if [ "$BAD" -eq 1 ]; then
    printf 'result: FAIL, a row was refused. Fix BUSINESS.md and run again\n'
    exit 1
fi
printf 'ok   %s function(s) read from BUSINESS.md\n' "$N"
if [ "$DRY" -eq 0 ]; then
    printf 'note next: scripts/icm-plan.sh, then scripts/icm-apply.sh, so the map and the routing are written around these folders\n'
fi
printf 'result: clean\n'
exit 0
