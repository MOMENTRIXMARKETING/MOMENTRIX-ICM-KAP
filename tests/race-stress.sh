#!/bin/sh
# Throwaway: replays the concurrent apply test N times and prints everything
# on a failure. Not part of the suite. usage: race-stress.sh N TAG
ROOT=$(cd -P -- "$(dirname -- "$0")/.." && pwd -P)
SCRIPTS="$ROOT/scripts"
N=${1:-100}
TAG=${2:-x}
WORK="${TMPDIR:-/tmp}/icm tests $$"
mkdir -p "$WORK"
I=0
BAD=0
: > "$WORK/tally"
while [ "$I" -lt "$N" ]; do
    D="$WORK/t-concurrent apply"
    rm -rf "$D"
    mkdir -p "$D"
    printf '# Acme\n\nTHE ONLY COPY, hand written\n' > "$D/CLAUDE.md"
    cp "$D/CLAUDE.md" "$WORK/conc.orig"
    "$SCRIPTS/icm-plan.sh" "$D" --quiet > "$WORK/conc.plan" 2>&1
    PRC=$?
    "$SCRIPTS/icm-apply.sh" "$D" > "$WORK/conc.a" 2>&1 &
    CP1=$!
    "$SCRIPTS/icm-apply.sh" "$D" > "$WORK/conc.b" 2>&1 &
    CP2=$!
    wait "$CP1" 2>"$WORK/conc.w1"; R1=$?
    wait "$CP2" 2>"$WORK/conc.w2"; R2=$?
    CI=0
    while [ "$CI" -lt 4 ]; do
        "$SCRIPTS/icm-rollback.sh" "$D" > "$WORK/conc.r$CI" 2>&1
        eval "RR$CI=$?"
        CI=$((CI + 1))
    done
    NR=$(ls "$D/.icm/backup" 2>/dev/null | wc -l | awk '{ print $1 + 0 }')
    if cmp -s "$D/CLAUDE.md" "$WORK/conc.orig"; then V=ok; else V=BAD; BAD=$((BAD + 1)); fi
    printf '%s plan=%s a=%s b=%s runs=%s r=%s%s%s%s\n' "$V" "$PRC" "$R1" "$R2" "$NR" "$RR0" "$RR1" "$RR2" "$RR3" >> "$WORK/tally"
    if [ "$NR" -ge 2 ] && [ "$V" != BAD ] && [ "$SHOWN" != 1 ]; then
        SHOWN=1
        printf '=== %s DOUBLE at iteration %s pids %s %s rc %s %s\n' "$TAG" "$I" "$CP1" "$CP2" "$R1" "$R2"
        printf -- '--- trace\n'; cat "$D/.icm/trace"
        printf -- '--- conc.a\n'; cat "$WORK/conc.a"
        printf -- '--- conc.b\n'; cat "$WORK/conc.b"
    fi
    if [ "$V" = BAD ]; then
        printf '=== %s BAD at iteration %s pids %s %s rc %s %s\n' "$TAG" "$I" "$CP1" "$CP2" "$R1" "$R2"
        for CF in conc.plan conc.w1 conc.w2 conc.a conc.b conc.r0 conc.r1 conc.r2 conc.r3; do
            printf -- '--- %s\n' "$CF"
            cat "$WORK/$CF"
        done
        printf -- '--- trace\n'; cat "$D/.icm/trace"
        printf -- '--- tree\n'
        ( cd "$D" && find . -print | sort )
        for M in "$D"/.icm/backup/*/manifest.txt; do
            printf -- '--- %s\n' "$M"
            cat "$M"
        done
        printf -- '--- CLAUDE.md now\n'
        cat "$D/CLAUDE.md"
        printf -- '--- diff\n'
        diff "$WORK/conc.orig" "$D/CLAUDE.md"
        cp -R "$D" "$WORK/bad.$I"
    fi
    I=$((I + 1))
done
printf '=== %s tally over %s\n' "$TAG" "$N"
sort "$WORK/tally" | uniq -c
[ "$BAD" -eq 0 ]
