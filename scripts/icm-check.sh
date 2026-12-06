#!/bin/sh
# icm-check.sh - the verifier for an ICM workspace.
#
# Report only. This script never writes a file inside the target.
# Exit 0 when clean, 1 when anything FAILed, 2 on a usage or environment error.
#
# POSIX sh only. No bashisms. No python required.

set -e

usage() {
    cat <<'ICM_USAGE'
usage: icm-check.sh [--only ID]... [--<check>]... [--all] [-h|--help] [target-dir]
       icm-check.sh --only orchestra [target-dir]
       icm-check.sh --orchestra [target-dir]
       icm-check.sh --orchestra --job CARD [--input NAME=PATH]...
                    [--tool-version NAME=VERSION]... [target-dir]
       icm-check.sh --orchestra-view [target-dir]

Verifies an ICM workspace against icm.defaults.json. Report only, never writes.
target-dir defaults to the current directory.

Generic checks (the default and --all select these eleven, never Orchestra):
  --self          shell layer: sh -n, bashism sweep, defaults parse
  --frontmatter   skills/<name>/SKILL.md frontmatter and naming
  --budgets       character and line ceilings from budgets and path_budgets
  --adapters      CLAUDE.md aliases IDENTITY.md; every other adapter is a pointer, never a rule file
  --drift         the map covers the real tree; STATE.md keeps up with the ledger; review_by dates hold
  --sections      required sections per icm.defaults.json
  --routes        every routing-table target in a CONTEXT.md exists on disk
  --links         every relative Markdown and wiki link in every .md resolves on disk
  --fences        markdown code fences are balanced
  --placeholders  no unfilled {{ }} placeholders survive
  --evidence      deep grounding sweep (needs python3 and wiki/; part of --all)
  --all           the eleven generic checks above
  -h, --help      this text

  --only ID       select one check by its id. Repeatable. The twelve ids are:
                  self frontmatter budgets adapters drift sections routes
                  links fences placeholders evidence orchestra

Orchestra is explicit only:
  --orchestra       structural graph, same as --only orchestra
  --orchestra-view  deterministic Markdown graph and inverse indexes
  --job CARD        strict preflight, only with literal --orchestra --job
  --input NAME=PATH bind an external input to existing workspace material
  --tool-version NAME=VERSION attest an exact Tool version, never runs NAME --version

RUN means ready to start, not completed work or external-action approval.
Exit: 0 clean or RUN, 1 findings or MISSING, 2 usage or environment error.
ICM_USAGE
}

ICM_SELF=$(cd "$(dirname "$0")" && pwd)
ICM_HOME=$(cd "$ICM_SELF/.." && pwd)
. "$ICM_HOME/scripts/icm_lib.sh"

TARGET=""
SEL=0
D_SELF=0; D_FM=0; D_BUD=0; D_ADP=0; D_DRIFT=0
D_SEC=0; D_ROUTE=0; D_LINK=0; D_FENCE=0; D_PLACE=0; D_EVID=0
ORCH_FLAG=0; ORCH_ONLY=0; ORCH_VIEW=0; ORCH_GENERIC=0; ORCH_ALL=0
JOB_SET=0; JOB=""; INPUT_ARGS=""; TOOL_ARGS=""; INPUT_NAMES=" "; TOOL_NAMES=" "
CLI_TAB=$(printf '\t')
CLI_NL='
'

ICM_TAB=$(printf '\t')
ICM_CHECK_IDS='self frontmatter budgets adapters drift sections routes links fences placeholders evidence orchestra'

only_id() {
    case "$1" in
        self)         D_SELF=1; ORCH_GENERIC=1 ;;
        frontmatter)  D_FM=1; ORCH_GENERIC=1 ;;
        budgets)      D_BUD=1; ORCH_GENERIC=1 ;;
        adapters)     D_ADP=1; ORCH_GENERIC=1 ;;
        drift)        D_DRIFT=1; ORCH_GENERIC=1 ;;
        sections)     D_SEC=1; ORCH_GENERIC=1 ;;
        routes)       D_ROUTE=1; ORCH_GENERIC=1 ;;
        links)        D_LINK=1; ORCH_GENERIC=1 ;;
        fences)       D_FENCE=1; ORCH_GENERIC=1 ;;
        placeholders) D_PLACE=1; ORCH_GENERIC=1 ;;
        evidence)     D_EVID=1; ORCH_GENERIC=1 ;;
        orchestra)    ORCH_ONLY=1 ;;
        *)
            printf 'FAIL unknown check id: %s\n' "$1" >&2
            printf 'note the twelve check ids are:\n' >&2
            for _oi in $ICM_CHECK_IDS; do printf 'note   %s\n' "$_oi" >&2; done
            printf 'note each one also has a flag of the same name, for example --routes\n' >&2
            exit 2
            ;;
    esac
    SEL=1
}

cli_machine_field() {
    case "$2" in
        *"$CLI_TAB"*) printf 'FAIL tab in a CLI machine field\n' >&2; exit 2 ;;
        *"$CLI_NL"*)  printf 'FAIL newline in a CLI machine field\n' >&2; exit 2 ;;
    esac
}

cli_binding() {
    _cb_flag="$1"
    _cb_value="$2"
    cli_machine_field "$_cb_flag" "$_cb_value"
    case "$_cb_value" in
        *=*) _cb_name=${_cb_value%%=*}; _cb_data=${_cb_value#*=} ;;
        *)   printf 'FAIL malformed %s\n' "$_cb_flag" >&2; exit 2 ;;
    esac
    _cb_bad=0
    [ -n "$_cb_name" ] && [ -n "$_cb_data" ] || _cb_bad=1
    case "$_cb_name" in [A-Za-z]*) ;; *) _cb_bad=1 ;; esac
    case "$_cb_name" in *[!A-Za-z0-9_-]*) _cb_bad=1 ;; esac
    [ "$_cb_bad" -eq 0 ] || { printf 'FAIL malformed %s\n' "$_cb_flag" >&2; exit 2; }
    if [ "$_cb_flag" = "--input" ]; then
        case "$INPUT_NAMES" in *" $_cb_name "*) printf 'FAIL duplicate --input: %s\n' "$_cb_name" >&2; exit 2 ;; esac
        INPUT_NAMES="$INPUT_NAMES$_cb_name "
        INPUT_ARGS="${INPUT_ARGS}${_cb_value}
"
    else
        case "$TOOL_NAMES" in *" $_cb_name "*) printf 'FAIL duplicate --tool-version: %s\n' "$_cb_name" >&2; exit 2 ;; esac
        TOOL_NAMES="$TOOL_NAMES$_cb_name "
        TOOL_ARGS="${TOOL_ARGS}${_cb_value}
"
    fi
}

while [ $# -gt 0 ]; do
    case "$1" in
        --self)         D_SELF=1;  SEL=1; ORCH_GENERIC=1 ;;
        --frontmatter)  D_FM=1;    SEL=1; ORCH_GENERIC=1 ;;
        --budgets)      D_BUD=1;   SEL=1; ORCH_GENERIC=1 ;;
        --adapters)     D_ADP=1;   SEL=1; ORCH_GENERIC=1 ;;
        --drift)        D_DRIFT=1; SEL=1; ORCH_GENERIC=1 ;;
        --sections)     D_SEC=1;   SEL=1; ORCH_GENERIC=1 ;;
        --routes)       D_ROUTE=1; SEL=1; ORCH_GENERIC=1 ;;
        --links)        D_LINK=1;  SEL=1; ORCH_GENERIC=1 ;;
        --fences)       D_FENCE=1; SEL=1; ORCH_GENERIC=1 ;;
        --placeholders) D_PLACE=1; SEL=1; ORCH_GENERIC=1 ;;
        --evidence)     D_EVID=1;  SEL=1; ORCH_GENERIC=1 ;;
        --orchestra)    ORCH_FLAG=1; SEL=1 ;;
        --orchestra-view) ORCH_VIEW=1; SEL=1 ;;
        --job)
            [ $# -ge 2 ] || { printf 'FAIL --job needs a card\n' >&2; exit 2; }
            [ "$JOB_SET" -eq 0 ] || { printf 'FAIL duplicate --job\n' >&2; exit 2; }
            cli_machine_field --job "$2"
            JOB_SET=1; JOB="$2"; SEL=1; shift ;;
        --input)
            [ $# -ge 2 ] || { printf 'FAIL malformed --input\n' >&2; exit 2; }
            cli_binding --input "$2"; SEL=1; shift ;;
        --tool-version)
            [ $# -ge 2 ] || { printf 'FAIL malformed --tool-version\n' >&2; exit 2; }
            cli_binding --tool-version "$2"; SEL=1; shift ;;
        --only)
            [ $# -ge 2 ] || {
                printf 'FAIL --only needs a check id\n' >&2
                printf 'note the twelve check ids are: %s\n' "$ICM_CHECK_IDS" >&2
                exit 2
            }
            only_id "$2"
            shift ;;
        --only=*)       only_id "${1#--only=}" ;;
        --all)          SEL=0; ORCH_ALL=1 ;;
        -h|--help)      usage; exit 0 ;;
        --*)            printf 'FAIL unknown flag: %s\n' "$1" >&2; usage >&2; exit 2 ;;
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

ORCH_MODE=""
if [ "$ORCH_VIEW" -eq 1 ] && { [ "$ORCH_FLAG" -eq 1 ] || [ "$ORCH_ONLY" -eq 1 ] || [ "$JOB_SET" -eq 1 ] || [ -n "$INPUT_ARGS" ] || [ -n "$TOOL_ARGS" ] || [ "$ORCH_GENERIC" -eq 1 ] || [ "$ORCH_ALL" -eq 1 ]; }; then
    printf 'FAIL mixed Orchestra view and another check mode\n' >&2
    exit 2
fi
if { [ "$ORCH_FLAG" -eq 1 ] || [ "$ORCH_ONLY" -eq 1 ]; } && { [ "$ORCH_GENERIC" -eq 1 ] || [ "$ORCH_ALL" -eq 1 ]; }; then
    printf 'FAIL mixed Orchestra and generic check selection\n' >&2
    exit 2
fi
if [ "$ORCH_FLAG" -eq 1 ] && [ "$JOB_SET" -eq 1 ] && [ "$ORCH_ONLY" -eq 0 ]; then
    ORCH_MODE=strict
elif [ "$JOB_SET" -eq 1 ] || [ -n "$INPUT_ARGS" ] || [ -n "$TOOL_ARGS" ]; then
    printf 'FAIL --job, --input and --tool-version require literal --orchestra --job strict mode\n' >&2
    exit 2
elif [ "$ORCH_VIEW" -eq 1 ]; then
    ORCH_MODE=view
elif [ "$ORCH_FLAG" -eq 1 ] || [ "$ORCH_ONLY" -eq 1 ]; then
    ORCH_MODE=structural
fi

[ -n "$TARGET" ] || TARGET="."
TARGET=$(icm_require_target "$TARGET") || exit 2

if [ -z "$ORCH_MODE" ] && [ "$SEL" -eq 0 ]; then
    D_SELF=1; D_FM=1; D_BUD=1; D_ADP=1; D_DRIFT=1
    D_SEC=1; D_ROUTE=1; D_LINK=1; D_FENCE=1; D_PLACE=1; D_EVID=1
fi

icm_init "$TARGET"

if [ -n "$ORCH_MODE" ]; then
    icm_tally_init
    icm_trap_default
    : > "$ICM_TMPDIR/cli.inputs"
    : > "$ICM_TMPDIR/cli.tools"
    printf '%s' "$INPUT_ARGS" | while IFS= read -r _cli_row; do
        [ -n "$_cli_row" ] || continue
        printf '%s\t%s\n' "${_cli_row%%=*}" "${_cli_row#*=}" >> "$ICM_TMPDIR/cli.inputs"
    done
    printf '%s' "$TOOL_ARGS" | while IFS= read -r _cli_row; do
        [ -n "$_cli_row" ] || continue
        printf '%s\t%s\n' "${_cli_row%%=*}" "${_cli_row#*=}" >> "$ICM_TMPDIR/cli.tools"
    done
    cp "$ICM_TMPDIR/cli.inputs" "$ICM_TMPDIR/orchestra.cli.inputs"
    cp "$ICM_TMPDIR/cli.tools" "$ICM_TMPDIR/orchestra.cli.tools"
    if icm_orchestra_report "$ORCH_MODE" "$JOB"; then
        exit 0
    else
        exit $?
    fi
fi

ICM_ARCHETYPE=$(icm_detect_archetype "$TARGET")
export ICM_ARCHETYPE
icm_tally_init
icm_trap_default

printf '# icm-check\n'
printf 'target:   %s\n' "$TARGET"
printf 'defaults: %s\n' "$ICM_DEFAULTS"
printf '\n'

_shanote=$(icm_sha_mode_note)
if [ -n "$_shanote" ]; then
    icm_note "$_shanote"
fi

# ------------------------------------------------------------------- helpers --

# A folder that holds its own IDENTITY.md is a workspace root in its own right.
# spec/layers.md, layer 0: a folder that feels like it needs an IDENTITY.md is a
# separate workspace, not a department. So the CONTEXT.md sitting beside one is
# that workspace's layer 1, not a job card, and the tree under it is documented
# by that IDENTITY.md rather than by the target's. Without this a repo carrying a
# worked example workspace inside it grades that workspace against the wrong file
# and reports failures that are not there.

# True when the relative path of a CONTEXT.md sits beside an IDENTITY.md.
nested_root_card() {
    [ -f "$(dirname "$TARGET/$1")/IDENTITY.md" ]
}

# True when a relative directory sits inside a nested workspace root, meaning
# some ancestor below the target holds its own IDENTITY.md. The target's own
# root never matches, because the walk stops before it.
under_nested_root() {
    _un_p="$1"
    while [ -n "$_un_p" ] && [ "$_un_p" != "." ] && [ "$_un_p" != "/" ]; do
        if [ -f "$TARGET/$_un_p/IDENTITY.md" ]; then
            return 0
        fi
        _un_p=$(dirname "$_un_p")
    done
    return 1
}

rel_of() {
    printf '%s\n' "${1#$TARGET/}"
}

# Report byte and optional line budgets against explicit values.
budget_file_values() {
    [ -f "$1" ] || return 0
    _b_rel=$(rel_of "$1")
    _b_c=$(icm_chars "$1")
    _b_target=$2
    _b_ceil=$3
    _b_lc=$4
    _b_label=$5
    if [ "$_b_ceil" -gt 0 ] && [ "$_b_c" -gt "$_b_ceil" ]; then
        icm_fail "$_b_rel is $_b_c chars, over the $_b_label ceiling of $_b_ceil (icm.defaults.json)"
    elif [ "$_b_target" -gt 0 ] && [ "$_b_c" -gt "$_b_target" ]; then
        icm_warn "$_b_rel is $_b_c chars, over the $_b_label target of $_b_target (icm.defaults.json)"
    else
        icm_ok "$_b_rel $_b_c chars, inside the $_b_label budget"
    fi
    if [ "$_b_lc" -gt 0 ]; then
        _b_l=$(icm_lines "$1")
        if [ "$_b_l" -gt "$_b_lc" ]; then
            icm_fail "$_b_rel is $_b_l lines, over the $_b_label line ceiling of $_b_lc (icm.defaults.json)"
        fi
    fi
}

# Report a char budget. $1 file, $2 label, $3 json budget key.
budget_file() {
    [ -f "$1" ] || return 0
    _b_target=$(icm_json_num "$ICM_DEFAULTS" "budgets.$3.target_chars" 0)
    _b_ceil=$(icm_json_num "$ICM_DEFAULTS" "budgets.$3.ceiling_chars" 0)
    _b_lc=$(icm_json_num "$ICM_DEFAULTS" "budgets.$3.ceiling_lines" 0)
    budget_file_values "$1" "$_b_target" "$_b_ceil" "$_b_lc" "$3"
}

path_budgets_init() {
    _pb_rules="$ICM_TMPDIR/path-budgets"
    _pb_active=0
    : > "$_pb_rules"
    _pb_i=0
    while _pb_pattern=$(icm_json_get "$ICM_DEFAULTS" "path_budgets.${_pb_i}.pattern" 2>/dev/null); do
        _pb_target=$(icm_json_num "$ICM_DEFAULTS" "path_budgets.${_pb_i}.target_chars" 0)
        _pb_ceil=$(icm_json_num "$ICM_DEFAULTS" "path_budgets.${_pb_i}.ceiling_chars" 0)
        _pb_lines=$(icm_json_num "$ICM_DEFAULTS" "path_budgets.${_pb_i}.ceiling_lines" 0)
        printf '%s|%s|%s|%s\n' "$_pb_pattern" "$_pb_target" "$_pb_ceil" "$_pb_lines" >> "$_pb_rules"
        _pb_active=1
        _pb_i=$((_pb_i + 1))
    done
}

path_budget_file() {
    [ "$_pb_active" -eq 1 ] || return 1
    [ -f "$TARGET/$1" ] || return 1
    while IFS='|' read -r _pb_pattern _pb_target _pb_ceil _pb_lines; do
        [ -n "$_pb_pattern" ] || continue
        case "$1" in
            $_pb_pattern)
                budget_file_values "$TARGET/$1" "$_pb_target" "$_pb_ceil" "$_pb_lines" "path pattern $_pb_pattern"
                return 0
                ;;
        esac
    done < "$_pb_rules"
    return 1
}

# Check the required sections of one file. $1 file, $2 json path.
sections_of() {
    [ -f "$1" ] || return 0
    _s_rel=$(rel_of "$1")
    _s_list="$ICM_TMPDIR/secs.$$"
    icm_json_list "$ICM_DEFAULTS" "$2" > "$_s_list"
    if [ ! -s "$_s_list" ]; then
        rm -f "$_s_list"
        return 0
    fi
    _s_bad=0
    while IFS= read -r _s_sec; do
        [ -n "$_s_sec" ] || continue
        if awk -v s="$_s_sec" 'index($0, s) == 1 { f = 1 } END { exit f ? 0 : 1 }' "$1"; then
            :
        else
            icm_fail "$_s_rel is missing a required section: $_s_sec"
            _s_bad=1
        fi
    done < "$_s_list"
    rm -f "$_s_list"
    if [ "$_s_bad" -eq 0 ]; then
        icm_ok "$_s_rel has every required section"
    fi
}

# Candidate path tokens out of a markdown file: backticked spans and link
# targets, ignoring anything inside a fenced code block.
route_tokens() {
    awk '
        /^ *```/ { inf = 1 - inf; next }
        inf == 1 { next }
        /^## / {
            preflight = ($0 == "## Preflight")
            if (preflight) { next }
        }
        preflight == 1 { next }
        {
            line = $0
            while ((a = index(line, "`")) > 0) {
                rest = substr(line, a + 1)
                b = index(rest, "`")
                if (b == 0) { break }
                print substr(rest, 1, b - 1)
                line = substr(rest, b + 1)
            }
            l2 = $0
            while ((a = index(l2, "](")) > 0) {
                rest = substr(l2, a + 2)
                b = index(rest, ")")
                if (b == 0) { break }
                print substr(rest, 1, b - 1)
                l2 = substr(rest, b + 1)
            }
        }
    ' "$1"
}

# Markdown and wiki targets, typed M| or W|. Fenced blocks and inline code
# are documentation quoting syntax, not path claims.
link_tokens() {
    awk '
        function inline_text(line,    out,i,n,rest,j,run,finish) {
            out = ""; i = 1
            while (i <= length(line)) {
                if (substr(line, i, 1) != "`") { out = out substr(line, i, 1); i++; continue }
                n = 0
                while (substr(line, i + n, 1) == "`") { n++ }
                rest = substr(line, i + n); finish = 0; j = 1
                while (j <= length(rest)) {
                    if (substr(rest, j, 1) == "`") {
                        run = 0
                        while (substr(rest, j + run, 1) == "`") { run++ }
                        if (run == n) { finish = j; break }
                        j += run
                    } else { j++ }
                }
                if (finish == 0) { out = out substr(line, i, n); i += n }
                else { i = i + finish + 2 * n - 1 }
            }
            return out
        }
        BEGIN { lb = "[" }
        {
            if (in_f) {
                tmp = $0; sub(/^ */, "", tmp); n = 0
                while (substr(tmp, n + 1, 1) == fch) { n++ }
                rest = substr(tmp, n + 1)
                if (n >= flen && rest ~ /^[ \t]*$/) { in_f = 0; fch = ""; flen = 0 }
                next
            }
            tmp = $0; sub(/^ */, "", tmp)
            if (substr(tmp, 1, 3) == "```" || substr(tmp, 1, 3) == "~~~") {
                ch = substr(tmp, 1, 1); n = 0
                while (substr(tmp, n + 1, 1) == ch) { n++ }
                rest = substr(tmp, n + 1)
                if (ch == "~" || rest !~ /`/) { in_f = 1; fch = ch; flen = n; next }
            }
            out = inline_text($0)
            md = out
            while ((a = index(md, "](")) > 0) {
                rest = substr(md, a + 2)
                b = index(rest, ")")
                if (b == 0) { break }
                printf "M|%s\n", substr(rest, 1, b - 1)
                md = substr(rest, b + 1)
            }
            while ((a = index(out, lb lb)) > 0) {
                rest = substr(out, a + 2)
                b = index(rest, "]]" )
                if (b == 0) { break }
                target = substr(rest, 1, b - 1)
                if (target != "" && substr(target, 1, 1) != "[") {
                    printf "W|%s\n", target
                }
                out = substr(rest, b + 1)
            }
        }
    ' "$1"
}

# -------------------------------------------------------------------- checks --

c_self() {
    printf '%s\n' '-- self --'
    # The parse is judged on the file's own flatten. The merged view always
    # has a toolkit key from the toolkit, so it cannot say this file parses.
    _c_d="$ICM_TMPDIR/self.defaults"
    if ! icm_json_parse "$ICM_DEFAULTS" "$_c_d" 2>/dev/null; then
        icm_fail "icm.defaults.json did not parse: $(head -n 1 "$_c_d.err")"
    elif icm_json_get "$ICM_DEFAULTS" toolkit >/dev/null 2>&1; then
        icm_ok "icm.defaults.json parses, toolkit is $ICM_TOOLKIT $ICM_VERSION"
    else
        icm_fail "icm.defaults.json parses but names no toolkit"
    fi
    for _c_k in excluded_globs never_write; do
        if icm_json_list "$ICM_DEFAULTS" "$_c_k" | grep -q .; then
            icm_ok "icm.defaults.json $_c_k is populated"
        else
            icm_fail "icm.defaults.json $_c_k is empty"
        fi
    done

    _c_sh="$ICM_TMPDIR/shfiles"
    : > "$_c_sh"
    icm_walk_files "$TARGET" | grep '\.sh$' >> "$_c_sh" || true
    if [ ! -s "$_c_sh" ]; then
        icm_note "no shell scripts under $TARGET, syntax and bashism sweep skipped"
        return 0
    fi

    # The patterns are split across two printf arguments on purpose. Written
    # whole they would be literal bashisms in this file, and a plain grep for
    # them would flag the checker itself.
    _c_pat="$ICM_TMPDIR/bashisms"
    {
        printf '%s\n' '\[\[($|[^:])'
        printf '%s%s\n' '(^| |;)lo' 'cal '
        printf '%s\n' '<\('
        printf '%s\n' '\$\{[A-Za-z_][A-Za-z0-9_]*\^\^'
        printf '%s\n' '=\('
        printf '%s\n' '(^|;)[ ]*(declare|typeset|mapfile|readarray|shopt) '
        printf '%s%s\n' 'echo ' '-e'
        printf '%s%s\n' '(^|;)[ ]*sou' 'rce '
        printf '%s\n' '\$\{![A-Za-z_]'
    } > "$_c_pat"

    while IFS= read -r _c_f; do
        [ -n "$_c_f" ] || continue
        if sh -n "$TARGET/$_c_f" 2>"$ICM_TMPDIR/shn"; then
            icm_ok "$_c_f passes sh -n"
        else
            icm_fail "$_c_f fails sh -n: $(head -n 2 "$ICM_TMPDIR/shn" | tr '\n' ' ')"
        fi
        if grep -n -E -f "$_c_pat" "$TARGET/$_c_f" > "$ICM_TMPDIR/bhits" 2>/dev/null; then
            while IFS= read -r _c_h; do
                icm_fail "$_c_f bashism: $_c_h"
            done < "$ICM_TMPDIR/bhits"
        fi
    done < "$_c_sh"

    # The banned frontmatter key must not appear as a key anywhere.
    _c_ban="$ICM_TMPDIR/banned"
    : > "$_c_ban"
    icm_json_list "$ICM_DEFAULTS" frontmatter.banned_keys > "$_c_ban"
    _c_md="$ICM_TMPDIR/allmd"
    icm_walk_md "$TARGET" > "$_c_md"
    while IFS= read -r _c_k2; do
        [ -n "$_c_k2" ] || continue
        while IFS= read -r _c_f2; do
            [ -n "$_c_f2" ] || continue
            if grep -q -E "^ *$_c_k2 *:" "$TARGET/$_c_f2" 2>/dev/null; then
                icm_fail "$_c_f2 uses the banned key $_c_k2"
            fi
        done < "$_c_md"
    done < "$_c_ban"
}

c_frontmatter() {
    printf '%s\n' '-- frontmatter --'
    # Root skills are shared; a skill one department alone uses lives in that
    # department's own skills folder. Both carry the same frontmatter.
    _f_dirs="$ICM_TMPDIR/skdirs"
    {
        if [ -d "$TARGET/skills" ]; then
            icm_top_entries "$TARGET/skills" | sed 's|^|skills/|'
        fi
        for _f_g in "$TARGET"/*/skills/*/ "$TARGET"/*/*/skills/*/; do
            [ -d "$_f_g" ] || continue
            _f_r=${_f_g#"$TARGET"/}
            _f_r=${_f_r%/}
            case "$_f_r" in _*) continue ;; esac
            under_nested_root "$_f_r" && continue
            printf '%s\n' "$_f_r"
        done
    } > "$_f_dirs"
    if [ ! -s "$_f_dirs" ]; then
        icm_note "no skills under the target, frontmatter check skipped"
        return 0
    fi
    _f_req="$ICM_TMPDIR/fmreq"
    _f_ban="$ICM_TMPDIR/fmban"
    icm_json_list "$ICM_DEFAULTS" frontmatter.required_keys > "$_f_req"
    icm_json_list "$ICM_DEFAULTS" frontmatter.banned_keys > "$_f_ban"
    _f_eq=$(icm_json_get "$ICM_DEFAULTS" frontmatter.name_must_equal_dirname 2>/dev/null) || _f_eq="true"

    while IFS= read -r _f_p; do
        [ -n "$_f_p" ] || continue
        [ -d "$TARGET/$_f_p" ] || continue
        _f_d=$(basename "$_f_p")
        _f_file="$TARGET/$_f_p/SKILL.md"
        if [ ! -f "$_f_file" ]; then
            icm_fail "$_f_p has no SKILL.md"
            continue
        fi
        _f_l1=$(head -n 1 "$_f_file")
        if [ "$_f_l1" != "---" ]; then
            if [ "$(printf '%s' "$_f_l1" | tr -d '\r')" = "---" ]; then
                icm_fail "$_f_p/SKILL.md has CRLF line endings; the frontmatter reader wants LF. convert it, then rerun"
            else
                icm_fail "$_f_p/SKILL.md does not open with frontmatter, line 1 is not ---"
            fi
            continue
        fi
        _f_blk="$ICM_TMPDIR/fmblk"
        icm_fm_block "$_f_file" > "$_f_blk"
        if [ ! -s "$_f_blk" ]; then
            icm_fail "$_f_p/SKILL.md has an empty or unterminated frontmatter block"
            continue
        fi
        _f_bad=0
        while IFS= read -r _f_k; do
            [ -n "$_f_k" ] || continue
            if grep -q -E "^ *$_f_k *:" "$_f_blk"; then
                if [ -z "$(icm_fm_get "$_f_file" "$_f_k")" ]; then
                    icm_fail "$_f_p/SKILL.md has an empty $_f_k"
                    _f_bad=1
                fi
            else
                icm_fail "$_f_p/SKILL.md is missing the required key $_f_k"
                _f_bad=1
            fi
        done < "$_f_req"
        while IFS= read -r _f_b; do
            [ -n "$_f_b" ] || continue
            if grep -q -E "^ *$_f_b *:" "$_f_blk"; then
                icm_fail "$_f_p/SKILL.md uses the banned key $_f_b"
                _f_bad=1
            fi
        done < "$_f_ban"
        if [ "$_f_eq" = "true" ]; then
            _f_name=$(icm_fm_get "$_f_file" name)
            if [ "$_f_name" != "$_f_d" ]; then
                icm_fail "$_f_p/SKILL.md name is '$_f_name', it must equal the directory name '$_f_d'"
                _f_bad=1
            fi
        fi
        if ! grep -q -E '^ *user-invocable *:' "$_f_blk"; then
            icm_warn "$_f_p/SKILL.md has no user-invocable key (hyphen, per BUILD-CONTRACT.md)"
        fi
        if ! grep -q -E '^ *argument-hint *:' "$_f_blk"; then
            icm_warn "$_f_p/SKILL.md has no argument-hint key"
        else
            # Skill lint. A mode the hint offers and the body never names is a
            # mode an agent is told to run with nothing to run. A mode is a
            # hint part, split on " | ", whose first word is a plain lowercase
            # word; a part that opens with a placeholder is an argument.
            _f_modes=$(icm_fm_get "$_f_file" argument-hint | awk '
                {
                    gsub(/^"|"$/, "")
                    n = split($0, part, / \| /)
                    if (n < 2) exit
                    for (i = 1; i <= n; i++) {
                        split(part[i], w, " ")
                        if (w[1] ~ /^[a-z][a-z-]*$/) print w[1]
                    }
                }')
            for _f_m in $_f_modes; do
                if ! awk 'f >= 2 { print } /^---[ \t]*$/ { f++ }' "$_f_file" \
                    | grep -i -q -E "^#+ .*(^|[^a-z-])$_f_m([^a-z-]|\$)|\`$_f_m\`"; then
                    icm_warn "$_f_p/SKILL.md offers the mode $_f_m in argument-hint and the body never names it, in a heading or in backticks"
                    _f_bad=1
                fi
            done
        fi
        # A skill that is all frontmatter tells an agent when to run and not
        # what to do.
        if ! awk 'f >= 2 && /^#+ / { ok = 1 } /^---[ \t]*$/ { f++ } END { exit ok ? 0 : 1 }' "$_f_file"; then
            icm_warn "$_f_p/SKILL.md has no heading after its frontmatter, so it says when to run and not what to do"
            _f_bad=1
        fi
        if [ "$_f_bad" -eq 0 ]; then
            icm_ok "$_f_p/SKILL.md frontmatter is clean"
        fi
    done < "$_f_dirs"
}

c_budgets() {
    printf '%s\n' '-- budgets --'
    path_budgets_init
    if ! path_budget_file "IDENTITY.md"; then
        budget_file "$TARGET/IDENTITY.md" "identity" "IDENTITY.md"
    fi
    if ! path_budget_file "CONTEXT.md"; then
        budget_file "$TARGET/CONTEXT.md" "context-root" "CONTEXT.root.md"
    fi
    _bu_md="$ICM_TMPDIR/bumd"
    icm_walk_md "$TARGET" > "$_bu_md"
    while IFS= read -r _bu_r; do
        [ -n "$_bu_r" ] || continue
        if path_budget_file "$_bu_r"; then
            continue
        fi
        case "$_bu_r" in
            CONTEXT.md|IDENTITY.md) continue ;;
            */CONTEXT.md)
                if nested_root_card "$_bu_r"; then
                    budget_file "$TARGET/$_bu_r" "context-root" "CONTEXT.root.md"
                else
                    budget_file "$TARGET/$_bu_r" "stage" "CONTEXT.stage.md"
                fi ;;
            _config/*.md)   budget_file "$TARGET/$_bu_r" "rulebook" "rulebook.md" ;;
            wiki/index.md|wiki/log.md) : ;;
            wiki/*.md)      budget_file "$TARGET/$_bu_r" "article" "wiki_article.md" ;;
        esac
    done < "$_bu_md"
}

c_adapters() {
    printf '%s\n' '-- adapters --'
    _ad_id="$TARGET/IDENTITY.md"
    _ad_cl="$TARGET/CLAUDE.md"
    if [ ! -f "$_ad_id" ]; then
        icm_warn "no IDENTITY.md at the target root, this is not an ICM workspace yet"
        return 0
    fi
    if [ ! -f "$_ad_cl" ]; then
        icm_warn "no CLAUDE.md adapter, nothing points Claude at IDENTITY.md"
    else
        if grep -q -F '@IDENTITY.md' "$_ad_cl"; then
            icm_ok "CLAUDE.md aliases IDENTITY.md"
        else
            icm_fail "CLAUDE.md does not contain @IDENTITY.md, so it is not an alias"
        fi
        _ad_sig="$ICM_TMPDIR/idsig"
        grep -v '^ *$' "$_ad_id" | awk 'length($0) >= 20' | sort -u > "$_ad_sig"
        _ad_tot=$(awk 'END { print NR + 0 }' "$_ad_sig")
        if [ "$_ad_tot" -gt 0 ]; then
            _ad_dup=$(grep -c -F -x -f "$_ad_sig" "$_ad_cl" 2>/dev/null) || _ad_dup=0
            if [ "$_ad_dup" -ge 3 ] && [ $((_ad_dup * 2)) -ge "$_ad_tot" ]; then
                icm_fail "CLAUDE.md duplicates the IDENTITY.md body ($_ad_dup of $_ad_tot lines copied), it must be an alias not a copy"
            else
                icm_ok "CLAUDE.md is not a copy of IDENTITY.md ($_ad_dup of $_ad_tot lines shared)"
            fi
        fi
    fi
    # Every other harness gets a pointer, never a rule file. The list and the
    # ceiling are icm.defaults.json adapters.files and adapters.ceiling_chars.
    _ad_list="$ICM_TMPDIR/adlist"
    icm_json_list "$ICM_DEFAULTS" adapters.files > "$_ad_list" 2>/dev/null || : > "$_ad_list"
    _ad_ceil=$(icm_json_get "$ICM_DEFAULTS" adapters.ceiling_chars 2>/dev/null) || _ad_ceil=600
    _ad_seen=0
    while IFS= read -r _ad_o; do
        [ -n "$_ad_o" ] || continue
        [ -f "$TARGET/$_ad_o" ] || continue
        _ad_seen=$((_ad_seen + 1))
        _ad_bad=0
        if ! grep -q -F 'IDENTITY.md' "$TARGET/$_ad_o"; then
            icm_fail "$_ad_o never mentions IDENTITY.md, so it is not a pointer and it will drift"
            _ad_bad=1
        fi
        if ! grep -q -F 'Session Close' "$TARGET/$_ad_o"; then
            icm_fail "$_ad_o skips the Session Close pointer, an agent entering through it leaves no trace"
            _ad_bad=1
        fi
        _ad_n=$(icm_chars "$TARGET/$_ad_o")
        if [ "$_ad_n" -gt "$_ad_ceil" ]; then
            icm_fail "$_ad_o is $_ad_n chars, over the $_ad_ceil adapter ceiling: it holds rules. Move them to IDENTITY.md or a rule book and leave the pointer"
            _ad_bad=1
        fi
        [ "$_ad_bad" -eq 1 ] || icm_ok "$_ad_o is a pointer to IDENTITY.md and the Session Close"
    done < "$_ad_list"
    if [ "$_ad_seen" -eq 0 ]; then
        icm_warn "no adapter besides CLAUDE.md: an agent on any other harness has no front door. Add AGENTS.md, a two line pointer"
    fi
}

# An auto patch is a Patched line whose id starts AP-: the forge changed a
# skill with no human approval. The fence is machine checked. It may only name
# a SKILL.md under a skills folder, its prior version must be on disk so it
# can be undone, and it may not exist at all when forge.auto_patch.enabled is
# false.
auto_patch_fence() {
    _ap_led=$(icm_json_get "$ICM_DEFAULTS" log.ledger 2>/dev/null) || _ap_led="_log/LOOP-LEDGER.md"
    _ap_cls=$(icm_json_get "$ICM_DEFAULTS" log.closes 2>/dev/null) || _ap_cls="_log/closes"
    _ap_on=$(icm_json_get "$ICM_DEFAULTS" forge.auto_patch.enabled 2>/dev/null) || _ap_on="false"
    _ap_ver=$(icm_json_get "$ICM_DEFAULTS" forge.auto_patch.versions 2>/dev/null) || _ap_ver="_log/skill-versions"
    _ap_rows="$ICM_TMPDIR/ap.rows"
    {
        [ -f "$TARGET/$_ap_led" ] && cat "$TARGET/$_ap_led"
        if [ -d "$TARGET/$_ap_cls" ]; then
            for _ap_c in "$TARGET/$_ap_cls"/*.md; do
                [ -f "$_ap_c" ] && cat "$_ap_c"
            done
        fi
    } 2>/dev/null | awk -F '|' '
        function trim(x) { gsub(/^[ \t]+|[ \t]+$/, "", x); return x }
        trim($3) == "Patched" && trim($5) ~ /^AP-/ { print trim($5) "\t" trim($4) }' > "$_ap_rows"
    [ -s "$_ap_rows" ] || return 0
    _ap_tab=$(printf '\t')
    _ap_bad=0
    _ap_n=0
    while IFS="$_ap_tab" read -r _ap_id _ap_path; do
        [ -n "$_ap_id" ] || continue
        _ap_n=$((_ap_n + 1))
        if [ "$_ap_on" != "true" ]; then
            icm_fail "auto patch $_ap_id is in the ledger and forge.auto_patch.enabled is not true: a skill was changed with no approval in a workspace that requires one"
            _ap_bad=1
        fi
        case "$_ap_id" in
            *[!A-Za-z0-9-]*) icm_fail "auto patch id $_ap_id carries a character outside letters, digits and dashes"; _ap_bad=1; continue ;;
        esac
        case "$_ap_path" in
            skills/*/SKILL.md|*/skills/*/SKILL.md) ;;
            *) icm_fail "auto patch $_ap_id changed $_ap_path, which is outside the fence: an unapproved edit may only touch a SKILL.md under a skills folder"
               _ap_bad=1 ;;
        esac
        if [ ! -f "$TARGET/$_ap_ver/$_ap_id.prev" ]; then
            icm_fail "auto patch $_ap_id has no saved prior version at $_ap_ver/$_ap_id.prev, so it cannot be undone"
            _ap_bad=1
        fi
    done < "$_ap_rows"
    [ "$_ap_bad" -eq 1 ] || icm_ok "all $_ap_n auto patch(es) stayed inside the fence and can be undone"
}

# The decisions queue. A question for the owner waits in STATE.md with what
# happens on silence and the date that takes effect. With no default it waits
# forever, and so does the agent behind it. `Default: none` is an honest answer
# for the few only the owner can give: it is reported, never taken.
decisions_queue() {
    _dq_now=$(icm_today)
    awk '
        /^## / { on = ($0 == "## Decisions Waiting"); next }
        on == 1 && /^- / {
            t = substr($0, 3)
            if (t ~ /^none[ .]*$/) next
            d = "-"; by = "-"
            if (match(t, /Default: */)) {
                r = substr(t, RSTART + RLENGTH)
                d = (r ~ /^(none|None|waits|Waits)/) ? "owner" : "set"
            }
            if (match(t, /By: *[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) {
                by = substr(t, RSTART + RLENGTH - 10, 10)
            }
            sub(/[ .]*Default:.*$/, "", t)
            if (length(t) > 90) t = substr(t, 1, 90) "..."
            printf "%s\t%s\t%s\n", d, by, t
        }' "$1" > "$ICM_TMPDIR/state.dq"
    while IFS="$ICM_TAB" read -r _dq_d _dq_by _dq_t; do
        [ -n "$_dq_t" ] || continue
        if [ "$_dq_d" = "-" ]; then
            icm_warn "STATE.md: a decision waits with no Default, so it waits forever. Say what happens on silence: $_dq_t"
            continue
        fi
        if [ "$_dq_by" = "-" ]; then
            icm_warn "STATE.md: a decision has no By date (YYYY-MM-DD), so nothing ever ends the wait: $_dq_t"
            continue
        fi
        if [ "$(printf '%s\n%s\n' "$_dq_by" "$_dq_now" | sort | head -n 1)" = "$_dq_by" ] && [ "$_dq_by" != "$_dq_now" ]; then
            if [ "$_dq_d" = "owner" ]; then
                icm_warn "STATE.md: a decision only the owner can make passed its date $_dq_by. Raise it again: $_dq_t"
            else
                icm_warn "STATE.md: a decision passed its date $_dq_by unanswered. Its default applies now: take it, log a call line, clear the row: $_dq_t"
            fi
        else
            icm_ok "STATE.md: a decision waits until $_dq_by: $_dq_t"
        fi
    done < "$ICM_TMPDIR/state.dq"
}

# The handoff and the shelf life. STATE.md is where the work stands; when the
# ledger holds a newer line than its Updated date, the last agent left without
# writing the handoff. review_by is a date a fact promised to be re-read by.
c_state() {
    printf '%s\n' '-- state --'
    [ -f "$TARGET/IDENTITY.md" ] || return 0
    # The contract that lets an agent run without asking: done lines and calls.
    if [ -f "$TARGET/GOAL.md" ]; then
        sections_of "$TARGET/GOAL.md" "required_sections.GOAL.md"
        _st_dl=$(awk -F '|' '/^## / { on = ($0 == "## Goal"); next } on == 1 && /^\| *[0-9]/ { n++ } END { print n + 0 }' "$TARGET/GOAL.md")
        if [ "$_st_dl" -eq 0 ]; then
            icm_note "GOAL.md holds no done line yet. Write them before the work starts: an agent with no done line has nothing to run to"
        else
            icm_ok "GOAL.md holds $_st_dl done line(s)"
        fi
        # A standing approval is a human yes with an end date. No date is no
        # approval; a passed date makes the action a call to the owner again.
        _st_now=$(icm_today)
        awk -F '|' '
            function trim(x) { gsub(/^[ \t]+|[ \t]+$/, "", x); return x }
            /^## / { on = ($0 == "## Standing approvals"); next }
            on == 1 && /^\|/ {
                c = trim($2)
                if (c == "" || c == "Class" || c ~ /^-+$/) next
                printf "%s\t%s\n", trim($5), c
            }' "$TARGET/GOAL.md" > "$ICM_TMPDIR/goal.appr"
        while IFS="$ICM_TAB" read -r _st_sd _st_cl; do
            [ -n "$_st_cl" ] || continue
            case "$_st_sd" in
                [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9])
                    if [ "$(printf '%s\n%s\n' "$_st_sd" "$_st_now" | sort | head -n 1)" = "$_st_sd" ] && [ "$_st_sd" != "$_st_now" ]; then
                        icm_warn "GOAL.md: a standing approval ended on $_st_sd and is a call to the owner again: $_st_cl"
                    else
                        icm_ok "GOAL.md: standing approval runs to $_st_sd: $_st_cl"
                    fi ;;
                *)  icm_fail "GOAL.md: a standing approval has no end date (YYYY-MM-DD) in its Sunset column: $_st_cl" ;;
            esac
        done < "$ICM_TMPDIR/goal.appr"
    else
        icm_note "no GOAL.md: an agent here has no done line to run to and no list of when to call the owner"
    fi
    _st_f="$TARGET/STATE.md"
    if [ ! -f "$_st_f" ]; then
        icm_warn "no STATE.md: nothing tells the next agent where the work stands"
    else
        sections_of "$_st_f" "required_sections.STATE.md"
        _st_up=$(sed -n 's/^- Updated: *\([0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\).*/\1/p' "$_st_f" | head -n 1)
        _st_led=$(icm_json_get "$ICM_DEFAULTS" log.ledger 2>/dev/null) || _st_led="_log/LOOP-LEDGER.md"
        _st_cls=$(icm_json_get "$ICM_DEFAULTS" log.closes 2>/dev/null) || _st_cls="_log/closes"
        _st_new=$(
            {
                [ -f "$TARGET/$_st_led" ] && cat "$TARGET/$_st_led"
                if [ -d "$TARGET/$_st_cls" ]; then
                    for _st_c in "$TARGET/$_st_cls"/*.md; do
                        [ -f "$_st_c" ] && cat "$_st_c"
                    done
                fi
            } 2>/dev/null \
                | sed -n 's/^| \([0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\) |.*/\1/p' \
                | sort | tail -n 1
        )
        if [ -z "$_st_new" ]; then
            icm_ok "STATE.md has no ledger line to fall behind"
        elif [ -z "$_st_up" ]; then
            icm_warn "STATE.md carries no Updated date and the ledger's newest line is $_st_new: Session Close step 0 was skipped"
        elif [ "$(printf '%s\n%s\n' "$_st_up" "$_st_new" | sort | head -n 1)" = "$_st_up" ] && [ "$_st_up" != "$_st_new" ]; then
            icm_warn "STATE.md was updated $_st_up, the ledger's newest line is $_st_new: the handoff is stale"
        else
            icm_ok "STATE.md ($_st_up) is as new as the ledger ($_st_new)"
        fi
        decisions_queue "$_st_f"
    fi
    # The derived page that holds the handoff to account. It is only as good
    # as the record it was built from, and it says which record that was: a
    # line count and a newest date. A record that has moved on makes it stale.
    _st_syn=$(icm_json_get "$ICM_DEFAULTS" log.synthesis 2>/dev/null) || _st_syn="SYNTHESIS.md"
    if [ -f "$TARGET/$_st_syn" ] && [ ! -L "$TARGET/$_st_syn" ] && grep -q '^DERIVED [0-9]' "$TARGET/$_st_syn"; then
        _st_led=$(icm_json_get "$ICM_DEFAULTS" log.ledger 2>/dev/null) || _st_led="_log/LOOP-LEDGER.md"
        _st_cls=$(icm_json_get "$ICM_DEFAULTS" log.closes 2>/dev/null) || _st_cls="_log/closes"
        _st_rec=$(
            {
                [ -f "$TARGET/$_st_led" ] && cat "$TARGET/$_st_led"
                if [ -d "$TARGET/$_st_cls" ]; then
                    for _st_c in "$TARGET/$_st_cls"/[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]-*.md; do
                        [ -f "$_st_c" ] && cat "$_st_c"
                    done
                fi
            } 2>/dev/null \
                | sed -n 's/^| *\([0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\) *|.*/\1/p' \
                | awk '{ n++; if ($1 > d) d = $1 } END { printf "%d line(s) through %s", n, (d == "") ? "none" : d }'
        )
        _st_has=$(sed -n 's/^DERIVED .* Record: \([0-9]* line(s) through [0-9a-z-]*\)\. .*/\1/p' "$TARGET/$_st_syn" | head -n 1)
        if [ "$_st_has" != "$_st_rec" ]; then
            icm_warn "$_st_syn was built from a record of ${_st_has:-unknown size}, the record now holds $_st_rec: it is older than the newest ledger line. run icm-loop.sh --synthesise"
        elif grep -q '^- STALE ' "$TARGET/$_st_syn"; then
            icm_warn "$_st_syn marks the handoff STALE: rewrite STATE.md against its STATE CHECK, then run icm-loop.sh --synthesise"
        else
            icm_ok "$_st_syn matches the record ($_st_rec) and marks every handoff line HELD"
        fi
    fi
    auto_patch_fence
    _st_today=$(icm_today)
    _st_md="$ICM_TMPDIR/stmd"
    icm_walk_md "$TARGET" > "$_st_md"
    _st_dated=0
    _st_late=0
    while IFS= read -r _st_r; do
        [ -n "$_st_r" ] || continue
        _st_rb=$(icm_fm_get "$TARGET/$_st_r" review_by 2>/dev/null) || _st_rb=""
        case "$_st_rb" in
            [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
            *) continue ;;
        esac
        _st_dated=$((_st_dated + 1))
        if [ "$(printf '%s\n%s\n' "$_st_rb" "$_st_today" | sort | head -n 1)" = "$_st_rb" ] && [ "$_st_rb" != "$_st_today" ]; then
            icm_warn "$_st_r passed its review_by date ($_st_rb): verify it, or archive it with a superseded-by pointer"
            _st_late=$((_st_late + 1))
        fi
    done < "$_st_md"
    if [ "$_st_dated" -gt 0 ] && [ "$_st_late" -eq 0 ]; then
        icm_ok "all $_st_dated file(s) carrying review_by are inside their date"
    fi
}

c_drift() {
    printf '%s\n' '-- drift --'
    _dr_id="$TARGET/IDENTITY.md"
    if [ ! -f "$_dr_id" ]; then
        icm_warn "no IDENTITY.md, the workspace map cannot be checked"
        return 0
    fi
    _dr_blk="$ICM_TMPDIR/idtree"
    icm_first_fence_block "$_dr_id" > "$_dr_blk"
    if [ ! -s "$_dr_blk" ]; then
        icm_fail "IDENTITY.md has no fenced workspace map, there is nothing to compare to disk"
        return 0
    fi
    # Two name lists from the map, compared whole-line, never as substrings:
    # "_log/" in the map must not vouch for a real "log/", nor a nested
    # "voice.md" row for a top-level file of that name. A top level row is
    # "<box drawing>── <name>" and the name may hold spaces, so take the whole
    # rest of the row, then drop the aligned "# ..." comment the map writes
    # after two or more spaces, then the trailing slash. Nested rows carry
    # leading spaces before their box drawing; "documented" leaves them out on
    # purpose, because their names are relative to a parent, not to the
    # target, while "allnames" keeps every row for the job card folder check.
    sed -n 's/^[^ ]*── //p' "$_dr_blk" \
        | sed -e 's/  *#.*$//' -e 's/[ 	]*$//' -e 's|/$||' \
        > "$ICM_TMPDIR/documented"
    sed -n 's/^.*── //p' "$_dr_blk" \
        | sed -e 's/  *#.*$//' -e 's/[ 	]*$//' -e 's|/$||' \
        > "$ICM_TMPDIR/allnames"
    _dr_real="$ICM_TMPDIR/realtop"
    icm_top_entries "$TARGET" > "$_dr_real"
    _dr_miss=0
    _dr_syn=$(icm_json_get "$ICM_DEFAULTS" log.synthesis 2>/dev/null) || _dr_syn="SYNTHESIS.md"
    while IFS= read -r _dr_e; do
        [ -n "$_dr_e" ] || continue
        if grep -q -x -F -- "$_dr_e" "$ICM_TMPDIR/documented"; then
            :
        elif [ "$_dr_e" = "$_dr_syn" ] && [ -f "$TARGET/$_dr_e" ] && grep -q '^DERIVED [0-9]' "$TARGET/$_dr_e"; then
            # A derived page icm-loop.sh --synthesise wrote. No hand wrote it, so
            # no hand owes the map a row for it.
            :
        else
            icm_fail "the workspace map in IDENTITY.md does not document: $_dr_e"
            _dr_miss=$((_dr_miss + 1))
        fi
    done < "$_dr_real"

    _dr_cards="$ICM_TMPDIR/cards"
    icm_walk_md "$TARGET" | grep '/CONTEXT\.md$' > "$_dr_cards" || true
    _dr_nested=0
    while IFS= read -r _dr_c; do
        [ -n "$_dr_c" ] || continue
        _dr_dir=$(dirname "$_dr_c")
        if under_nested_root "$_dr_dir"; then
            _dr_nested=$((_dr_nested + 1))
            continue
        fi
        _dr_base=$(basename "$_dr_dir")
        if grep -q -x -F -- "$_dr_base" "$ICM_TMPDIR/allnames"; then
            :
        else
            icm_fail "the workspace map does not document the folder that holds a job card: $_dr_dir"
            _dr_miss=$((_dr_miss + 1))
        fi
    done < "$_dr_cards"

    if [ "$_dr_miss" -eq 0 ]; then
        icm_ok "the workspace map covers every real top-level entry and every job card folder"
    fi
    if [ "$_dr_nested" -gt 0 ]; then
        icm_note "$_dr_nested job card folder(s) sit inside a nested workspace root, which carries its own IDENTITY.md; run the checker on that folder to grade them against their own map"
    fi

    # The reverse pass: every top level row the map documents must be on disk.
    while IFS= read -r _dr_d; do
        [ -n "$_dr_d" ] || continue
        if [ -e "$TARGET/$_dr_d" ]; then
            :
        else
            icm_warn "the workspace map documents a path that is not on disk: $_dr_d"
        fi
    done < "$ICM_TMPDIR/documented"
}

c_sections() {
    printf '%s\n' '-- sections --'
    sections_of "$TARGET/IDENTITY.md" "required_sections.IDENTITY.md"
    sections_of "$TARGET/CONTEXT.md" "required_sections.CONTEXT.root.md"
    sections_of "$TARGET/BUSINESS.md" "required_sections.BUSINESS.md"
    _se_md="$ICM_TMPDIR/semd"
    icm_walk_md "$TARGET" > "$_se_md"
    while IFS= read -r _se_r; do
        [ -n "$_se_r" ] || continue
        case "$_se_r" in
            CONTEXT.md) continue ;;
            */SOP.md)
                under_nested_root "$(dirname -- "$_se_r")" || sections_of "$TARGET/$_se_r" "required_sections.SOP.md" ;;
            */CONTEXT.md)
                if nested_root_card "$_se_r"; then
                    sections_of "$TARGET/$_se_r" "required_sections.CONTEXT.root.md"
                else
                    sections_of "$TARGET/$_se_r" "required_sections.CONTEXT.stage.md"
                fi ;;
        esac
    done < "$_se_md"
}

# A backticked token that holds a space and names nothing on disk. It is a
# path claim, and so a FAIL when missing, only when it ends in / or .md and
# the folder it sits in does exist: a file missing from a real spaced folder
# is a dead route. Prose, a bare name with no folder, and a path under a folder
# that is not there are left alone, as they always were. Args: token, the two
# bases it may resolve under.
spaced_path_claim() {
    _sp_t="${1#./}"
    case "$_sp_t" in
        */|*.md) ;;
        *) return 1 ;;
    esac
    case "$_sp_t" in
        */*) ;;
        *) return 1 ;;
    esac
    _sp_par=$(dirname -- "${_sp_t%/}")
    [ "$_sp_par" != "." ] || return 1
    [ -d "$2/$_sp_par" ] || [ -d "$3/$_sp_par" ]
}

c_routes() {
    printf '%s\n' '-- routes --'
    _ro_md="$ICM_TMPDIR/romd"
    # The business index is a router too: its Functions table sends an agent
    # into every function folder, at the root and in any nested workspace.
    icm_walk_md "$TARGET" | grep -E '(^|/)(CONTEXT|BUSINESS)\.md$' > "$_ro_md" || true
    if [ ! -s "$_ro_md" ]; then
        icm_note "no CONTEXT.md anywhere under the target, route check skipped"
        return 0
    fi
    _ro_bad=0
    : > "$ICM_TMPDIR/depth.notes"
    _ro_reach="$ICM_TMPDIR/reach"
    : > "$_ro_reach"
    while IFS= read -r _ro_r; do
        [ -n "$_ro_r" ] || continue
        _ro_file="$TARGET/$_ro_r"
        _ro_dir=$(dirname "$_ro_file")
        _ro_root="$TARGET"
        _ro_scope=$(dirname -- "$_ro_r")
        while [ "$_ro_scope" != "." ] && [ "$_ro_scope" != "/" ] && [ -n "$_ro_scope" ]; do
            if [ -f "$TARGET/$_ro_scope/IDENTITY.md" ]; then
                _ro_root="$TARGET/$_ro_scope"
                break
            fi
            _ro_scope=$(dirname -- "$_ro_scope")
        done
        route_tokens "$_ro_file" > "$ICM_TMPDIR/rtok"
        # The same tokens, from the Routing section alone: only a routing row
        # sends an agent into a folder. An Outputs row names where a file lands.
        awk '/^## / { keep = ($0 == "## Routing" || $0 == "## Functions") } keep == 1 { print }' "$_ro_file" > "$ICM_TMPDIR/rsec"
        route_tokens "$ICM_TMPDIR/rsec" > "$ICM_TMPDIR/rtokR"
        while IFS= read -r _ro_t; do
            case "$_ro_t" in
                ''|http*|'#'*) continue ;;
            esac
            # The token as written, for the Routing-section match below. A link
            # target spells a space %20; the path on disk has the space itself.
            _ro_raw="$_ro_t"
            case "$_ro_t" in
                *%20*) _ro_t=$(printf '%s\n' "$_ro_t" | sed 's/%20/ /g') ;;
            esac
            case "$_ro_t" in
                *'{{'*|*'*'*|*'['*|*'<'*|*'|'*|*'...'*|*'$'*|*'`'*) continue ;;
            esac
            case "$_ro_t" in
                */*|*.md) ;;
                *) continue ;;
            esac
            _ro_p="${_ro_t#./}"
            # A folder or file name may carry spaces. A token with a space is a
            # path when it exists on disk. When it does not exist it is a route
            # claim only if it is shaped like a path (see spaced_path_claim),
            # so a backticked phrase of prose is still left alone.
            case "$_ro_t" in
                *' '*)
                    if [ ! -e "$_ro_dir/$_ro_p" ] && [ ! -e "$_ro_root/$_ro_p" ] && ! spaced_path_claim "$_ro_t" "$_ro_dir" "$_ro_root"; then
                        continue
                    fi
                    ;;
            esac
            if [ -e "$_ro_dir/$_ro_p" ] || [ -e "$_ro_root/$_ro_p" ]; then
                _ro_rdir=$(dirname -- "$_ro_r")
                if [ -e "$_ro_dir/$_ro_p" ]; then
                    _ro_dest=$(icm_orchestra_normalize "$_ro_rdir" "$_ro_p" 2>/dev/null || printf '')
                else
                    _ro_dest=$(icm_orchestra_normalize . "$_ro_p" 2>/dev/null || printf '')
                fi
                if [ ! -e "$_ro_dir/$_ro_p" ] && [ "$_ro_scope" != "." ] && [ -n "$_ro_dest" ]; then
                    _ro_dest="$_ro_scope/$_ro_dest"
                fi
                _ro_kind=other
                if grep -q -F -x -- "$_ro_raw" "$ICM_TMPDIR/rtokR"; then _ro_kind=route; fi
                [ -z "$_ro_dest" ] || printf '%s\t%s\t%s\n' "$_ro_r" "$_ro_dest" "$_ro_kind" >> "$_ro_reach"
                _ro_stage=$(basename -- "$_ro_rdir")
                case "$_ro_stage:$_ro_dest" in
                    [0-9][0-9]-*:"$_ro_rdir"/*/CONTEXT.md)
                        if ! grep -q -F -x -- "$_ro_dest" "$ICM_TMPDIR/depth.notes"; then
                            printf '%s\n' "$_ro_dest" >> "$ICM_TMPDIR/depth.notes"
                            icm_note "$_ro_r routes to a fourth nested context card (depth): $_ro_dest"
                        fi
                        ;;
                esac
            else
                icm_fail "$_ro_r routes to a path that does not exist: $_ro_t"
                _ro_bad=1
            fi
        done < "$ICM_TMPDIR/rtok"
    done < "$_ro_md"
    if [ "$_ro_bad" -eq 0 ]; then
        icm_ok "every routing target in every CONTEXT.md exists on disk"
    fi
    routes_closed
    skills_placed
    business_holds
}

# Where a skill lives is decided by who uses it, never by taste.
#   a skill under <dept>/skills/ is named on a job card inside <dept>, and on
#   no job card outside it; a root skill a single department uses belongs in
#   that department; one name is one skill, wherever it sits.
# "Uses" is a job card naming the SKILL.md or its folder. The root CONTEXT.md
# is not a department, and neither is the root skills folder own card. A
# nested workspace is graded on its own run.
# The business index, held to its word. Every function it lists is built, every
# connection and role points at a function it lists, every owner is a named
# role, every function has a number on the scorecard. Nothing here knows what
# a business does: the rows are the only list.
business_holds() {
    [ -f "$TARGET/BUSINESS.md" ] || return 0
    _bh_t="$ICM_TMPDIR/bh.tsv"
    awk -F '|' '
        function trim(x) { gsub(/^[ \t]+|[ \t]+$/, "", x); return x }
        /^## / { sec = substr($0, 4); next }
        /^\|/ {
            a = trim($2); gsub(/`/, "", a); sub(/\/$/, "", a)
            if (a == "" || a ~ /^-+$/ || a == "Folder" || a == "System" || a == "Role") next
            if (sec == "Functions")   printf "F\t%s\t%s\n", a, trim($5)
            if (sec == "Connections") printf "C\t%s\t%s\n", a, trim($4)
            if (sec == "Roles")       printf "R\t%s\t%s\n", a, trim($4)
        }' "$TARGET/BUSINESS.md" > "$_bh_t"
    _bh_f="$ICM_TMPDIR/bh.funcs"
    awk -F '\t' '$1 == "F" { print $2 }' "$_bh_t" > "$_bh_f"
    if [ ! -s "$_bh_f" ]; then
        icm_note "BUSINESS.md lists no functions yet"
        return 0
    fi
    _bh_bad=0
    while IFS= read -r _bh_x; do
        [ -n "$_bh_x" ] || continue
        if [ ! -f "$TARGET/$_bh_x/CONTEXT.md" ] || [ ! -f "$TARGET/$_bh_x/SOP.md" ]; then
            icm_fail "BUSINESS.md lists the function $_bh_x and it is not built: it needs a job card and a SOP.md. run icm-business.sh"
            _bh_bad=1
        fi
    done < "$_bh_f"
    # Connections and Roles name functions in their last column, comma separated.
    awk -F '\t' '$1 == "C" || $1 == "R" {
            n = split($3, p, ",")
            for (i = 1; i <= n; i++) {
                x = p[i]; gsub(/^[ \t`]+|[ \t`\/]+$/, "", x)
                if (x != "" && x != "-" && x != "all") printf "%s\t%s\t%s\n", $1, $2, x
            }
        }' "$_bh_t" > "$ICM_TMPDIR/bh.refs"
    while IFS="$ICM_TAB" read -r _bh_k _bh_n _bh_x; do
        [ -n "$_bh_x" ] || continue
        if ! grep -q -x -F -- "$_bh_x" "$_bh_f"; then
            if [ "$_bh_k" = C ]; then _bh_w="connection"; else _bh_w="role"; fi
            icm_fail "BUSINESS.md: the $_bh_w $_bh_n names the function $_bh_x, which the Functions table does not list"
            _bh_bad=1
        fi
    done < "$ICM_TMPDIR/bh.refs"
    if grep -q '^R' "$_bh_t"; then
        awk -F '\t' '$1 == "R" { print $2 }' "$_bh_t" > "$ICM_TMPDIR/bh.roles"
        awk -F '\t' '$1 == "F" && $3 != "" && $3 != "-" { print $3 }' "$_bh_t" | sort -u > "$ICM_TMPDIR/bh.owners"
        while IFS= read -r _bh_o; do
            [ -n "$_bh_o" ] || continue
            if ! grep -q -x -F -- "$_bh_o" "$ICM_TMPDIR/bh.roles"; then
                icm_fail "BUSINESS.md: the owner $_bh_o runs a function and is not a row in Roles"
                _bh_bad=1
            fi
        done < "$ICM_TMPDIR/bh.owners"
    fi
    if [ -f "$TARGET/SCORECARD.md" ]; then
        while IFS= read -r _bh_x; do
            [ -n "$_bh_x" ] || continue
            if ! grep -q -F -- "| \`$_bh_x/\` |" "$TARGET/SCORECARD.md"; then
                icm_fail "SCORECARD.md has no row for the function $_bh_x. run icm-business.sh, it adds the row"
                _bh_bad=1
            fi
        done < "$_bh_f"
    else
        icm_note "no SCORECARD.md: no function here has a number on record. run icm-business.sh"
    fi
    if [ "$_bh_bad" -eq 0 ]; then
        icm_ok "the business index holds: $(awk 'END { print NR + 0 }' "$_bh_f") function(s) built, connections, roles and scorecard agree with it"
    fi
}

skills_placed() {
    _sp_tab=$(printf '\t')
    _sp_all="$ICM_TMPDIR/sp.all"
    icm_walk_md "$TARGET" | awk '
        /(^|\/)skills\/[^\/]+\/SKILL\.md$/ { print }' > "$_sp_all"
    [ -s "$_sp_all" ] || return 0
    _sp_bad=0
    _sp_dept=0
    _sp_names="$ICM_TMPDIR/sp.names"
    : > "$_sp_names"
    while IFS= read -r _sp_s; do
        [ -n "$_sp_s" ] || continue
        _sp_dir=$(dirname -- "$_sp_s")
        under_nested_root "$_sp_dir" && continue
        _sp_name=$(basename -- "$_sp_dir")
        printf '%s\t%s\n' "$_sp_name" "$_sp_dir" >> "$_sp_names"
        case "$_sp_s" in
            skills/*) _sp_owner="" ;;
            *)        _sp_owner=${_sp_s%/skills/*} ;;
        esac
        _sp_users="$ICM_TMPDIR/sp.users"
        awk -F "$_sp_tab" -v f="$_sp_s" -v d="$_sp_dir" '
            $1 != "CONTEXT.md" && $1 != "BUSINESS.md" && index($1, "skills/") != 1 && ($2 == f || $2 == d) { print $1 }' "$_ro_reach" | sort -u > "$_sp_users"
        if [ -z "$_sp_owner" ]; then
            _sp_depts=$(awk '{ p = index($0, "/"); if (p > 0) print substr($0, 1, p - 1) }' "$_sp_users" | sort -u)
            _sp_n=$(printf '%s\n' "$_sp_depts" | awk 'NF { n++ } END { print n + 0 }')
            if [ "$_sp_n" -eq 1 ]; then
                icm_fail "$_sp_dir is a root skill only $_sp_depts/ uses: a skill one department uses lives in it. Move it to $_sp_depts/skills/$_sp_name"
                _sp_bad=1
            fi
            continue
        fi
        _sp_dept=$((_sp_dept + 1))
        _sp_in=$(awk -v o="$_sp_owner/" 'index($0, o) == 1 { n++ } END { print n + 0 }' "$_sp_users")
        _sp_out=$(awk -v o="$_sp_owner/" 'index($0, o) != 1 { print; exit }' "$_sp_users")
        if [ "$_sp_in" -eq 0 ]; then
            icm_fail "$_sp_dir is on disk and no job card in $_sp_owner/ names it: an agent working there will never load it. List it on the card or remove it"
            _sp_bad=1
        fi
        if [ -n "$_sp_out" ]; then
            icm_fail "$_sp_out uses $_sp_dir, a skill that belongs to $_sp_owner/: a skill two departments use lives at the root. Move it to skills/$_sp_name"
            _sp_bad=1
        fi
    done < "$_sp_all"
    _sp_dup=$(cut -f 1 "$_sp_names" | sort | uniq -d)
    if [ -n "$_sp_dup" ]; then
        printf '%s\n' "$_sp_dup" > "$ICM_TMPDIR/sp.dup"
        while IFS= read -r _sp_d; do
            [ -n "$_sp_d" ] || continue
            _sp_where=$(awk -F "$_sp_tab" -v n="$_sp_d" '$1 == n { printf "%s%s", sep, $2; sep = ", " }' "$_sp_names")
            icm_fail "the skill name $_sp_d exists in more than one place ($_sp_where): one name is one skill. Keep one copy"
            _sp_bad=1
        done < "$ICM_TMPDIR/sp.dup"
    fi
    if [ "$_sp_bad" -eq 0 ] && [ "$_sp_dept" -gt 0 ]; then
        icm_ok "skill placement holds: $_sp_dept department skill(s) each listed by their own department, no root skill serving one department, no duplicate name"
    fi
}

# The routing graph is closed in both directions, or an agent goes blind.
#   cardless  a folder a Routing row sends an agent into holds no job card,
#             no IDENTITY.md and no index.md
#   unrouted  a job card no other CONTEXT.md in its workspace points at
#   stray     a top-level folder with no card and no route, invisible to an
#             agent. WARN, or FAIL when routes.unrouted_folder is "fail".
# A name that starts with _ or . is plumbing and is never a working folder.
routes_closed() {
    _rc_tab=$(printf '\t')
    _rc_bad=0
    _rc_dirs="$ICM_TMPDIR/rc.dirs"
    awk -F "$_rc_tab" '$3 == "route" { print $2 }' "$_ro_reach" | sort -u > "$_rc_dirs"
    while IFS= read -r _rc_d; do
        [ -n "$_rc_d" ] || continue
        [ -d "$TARGET/$_rc_d" ] || continue
        case "/$_rc_d" in */_*|*/.*) continue ;; esac
        [ -f "$TARGET/$_rc_d/CONTEXT.md" ] && continue
        [ -f "$TARGET/$_rc_d/IDENTITY.md" ] && continue
        [ -f "$TARGET/$_rc_d/index.md" ] && continue
        [ -f "$TARGET/$_rc_d/SKILL.md" ] && continue
        _rc_src=$(awk -F "$_rc_tab" -v d="$_rc_d" '$2 == d { print $1; exit }' "$_ro_reach")
        icm_fail "$_rc_src sends an agent into $_rc_d/, a folder with no job card. Write $_rc_d/CONTEXT.md"
        _rc_bad=1
    done < "$_rc_dirs"
    while IFS= read -r _rc_r; do
        [ -n "$_rc_r" ] || continue
        case "$_rc_r" in CONTEXT.md|BUSINESS.md|*/BUSINESS.md) continue ;; esac
        nested_root_card "$_rc_r" && continue
        _rc_cd=$(dirname -- "$_rc_r")
        if awk -F "$_rc_tab" -v me="$_rc_r" -v d="$_rc_cd" '
                $1 == me { next }
                $2 == d || $2 == me || index($2, d "/") == 1 { hit = 1 }
                END { exit hit ? 0 : 1 }' "$_ro_reach"; then
            :
        else
            icm_fail "$_rc_r is a job card nothing routes to: no other CONTEXT.md names $_rc_cd/, so no agent will find it"
            _rc_bad=1
        fi
    done < "$_ro_md"
    _rc_mode=$(icm_json_get "$ICM_DEFAULTS" routes.unrouted_folder 2>/dev/null) || _rc_mode="warn"
    _rc_stray=0
    icm_top_entries "$TARGET" > "$ICM_TMPDIR/rc.top"
    while IFS= read -r _rc_t; do
        [ -n "$_rc_t" ] || continue
        [ -d "$TARGET/$_rc_t" ] || continue
        case "$_rc_t" in _*|.*|skills) continue ;; esac
        if awk -F "$_rc_tab" -v d="$_rc_t" '
                $2 == d || index($2, d "/") == 1 { hit = 1 }
                END { exit hit ? 0 : 1 }' "$_ro_reach"; then
            continue
        fi
        _rc_stray=$((_rc_stray + 1))
        if [ "$_rc_mode" = "fail" ]; then
            icm_fail "$_rc_t/ is on disk and no CONTEXT.md routes to it: an agent cannot find it. Route it or remove it"
            _rc_bad=1
        else
            icm_warn "$_rc_t/ is on disk and no CONTEXT.md routes to it: an agent cannot find it. Route it, or give it a job card with /icm-context"
        fi
    done < "$ICM_TMPDIR/rc.top"
    if [ "$_rc_bad" -eq 0 ] && [ "$_rc_stray" -eq 0 ]; then
        icm_ok "the routing graph is closed: every routed folder has a job card, every job card and top-level folder is routed"
    fi
}

link_has_scheme() {
    _ls_prefix=${1%%:*}
    [ "$_ls_prefix" != "$1" ] || return 1
    case $_ls_prefix in *\\) _ls_prefix=${_ls_prefix%\\} ;; esac
    case $_ls_prefix in
        ''|[!A-Za-z]*|*[!A-Za-z0-9+.-]*) return 1 ;;
    esac
    return 0
}

# Prints the root of the workspace a path sits in, when that path is outside
# this workspace and inside another one. Prints nothing otherwise. A workspace
# root is the nearest folder above the path holding IDENTITY.md or BUSINESS.md.
# A folder this workspace sits inside is its own parent, not another company.
other_workspace() {
    _ow_d=$1
    [ -d "$_ow_d" ] || _ow_d=$(dirname -- "$_ow_d")
    _ow_d=$(cd -P -- "$_ow_d" 2>/dev/null && pwd -P) || return 0
    _ow_t=$(cd -P -- "$TARGET" && pwd -P)
    case "$_ow_d/" in
        "$_ow_t"/*) return 0 ;;
    esac
    while [ -n "$_ow_d" ] && [ "$_ow_d" != "/" ]; do
        if [ -f "$_ow_d/IDENTITY.md" ] || [ -f "$_ow_d/BUSINESS.md" ]; then
            case "$_ow_t/" in
                "$_ow_d"/*) return 0 ;;
            esac
            printf '%s\n' "${_ow_d##*/}"
            return 0
        fi
        _ow_d=${_ow_d%/*}
    done
    return 0
}

c_links() {
    printf '%s\n' '-- links --'
    _lk_md="$ICM_TMPDIR/lkmd"
    icm_walk_md "$TARGET" > "$_lk_md"
    if [ ! -s "$_lk_md" ]; then
        icm_note "no markdown under the target, link check skipped"
        return 0
    fi
    _lk_bad=0
    _lk_n=0
    _lk_lb='['
    _lk_wtok="$ICM_TMPDIR/lkwiki.tokens"
    : > "$_lk_wtok"
    while IFS= read -r _lk_r; do
        [ -n "$_lk_r" ] || continue
        case "$_lk_r" in
            *.tmpl|*.md.tmpl) continue ;;
        esac
        _lk_file="$TARGET/$_lk_r"
        _lk_dir=$(dirname "$_lk_file")
        link_tokens "$_lk_file" > "$ICM_TMPDIR/ltok"
        while IFS= read -r _lk_line; do
            case $_lk_line in
                W\|*)
                    _lk_t=${_lk_line#W|}
                    _lk_w=${_lk_t%%|*}
                    _lk_w=${_lk_w%%#*}
                    [ -n "$_lk_w" ] || continue
                    _lk_n=$((_lk_n + 1))
                    _lk_c1=""
                    _lk_c2=""
                    case $_lk_w in
                        */*)
                            _lk_rel=$(dirname -- "$_lk_r")
                            _lk_c1=$(icm_orchestra_normalize "$_lk_rel" "$_lk_w" 2>/dev/null || printf '')
                            _lk_c2=$(icm_orchestra_normalize . "$_lk_w" 2>/dev/null || printf '')
                            if [ -z "$_lk_c1" ] && [ -z "$_lk_c2" ]; then
                                icm_fail "$_lk_r wiki target escapes the workspace: ${_lk_lb}[${_lk_t}]]"
                                _lk_bad=1
                                continue
                            fi
                            ;;
                    esac
                    printf '%s\t%s\t%s\t%s\n' "$_lk_r" "$_lk_t" "$_lk_c1" "$_lk_c2" >> "$_lk_wtok"
                    ;;
                M\|*)
                    _lk_t=${_lk_line#M|}
                    [ -n "$_lk_t" ] || continue
                    case $_lk_t in
                        '#'*) continue ;;
                    esac
                    if link_has_scheme "$_lk_t"; then
                        continue
                    fi
                    # a placeholder, a glob or a shell expansion is not a path claim
                    case $_lk_t in
                        *'{{'*|*'*'*|*'<'*|*'$'*|*'|'*) continue ;;
                    esac
                    # A markdown destination may carry a title after a space,
                    # [m](IDENTITY.md "the map"), and a space in a path is written
                    # %20. Neither is part of the path claim.
                    _lk_p=$(printf '%s\n' "$_lk_t" | sed -e 's/ *"[^"]*" *$//' -e "s/ *'[^']*' *$//" -e 's/%20/ /g')
                    _lk_p=${_lk_p%%\?*}
                    _lk_p=${_lk_p%%#*}
                    _lk_p=${_lk_p#./}
                    [ -n "$_lk_p" ] || continue
                    _lk_n=$((_lk_n + 1))
                    if [ -e "$_lk_dir/$_lk_p" ] || [ -e "$TARGET/$_lk_p" ]; then
                        # One company, one workspace. A link that climbs out
                        # and lands inside another workspace is a reference to
                        # another company's files, and it fails.
                        case $_lk_p in
                            ../*|*/../*)
                                _lk_ow=$(other_workspace "$_lk_dir/$_lk_p")
                                if [ -n "$_lk_ow" ]; then
                                    icm_fail "$_lk_r links into another workspace, $_lk_ow: $_lk_t. One company, one workspace: copy what you need into raw/ and cite it there"
                                    _lk_bad=1
                                fi
                                ;;
                        esac
                    else
                        icm_fail "$_lk_r links to a path that does not exist: $_lk_t"
                        _lk_bad=1
                    fi
                    ;;
            esac
        done < "$ICM_TMPDIR/ltok"
    done < "$_lk_md"

    if [ -s "$_lk_wtok" ]; then
        _lk_files="$ICM_TMPDIR/lkfiles"
        _lk_wout="$ICM_TMPDIR/lkwiki.out"
        icm_walk "$TARGET" f > "$_lk_files"
        awk -F '\t' '
            NR == FNR {
                path = $0
                present[path] = 1
                n = split(path, part, "/")
                base = part[n]
                count[base]++
                if (count[base] == 1) { first[base] = path }
                next
            }
            BEGIN { lb = "[" }
            {
                src = $1; raw = $2; c1 = $3; c2 = $4; target = raw
                sub(/\|.*/, "", target)
                sub(/#.*/, "", target)
                if (target == "") { next }
                matches = 0
                if (index(target, "/") == 0) {
                    for (j = 0; j < 2; j++) {
                        if (j == 0) { key = target }
                        else {
                            if (target ~ /\.md$/) { continue }
                            key = target ".md"
                        }
                        if (key in count) {
                            if (count[key] > 1) { matches += count[key]; continue }
                            p = first[key]
                            if (seen[p] != FNR) { seen[p] = FNR; matches++ }
                        }
                    }
                } else {
                    for (j = 0; j < 2; j++) {
                        c = (j == 0 ? c1 : c2)
                        if (c == "") { continue }
                        for (k = 0; k < 2; k++) {
                            if (k == 1 && c ~ /\.md$/) { continue }
                            p = (k == 0 ? c : c ".md")
                            if ((p in present) && seen[p] != FNR) { seen[p] = FNR; matches++ }
                        }
                    }
                }
                if (matches == 0) {
                    printf "%s links to a wiki target that does not exist: %s%s%s]]\n", src, lb, lb, raw
                } else if (matches > 1) {
                    printf "%s has an ambiguous wiki target: %s%s%s]] (%d matches)\n", src, lb, lb, raw, matches
                }
            }
        ' "$_lk_files" "$_lk_wtok" > "$_lk_wout"
        while IFS= read -r _lk_msg; do
            [ -n "$_lk_msg" ] || continue
            icm_fail "$_lk_msg"
            _lk_bad=1
        done < "$_lk_wout"
    fi
    if [ "$_lk_bad" -eq 0 ]; then
        icm_ok "every relative markdown and wiki link resolves on disk ($_lk_n checked)"
    fi
}

c_fences() {
    printf '%s\n' '-- fences --'
    _fe_md="$ICM_TMPDIR/femd"
    icm_walk_md "$TARGET" > "$_fe_md"
    if [ ! -s "$_fe_md" ]; then
        icm_note "no markdown under the target, fence check skipped"
        return 0
    fi
    _fe_bad=0
    while IFS= read -r _fe_r; do
        [ -n "$_fe_r" ] || continue
        _fe_b=$(icm_fence_count "$TARGET/$_fe_r" | head -n 1)
        _fe_t=$(icm_fence_count "$TARGET/$_fe_r" | tail -n 1)
        if [ $((_fe_b % 2)) -ne 0 ]; then
            icm_fail "$_fe_r has $_fe_b backtick fence lines, an odd count leaves a block open"
            _fe_bad=1
        fi
        if [ $((_fe_t % 2)) -ne 0 ]; then
            icm_fail "$_fe_r has $_fe_t tilde fence lines, an odd count leaves a block open"
            _fe_bad=1
        fi
    done < "$_fe_md"
    if [ "$_fe_bad" -eq 0 ]; then
        icm_ok "every markdown file has balanced code fences"
    fi
}

c_placeholders() {
    printf '%s\n' '-- placeholders --'
    _pl_md="$ICM_TMPDIR/plmd"
    icm_walk_md "$TARGET" > "$_pl_md"
    _pl_bad=0
    while IFS= read -r _pl_r; do
        [ -n "$_pl_r" ] || continue
        case "$_pl_r" in
            *.tmpl) continue ;;
            */_log/*|_log/*) continue ;;
            *pack_template.md|*template*|*Template*|*TEMPLATE*) continue ;;
        esac
        icm_live_placeholders "$TARGET/$_pl_r" > "$ICM_TMPDIR/plhits"
        if [ -s "$ICM_TMPDIR/plhits" ]; then
            while IFS= read -r _pl_h; do
                icm_fail "$_pl_r carries an unfilled placeholder at line $_pl_h"
                _pl_bad=1
            done < "$ICM_TMPDIR/plhits"
        fi
    done < "$_pl_md"
    if [ "$_pl_bad" -eq 0 ]; then
        icm_ok "no unfilled placeholders in live prose"
    fi
    icm_note "a *.tmpl file, pack_template.md, any *template* path, and files under _log/ are exempt; so is any placeholder inside a code fence or backticks, and so are known send/merge tokens such as firstName, value_play_url and adset.id"
}

c_evidence() {
    printf '%s\n' '-- evidence --'
    if [ ! -d "$TARGET/wiki" ]; then
        icm_note "no wiki/ under the target, the deep grounding check does not apply"
        return 0
    fi
    if ! command -v python3 >/dev/null 2>&1; then
        icm_note "python3 is not on PATH, the deep grounding check was skipped; every other check still ran"
        return 0
    fi
    _ev_py="$ICM_HOME/scripts/check_evidence.py"
    if [ ! -f "$_ev_py" ]; then
        icm_note "scripts/check_evidence.py is not present, the deep grounding check was skipped"
        return 0
    fi
    _ev_out="$ICM_TMPDIR/evidence.txt"
    _ev_rc=0
    python3 "$_ev_py" "$TARGET" > "$_ev_out" 2>&1 || _ev_rc=$?
    head -n 60 "$_ev_out" | while IFS= read -r _ev_l; do
        printf '     | %s\n' "$_ev_l"
    done
    if [ "$(icm_lines "$_ev_out")" -gt 60 ]; then
        printf '     | ... relay truncated at 60 lines\n'
    fi
    # No Summary line means the script did not complete. Say the check was
    # skipped. Never report a clean grounding sweep that never happened.
    if ! grep -q '^## Summary' "$_ev_out"; then
        icm_note "check_evidence.py did not complete here (exit $_ev_rc), so the deep grounding check was skipped; every other check still ran"
        icm_note "it needs python3 3.10 or newer; on a newer python the relayed lines above hold the cause. the toolkit does not require python at all, this check is the one optional extra"
        return 0
    fi
    _ev_err=$(sed -n 's/.*, \([0-9][0-9]*\) evidence error(s).*/\1/p' "$_ev_out" | head -n 1)
    _ev_sus=$(sed -n 's/^\([0-9][0-9]*\) fidelity suspect(s).*/\1/p' "$_ev_out" | head -n 1)
    [ -n "$_ev_err" ] || _ev_err=0
    [ -n "$_ev_sus" ] || _ev_sus=0
    if [ "$_ev_err" -gt 0 ]; then
        icm_fail "check_evidence.py found $_ev_err evidence error(s): an article cannot be verified at all"
    else
        icm_ok "check_evidence.py found no evidence errors"
    fi
    if [ "$_ev_sus" -gt 0 ]; then
        icm_warn "check_evidence.py found $_ev_sus fidelity suspect(s), each one is a judgment call for a human"
    fi
}

# ----------------------------------------------------------------------- run --

if [ "$D_SELF"  -eq 1 ]; then c_self;         fi
if [ "$D_FM"    -eq 1 ]; then c_frontmatter;  fi
if [ "$D_BUD"   -eq 1 ]; then c_budgets;      fi
if [ "$D_ADP"   -eq 1 ]; then c_adapters;     fi
if [ "$D_DRIFT" -eq 1 ]; then c_drift; c_state; fi
if [ "$D_SEC"   -eq 1 ]; then c_sections;     fi
if [ "$D_ROUTE" -eq 1 ]; then c_routes;       fi
if [ "$D_LINK"  -eq 1 ]; then c_links;        fi
if [ "$D_FENCE" -eq 1 ]; then c_fences;       fi
if [ "$D_PLACE" -eq 1 ]; then c_placeholders; fi
if [ "$D_EVID"  -eq 1 ]; then c_evidence;     fi

FAILS=$(icm_count FAIL)
WARNS=$(icm_count WARN)
OKS=$(icm_count OK)

printf '\n'; printf '%s\n' '-- summary --'
printf 'ok %s   warn %s   FAIL %s\n' "$OKS" "$WARNS" "$FAILS"

if [ "$FAILS" -gt 0 ]; then
    printf 'result: FAIL\n'
    exit 1
fi
printf 'result: clean\n'
exit 0
