#!/bin/sh
# icm-loop.sh - the librarian for the loop.
#
# Six jobs, all mechanical, none of them judgment:
#   --index   read _log/LOOP-LEDGER.md, every close file under _log/closes and
#             the workspace, write _log/SKILL-INDEX.md: one row per skill, job
#             card and rule book, with use counts, open misses, recurrences
#             and a verdict word from the kill rules.
#   --starve  the starvation check alone: real work in the window and not one
#             miss line means the write back is not firing.
#   --block   print the Session Close block between markers, for a host that is
#             not an ICM workspace and needs the write back pasted into whatever
#             file it loads on every run.
#   --consolidate  read wiki/ and the record, print a forge proposal for every
#             pair of table rows that give one fact two values and for every
#             Outdated block with no pointer, then the months old enough to
#             roll up. Every evidence line is quoted with its path and line
#             number. It writes nothing.
#   --replay  walk the record a day at a time and hold it to its word: in
#             time order, every line in a counted shape, every scorecard
#             reading backed by a line that day. It writes nothing.
#
#   --synthesise  read the record, STATE.md and wiki/index.md and write
#             SYNTHESIS.md, a derived page that holds the handoff to account:
#             every In Flight and Next Action line marked HELD or STALE.
#
# It writes two files and no others: <target>/_log/SKILL-INDEX.md in --index
# mode and <target>/SYNTHESIS.md in --synthesise mode. It never touches the ledger, a rule book, a job card or a skill. The
# index is a compiled artifact, overwritten every run: the ledger is the record.
#
# No model is needed to run it. A cron, a CI job or a shell alias gets the same
# index a model would, which is the point: the loop must not depend on which
# agent is over the top of it.
#
# The closes folder is how many agents write at once without a collision. Two
# pull requests that append to the same ledger file both change its last line,
# and the second one conflicts. Two pull requests that each add their own file
# never touch the same path. So an agent that closes through a pull request
# writes its lines into one new file under log.closes, named
# YYYY-MM-DD-<who>-<what>.md, and this script reads the ledger first and then
# every such file in name order, as one record. The ledger file stays the
# record of everything written before the folder existed.
#
# POSIX sh only. No bashisms. No python required.

set -e

usage() {
    cat <<'ICM_USAGE'
usage: icm-loop.sh [--index] [--starve] [--block] [--consolidate] [--replay]
                   [--synthesise] [--today YYYY-MM-DD] [-h|--help] [target-dir]

Compiles the skill index from the ledger, or checks it for starvation, or
prints the Session Close block. target-dir defaults to the current directory.
With no mode flag, --index runs.

  --index         read _log/LOOP-LEDGER.md and every close file under
                  _log/closes, write _log/SKILL-INDEX.md, print it
  --starve        starvation check only, nothing written
  --block         print the Session Close block between its markers, nothing written
  --consolidate   print a proposal for each wiki contradiction and each Outdated
                  block with no pointer, then the ledger roll up, nothing written
  --replay        walk the record a day at a time: time order, line shapes and
                  every scorecard reading backed by a line that day, nothing written
  --synthesise    read the record, STATE.md and wiki/index.md, write SYNTHESIS.md:
                  a derived page that marks every In Flight and Next Action
                  line HELD or STALE against the record and the tags on disk
  --today DATE    count windows back from DATE instead of today (tests, replays)
  -h, --help      this text

Windows and thresholds come from the loop section of icm.defaults.json.

Exit: 0 clean, 1 a verdict or the starvation check is waiting on a human,
2 refused (no ledger, bad target, usage error).
ICM_USAGE
}

ICM_SELF=$(cd -P -- "$(dirname -- "$0")" && pwd -P)
ICM_HOME=$(cd -P -- "$ICM_SELF/.." && pwd -P)
. "$ICM_HOME/scripts/icm_lib.sh"

TARGET=""
MODE=""
TODAY=""

set_mode() {
    if [ -n "$MODE" ] && [ "$MODE" != "$1" ]; then
        printf 'FAIL one mode at a time: --%s and --%s\n' "$MODE" "$1" >&2
        exit 2
    fi
    MODE="$1"
}

while [ $# -gt 0 ]; do
    case "$1" in
        --index)   set_mode index ;;
        --starve)  set_mode starve ;;
        --block)   set_mode block ;;
        --consolidate) set_mode consolidate ;;
        --replay)  set_mode replay ;;
        --synthesise|--synthesize) set_mode synthesise ;;
        --today)
            [ $# -ge 2 ] || { printf 'FAIL --today needs a date\n' >&2; exit 2; }
            TODAY="$2"
            shift ;;
        --today=*) TODAY="${1#--today=}" ;;
        -h|--help) usage; exit 0 ;;
        --*)       printf 'FAIL unknown flag: %s\n' "$1" >&2; usage >&2; exit 2 ;;
        *)
            if [ -n "$TARGET" ]; then
                printf 'FAIL more than one target given: %s\n' "$1" >&2
                exit 2
            fi
            TARGET="$1"
            ;;
    esac
    shift
done

[ -n "$MODE" ] || MODE=index
[ -n "$TARGET" ] || TARGET="."
[ -n "$TODAY" ] || TODAY=$(icm_today)
case "$TODAY" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) : ;;
    *) printf 'FAIL --today wants YYYY-MM-DD, got: %s\n' "$TODAY" >&2; exit 2 ;;
esac
_td_y=${TODAY%%-*}; _td_m=${TODAY#*-}; _td_m=${_td_m%-*}; _td_d=${TODAY##*-}
if ! icm_is_calendar_date "$_td_y" "${_td_m#0}" "${_td_d#0}"; then
    printf 'FAIL --today is not a calendar date: %s\n' "$TODAY" >&2
    exit 2
fi

# --block needs no workspace. Everything else does.
if [ "$MODE" = block ]; then
    printf '%s\n' '<!-- ICM-LOOP:START -->'
    icm_body_session_close
    printf '%s\n' '<!-- ICM-LOOP:END -->'
    exit 0
fi

TARGET=$(icm_require_target "$TARGET") || exit 2
icm_init "$TARGET"
icm_trap_default

LEDGER=$(icm_key_path "$TARGET" log.ledger "_log/LOOP-LEDGER.md") || exit 2
_ix_use=read
if [ "$MODE" = index ]; then
    _ix_use=write
fi
INDEX=$(icm_key_path "$TARGET" log.skill_index "_log/SKILL-INDEX.md" "$_ix_use") || exit 2
STARVE_DAYS=$(icm_json_num "$ICM_DEFAULTS" loop.starve_days 7)
RECENT_DAYS=$(icm_json_num "$ICM_DEFAULTS" loop.recent_days 30)
ARCHIVE_DAYS=$(icm_json_num "$ICM_DEFAULTS" loop.archive_days 60)
SEV3_N=$(icm_json_num "$ICM_DEFAULTS" loop.hole_sev3_count 1)
SEV2_N=$(icm_json_num "$ICM_DEFAULTS" loop.hole_sev2_count 2)
RECUR_N=$(icm_json_num "$ICM_DEFAULTS" loop.recurrence_rewrite_count 2)
CWB_N=$(icm_json_num "$ICM_DEFAULTS" loop.check_write_back_uses 3)

CLOSES=$(icm_json_get "$ICM_DEFAULTS" log.closes 2>/dev/null) || CLOSES="_log/closes"
# Config is data. The value names a folder inside the workspace and nothing
# else: no absolute path, no parent step, no empty string.
case "$CLOSES" in
    ""|/*|..|../*|*/..|*/../*)
        icm_die "key log.closes must name a folder inside the workspace, got: $CLOSES" ;;
esac

LEDGER_FILE="$TARGET/$LEDGER"
[ -f "$LEDGER_FILE" ] || icm_die "no ledger at $LEDGER. nothing to index. run: sh \"\$ICM_HOME/scripts/icm-plan.sh\" then icm-apply.sh, or /icm-log miss"

icm_tmp_init
DISK="$ICM_TMPDIR/loop-disk.$$"
ROWS="$ICM_TMPDIR/loop-rows.$$"
RECORD="$ICM_TMPDIR/loop-record.$$"
CLOSELIST="$ICM_TMPDIR/loop-closes.$$"

# -------------------------------------------------------------- the record ---
# The ledger first, then every close file in name order. A close file is a
# regular file under log.closes whose name starts with a date, so a README in
# that folder is never read as a record and a link is never followed. The
# name carries the date, so name order is time order.
cat "$LEDGER_FILE" > "$RECORD"
NCLOSE=0
: > "$CLOSELIST"
if [ -d "$TARGET/$CLOSES" ]; then
    find "$TARGET/$CLOSES" -type f \
        -name '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]-*.md' \
        | LC_ALL=C sort > "$CLOSELIST"
    while IFS= read -r _cl_f; do
        printf '\n' >> "$RECORD"
        cat "$_cl_f" >> "$RECORD"
        NCLOSE=$((NCLOSE + 1))
    done < "$CLOSELIST"
fi

# --------------------------------------------------------- consolidate ---
# Forget and consolidate, the counting half. Read only. It finds two wiki
# table rows that give one fact two values, an Outdated block with no
# pointer, and the months of the record old enough to roll up. Every line
# it prints as evidence is quoted from a file with its path and line
# number: it restates, it never writes a fact of its own, and it changes
# no file. The forge appends the blocks; a human or the forge marks the
# older line.
if [ "$MODE" = consolidate ]; then
    WIKILINES="$ICM_TMPDIR/loop-wiki.$$"
    WIKILIST="$ICM_TMPDIR/loop-wikilist.$$"
    : > "$WIKILINES"
    : > "$WIKILIST"
    if [ -d "$TARGET/wiki" ] && [ ! -L "$TARGET/wiki" ]; then
        find "$TARGET/wiki" -type f -name '*.md' | LC_ALL=C sort > "$WIKILIST"
        while IFS= read -r _co_f; do
            _co_rel=${_co_f#"$TARGET"/}
            case "$_co_rel" in
                wiki/index.md|wiki/log.md) continue ;;
            esac
            ICM_REL="$_co_rel" awk '{ print ENVIRON["ICM_REL"] "\t" NR "\t" $0 }' "$_co_f" >> "$WIKILINES"
        done < "$WIKILIST"
    fi
    FORGE=$(icm_key_path "$TARGET" log.forge_proposals "_log/FORGE-PROPOSALS.md") || exit 2
    _co_next=1
    if [ -f "$TARGET/$FORGE" ]; then
        _co_last=$(sed -n "s/^## FP-$TODAY-\\([0-9][0-9]*\\) .*/\\1/p" "$TARGET/$FORGE" | sort -n | tail -n 1)
        if [ -n "$_co_last" ]; then
            _co_next=$((${_co_last#0} + 1))
        fi
    fi
    awk -v today="$TODAY" -v archive="$ARCHIVE_DAYS" -v next_id="$_co_next" \
        -v record="$RECORD" -v ledger="$LEDGER" '
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function isdate(s) { return s ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/ }
function dn(s,   y, m, d, a, yy, mm) {
    y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
    a = int((14 - m) / 12); yy = y + 4800 - a; mm = m + 12 * a - 3
    return d + int((153 * mm + 2) / 5) + 365 * yy + int(yy / 4) - int(yy / 100) + int(yy / 400) - 32045
}
function endblock() {
    if (inq && !qptr) { np++; prel[np] = qrel; pln[np] = qln; ptext[np] = qtext }
    inq = 0
}
function head(path) {
    nprop++
    printf "## FP-%s-%02d | %s\n", today, next_id + nprop - 1, path
    printf "- Status: proposed (unattended run)\n- Kind: edit\n"
}
{
    t = index($0, "\t"); rel = substr($0, 1, t - 1); rest = substr($0, t + 1)
    t = index(rest, "\t"); ln = substr(rest, 1, t - 1); line = substr(rest, t + 1)
    if (rel != cur) { endblock(); cur = rel; sec = 0; prevrow = 0 }
    if (line ~ /^## /) sec++
    if (line ~ /^>[ \t]*Updated:/) { u = line; sub(/^>[ \t]*Updated:[ \t]*/, "", u); upd[rel] = trim(u) }
    if (line ~ /^>[ \t]*\*\*Status:[ \t]*(Outdated|Disputed)/) {
        endblock()
        retired[rel, sec] = 1
        if (line ~ /Outdated/) { inq = 1; qptr = 0; qrel = rel; qln = ln; qtext = line }
    } else if (inq) {
        if (line ~ /^>/) { if (line ~ /Superseded by/) qptr = 1 }
        else endblock()
    }
    if (line ~ /^\|/) {
        if (line ~ /^[ \t|:-]+$/) { if (prevrow) drop[prevrow] = 1; prevrow = 0 }
        else { n++; rrel[n] = rel; rln[n] = ln; rtext[n] = line; rsec[n] = sec; prevrow = n }
    } else prevrow = 0
}
END {
    endblock()
    print "# CONSOLIDATE"
    print ""
    print "Read only. Every evidence line below is quoted from a file, with its path and line number. Nothing here is a new fact, and no file was changed."
    print ""
    print "## Proposals"
    print ""
    for (i = 1; i <= n; i++) {
        if (drop[i] || ((rrel[i], rsec[i]) in retired)) continue
        row = rtext[i]
        sub(/^\|[ \t]*/, "", row); sub(/[ \t]*\|[ \t]*$/, "", row)
        nc = split(row, cell, "|")
        if (nc < 2) continue
        val = trim(cell[nc])
        if (val == "") continue
        key = ""
        for (c = 1; c < nc; c++) key = key "|" tolower(trim(cell[c]))
        if (!(key in first)) { first[key] = i; fval[key] = val; continue }
        if (fval[key] == val) continue
        j = first[key]
        a = rrel[j]; b = rrel[i]
        head(a)
        print "- Hole: two wiki lines give one fact two values"
        printf "- Evidence: `%s:%s` reads `%s`. `%s:%s` reads `%s`.\n", a, rln[j], rtext[j], b, rln[i], rtext[i]
        if (a != b && isdate(upd[a]) && isdate(upd[b]) && upd[a] != upd[b]) {
            if (upd[a] < upd[b]) { old = a; new = b } else { old = b; new = a }
            printf "- Smallest edit: `%s` was updated %s and `%s` was updated %s. Put a `Status: Outdated` block with a `Superseded by` pointer to `%s` in the section of `%s` that holds the line. Change neither value.\n", old, upd[old], new, upd[new], new, old
        } else {
            print "- Smallest edit: the files do not say which is newer. Put a `Status: Disputed` block naming both sources in each section that holds a line. Change neither value."
        }
        print "- Test that proves it: `icm-loop.sh --consolidate` prints no proposal for these two lines"
        print ""
    }
    for (i = 1; i <= np; i++) {
        head(prel[i])
        print "- Hole: a claim is marked Outdated and nothing says what replaced it"
        printf "- Evidence: `%s:%s` reads `%s`. No line of that block says `Superseded by`.\n", prel[i], pln[i], ptext[i]
        print "- Smallest edit: add one line to the block, `> Superseded by <the newer source>.`, naming a source on disk"
        print "- Test that proves it: `icm-loop.sh --consolidate` prints no proposal for this block"
        print ""
    }
    if (nprop == 0) { print "none"; print "" }
    tnow = dn(today)
    while ((getline line < record) > 0) {
        if (line !~ /^\|/) continue
        nf = split(line, f, "|")
        d = trim(f[2])
        if (!isdate(d)) continue
        mo = substr(d, 1, 7)
        if (!(mo in mseen)) { mseen[mo] = 1; months[++nm] = mo; mnew[mo] = d }
        if (d > mnew[mo]) mnew[mo] = d
        k = trim(f[3])
        if (k == "Miss") { miss[mo]++; if (trim(f[4]) + 0 >= 3) sev3[mo]++ }
        else if (k == "Use") use[mo]++
        else if (k == "Patched") pat[mo]++
        else if (nf == 7) call[mo]++
        else task[mo]++
    }
    close(record)
    print "## Ledger roll up"
    print ""
    printf "Months whose newest line is more than %d days old. The lines stay in `%s`, which is append only. This is the count, so a reader can skip them.\n\n", archive, ledger
    print "| Month | Tasks | Calls | Misses | Sev 3 | Uses | Patched |"
    print "|---|---|---|---|---|---|---|"
    # months in time order: a simple insertion sort, the list is short
    for (i = 2; i <= nm; i++) {
        v = months[i]
        for (j = i - 1; j >= 1 && months[j] > v; j--) months[j + 1] = months[j]
        months[j + 1] = v
    }
    rolled = 0
    for (i = 1; i <= nm; i++) {
        mo = months[i]
        if (tnow - dn(mnew[mo]) <= archive) continue
        rolled++
        printf "| %s | %d | %d | %d | %d | %d | %d |\n", mo, task[mo], call[mo], miss[mo], sev3[mo], use[mo], pat[mo]
    }
    if (rolled == 0) print "| none | 0 | 0 | 0 | 0 | 0 | 0 |"
    print ""
    printf "%d proposal(s), %d month(s) rolled up.\n", nprop, rolled
    exit (nprop > 0) ? 1 : 0
}' "$WIKILINES"
    exit $?
fi

# -------------------------------------------------------------- replay ---
# The audit trail, walked. Read only. The record is replayed a day at a time
# and held to what it claims to be: every Miss, Use and Patched line in the
# shape the loop counts, no date that is not a day, a line out of time order
# shown, and every reading on the scorecard backed
# by a line in the record on the day it was read. A break is a line the
# record cannot stand behind. Nothing is written.
if [ "$MODE" = replay ]; then
    SCORE="$TARGET/SCORECARD.md"
    [ -f "$SCORE" ] || SCORE=/dev/null
    awk -F '|' -v today="$TODAY" -v ledger="$LEDGER" -v ledgerfile="$LEDGER_FILE" -v score="$SCORE" -v target="$TARGET" -v closelist="$CLOSELIST" '
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function isdate(s,   y, m, d, dim) {
    if (s !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) return 0
    y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
    if (m < 1 || m > 12 || d < 1) return 0
    dim = 31
    if (m == 4 || m == 6 || m == 9 || m == 11) dim = 30
    if (m == 2) dim = ((y % 4 == 0 && y % 100 != 0) || y % 400 == 0) ? 29 : 28
    return d <= dim
}
function brk(msg) { nbrk++; bmsg[nbrk] = msg }
function rel(file) { return file == ledgerfile ? ledger : substr(file, length(target) + 2) }
function count(file, inledger,   line, n, f, nf, d, k, ln, prev, prevln) {
    ln = 0; prev = ""
    while ((getline line < file) > 0) {
        ln++
        if (line !~ /^\|/) continue
        nf = split(line, f, "|")
        d = trim(f[2])
        if (d !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) continue
        if (!isdate(d)) { brk(sprintf("%s:%d is dated %s, which is not a calendar date", rel(file), ln, d)); continue }
        if (d > today) brk(sprintf("%s:%d is dated %s, after today, %s", rel(file), ln, d, today))
        if (inledger && prev != "" && d < prev) {
            nwarn++
            wmsg[nwarn] = sprintf("%s:%d is dated %s, below line %d dated %s. A merge or a back-dated line: it cannot be fixed without rewriting the record, so it is shown, not failed", ledger, ln, d, prevln, prev)
        }
        if (inledger) { prev = d; prevln = ln }
        total++
        if (!(d in dseen)) { dseen[d] = 1; days[++nd] = d }
        dlines[d]++
        k = trim(f[3])
        if (k == "Miss") {
            dmiss[d]++
            if (nf != 8) brk(sprintf("%s:%d is a Miss line with %d column(s), the shape has 6", rel(file), ln, nf - 2))
            else if (trim(f[4]) !~ /^[123]$/) brk(sprintf("%s:%d is a Miss line with sev %s, sev is 1, 2 or 3", rel(file), ln, trim(f[4])))
        } else if (k == "Use") {
            duse[d]++
            if (nf != 9) brk(sprintf("%s:%d is a Use line with %d column(s), the shape has 7", rel(file), ln, nf - 2))
            else if (trim(f[7]) !~ /^(ok|rework|abandoned)$/) brk(sprintf("%s:%d is a Use line with outcome %s, outcome is ok, rework or abandoned", rel(file), ln, trim(f[7])))
        } else if (k == "Patched") {
            dpat[d]++
            if (nf != 6) brk(sprintf("%s:%d is a Patched line with %d column(s), the shape has 4", rel(file), ln, nf - 2))
        } else if (nf == 7) dcall[d]++
        else dtask[d]++
    }
    close(file)
}
BEGIN {
    count(ledgerfile, 1)
    while ((getline cf < closelist) > 0) if (cf != "") count(cf, 0)
    for (i = 2; i <= nd; i++) {
        v = days[i]
        for (j = i - 1; j >= 1 && days[j] > v; j--) days[j + 1] = days[j]
        days[j + 1] = v
    }
    print "# REPLAY"
    print ""
    print "Read only. The record, a day at a time."
    print ""
    print "| Day | Lines | Tasks | Calls | Misses | Uses | Patched |"
    print "|---|---|---|---|---|---|---|"
    for (i = 1; i <= nd; i++) {
        d = days[i]
        printf "| %s | %d | %d | %d | %d | %d | %d |\n", d, dlines[d], dtask[d], dcall[d], dmiss[d], duse[d], dpat[d]
    }
    print ""
    nread = 0
    while ((getline line < score) > 0) {
        if (line !~ /^\|/) continue
        nf = split(line, f, "|")
        if (nf < 7) continue
        d = trim(f[6])
        if (d !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) continue
        nread++
        if (!(d in dseen))
            brk(sprintf("SCORECARD.md reads %s as %s on %s, and the record holds no line that day. A number is read off work that was logged", trim(f[2]), trim(f[5]), d))
    }
    if (score != "/dev/null") printf "%d scorecard reading(s) checked against the record.\n\n", nread
    for (i = 1; i <= nwarn; i++) printf "warn %s\n", wmsg[i]
    if (nwarn > 0) print ""
    for (i = 1; i <= nbrk; i++) printf "FAIL %s\n", bmsg[i]
    if (nbrk > 0) print ""
    if (nd > 0) printf "replay %s: %d line(s) across %d day(s), %s to %s, %d break(s)\n", nbrk ? "broke" : "ok", total, nd, days[1], days[nd], nbrk
    else printf "replay %s: no dated line in the record, %d break(s)\n", nbrk ? "broke" : "ok", nbrk
    exit nbrk ? 1 : 0
}'
    exit $?
fi

# ---------------------------------------------------------- synthesise ---
# The handoff held to account. STATE.md is written by hand at Session Close
# and the check holds its shape and its date, not its claims. This mode reads
# the record, STATE.md and wiki/index.md and writes one derived page: where
# things stand, what is owed, what repeats, what is used, the first move, and
# a STATE CHECK that marks every In Flight and Next Action line HELD or STALE
# against the record and the tags on disk. Every line it writes quotes a line
# it read, with its path and line number. It states no fact of its own.
#
# STALE has three mechanical causes and no others:
#   a version the line names is already a tag on disk;
#   a thing the line names by word and number (job 14, PR 44) was last seen
#     in the record on a line, or under a task line, that holds a closing word;
#   the handoff's Updated date is older than the newest record line.
# HELD means the record does not contradict the line. It is not proof.
if [ "$MODE" = synthesise ]; then
    SYN=$(icm_key_path "$TARGET" log.synthesis "SYNTHESIS.md" write) || exit 2
    SYN_MAX=$(icm_json_num "$ICM_DEFAULTS" loop.synthesis_max_lines 40)
    SYN_CLOSED=$(icm_json_get "$ICM_DEFAULTS" loop.closed_words 2>/dev/null) || SYN_CLOSED="closed|shipped|merged|released|tagged|cancelled"
    SYN_FILE="$TARGET/$SYN"
    if [ -L "$SYN_FILE" ] || { [ -e "$SYN_FILE" ] && [ ! -f "$SYN_FILE" ]; }; then
        icm_die "$SYN is not a regular file. nothing was written."
    fi
    if [ -f "$SYN_FILE" ] && ! grep -q '^DERIVED [0-9]' "$SYN_FILE"; then
        icm_die "$SYN exists and does not carry the DERIVED line, so it is yours. nothing was written. move it, then rerun."
    fi
    STATE_FILE="$TARGET/STATE.md"
    [ -f "$STATE_FILE" ] || icm_die "no STATE.md. there is no handoff to hold to account."

    LOC="$ICM_TMPDIR/loop-loc.$$"
    TAGS="$ICM_TMPDIR/loop-tags.$$"
    SYNOUT="$ICM_TMPDIR/loop-syn.$$"
    awk -v p="$LEDGER" '/^\| *[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] *\|/ { printf "%s:%d\t%s\n", p, NR, $0 }' "$LEDGER_FILE" > "$LOC"
    while IFS= read -r _sy_f; do
        [ -n "$_sy_f" ] || continue
        awk -v p="$CLOSES/${_sy_f##*/}" '/^\| *[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9] *\|/ { printf "%s:%d\t%s\n", p, NR, $0 }' "$_sy_f" >> "$LOC"
    done < "$CLOSELIST"

    # Tags are read off the disk, never asked of a git binary: the nearest
    # .git directory at or above the workspace, loose refs and packed refs.
    : > "$TAGS"
    _sy_d="$TARGET"
    while [ -n "$_sy_d" ] && [ "$_sy_d" != "/" ]; do
        if [ -d "$_sy_d/.git" ]; then
            if [ -d "$_sy_d/.git/refs/tags" ]; then
                ( cd "$_sy_d/.git/refs/tags" && find . -type f -print ) | sed 's|^\./||' >> "$TAGS"
            fi
            if [ -f "$_sy_d/.git/packed-refs" ]; then
                sed -n 's|^[0-9a-f]* refs/tags/||p' "$_sy_d/.git/packed-refs" >> "$TAGS"
            fi
            break
        fi
        _sy_d=$(dirname -- "$_sy_d")
    done

    _sy_wiki="/dev/null"
    _sy_src="\`$LEDGER\`, \`STATE.md\`"
    if [ -f "$TARGET/wiki/index.md" ] && [ ! -L "$TARGET/wiki/index.md" ] && [ ! -L "$TARGET/wiki" ]; then
        _sy_wiki="$TARGET/wiki/index.md"
        _sy_src="$_sy_src, \`wiki/index.md\`"
    fi

    awk -F '|' -v today="$TODAY" -v max="$SYN_MAX" -v closedre="$SYN_CLOSED" \
        -v statef="$STATE_FILE" -v tagsf="$TAGS" -v wikif="$_sy_wiki" -v src="$_sy_src" \
        -v ws="$(basename -- "$TARGET")" '
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function clip(s, n) { return (length(s) > n) ? substr(s, 1, n - 3) "..." : s }
function out(s) { o[++no] = s }
# hasword(hay, w): w in hay, not inside a longer word or number. both lower case.
function hasword(hay, w,   i, b, a, rest, off) {
    rest = hay; off = 0
    while ((i = index(rest, w)) > 0) {
        b = (off + i == 1) ? " " : substr(hay, off + i - 1, 1)
        a = substr(hay, off + i + length(w), 1)
        if (b !~ /[a-z0-9]/ && a !~ /[a-z0-9]/) return 1
        off += i; rest = substr(hay, off + 1)
    }
    return 0
}
function closing(s,   i) {
    for (i = 1; i <= ncw; i++) if (hasword(s, cw[i])) return cw[i]
    return ""
}
# check(text): sets verdict and why for one handoff line.
function check(text,   rest, v, id, low, i, last, lastpair, w, nid) {
    verdict = "HELD"; why = ""
    rest = text
    while (match(rest, /v?[0-9]+\.[0-9]+\.[0-9]+/)) {
        v = substr(rest, RSTART, RLENGTH); rest = substr(rest, RSTART + RLENGTH)
        sub(/^v/, "", v)
        if (("v" v) in tag) { verdict = "STALE"; why = "tag v" v " is on disk"; return }
        if (v in tag) { verdict = "STALE"; why = "tag " v " is on disk"; return }
    }
    low = tolower(text); rest = low; nid = 0
    while (match(rest, /[a-z]+ #?[0-9]+/)) {
        id = substr(rest, RSTART, RLENGTH)
        w = substr(rest, RSTART + RLENGTH, 1)
        rest = substr(rest, RSTART + RLENGTH)
        if (w ~ /[0-9.:-]/) continue
        nid++
        last = 0
        for (i = 1; i <= nrec; i++) if (hasword(rlow[i], id)) last = i
        if (last == 0) { if (why == "") why = "no record line names " id; continue }
        w = closing(rlow[last]); lastpair = last
        if (w == "" && rpair[last] > 0) { w = closing(rlow[rpair[last]]); lastpair = rpair[last] }
        if (w != "") {
            verdict = "STALE"
            why = id " was last seen at " rloc[last] " and " rloc[lastpair] " says " w ": " clip(rtxt[lastpair], 90)
            return
        }
        why = id " was last seen open at " rloc[last]
    }
    if (why == "") why = "it names no version and no numbered thing the record could close"
}
BEGIN {
    ncw = split(tolower(closedre), cw, "|")
    while ((getline line < tagsf) > 0) if (line != "") tag[line] = 1
    close(tagsf)
    sec = ""; ln = 0
    while ((getline line < statef) > 0) {
        ln++
        # the page is named after the handoff it checks, not after the folder
        if (ln == 1 && line ~ /^# .* - State$/) { ws = substr(line, 3, length(line) - 10) }
        if (line ~ /^## /) { sec = substr(line, 4); continue }
        if (sec == "Last Agent" && line ~ /^- Updated: *[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/) {
            updated = line; sub(/^- Updated: */, "", updated); updated = substr(updated, 1, 10); updln = ln
        }
        if (line !~ /^- /) continue
        t = trim(substr(line, 3))
        if (t == "" || tolower(t) == "none") continue
        ns[sec]++; st[sec, ns[sec]] = t; sl[sec, ns[sec]] = ln
    }
    close(statef)
    ln = 0
    while ((getline line < wikif) > 0) {
        ln++
        if (line !~ /^\|/) continue
        n = split(line, f, "|")
        if (n < 5) continue
        d = trim(f[4])
        if (d !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) continue
        nwiki++
        if (d >= wnew) {
            wnew = d; wart = trim(f[2]); wln = ln
            # a linked article name is shown as its text: the link is relative to wiki/
            k = index(wart, "](")
            if (substr(wart, 1, 1) == "[" && k > 0) wart = substr(wart, 2, k - 2)
        }
    }
    if (wikif != "/dev/null") close(wikif)
    FS = "\t"
}
{
    loc = $1; row = $2
    n = split(row, f, "|")
    d = trim(f[2]); sel = trim(f[3])
    nrec++; rloc[nrec] = loc; rtxt[nrec] = trim(row); rlow[nrec] = tolower(row); rpair[nrec] = 0
    if (d > newest) newest = d
    if (sel == "Miss") {
        p = trim(f[5]); if (p == "") p = "none"
        if (!(p in mc)) morder[++nm] = p
        mc[p]++; mlast[p] = nrec; mwhat[p] = trim(f[6]); mdate[p] = d
    } else if (sel == "Use") {
        p = trim(f[5])
        if (!(p in uc)) uorder[++nu] = p
        uc[p]++; ulast[p] = nrec; udate[p] = d
        if (ltask > 0 && ltaskd == d) rpair[nrec] = ltask
    } else if (sel != "Patched" && n >= 11) {
        ltask = nrec; ltaskd = d; ttask = trim(f[3])
    }
}
END {
    # the checks first: the first move depends on them
    nchk = 0; nstale = 0
    nsec = split("In Flight|Next Action", secs, "|")
    for (s = 1; s <= nsec; s++) for (i = 1; i <= ns[secs[s]]; i++) {
        check(st[secs[s], i])
        nchk++; cv[nchk] = verdict
        cl[nchk] = sprintf("- %s `STATE.md:%d` %s: \"%s\" <- %s", verdict, sl[secs[s], i], secs[s], clip(st[secs[s], i], 110), why)
        if (verdict == "STALE") nstale++
        else if (secs[s] == "Next Action" && firstheld == "") firstheld = sprintf("- %s (`STATE.md:%d`)", st[secs[s], i], sl[secs[s], i])
    }
    if (newest != "") {
        nchk++
        if (updated == "") { cv[nchk] = "STALE"; nstale++; cl[nchk] = sprintf("- STALE `STATE.md` carries no Updated date <- the newest record line is %s", newest) }
        else if (updated < newest) { cv[nchk] = "STALE"; nstale++; cl[nchk] = sprintf("- STALE `STATE.md:%d` Updated %s <- the newest record line is %s", updln, updated, newest) }
        else { cv[nchk] = "HELD"; cl[nchk] = sprintf("- HELD `STATE.md:%d` Updated %s <- the newest record line is %s", updln, updated, newest) }
    }

    out("# " ws " - Synthesis")
    out("")
    out(sprintf("DERIVED %s by icm-loop.sh --synthesise from %s. Record: %d line(s) through %s. Not a source of truth, never evidence. Regenerate it, never edit it.", today, src, nrec, newest == "" ? "none" : newest))
    out(""); out("## Where things stand")
    k = 0
    for (i = 1; i <= ns["In Flight"] && k < 3; i++) { out(sprintf("- In flight: %s (`STATE.md:%d`)", st["In Flight", i], sl["In Flight", i])); k++ }
    if (ns["In Flight"] > 3) out(sprintf("- and %d more in flight line(s) in `STATE.md`", ns["In Flight"] - 3))
    if (ns["In Flight"] == 0) out("- `STATE.md` names nothing in flight")
    if (ltask > 0) out(sprintf("- Last closed: %s %s (`%s`)", ltaskd, clip(ttask, 90), rloc[ltask]))
    if (nwiki > 0) out(sprintf("- Knowledge: %d article(s), newest %s on %s (`wiki/index.md:%d`)", nwiki, wart, wnew, wln))
    out(""); out("## What is owed")
    k = 0
    for (i = 1; i <= ns["Next Action"] && i <= 2; i++) { out(sprintf("- Next: %s (`STATE.md:%d`)", st["Next Action", i], sl["Next Action", i])); k++ }
    for (i = 1; i <= ns["Blockers"] && i <= 1; i++) { out(sprintf("- Blocked: %s (`STATE.md:%d`)", st["Blockers", i], sl["Blockers", i])); k++ }
    for (i = 1; i <= ns["Decisions Waiting"] && i <= 2; i++) { out(sprintf("- Decision: %s (`STATE.md:%d`)", clip(st["Decisions Waiting", i], 160), sl["Decisions Waiting", i])); k++ }
    rest = ns["Next Action"] + ns["Blockers"] + ns["Decisions Waiting"] - k
    if (rest > 0) out(sprintf("- and %d more owed line(s) in `STATE.md`", rest))
    if (k == 0) out("- `STATE.md` names nothing owed")
    out(""); out("## What keeps going wrong")
    k = 0
    for (pass = 0; pass < 3; pass++) {
        best = ""
        for (i = 1; i <= nm; i++) { p = morder[i]; if (mc[p] >= 2 && !(p in mdone) && (best == "" || mc[p] > mc[best])) best = p }
        if (best == "") break
        mdone[best] = 1; k++
        out(sprintf("- %s: %d misses, last %s, %s (`%s`)", best, mc[best], mdate[best], clip(mwhat[best], 80), rloc[mlast[best]]))
    }
    if (k == 0) out("- no path holds two miss lines in the record")
    out(""); out("## What the business actually uses")
    k = 0
    for (pass = 0; pass < 3; pass++) {
        best = ""
        for (i = 1; i <= nu; i++) { p = uorder[i]; if (!(p in udone) && (best == "" || uc[p] > uc[best])) best = p }
        if (best == "") break
        udone[best] = 1; k++
        out(sprintf("- %s: %d use line(s), last %s (`%s`)", best, uc[best], udate[best], rloc[ulast[best]]))
    }
    if (k == 0) out("- the record holds no use line")
    out(""); out("## First move")
    if (nstale > 0) out(sprintf("- Rewrite `STATE.md`: %d line(s) below are STALE. Nothing above is safe to act on until it is.", nstale))
    else if (firstheld != "") out(firstheld)
    else out("- `STATE.md` names no next action. Write one.")
    out(""); out("## STATE CHECK")
    room = max - no
    shown = 0
    for (pass = 0; pass < 2; pass++) for (i = 1; i <= nchk; i++) {
        if ((pass == 0) != (cv[i] == "STALE")) continue
        if (shown >= room - 1 && nchk > room) continue
        out(cl[i]); shown++
    }
    if (shown < nchk) out(sprintf("- and %d more HELD line(s), not shown", nchk - shown))
    if (nchk == 0) out("- `STATE.md` holds no In Flight or Next Action line to check")
    for (i = 1; i <= no; i++) print o[i]
    exit nstale > 0 ? 1 : 0
}' "$LOC" > "$SYNOUT" && _sy_rc=0 || _sy_rc=$?
    case "$_sy_rc" in
        0|1) ;;
        *) icm_die "the synthesis could not be built. nothing was written." ;;
    esac
    icm_atomic_write "$SYN_FILE" < "$SYNOUT"
    cat "$SYNOUT"
    printf '\n'
    if [ "$_sy_rc" -eq 1 ]; then
        printf 'warn the handoff is STALE. rewrite STATE.md against the STATE CHECK, then rerun.\n'
        printf 'result: a decision is waiting\n'
        exit 1
    fi
    printf 'ok   wrote %s, every handoff line HELD\n' "$SYN"
    printf 'result: clean\n'
    exit 0
fi

# --------------------------------------------------------------- the walk ---
# What is on disk that the loop can hold to account. Three kinds, by path shape.
# The root CONTEXT.md is routing, not a job card, so it is not a row.
: > "$DISK"
icm_walk_md "$TARGET" | while IFS= read -r _w_rel; do
    case "$_w_rel" in
        skills/*/SKILL.md)
            _w_name=${_w_rel#skills/}
            _w_name=${_w_name%/SKILL.md}
            printf 'skill\t%s\t%s\n' "$_w_name" "$_w_rel" >> "$DISK" ;;
        */skills/*/SKILL.md)
            _w_name=${_w_rel%/SKILL.md}
            _w_name=${_w_name##*/}
            printf 'skill\t%s\t%s\n' "$_w_name" "$_w_rel" >> "$DISK" ;;
        _config/*.md|*/_config/*.md)
            _w_name=${_w_rel##*/}
            _w_name=${_w_name%.md}
            printf 'rule book\t%s\t%s\n' "$_w_name" "$_w_rel" >> "$DISK" ;;
        CONTEXT.md) : ;;
        */CONTEXT.md)
            _w_name=${_w_rel%/CONTEXT.md}
            printf 'job card\t%s\t%s\n' "$_w_name" "$_w_rel" >> "$DISK" ;;
    esac
done

# ------------------------------------------------------------- the count ---
# One awk pass over the ledger and the disk list. Every number here is a
# count. The verdict word is the kill rule that count trips, and the kill
# rules are stated in the index it writes, so a reader can check the sum.
#
# Ledger line shapes read, by the literal in column two:
#   | date | Miss    | sev | path | what | fix |
#   | date | Use     | name | path | task | outcome | misses |
#   | date | Patched | path | id |     an id starting AP- is an auto patch
# Anything else with a date in column one is a task line or a call line and
# counts as work done.
awk -F '|' \
    -v today="$TODAY" -v starve="$STARVE_DAYS" -v recent="$RECENT_DAYS" \
    -v archive="$ARCHIVE_DAYS" -v sev3n="$SEV3_N" -v sev2n="$SEV2_N" \
    -v recurn="$RECUR_N" -v cwbn="$CWB_N" -v disk="$DISK" -v mode="$MODE" -v ledger="$LEDGER" \
    -v target="$TARGET" -v icmhome="$ICM_HOME" -v nclose="$NCLOSE" -v closes="$CLOSES" '
function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
function isdate(s,   y, m, d, dim) {
    if (s !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) return 0
    y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
    if (m < 1 || m > 12 || d < 1) return 0
    dim = 31
    if (m == 4 || m == 6 || m == 9 || m == 11) dim = 30
    if (m == 2) dim = ((y % 4 == 0 && y % 100 != 0) || y % 400 == 0) ? 29 : 28
    return d <= dim
}
function dn(s,   y, m, d, a, yy, mm) {
    y = substr(s, 1, 4) + 0; m = substr(s, 6, 2) + 0; d = substr(s, 9, 2) + 0
    a = int((14 - m) / 12); yy = y + 4800 - a; mm = m + 12 * a - 3
    return d + int((153 * mm + 2) / 5) + 365 * yy + int(yy / 4) - int(yy / 100) + int(yy / 400) - 32045
}
function seen(p) { if (!(p in known)) { known[p] = 1; order[++norder] = p } }
BEGIN {
    tnow = dn(today)
    while ((getline line < disk) > 0) {
        n = split(line, f, "\t")
        if (n < 3) continue
        seen(f[3]); kind[f[3]] = f[1]; name[f[3]] = f[2]; ondisk[f[3]] = 1
    }
    close(disk)
    first = ""; nlines = 0
}
/^\|/ {
    d = trim($2)
    if (!isdate(d)) next
    nlines++
    if (first == "" || dn(d) < dn(first)) first = d
    age = tnow - dn(d)
    sel = trim($3)
    if (sel == "Miss") {
        sev = trim($4) + 0; p = trim($5); what = trim($6)
        if (p == "") p = "none"
        seen(p); if (!(p in kind)) kind[p] = (p == "none") ? "none" : "?"
        if (!(p in name)) name[p] = p
        nmiss++
        if (age >= 0 && age < starve) miss_win++
        misstotal[p]++
        # A miss dated after an auto patch means the unapproved edit made the
        # skill worse. Strictly after: same day lines cannot be ordered.
        if (lastpatch[p] != "" && dn(d) > lastpatch_dn[p]) aftermiss[p]++
        if (dn(d) >= lastpatch_dn[p]) {
            openmiss[p]++
            if (sev >= 3) osev3[p]++
            if (sev >= 2) osev2[p]++
            if (sev > maxsev[p]) maxsev[p] = sev
            if (what ~ /^RECURRENCE:/) recur[p]++
        }
        next
    }
    if (sel == "Use") {
        nm = trim($4); p = trim($5)
        if (p == "") p = nm
        # A Use line with neither a name nor a path is a private shape, not a
        # row: contract 3.6 says such a line is silently not counted.
        if (p == "") next
        seen(p); if (!(p in kind)) kind[p] = "?"
        if (!(p in name)) name[p] = nm
        nuse++
        if (age >= 0 && age < starve) work_win++
        if (age >= 0 && age < recent) uses30[p]++
        if (age >= 0 && age < archive) uses60[p]++
        if (lastuse[p] == "" || dn(d) > dn(lastuse[p])) lastuse[p] = d
        next
    }
    if (sel == "Patched") {
        p = trim($4)
        seen(p); if (!(p in kind)) kind[p] = "?"
        if (!(p in name)) name[p] = p
        if (dn(d) >= lastpatch_dn[p]) {
            lastpatch_dn[p] = dn(d); lastpatch[p] = d
            lastpatch_id[p] = trim($5); aftermiss[p] = 0
            # misses before this patch are closed: reset the open counters
            openmiss[p] = 0; osev3[p] = 0; osev2[p] = 0; maxsev[p] = 0; recur[p] = 0
        }
        next
    }
    # a task line or a call line: work happened
    ntask++
    if (age >= 0 && age < starve) work_win++
}
END {
    ledger_age = (first == "") ? -1 : tnow - dn(first)
    starved = 0
    if (work_win > 0 && miss_win == 0) starved = 1
    if (mode == "starve") {
        if (first == "") {
            printf "note the ledger has no dated lines yet. install date unknown, nothing to judge\n"
            exit 0
        }
        printf "note window %d days back from %s: %d task or use lines, %d miss lines\n", starve, today, work_win, miss_win
        if (starved) {
            printf "FAIL STARVED. real work and not one miss in %d days means the Session Close is not firing. reinstall it before touching a rule book. run: sh \"$ICM_HOME/scripts/icm-loop.sh\" --block\n", starve
            exit 1
        }
        if (work_win == 0) printf "note no work logged in the window either. quiet week or a dead workspace\n"
        else printf "ok   the write back is firing\n"
        exit 0
    }
    waiting = 0
    printf "# SKILL INDEX\n\n"
    printf "Compiled by icm-loop.sh on %s from `%s`. Overwritten every run. Do not edit: the ledger is the record, this is the count.\n\n", today, ledger
    if (first == "") printf "Ledger: no dated lines yet.\n\n"
    else printf "Ledger: first line %s, %d days old, %d dated lines (%d task or call, %d use, %d miss).\n\n", first, ledger_age, nlines, ntask, nuse, nmiss
    if (nclose + 0 > 0) printf "Closes: %d close files under `%s` are counted in the lines above, read after the ledger in name order.\n\n", nclose, closes
    printf "## Starvation\n\n"
    if (first == "") printf "Unknown. Nothing dated in the ledger.\n\n"
    else if (starved) { printf "STARVED. %d task or use lines and 0 miss lines in the last %d days. The Session Close is not firing. Reinstall it before touching a rule book.\n\n", work_win, starve; waiting = 1 }
    else if (work_win == 0) printf "Quiet. No task or use lines in the last %d days, %d miss lines.\n\n", starve, miss_win
    else printf "Firing. %d task or use lines and %d miss lines in the last %d days.\n\n", work_win, miss_win, starve
    printf "## Index\n\n"
    printf "| Name | Kind | Path | Uses %dd | Uses %dd | Last used | Open misses | Max sev | Recurrences | Last patched | Verdict |\n", recent, archive
    printf "|---|---|---|---|---|---|---|---|---|---|---|\n"
    for (i = 1; i <= norder; i++) {
        p = order[i]
        # A ledger path outside the three kinds the walk collects (a spec, a
        # script, a doc) is still a real file, and a toolkit skill lives in
        # the toolkit, not the workspace. Ask both disks before calling it a
        # ghost. The path is data anyone can append to the ledger, so it goes
        # to the shell inside single quotes, where $(...), backticks and $VAR
        # are bytes and nothing else; a single quote in the path becomes '\''.
        # \047 is the single quote, spelled so because this awk program is
        # itself inside shell single quotes. Split and rejoin rather than
        # gsub, because a gsub replacement string re-reads backslashes and
        # awks disagree on how many survive. No apostrophe in this comment:
        # it would end the shell quoting around the program.
        if (!(p in ondisk) && p != "none") {
            nq = split(p, qparts, "\047"); q = qparts[1]
            for (qi = 2; qi <= nq; qi++) q = q "\047\\\047\047" qparts[qi]
            if (system("[ -f \047" target "/" q "\047 ]") == 0) { ondisk[p] = 1; kind[p] = "other" }
            else if (system("[ -f \047" icmhome "/" q "\047 ]") == 0) { ondisk[p] = 1; kind[p] = "toolkit skill" }
        }
        k = kind[p]
        v = "ok"
        if (p == "none") v = (openmiss[p] > 0) ? "uncovered" : "ok"
        else if (!(p in ondisk)) v = "ghost"
        else if (lastpatch_id[p] ~ /^AP-/ && aftermiss[p] > 0) v = "revert"
        else if (recur[p] >= recurn) v = "rewrite"
        else if (osev3[p] >= sev3n || osev2[p] >= sev2n) v = "hole"
        else if ((k == "skill" || k == "job card") && ledger_age >= archive && uses60[p] == 0) v = "archive"
        else if ((k == "skill" || k == "job card") && uses30[p] >= cwbn && misstotal[p] == 0) v = "check-write-back"
        else if ((k == "skill" || k == "job card") && uses60[p] == 0 && misstotal[p] == 0) v = "unlogged"
        if (v != "ok" && v != "unlogged") waiting = 1
        u30 = (k == "rule book") ? "-" : uses30[p] + 0
        u60 = (k == "rule book") ? "-" : uses60[p] + 0
        lu = (lastuse[p] == "") ? "-" : lastuse[p]
        lp = (lastpatch[p] == "") ? "-" : lastpatch[p]
        printf "| %s | %s | `%s` | %s | %s | %s | %d | %d | %d | %s | %s |\n", name[p], k, p, u30, u60, lu, openmiss[p] + 0, maxsev[p] + 0, recur[p] + 0, lp, v
    }
    printf "\n## Verdicts\n\n"
    printf "Every verdict is a mechanical report. The count is a fact, the action is a human decision, and the forge writes the proposal.\n\n"
    printf "| Verdict | The count that tripped it | What a human decides |\n|---|---|---|\n"
    printf "| revert | The last patch was an auto patch, id AP-, and a miss is dated after it | Nothing to decide. The forge restores the saved version, then proposes the fix the slow way |\n"
    printf "| rewrite | %d or more open misses starting RECURRENCE: | The last fix was wrong at the concept level. Rewrite the file, do not patch it |\n", recurn
    printf "| hole | %d open miss at sev 3, or %d at sev 2 or higher, since the last patch | The forge proposes the smallest edit |\n", sev3n, sev2n
    printf "| ghost | The ledger names a path that is not on disk. Ghost wins over hole and rewrite, so the forge never proposes an edit to a file that does not exist | Fix the path in future lines, or the file was moved without a patched line |\n"
    printf "| uncovered | Misses logged against none | No file covers this ground. Placement question: what kind, what path |\n"
    printf "| archive | Ledger older than %d days and no use line in that window | It is not part of how you work. Archive it |\n", archive
    printf "| check-write-back | %d or more uses in %d days and never one miss | Under logged, not perfect. Fix the Session Close before touching the file |\n", cwbn, recent
    printf "| unlogged | On disk, no use and no miss yet, ledger younger than %d days | Nothing yet. Young, not dead |\n", archive
    printf "| ok | None of the above | Nothing |\n"
    exit waiting
}' "$RECORD" > "$ROWS" && RC=0 || RC=$?

if [ "$RC" -gt 1 ]; then
    cat "$ROWS" >&2
    icm_die "the index pass failed"
fi

if [ "$MODE" = starve ]; then
    cat "$ROWS"
    exit "$RC"
fi

icm_atomic_write "$TARGET/$INDEX" < "$ROWS"
cat "$ROWS"
printf '\n'
if [ "$RC" -eq 0 ]; then
    printf 'ok   wrote %s, nothing waiting\n' "$INDEX"
else
    printf 'warn wrote %s, at least one verdict is waiting on a human. next: /icm-forge run\n' "$INDEX"
fi
exit "$RC"
