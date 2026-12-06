#!/bin/sh
# icm-init.sh - one command from an empty folder to a checked workspace.
#
# It runs what a new user would otherwise type in order, and nothing else:
#   1. icm-business.sh, when --pack is given or a BUSINESS.md is already there
#   2. icm-plan.sh
#   3. icm-apply.sh, only when the plan needs no decision
#   4. icm-check.sh
# It holds no logic of its own. Every write is made by the script that owns
# it, under that script's rules, so a file that exists is still never
# rewritten and rollback still undoes the apply.
#
# On a folder with files of its own the plan may hold collisions. Then this
# stops before the apply and says where the plan is: a live project is a
# decision, and a decision is not made by a convenience command.
#
# POSIX sh only. No bashisms. No python required.

set -e

usage() {
    cat <<'ICM_USAGE'
usage: icm-init.sh [--pack NAME] [--archetype quick|full|wiki] [-h|--help]
                   [target-dir]

One command from an empty folder to a checked workspace. Runs, in order:
icm-business.sh (when --pack is given or BUSINESS.md exists), icm-plan.sh,
icm-apply.sh and icm-check.sh. target-dir defaults to the current directory
and is created when it does not exist.

  --pack NAME      start from an industry pack. List them with
                   icm-business.sh --packs
  --archetype ID   passed to icm-plan.sh. Default quick
  -h, --help       this text

It stops before the apply when the plan needs a decision, and tells you
where the plan is. Nothing you wrote is rewritten.

Exit: 0 installed and the check is clean, 1 the plan or the check is waiting
on you, 2 refused (usage error, bad target, a step refused).
ICM_USAGE
}

ICM_SELF=$(cd -P -- "$(dirname -- "$0")" && pwd -P)

PACK=""
ARCH=""
TARGET=""
while [ $# -gt 0 ]; do
    case "$1" in
        --pack)
            [ $# -ge 2 ] || { printf 'FAIL --pack needs a name\n' >&2; exit 2; }
            PACK="$2"
            shift ;;
        --pack=*) PACK="${1#--pack=}" ;;
        --archetype)
            [ $# -ge 2 ] || { printf 'FAIL --archetype needs a name\n' >&2; exit 2; }
            ARCH="$2"
            shift ;;
        --archetype=*) ARCH="${1#--archetype=}" ;;
        -h|--help) usage; exit 0 ;;
        -*) printf 'FAIL unknown flag: %s\n' "$1" >&2; usage >&2; exit 2 ;;
        *)
            if [ -n "$TARGET" ]; then
                printf 'FAIL more than one target given: %s\n' "$1" >&2
                exit 2
            fi
            TARGET="$1" ;;
    esac
    shift
done
[ -n "$TARGET" ] || TARGET="."
if [ -e "$TARGET" ] && [ ! -d "$TARGET" ]; then
    printf 'FAIL not a directory: %s\n' "$TARGET" >&2
    exit 2
fi
if [ ! -d "$TARGET" ]; then
    mkdir -p -- "$TARGET" || { printf 'FAIL cannot create %s\n' "$TARGET" >&2; exit 2; }
fi

step() {
    printf '\n== %s ==\n' "$1"
}

if [ -n "$PACK" ]; then
    step "business, from the $PACK pack"
    sh "$ICM_SELF/icm-business.sh" --pack "$PACK" "$TARGET" || exit 2
elif [ -f "$TARGET/BUSINESS.md" ]; then
    step "business, from your BUSINESS.md"
    _in_rc=0
    sh "$ICM_SELF/icm-business.sh" "$TARGET" || _in_rc=$?
    if [ "$_in_rc" -ne 0 ]; then
        printf '\nFAIL the answer sheet did not build. Fix the rows it names, then run this again\n' >&2
        exit 2
    fi
fi

step "plan"
_in_rc=0
if [ -n "$ARCH" ]; then
    sh "$ICM_SELF/icm-plan.sh" --quiet --archetype "$ARCH" "$TARGET" || _in_rc=$?
else
    sh "$ICM_SELF/icm-plan.sh" --quiet "$TARGET" || _in_rc=$?
fi
if [ "$_in_rc" -ge 2 ]; then
    exit 2
fi
if [ "$_in_rc" -eq 1 ]; then
    printf '\nwarn the plan needs a decision, so nothing was applied. Read .icm/plan.txt in the target, then run icm-apply.sh yourself\n'
    exit 1
fi

step "apply"
sh "$ICM_SELF/icm-apply.sh" "$TARGET" || exit 2

step "check"
_in_rc=0
sh "$ICM_SELF/icm-check.sh" "$TARGET" || _in_rc=$?
if [ "$_in_rc" -ge 2 ]; then
    exit 2
fi
if [ "$_in_rc" -eq 1 ]; then
    printf '\nwarn installed, and the check has a FAIL to read above\n'
    exit 1
fi
printf '\nok   installed and checked. Open IDENTITY.md, then CONTEXT.md. Write your goal in GOAL.md\n'
exit 0
