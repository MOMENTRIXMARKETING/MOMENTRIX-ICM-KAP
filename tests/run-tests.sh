#!/bin/sh
# tests/run-tests.sh - the POSIX test harness for the shell layer.
#
# No pytest. No python. No bash. Builds throwaway fixture workspaces under a
# temp directory, drives the real scripts against them, and asserts on exit
# codes, output text and bytes on disk.
#
# usage: tests/run-tests.sh [-v]
# Prints "PASS n / FAIL n" and exits non-zero when anything failed.

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SCRIPTS="$ROOT/scripts"
ICM_HOME="$ROOT"
. "$ROOT/scripts/icm_lib.sh"
icm_init "$ROOT"

VERBOSE=0
if [ "${1:-}" = "-v" ]; then
    VERBOSE=1
fi

# The work directory carries a space on purpose. Every fixture path in every
# test below therefore contains one, so an unquoted variable anywhere in the
# shell layer fails a test instead of failing quietly in someone's repo.
WORK="${TMPDIR:-/tmp}/icm tests $$"
rm -rf "$WORK"
mkdir -p "$WORK"
# The scripts name a target by its physical path (pwd -P). On macOS TMPDIR
# sits under /var, a symlink to /private/var, and ends in a slash, so resolve
# the work directory once and every expected path below matches.
WORK=$(cd "$WORK" && pwd -P)
# Some fixtures deliberately go read-only, mode 000 or 555, because that is the
# defect under test. Widen everything back before the sweep, or the sweep fails
# and leaves the fixtures behind.
trap 'chmod -R u+rwX "$WORK" 2>/dev/null; rm -rf "$WORK"; icm_cleanup' EXIT INT TERM

PASSN=0
FAILN=0
OUT=""
RC=0

t_pass() {
    PASSN=$((PASSN + 1))
    printf 'ok   %s\n' "$1"
}

t_fail() {
    FAILN=$((FAILN + 1))
    printf 'FAIL %s\n' "$1"
    printf '%s\n' "$2" | sed 's/^/     | /' | head -n 15
}

run() {
    OUT=$("$@" 2>&1)
    RC=$?
    if [ "$VERBOSE" -eq 1 ]; then
        printf '     $ %s\n' "$*"
        printf '%s\n' "$OUT" | sed 's/^/     > /'
    fi
    return 0
}

assert_rc() {
    if [ "$RC" -eq "$2" ]; then
        t_pass "$1"
    else
        t_fail "$1" "expected exit $2, got $RC
$OUT"
    fi
}

assert_out() {
    if printf '%s\n' "$OUT" | grep -q -F -- "$2"; then
        t_pass "$1"
    else
        t_fail "$1" "output did not contain: $2
$OUT"
    fi
}

assert_same() {
    if cmp -s "$2" "$3"; then
        t_pass "$1"
    else
        t_fail "$1" "$2 and $3 are not byte identical"
    fi
}

assert_differs() {
    if cmp -s "$2" "$3"; then
        t_fail "$1" "$2 and $3 are identical, they should not be"
    else
        t_pass "$1"
    fi
}

assert_file() {
    if [ -f "$2" ]; then
        t_pass "$1"
    else
        t_fail "$1" "missing file: $2"
    fi
}

assert_nofile() {
    if [ -e "$2" ]; then
        t_fail "$1" "file should be gone: $2"
    else
        t_pass "$1"
    fi
}

fixture() {
    _fx="$WORK/$1"
    rm -rf "$_fx"
    mkdir -p "$_fx"
    printf '%s\n' "$_fx"
}

# Every file under a workspace with its hash, ignoring .icm/ which is the
# toolkit's own scratch space.
snapshot() {
    ( cd "$1" && find . -type f -print ) \
        | sed 's|^\./||' \
        | grep -v '^\.icm/' \
        | sort \
        | while IFS= read -r _sn_f; do
              [ -n "$_sn_f" ] || continue
              printf '%s %s\n' "$_sn_f" "$(icm_sha "$1/$_sn_f")"
          done
}

skill_file() {
    # skill_file <path> <name-value> [extra-key-line]
    {
        printf '%s\n' '---'
        printf 'name: %s\n' "$2"
        printf 'description: "This skill should be used when the user asks to test."\n'
        printf 'user-invocable: true\n'
        printf 'argument-hint: "<mode>"\n'
        if [ -n "${3:-}" ]; then
            printf '%s\n' "$3"
        fi
        printf '%s\n' '---'
        printf '\n# %s\n\nA body.\n' "$2"
    } > "$1"
}

printf '# icm shell layer tests\n'
printf 'root: %s\n' "$ROOT"
printf 'work: %s\n\n' "$WORK"

# --------------------------------------------------------- 1 sh -n everywhere --

printf '%s\n' '-- syntax --'
for F in "$SCRIPTS"/icm_lib.sh "$SCRIPTS"/icm-check.sh "$SCRIPTS"/icm-plan.sh \
         "$SCRIPTS"/icm-apply.sh "$SCRIPTS"/icm-rollback.sh "$SCRIPTS"/icm-init.sh \
         "$SCRIPTS"/icm-business.sh "$SCRIPTS"/icm-loop.sh "$ROOT"/tests/run-tests.sh \
         "$ROOT"/tests/orchestra-tests.sh; do
    B=$(basename "$F")
    if [ ! -f "$F" ]; then
        t_fail "$B exists" "no such file: $F"
        continue
    fi
    run sh -n "$F"
    assert_rc "$B passes sh -n" 0
done

# The self check is the standing guard: it reruns sh -n and sweeps every
# script for bashisms. Reach for a bash-only test, keyword or array and it
# fails here, before it reaches anyone's machine.
run "$SCRIPTS/icm-check.sh" --self "$ROOT"
assert_rc "the toolkit passes its own --self check" 0

# Dogfood. The toolkit carries its own layer 0 and layer 1, and the full check
# has to pass on this repo, not only on the workspaces it builds.
run "$SCRIPTS/icm-check.sh" "$ROOT"
assert_rc "the toolkit passes its own full check" 0
assert_out "the full self check reports clean" "result: clean"
assert_file "the toolkit has its own IDENTITY.md" "$ROOT/IDENTITY.md"
assert_file "the toolkit has its own CONTEXT.md" "$ROOT/CONTEXT.md"
if grep -q -F '<!-- icm:begin -->' "$ROOT/CLAUDE.md" \
    && grep -q -F '@IDENTITY.md' "$ROOT/CLAUDE.md" \
    && grep -q -F '@CONTEXT.md' "$ROOT/CLAUDE.md" \
    && grep -q -F '<!-- icm:end -->' "$ROOT/CLAUDE.md"; then
    t_pass "CLAUDE.md aliases IDENTITY and CONTEXT inside managed markers"
else
    t_fail "CLAUDE.md aliases IDENTITY and CONTEXT inside managed markers" "$(cat "$ROOT/CLAUDE.md")"
fi

# The degraded hash path has to work on a box with no sha tool at all.
DEGRADED=$(ICM_SHA_MODE=degraded; printf 'contents\n' > "$WORK/h1"; icm_sha "$WORK/h1")
case "$DEGRADED" in
    nohash:*) t_pass "icm_sha degrades to size and mtime when no sha tool exists" ;;
    *)        t_fail "icm_sha degrades to size and mtime when no sha tool exists" "got: $DEGRADED" ;;
esac
if [ -n "$(ICM_SHA_MODE=degraded; icm_sha_mode_note)" ]; then
    t_pass "the degraded hash mode says so out loud"
else
    t_fail "the degraded hash mode says so out loud" "icm_sha_mode_note printed nothing"
fi

# ------------------------------------------------------------- 2 frontmatter --

printf '\n%s\n' '-- frontmatter --'

D=$(fixture t-fm-missing)
mkdir -p "$D/skills/foo"
printf 'name: foo\ndescription: no fence above me\n' > "$D/skills/foo/SKILL.md"
run "$SCRIPTS/icm-check.sh" --frontmatter "$D"
assert_rc "missing frontmatter fails the check" 1
assert_out "missing frontmatter is named in the report" "does not open with frontmatter"

D=$(fixture t-fm-banned)
mkdir -p "$D/skills/bar"
BANNED_KEY=$(printf 'user%sinvocable' '_')
skill_file "$D/skills/bar/SKILL.md" bar "$BANNED_KEY: true"
run "$SCRIPTS/icm-check.sh" --frontmatter "$D"
assert_rc "the banned underscore key fails the check" 1
assert_out "the banned key is named in the report" "uses the banned key"

D=$(fixture t-fm-name)
mkdir -p "$D/skills/baz"
skill_file "$D/skills/baz/SKILL.md" qux
run "$SCRIPTS/icm-check.sh" --frontmatter "$D"
assert_rc "name that does not equal the directory fails the check" 1
assert_out "the name mismatch is named in the report" "it must equal the directory name"

D=$(fixture t-fm-good)
mkdir -p "$D/skills/good-skill"
skill_file "$D/skills/good-skill/SKILL.md" good-skill
run "$SCRIPTS/icm-check.sh" --frontmatter "$D"
assert_rc "clean frontmatter passes" 0

# ----------------------------------------------------------------- 3 budgets --

printf '\n%s\n' '-- budgets --'

D=$(fixture t-budget)
awk 'BEGIN { for (i = 0; i < 400; i++) print "a line that is quite long, and repeated many times over" }' \
    > "$D/IDENTITY.md"
run "$SCRIPTS/icm-check.sh" --budgets "$D"
assert_rc "an over-budget IDENTITY.md fails the check" 1
assert_out "the ceiling breach is named in the report" "over the IDENTITY.md ceiling"

# ---------------------------------------------------------------- 4 adapters --

printf '\n%s\n' '-- adapters --'

D=$(fixture t-adapter)
{
    printf '# fixture - Identity\n\n'
    printf '## Workspace Map\n\n'
    printf 'The map of this workspace lives here, and it is long enough to count.\n'
    printf 'A second line of body text that is comfortably over twenty characters.\n'
    printf 'A third line of body text that is comfortably over twenty characters.\n'
    printf 'A fourth line of body text that is comfortably over twenty characters.\n\n'
    printf '## Rules\n\n'
    printf 'A rule line that is comfortably over twenty characters long as well.\n'
} > "$D/IDENTITY.md"
cp "$D/IDENTITY.md" "$D/CLAUDE.md"
run "$SCRIPTS/icm-check.sh" --adapters "$D"
assert_rc "a CLAUDE.md that copies IDENTITY.md fails the check" 1
assert_out "the copy is named in the report" "duplicates the IDENTITY.md body"

# ------------------------------------------------------------------ 5 fences --

printf '\n%s\n' '-- fences --'

D=$(fixture t-fences)
{
    printf '# notes\n\n'
    printf '```\n'
    printf 'closed block\n'
    printf '```\n\n'
    printf '```\n'
    printf 'this one never closes\n'
} > "$D/notes.md"
run "$SCRIPTS/icm-check.sh" --fences "$D"
assert_rc "an odd fence count fails the check" 1
assert_out "the open fence is named in the report" "an odd count leaves a block open"

# ------------------------------------------------------------ 6 placeholders --

printf '\n%s\n' '-- placeholders --'

D=$(fixture t-place)
printf '# brief\n\nOwned by %s.\n' '{{BRAND_NAME}}' > "$D/brief.md"
run "$SCRIPTS/icm-check.sh" --placeholders "$D"
assert_rc "an unfilled placeholder fails the check" 1
assert_out "the placeholder is named in the report" "unfilled placeholder"

# Known Instantly / Liquid / Meta send tags are not unfilled onboarding
# placeholders. They must not fail the check.
D=$(fixture t-place-allow)
printf '%s\n' "# email" "Hi {{firstName}}," "Read this: {{value_play_url}}" "or {{firstName | there}} and {{first_name}}." "Ad {{adset.id}} / {{ad.id}}." "Form {{FORM_URL}} at {{companyName}} via {{partnerLink}}." "Unsub {{unsubscribe_url}} {{mention}}." > "$D/email.md"
run "$SCRIPTS/icm-check.sh" --placeholders "$D"
assert_rc "known merge and Meta tokens pass the placeholder check" 0

# A mix of an allowlisted token and a real onboarding placeholder still fails.
D=$(fixture t-place-mix)
printf '%s\n' "Hi {{firstName}}, this is {{BRAND_NAME}}." > "$D/mix.md"
run "$SCRIPTS/icm-check.sh" --placeholders "$D"
assert_rc "a real placeholder still fails when mixed with a merge tag" 1
assert_out "the mixed-line report still names the unfilled placeholder" "unfilled placeholder"

# _log/ reprints must not feed the check (HANDOFF self-recursion).
D=$(fixture t-place-log)
mkdir -p "$D/_log"
printf '%s\n' "placeholders: file.md carries an unfilled placeholder at line 66: {{companyName}}" > "$D/_log/HANDOFF.md"
run "$SCRIPTS/icm-check.sh" --placeholders "$D"
assert_rc "placeholders inside _log/ are skipped" 0

# Template paths are exempt, the same way *.tmpl is.
D=$(fixture t-place-tmplpath)
mkdir -p "$D/images/founders-500/src"
printf '%s\n' "pack {{PNGS}} {{X_BRAND_URL}}" > "$D/images/founders-500/src/pack_template.md"
printf '%s\n' "also {{X_MATTY_LEN}}" > "$D/images/SOME-TEMPLATE.md"
run "$SCRIPTS/icm-check.sh" --placeholders "$D"
assert_rc "pack_template.md and *template* paths are skipped" 0

# The HANDOFF sanitizer breaks braces so a copied FAIL line will not match {{.
_san=$(icm_handoff_sanitize "file.md carries {{companyName}} and {{FORM_URL}}")
case "$_san" in
    *'{{'*) t_fail "icm_handoff_sanitize breaks double braces" "$_san" ;;
    *'{ {companyName} }'*) t_pass "icm_handoff_sanitize breaks double braces" ;;
    *) t_fail "icm_handoff_sanitize breaks double braces" "$_san" ;;
esac

# -------------------------------------------------------- 7 plan is read only --

printf '\n%s\n' '-- plan --'

D=$(fixture t-plan)
printf 'keep me exactly as i am\n' > "$D/keep.txt"
mkdir -p "$D/src"
printf 'a src file\n' > "$D/src/a.txt"
snapshot "$D" > "$WORK/plan.before"
run "$SCRIPTS/icm-plan.sh" "$D"
assert_rc "plan on a fresh project exits clean" 0
snapshot "$D" > "$WORK/plan.after"
assert_same "plan wrote nothing outside .icm/" "$WORK/plan.before" "$WORK/plan.after"
assert_file "plan wrote .icm/plan.txt" "$D/.icm/plan.txt"

# ------------------------------------------------------- 8 apply never stomps --

printf '\n%s\n' '-- apply --'

D=$(fixture t-collide)
printf 'my own routing notes, written by a human\n' > "$D/CONTEXT.md"
cp "$D/CONTEXT.md" "$WORK/collide.orig"
run "$SCRIPTS/icm-plan.sh" "$D"
assert_rc "plan reports the collision" 1
assert_out "the collision is named in the plan" "COLLIDE"
run "$SCRIPTS/icm-apply.sh" "$D"
assert_rc "apply reports the collision" 1
assert_same "apply left the existing CONTEXT.md byte identical" "$D/CONTEXT.md" "$WORK/collide.orig"
assert_file "apply parked the candidate in .icm/proposed/" "$D/.icm/proposed/CONTEXT.md"
snapshot "$D" > "$WORK/collide.1"
run "$SCRIPTS/icm-plan.sh" "$D"
run "$SCRIPTS/icm-apply.sh" "$D"
assert_rc "reapplying still reports the collision" 1
assert_out "reapplying has nothing left to write" "nothing to do"
snapshot "$D" > "$WORK/collide.2"
assert_same "reapplying over a collision changed nothing" "$WORK/collide.1" "$WORK/collide.2"

# -------------------------------------------------------- 9 apply is a no-op --

D=$(fixture t-idem)
run "$SCRIPTS/icm-plan.sh" "$D"
assert_rc "plan on an empty project exits clean" 0
run "$SCRIPTS/icm-apply.sh" "$D"
assert_rc "first apply exits clean" 0
snapshot "$D" > "$WORK/idem.1"
run "$SCRIPTS/icm-plan.sh" "$D"
run "$SCRIPTS/icm-apply.sh" "$D"
assert_rc "second apply exits clean" 0
assert_out "second apply says there is nothing to do" "nothing to do"
snapshot "$D" > "$WORK/idem.2"
assert_same "applying twice changed nothing on disk" "$WORK/idem.1" "$WORK/idem.2"

# ------------------------------------------------ 10 a fresh install verifies --

run "$SCRIPTS/icm-check.sh" "$D"
assert_rc "a freshly applied workspace passes icm-check --all" 0

# --------------------------------------------------------------- 11 rollback --

printf '\n%s\n' '-- rollback --'

D=$(fixture t-rollback)
{
    printf '# House rules\n\n'
    printf 'These are the instructions this project already had.\n'
} > "$D/CLAUDE.md"
cp "$D/CLAUDE.md" "$WORK/rollback.orig"
run "$SCRIPTS/icm-plan.sh" "$D"
run "$SCRIPTS/icm-apply.sh" "$D"
assert_rc "apply over an existing CLAUDE.md exits clean" 0
assert_out "the existing CLAUDE.md was adopted" "adopted  CLAUDE.md"
assert_differs "apply changed CLAUDE.md" "$D/CLAUDE.md" "$WORK/rollback.orig"
assert_file "apply created IDENTITY.md" "$D/IDENTITY.md"
run "$SCRIPTS/icm-rollback.sh" "$D"
assert_rc "rollback exits clean" 0
assert_same "rollback restored CLAUDE.md byte identical" "$D/CLAUDE.md" "$WORK/rollback.orig"
assert_nofile "rollback removed the created IDENTITY.md" "$D/IDENTITY.md"
assert_nofile "rollback removed the created _config/ folder" "$D/_config"
run "$SCRIPTS/icm-rollback.sh" "$D"
assert_rc "rolling back twice is a no-op" 0
assert_out "the second rollback says the run is already undone" "already rolled back"
run "$SCRIPTS/icm-rollback.sh" --list "$D"
assert_rc "rollback --list exits 0" 0
assert_out "rollback --list marks the undone run" "already rolled back"

D=$(fixture t-rollback-edited)
run "$SCRIPTS/icm-plan.sh" "$D"
run "$SCRIPTS/icm-apply.sh" "$D"
printf '\nedited by a human after apply\n' >> "$D/IDENTITY.md"
run "$SCRIPTS/icm-rollback.sh" "$D"
assert_rc "rollback reports that it left an edited file alone" 1
assert_file "rollback did not delete the edited file" "$D/IDENTITY.md"
assert_out "rollback says the file is yours now" "it is yours now"

# ----------------------------------------------- 12 the one source of truth --

printf '\n%s\n' '-- one source of truth --'

D=$(fixture t-render)

# There is no template lookup any more, so a destination-named file planted in a
# toolkit directory cannot win, and an empty one cannot ship a zero-byte file.
TPLH="$WORK/tplhome"
mkdir -p "$TPLH/templates/wiki" "$TPLH/interview-templates/wiki"
cp "$ROOT/icm.defaults.json" "$TPLH/icm.defaults.json"
printf 'PLANTED OVERRIDE\n' > "$TPLH/templates/wiki/log.md"
printf 'PLANTED OVERRIDE\n' > "$TPLH/interview-templates/wiki/log.md"
: > "$TPLH/templates/wiki/index.md"
: > "$TPLH/interview-templates/wiki/index.md"

OUT=$( ( ICM_HOME="$TPLH"; icm_render wiki/log.md "$D" ) 2>&1 ); RC=$?
assert_rc "a planted destination-named file does not disturb the render" 0
assert_out "the built-in body is what gets written" "# Wiki Log"
if printf '%s\n' "$OUT" | grep -q 'PLANTED OVERRIDE'; then
    t_fail "nothing outside icm_lib.sh can win the render" "$OUT"
else
    t_pass "nothing outside icm_lib.sh can win the render"
fi

OUT=$( ( ICM_HOME="$TPLH"; icm_render wiki/index.md "$D" ) 2>&1 ); RC=$?
assert_rc "an empty planted file cannot ship a zero-byte managed file" 0
assert_out "the empty planted file lost to the built-in body" "# Knowledge Index"

# An empty body is refused loudly and nothing is written.
OUT=$( ( icm_body_wiki_log() { :; }; icm_render wiki/log.md "$D" ) 2>&1 ); RC=$?
assert_rc "an empty body is refused with exit 2" 2
assert_out "the empty-body refusal names the path" "wiki/log.md"
assert_out "the empty-body refusal says what was wrong" "rendered empty"

# A truncated body is refused by the required-section gate.
OUT=$( ( icm_body_wiki_index() { printf '# Knowledge Index\n'; }; icm_render wiki/index.md "$D" ) 2>&1 ); RC=$?
assert_rc "a truncated body is refused with exit 2" 2
assert_out "the truncation refusal names the missing section" "missing a required section"

# A body that still carries a double-brace placeholder is refused.
OUT=$( ( icm_body_gitignore_block() { printf '# {{TOOLKIT}}\n.icm/\n'; }; icm_render .gitignore "$D" ) 2>&1 ); RC=$?
assert_rc "a body with an unfilled placeholder is refused with exit 2" 2
assert_out "the placeholder refusal says what was wrong" "unfilled placeholder"

# A path with no body is refused, never improvised.
OUT=$( icm_render docs/whatever.md "$D" 2>&1 ); RC=$?
assert_rc "a path with no body is refused with exit 2" 2
assert_out "the closed set names the path it will not render" "no renderer for"

# Every path the manifest owns renders clean through the same gate.
icm_manifest | awk '{ print $2 }' > "$WORK/manifest.paths"
ALLBAD=""
while IFS= read -r _mp; do
    [ -n "$_mp" ] || continue
    if ( icm_render "$_mp" "$D" ) >/dev/null 2>&1; then
        :
    else
        ALLBAD="$ALLBAD $_mp"
    fi
done < "$WORK/manifest.paths"
if [ -z "$ALLBAD" ]; then
    t_pass "every managed path has a body that passes the render gate"
else
    t_fail "every managed path has a body that passes the render gate" "failed:$ALLBAD"
fi

# The demotion is self-enforcing: nothing under scripts/ may name the interview
# directory, and the lookup that used to read it may not come back.
if grep -rl 'interview-templates' "$SCRIPTS" >/dev/null 2>&1; then
    t_fail "no file under scripts/ names the interview template directory" "$(grep -rn 'interview-templates' "$SCRIPTS")"
else
    t_pass "no file under scripts/ names the interview template directory"
fi
if grep -q 'icm_template_for' "$SCRIPTS/icm_lib.sh"; then
    t_fail "the template lookup stays deleted" "icm_template_for is back in icm_lib.sh"
else
    t_pass "the template lookup stays deleted"
fi

# The shipped interview directory: every file is interview material, and nothing
# in it is named for a destination a script writes.
assert_file "the interview directory ships its own contract" "$ROOT/interview-templates/README.md"
if [ -d "$ROOT/templates" ]; then
    t_fail "there is no directory called templates/ next to the renderer" "$ROOT/templates still exists"
else
    t_pass "there is no directory called templates/ next to the renderer"
fi
find "$ROOT/interview-templates" -type f -print > "$WORK/tpl.files"
TPLBAD=""
TPLN=0
while IFS= read -r _tf; do
    [ -n "$_tf" ] || continue
    TPLN=$((TPLN + 1))
    case "$(basename "$_tf")" in
        *.tmpl|README.md) ;;
        *) TPLBAD="$TPLBAD $_tf" ;;
    esac
done < "$WORK/tpl.files"
if [ "$TPLN" -gt 0 ] && [ -z "$TPLBAD" ]; then
    t_pass "every shipped interview template carries .tmpl and none is destination-named"
else
    t_fail "every shipped interview template carries .tmpl and none is destination-named" "count=$TPLN bad:$TPLBAD"
fi

# Rule book agreement: every _config row in the manifest has a body and an arm.
icm_manifest | awk '$1 == "create" && index($2, "_config/") == 1 { print $2 }' > "$WORK/rulebooks"
RBN=0
while IFS= read -r _rb; do
    [ -n "$_rb" ] || continue
    RBN=$((RBN + 1))
    _rbf="icm_body_$(basename "$_rb" .md)"
    if grep -q "^$_rbf() {" "$SCRIPTS/icm_lib.sh" && grep -qF "$_rb)" "$SCRIPTS/icm_lib.sh"; then
        t_pass "$_rb has a body and a render arm"
    else
        t_fail "$_rb has a body and a render arm" "missing $_rbf or the icm_render arm for $_rb"
    fi
done < "$WORK/rulebooks"
if [ "$RBN" -eq 5 ]; then
    t_pass "the manifest installs exactly the five canonical rule books"
else
    t_fail "the manifest installs exactly the five canonical rule books" "found $RBN _config rows"
fi

# Routing closure: every path the root CONTEXT.md points at is installed by the
# manifest or already on disk. This does not compare two sources, it asserts the
# one remaining source is internally closed.
# Each archetype is rendered and held to its own manifest, so a route to a path
# another archetype installs cannot pass.
_closure_keep=${ICM_ARCHETYPE:-}
for _ca in quick full wiki; do
    D=$(fixture "t-closure $_ca")
    ICM_ARCHETYPE=$_ca
    export ICM_ARCHETYPE
    icm_body_context_root "$D" > "$WORK/ctx.md"
    awk -F'`' '/^\| / { for (i = 2; i <= NF; i += 2) { if ($i != "") print $i } }' "$WORK/ctx.md" \
        | sort -u > "$WORK/ctx.routes"
    ROUTEBAD=""
    while IFS= read -r _rt; do
        [ -n "$_rt" ] || continue
        case "$_rt" in
            */)
                if icm_manifest "$_ca" | awk -v d="$_rt" 'index($2, d) == 1 { f = 1 } END { exit f ? 0 : 1 }'; then
                    continue
                fi
                ROUTEBAD="$ROUTEBAD $_rt"
                continue
                ;;
            */*|*.md) ;;
            *) continue ;;
        esac
        if icm_manifest "$_ca" | awk -v p="$_rt" '$2 == p { f = 1 } END { exit f ? 0 : 1 }' || [ -e "$D/$_rt" ]; then
            continue
        fi
        ROUTEBAD="$ROUTEBAD $_rt"
    done < "$WORK/ctx.routes"
    if [ -z "$ROUTEBAD" ]; then
        t_pass "$_ca: every routing target in the generated root CONTEXT.md is installed or exists"
    else
        t_fail "$_ca: every routing target in the generated root CONTEXT.md is installed or exists" "dangling:$ROUTEBAD"
    fi
done
if [ -n "$_closure_keep" ]; then ICM_ARCHETYPE=$_closure_keep; export ICM_ARCHETYPE; else unset ICM_ARCHETYPE; fi

# ------------------------------------------------------------ 13 dirty repo --

printf '\n%s\n' '-- git --'

if command -v git >/dev/null 2>&1; then
    D=$(fixture t-dirty)
    ( cd "$D" && git init -q ) >/dev/null 2>&1
    printf 'uncommitted work\n' > "$D/wip.txt"
    run "$SCRIPTS/icm-plan.sh" "$D"
    assert_rc "plan refuses a dirty git repo" 2
    assert_out "the refusal explains itself" "uncommitted changes"
    run "$SCRIPTS/icm-plan.sh" --allow-dirty "$D"
    assert_rc "--allow-dirty overrides the refusal" 0
else
    printf 'note git is not on PATH, the dirty repo test was skipped\n'
fi

# ---------------------------------------------------------------- 14 spaces --

printf '\n%s\n' '-- spaces --'

case "$WORK" in
    *' '*) t_pass "the fixture root itself contains a space" ;;
    *)     t_fail "the fixture root itself contains a space" "WORK has no space: $WORK" ;;
esac

D=$(fixture "a project with spaces/deep folder")
# --archetype wiki on purpose: quick is the default and installs no job card,
# and this block exists to prove a nested managed path survives a space.
run "$SCRIPTS/icm-plan.sh" --archetype wiki "$D"
assert_rc "plan handles a target path with spaces" 0
run "$SCRIPTS/icm-apply.sh" "$D"
assert_rc "apply handles a target path with spaces" 0
assert_file "apply wrote IDENTITY.md under a spaced path" "$D/IDENTITY.md"
assert_file "apply wrote the job card under a spaced path" "$D/raw/CONTEXT.md"
run "$SCRIPTS/icm-check.sh" "$D"
assert_rc "check passes on a workspace under a spaced path" 0
assert_out "the spaced path survives into the report" "a project with spaces"
run "$SCRIPTS/icm-rollback.sh" "$D"
assert_rc "rollback handles a target path with spaces" 0
assert_nofile "rollback removed IDENTITY.md under a spaced path" "$D/IDENTITY.md"

# ----------------------------------------------------------------- 15 usage --

printf '\n%s\n' '-- usage --'

for S in icm-check icm-plan icm-apply icm-rollback; do
    run "$SCRIPTS/$S.sh" --help
    assert_rc "$S.sh --help exits 0" 0
    run "$SCRIPTS/$S.sh" --no-such-flag
    assert_rc "$S.sh rejects an unknown flag" 2
done

run "$SCRIPTS/icm-apply.sh" "$WORK"
assert_rc "apply refuses to run without a plan" 2
assert_out "apply says to run the plan first" "run icm-plan.sh first"

# =============================================================================
# Regression tests for the verified defect set (HUNT-FINDINGS.json), written
# against spec/CLI-CONTRACT.md. Every assertion below is on observable
# behaviour: bytes on disk, a file's type or mode, an exit code, or a printed
# line. Nothing here reaches into a shell function to ask it what it thinks.
#
# The suite that shipped passed 89/89 while eleven blockers were live. These
# are the holes it had.
# =============================================================================

# ---------------------------------------------------------- extra assertions --

assert_eq() {
    if [ "$2" = "$3" ]; then
        t_pass "$1"
    else
        t_fail "$1" "expected [$3], got [$2]"
    fi
}

assert_not_out() {
    if printf '%s\n' "$OUT" | grep -q -F -- "$2"; then
        t_fail "$1" "output should not have contained: $2
$OUT"
    else
        t_pass "$1"
    fi
}

assert_dir() {
    if [ -d "$2" ]; then
        t_pass "$1"
    else
        t_fail "$1" "missing directory: $2"
    fi
}

assert_symlink() {
    if [ -L "$2" ]; then
        t_pass "$1"
    else
        t_fail "$1" "not a symlink any more: $2 ($(ls -ld "$2" 2>&1))"
    fi
}

# The first ten characters of ls -l, which is the file type plus the mode.
# Portable across the BSD and GNU spellings, and it ignores a trailing @ or .
mode_of() {
    ls -ld "$1" 2>/dev/null | awk 'NR == 1 { print substr($1, 1, 10) }'
}

assert_mode() {
    _am_got=$(mode_of "$2")
    if [ "$_am_got" = "$3" ]; then
        t_pass "$1"
    else
        t_fail "$1" "expected mode $3 on $2, got $_am_got"
    fi
}

link_target() {
    ls -ld "$1" 2>/dev/null | sed 's/.* -> //'
}

link_count() {
    ls -ld "$1" 2>/dev/null | awk 'NR == 1 { print $2 + 0 }'
}

bytes_of() {
    [ -f "$1" ] || { printf '0\n'; return 0; }
    wc -c < "$1" | awk '{ print $1 + 0 }'
}

files_under() {
    find "$1" -type f 2>/dev/null | wc -l | awk '{ print $1 + 0 }'
}

# The disposition the plan artifact records for one managed path. The plan is
# a documented artifact (CLI-CONTRACT section 4), so reading it is fair game;
# the field split is whitespace so this holds for the space-separated format
# and for the tab-separated five-column one.
plan_status() {
    [ -f "$1/.icm/plan.txt" ] || { printf 'NO-PLAN\n'; return 0; }
    awk -v p="$2" '
        $1 == "#" { next }
        /^#/      { next }
        { for (i = 1; i <= NF; i++) if ($i == p) { print $1; exit } }
    ' "$1/.icm/plan.txt"
}

newest_run() {
    [ -d "$1/.icm/backup" ] || return 0
    ( cd "$1/.icm/backup" && ls ) 2>/dev/null | sort | tail -n 1
}

# Run a command with a wall-clock cap, so a defect that hangs fails the suite
# instead of freezing it. Sets OUT, RC and TIMEDOUT.
run_capped() {
    _rc_lim="$1"
    shift
    _rc_out="$WORK/capped.out"
    _rc_st="$WORK/capped.status"
    rm -f "$_rc_out" "$_rc_st"
    ( "$@" > "$_rc_out" 2>&1; printf '%s\n' "$?" > "$_rc_st" ) &
    _rc_pid=$!
    _rc_i=0
    while [ "$_rc_i" -lt "$_rc_lim" ]; do
        [ -f "$_rc_st" ] && break
        sleep 1
        _rc_i=$((_rc_i + 1))
    done
    if [ -f "$_rc_st" ]; then
        RC=$(cat "$_rc_st")
        TIMEDOUT=0
    else
        RC=124
        TIMEDOUT=1
        kill -9 "$_rc_pid" 2>/dev/null || true
    fi
    OUT=$(cat "$_rc_out" 2>/dev/null)
    wait "$_rc_pid" 2>/dev/null || true
    if [ "$VERBOSE" -eq 1 ]; then
        printf '     $ %s\n' "$*"
        printf '%s\n' "$OUT" | sed 's/^/     > /'
    fi
    return 0
}

AM_ROOT=0
if [ "$(id -u 2>/dev/null || printf 1)" = "0" ]; then
    AM_ROOT=1
fi

# ------------------------------------------------ 16 concurrent applies ICM-01 --

printf '\n%s\n' '-- concurrency --'

# The lock is the mutex. CLI-CONTRACT 5.3: apply takes .icm/lock immediately
# after the plan-target check and before the stamp, and a second run refuses.
D=$(fixture "t-lock held")
printf '# Acme\n\nTHE ONLY COPY OF OUR RULES\n' > "$D/CLAUDE.md"
cp "$D/CLAUDE.md" "$WORK/lock.orig"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
mkdir -p "$D/.icm/lock"
run "$SCRIPTS/icm-apply.sh" "$D"
assert_rc "apply refuses to run while another apply holds the lock" 2
assert_out "the lock refusal says another apply is running" "another apply is running"
assert_same "the locked-out apply changed nothing" "$D/CLAUDE.md" "$WORK/lock.orig"
assert_nofile "the locked-out apply wrote no managed file" "$D/IDENTITY.md"
rmdir "$D/.icm/lock" 2>/dev/null || rm -rf "$D/.icm/lock"

# mkdir alone is not a mutex everywhere. A mkdir that looks for the folder and
# then creates it tells both runs of a race that they made it, and one
# userland on a hosted runner does. That is what let two applies through: the
# second stored the first one's output as the pre-image and the original was
# gone. The shim below is that mkdir, played to the loser of the race: the
# lock is held, with its owner written inside, and mkdir still says yes.
D=$(fixture "t-lying mkdir")
printf '# Acme\n\nTHE ONLY COPY OF OUR RULES\n' > "$D/CLAUDE.md"
cp "$D/CLAUDE.md" "$WORK/lying.orig"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
mkdir -p "$D/.icm/lock" "$WORK/lying bin"
printf 'pid 1\nstarted 2026-01-01T00:00:00Z\n' > "$D/.icm/lock/pid"
LM_REAL=$(command -v mkdir)
{
    printf '#!/bin/sh\n'
    printf 'for last; do :; done\n'
    printf 'case "$1" in -*) exec "%s" "$@" ;; esac\n' "$LM_REAL"
    printf '[ -d "$last" ] && exit 0\n'
    printf 'exec "%s" "$@"\n' "$LM_REAL"
} > "$WORK/lying bin/mkdir"
chmod +x "$WORK/lying bin/mkdir"
run sh -c 'PATH="$1:$PATH"; export PATH; exec sh "$2" "$3"' x "$WORK/lying bin" "$SCRIPTS/icm-apply.sh" "$D"
assert_rc "apply refuses a held lock even when mkdir reports success" 2
assert_out "the refusal says another run claimed the lock first" "another run claimed it first"
assert_out "the refusal names the owner written in the lock" "note   pid 1"
assert_same "the run that lost the claim changed nothing" "$D/CLAUDE.md" "$WORK/lying.orig"
assert_nofile "the run that lost the claim wrote no managed file" "$D/IDENTITY.md"
assert_file "the winner's lock is still in place" "$D/.icm/lock/pid"
rm -f "$D/.icm/lock/pid"
rmdir "$D/.icm/lock"

# Two applies racing over one target must never leave the user's original
# bytes nowhere on disk. Roll every recorded run back, then compare.
D=$(fixture "t-concurrent apply")
printf '# Acme\n\nTHE ONLY COPY, hand written\n' > "$D/CLAUDE.md"
cp "$D/CLAUDE.md" "$WORK/conc.orig"
"$SCRIPTS/icm-plan.sh" "$D" --quiet > /dev/null 2>&1
"$SCRIPTS/icm-apply.sh" "$D" > "$WORK/conc.a" 2>&1 &
CP1=$!
"$SCRIPTS/icm-apply.sh" "$D" > "$WORK/conc.b" 2>&1 &
CP2=$!
wait "$CP1" 2>/dev/null || true
wait "$CP2" 2>/dev/null || true
CI=0
while [ "$CI" -lt 4 ]; do
    "$SCRIPTS/icm-rollback.sh" "$D" > "$WORK/conc.r$CI" 2>&1 || true
    CI=$((CI + 1))
done
assert_same "two concurrent applies leave the original CLAUDE.md recoverable" \
    "$D/CLAUDE.md" "$WORK/conc.orig"
# This failed on a hosted runner whose mkdir is not atomic, about one run in
# seven once it was replayed there. If it fails again it prints both applies
# and every rollback, so the interleave is on the page.
if ! cmp -s "$D/CLAUDE.md" "$WORK/conc.orig"; then
    for CF in conc.a conc.b conc.r0 conc.r1 conc.r2 conc.r3; do
        printf '     | -- %s --\n' "$CF"
        sed 's/^/     | /' "$WORK/$CF" 2>/dev/null
    done
    ls "$D/.icm/backup" 2>/dev/null | sed 's/^/     | run: /'
fi

# A stamp that is only a whole second is not unique. CLI-CONTRACT 5.2 makes it
# <UTC>-<pid>, so the run directory name carries a suffix.
D=$(fixture "t-stamp unique")
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
STAMP1=$(newest_run "$D")
case "$STAMP1" in
    *Z-*) t_pass "the backup stamp carries a per-process suffix" ;;
    *)    t_fail "the backup stamp carries a per-process suffix" "stamp was: $STAMP1" ;;
esac

# CLI-CONTRACT 5.5: a MODIFIED row whose pre and post hashes are equal cannot
# be produced by a correct run. Rollback must refuse it, never restore from it.
D=$(fixture "t-pre equals post")
printf '# Acme\n\nORIGINAL HAND WRITTEN RULES\n' > "$D/CLAUDE.md"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
PPRUN=$(newest_run "$D")
if [ -n "$PPRUN" ] && [ -f "$D/.icm/backup/$PPRUN/manifest.txt" ]; then
    cp "$D/CLAUDE.md" "$WORK/prepost.applied"
    cp "$D/CLAUDE.md" "$D/.icm/backup/$PPRUN/files/CLAUDE.md"
    awk '
        $1 == "MODIFIED" && $2 == "CLAUDE.md" {
            if (NF >= 5) { printf "%s\t%s\t%s\t%s\t%s\n", $1, $2, $4, $4, $5 }
            else         { printf "%s %s %s %s\n", $1, $2, $4, $4 }
            next
        }
        { print }
    ' "$D/.icm/backup/$PPRUN/manifest.txt" > "$WORK/prepost.manifest"
    cp "$WORK/prepost.manifest" "$D/.icm/backup/$PPRUN/manifest.txt"
    run "$SCRIPTS/icm-rollback.sh" "$D"
    assert_same "rollback refuses a MODIFIED row whose pre and post hashes match" \
        "$D/CLAUDE.md" "$WORK/prepost.applied"
    assert_rc "that refusal is reported, not swallowed" 1
    assert_not_out "rollback does not call that run clean" "result: clean"
else
    t_fail "rollback refuses a MODIFIED row whose pre and post hashes match" \
        "no manifest was written for run [$PPRUN], so the row could not be tested"
fi

# ------------------------------------- 17 interrupted or aborted apply ICM-02 --

printf '\n%s\n' '-- interruption --'

if [ "$AM_ROOT" -eq 0 ]; then
    D=$(fixture "t-abort midwrite")
    mkdir -p "$D/_config"
    printf 'vendored, do not touch\n' > "$D/_config/vendor-notes.md"
    cp "$D/_config/vendor-notes.md" "$WORK/vendor.orig"
    printf '# Acme\n\nhand written rules\n' > "$D/CLAUDE.md"
    cp "$D/CLAUDE.md" "$WORK/abort.orig"
    run "$SCRIPTS/icm-plan.sh" "$D" --quiet
    chmod 555 "$D/_config"
    run "$SCRIPTS/icm-apply.sh" "$D"
    ABORT_RC=$RC
    ABORT_OUT=$OUT
    chmod 755 "$D/_config"
    RC=$ABORT_RC
    OUT=$ABORT_OUT
    assert_rc "an apply that cannot finish exits 3, not the collision status" 3
    assert_out "the aborted apply says it aborted" "apply aborted"
    assert_out "the aborted apply names the rollback command" "icm-rollback.sh"
    ARUN=$(newest_run "$D")
    assert_file "an aborted apply still leaves a durable manifest" \
        "$D/.icm/backup/$ARUN/manifest.txt"
    assert_nofile "an aborted run is not marked COMPLETE" \
        "$D/.icm/backup/$ARUN/COMPLETE"
    run "$SCRIPTS/icm-rollback.sh" "$D"
    if [ "$RC" -eq 0 ] && printf '%s\n' "$OUT" | grep -q -F 'result: clean' \
       && [ -e "$D/IDENTITY.md" ]; then
        t_fail "rollback never reports clean while an interrupted run's files remain" "$OUT"
    else
        t_pass "rollback never reports clean while an interrupted run's files remain"
    fi
    assert_same "the vendored file in the read-only folder is untouched" \
        "$D/_config/vendor-notes.md" "$WORK/vendor.orig"
else
    printf 'note running as root, the read-only abort test was skipped\n'
fi

# A run directory with no manifest must not be advertised as rollback-able.
D=$(fixture "t-list incomplete")
mkdir -p "$D/.icm/backup/20200101T000000Z-1"
run "$SCRIPTS/icm-rollback.sh" --list "$D"
assert_out "--list marks a run with no manifest as unusable" "cannot be rolled back"
assert_not_out "--list does not offer a run that --stamp would refuse" "ok   20200101T000000Z-1"

# Ctrl-C. CLI-CONTRACT 5.4: a trap handler that does not exit returns to the
# script, so SIGINT has to stop the run, not just delete its work directory.
INTOUT="$WORK/sigint.out"
# POSIX: a non-interactive shell sets INT and QUIT to SIG_IGN for every job in
# an asynchronous list while job control is off, and a script cannot trap a
# signal that was ignored on entry. `set -m` fixes that in some shells and does
# nothing in dash, which has no job control, so launching apply with & measures
# the harness rather than the toolkit and the result differs by shell.
#
# So apply is run in the FOREGROUND of a wrapper, where nothing has ignored INT
# for it, and a watcher inside that wrapper signals it once the run has taken
# its stamp. `$$` keeps the wrapper's pid inside the subshell, and `exec` gives
# that pid to apply, so the signal lands on the run itself.
INTWRAP="$WORK/sigint-wrapper.sh"
cat > "$INTWRAP" <<'ICM_INTWRAP'
OUTF=$1
TGT=$2
APPLY=$3
(
    _n=0
    while [ "$_n" -lt 20000000 ]; do
        [ -d "$TGT/.icm/backup" ] && break
        _n=$((_n + 1))
    done
    kill -INT $$ 2>/dev/null
) &
exec "$APPLY" "$TGT" > "$OUTF" 2>&1
ICM_INTWRAP
# The watcher and the run race, and on a loaded machine the run can finish
# first. That is a slow machine, not a passing toolkit, so retry rather than
# weaken the assertion. The wiki archetype is used because it has the most
# writes, which is the widest window to land the signal in.
INTTRY=0
while [ "$INTTRY" -lt 5 ]; do
    INTTRY=$((INTTRY + 1))
    D=$(fixture "t-sigint")
    printf '# Acme\n\nrules\n' > "$D/CLAUDE.md"
    run "$SCRIPTS/icm-plan.sh" --archetype wiki "$D" --quiet
    : > "$INTOUT"
    sh "$INTWRAP" "$INTOUT" "$D" "$SCRIPTS/icm-apply.sh"
    RC=$?
    OUT=$(cat "$INTOUT" 2>/dev/null)
    [ "$RC" -eq 130 ] && break
done
assert_rc "SIGINT stops apply with the conventional 130" 130
assert_not_out "an interrupted apply never claims it finished clean" "result: clean"

# ------------------------ 18 anything that is not a regular file ICM-03/06/07 --

printf '\n%s\n' '-- non regular files --'

# A dangling symlink: -e is false for it, so it used to be classified CREATE,
# overwritten with no backup, then deleted outright by rollback.
D=$(fixture "t-link dangling")
ln -s "generated/CLAUDE.md" "$D/CLAUDE.md"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
assert_eq "a dangling symlink at a managed path plans as COLLIDE" \
    "$(plan_status "$D" CLAUDE.md)" "COLLIDE"
run "$SCRIPTS/icm-apply.sh" "$D"
assert_symlink "apply left the dangling symlink in place" "$D/CLAUDE.md"
assert_eq "the dangling link still points where it did" \
    "$(link_target "$D/CLAUDE.md")" "generated/CLAUDE.md"
assert_file "apply parked the candidate instead of writing through the link" \
    "$D/.icm/proposed/CLAUDE.md"
assert_file "the collide branch wrote the promised diff" \
    "$D/.icm/proposed/CLAUDE.md.diff"
DRUN=$(newest_run "$D")
assert_file "a run that collided still records a manifest" \
    "$D/.icm/backup/$DRUN/manifest.txt"
run "$SCRIPTS/icm-rollback.sh" "$D"
assert_symlink "rollback did not delete the user's symlink" "$D/CLAUDE.md"

# A live symlink into a shared file. rename(2) replaces the link itself.
D=$(fixture "t-link live")
mkdir -p "$WORK/shared house"
printf '# Monorepo house rules\n\nshared across twelve repos\n' > "$WORK/shared house/CLAUDE.md"
cp "$WORK/shared house/CLAUDE.md" "$WORK/shared.orig"
ln -s "$WORK/shared house/CLAUDE.md" "$D/CLAUDE.md"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
assert_eq "a live symlink at a managed path plans as COLLIDE" \
    "$(plan_status "$D" CLAUDE.md)" "COLLIDE"
run "$SCRIPTS/icm-apply.sh" "$D"
assert_symlink "apply did not turn a symlinked CLAUDE.md into a regular file" "$D/CLAUDE.md"
assert_same "the shared file behind the link is untouched" \
    "$WORK/shared house/CLAUDE.md" "$WORK/shared.orig"
run "$SCRIPTS/icm-rollback.sh" "$D"
assert_symlink "rollback left the symlink a symlink" "$D/CLAUDE.md"

# A hard link. Either apply keeps the link, or it refuses and leaves the file
# byte identical. Silently severing it and reporting clean is the defect.
D=$(fixture "t-link hard")
mkdir -p "$WORK/hardlinked"
printf '# Shared rules\n\ntwo names, one inode\n' > "$WORK/hardlinked/CLAUDE.md"
cp "$WORK/hardlinked/CLAUDE.md" "$WORK/hard.orig"
ln "$WORK/hardlinked/CLAUDE.md" "$D/CLAUDE.md"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
if [ "$(link_count "$D/CLAUDE.md")" -ge 2 ] || cmp -s "$D/CLAUDE.md" "$WORK/hard.orig"; then
    t_pass "apply does not silently sever a hard-linked CLAUDE.md"
else
    t_fail "apply does not silently sever a hard-linked CLAUDE.md" \
        "link count is $(link_count "$D/CLAUDE.md") and the content changed"
fi
assert_same "the other name for a hard-linked file still holds its content" \
    "$WORK/hardlinked/CLAUDE.md" "$WORK/hard.orig"

# A directory sitting at a managed path.
D=$(fixture "t-link dir")
mkdir -p "$D/CLAUDE.md"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
assert_eq "a directory at a managed path plans as COLLIDE" \
    "$(plan_status "$D" CLAUDE.md)" "COLLIDE"
run "$SCRIPTS/icm-apply.sh" "$D"
assert_dir "apply left the directory at the managed path alone" "$D/CLAUDE.md"
XRUN=$(newest_run "$D")
assert_file "a directory collision still records a manifest" \
    "$D/.icm/backup/$XRUN/manifest.txt"

# A FIFO. cp and the hashers block forever on one with no writer, so this test
# is capped: a hang fails the suite rather than freezing it.
D=$(fixture "t-link fifo")
if mkfifo "$D/CLAUDE.md" 2>/dev/null; then
    run "$SCRIPTS/icm-plan.sh" "$D" --quiet
    assert_eq "a FIFO at a managed path plans as COLLIDE" \
        "$(plan_status "$D" CLAUDE.md)" "COLLIDE"
    run_capped 20 "$SCRIPTS/icm-apply.sh" "$D"
    if [ "$TIMEDOUT" -eq 1 ]; then
        t_fail "apply never blocks on a FIFO at a managed path" \
            "apply was still running after 20 seconds and had to be killed"
        ( printf '' > "$D/CLAUDE.md" 2>/dev/null ) &
        UNBLOCK=$!
        sleep 1
        kill -9 "$UNBLOCK" 2>/dev/null || true
    else
        t_pass "apply never blocks on a FIFO at a managed path"
    fi
    if [ -p "$D/CLAUDE.md" ]; then
        t_pass "apply left the FIFO at the managed path alone"
    else
        t_fail "apply left the FIFO at the managed path alone" \
            "$(ls -ld "$D/CLAUDE.md" 2>&1)"
    fi
    rm -f "$D/CLAUDE.md"
else
    printf 'note mkfifo is unavailable, the FIFO test was skipped\n'
fi

# A managed folder that is a symlink pointing outside the target. The textual
# guard on the relative path cannot see this; only resolving the parent can.
D=$(fixture "t-dirlink escape")
OUTSIDE="$WORK/outside the target"
rm -rf "$OUTSIDE"
mkdir -p "$OUTSIDE"
ln -s "$OUTSIDE" "$D/_config"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
assert_eq "apply writes nothing outside the target through a symlinked folder" \
    "$(files_under "$OUTSIDE")" "0"
run "$SCRIPTS/icm-rollback.sh" "$D"
assert_dir "rollback does not remove a directory outside the target" "$OUTSIDE"
rm -f "$D/_config"

# ------------------------------------------- 19 the managed block is ICM-04 --

printf '\n%s\n' '-- managed block --'

# Begin marker, no end marker. icm_splice starts skipping at the begin marker
# and never stops, so everything after it used to be silently deleted.
D=$(fixture "t-block no end")
{
    printf '# Acme API\n\n'
    printf '%s\n' '<!-- icm:begin -->'
    printf '@IDENTITY.md\n\n'
    printf '## Deploy runbook\n\n'
    printf '1. freeze the queue\n'
    printf '2. migrations on the replica first\n\n'
    printf '## On call\n\n'
    printf 'Escalate to the DB owner after fifteen minutes.\n'
} > "$D/CLAUDE.md"
cp "$D/CLAUDE.md" "$WORK/block.noend.orig"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
assert_eq "a managed block with no end marker plans as COLLIDE" \
    "$(plan_status "$D" CLAUDE.md)" "COLLIDE"
run "$SCRIPTS/icm-apply.sh" "$D"
assert_same "apply loses no line from a file whose end marker is missing" \
    "$D/CLAUDE.md" "$WORK/block.noend.orig"

# A lone end marker in ordinary prose was consumed and dropped.
D=$(fixture "t-block stray end")
{
    printf '# Project\n\nSome rules.\n\n'
    printf '%s\n' '<!-- icm:end -->'
    printf '\nMore rules after the stray marker.\n'
} > "$D/CLAUDE.md"
cp "$D/CLAUDE.md" "$WORK/block.strayend.orig"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
assert_same "a stray end marker in the user's prose is never deleted" \
    "$D/CLAUDE.md" "$WORK/block.strayend.orig"

# Two begin markers is also a malformed set.
D=$(fixture "t-block two begins")
{
    printf '# Project\n\n'
    printf '%s\n' '<!-- icm:begin -->'
    printf '@IDENTITY.md\n'
    printf '%s\n' '<!-- icm:begin -->'
    printf '@CONTEXT.md\n'
    printf '%s\n' '<!-- icm:end -->'
    printf '\nOur own rules below.\n'
} > "$D/CLAUDE.md"
cp "$D/CLAUDE.md" "$WORK/block.two.orig"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
assert_eq "a duplicated begin marker plans as COLLIDE" \
    "$(plan_status "$D" CLAUDE.md)" "COLLIDE"
run "$SCRIPTS/icm-apply.sh" "$D"
assert_same "apply does not splice into a duplicated marker set" \
    "$D/CLAUDE.md" "$WORK/block.two.orig"

# The control. A well-formed block adopts, and everything outside it survives.
D=$(fixture "t-block wellformed")
printf '# Acme API\n' > "$D/CLAUDE.md"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
{
    printf '\n## Deploy runbook\n\n'
    printf 'Freeze the queue first.\n'
} >> "$D/CLAUDE.md"
cp "$D/CLAUDE.md" "$WORK/block.good.orig"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
assert_same "sections added below a well-formed block survive a reapply" \
    "$D/CLAUDE.md" "$WORK/block.good.orig"

# --------------------------------- 20 hand edited and stale plans ICM-05/11 --

printf '\n%s\n' '-- plan artifact --'

# A duplicated row used to be executed twice, the second pass storing the
# post-apply file as the pre-image.
D=$(fixture "t-plan duplicate row")
printf '# Acme\n\nTHE ONLY COPY OF OUR HAND WRITTEN RULES\n' > "$D/CLAUDE.md"
cp "$D/CLAUDE.md" "$WORK/dup.orig"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
awk '{ print; if ($1 != "#" && $3 == "CLAUDE.md") print }' "$D/.icm/plan.txt" > "$WORK/dup.plan"
cp "$WORK/dup.plan" "$D/.icm/plan.txt"
run "$SCRIPTS/icm-apply.sh" "$D"
assert_rc "apply refuses a plan that lists the same path twice" 2
assert_out "the refusal names the duplication" "same path twice"
assert_same "a duplicated plan row changes nothing" "$D/CLAUDE.md" "$WORK/dup.orig"
assert_nofile "a refused plan writes no managed file at all" "$D/IDENTITY.md"

# A CRLF plan. The refusal used to name two strings that render identically.
D=$(fixture "t-plan crlf")
printf '# p\n' > "$D/CLAUDE.md"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
CR=$(printf '\r')
sed "s/\$/$CR/" "$D/.icm/plan.txt" > "$WORK/crlf.plan"
cp "$WORK/crlf.plan" "$D/.icm/plan.txt"
run "$SCRIPTS/icm-apply.sh" "$D"
if printf '%s\n' "$OUT" | grep -q 'the plan was written for [^[]'; then
    t_fail "a CRLF plan never produces a refusal naming two identical strings" "$OUT"
else
    t_pass "a CRLF plan never produces a refusal naming two identical strings"
fi

# A stale plan. CLI-CONTRACT 3.4: apply is not a staleness gate. It
# re-classifies every row live and warns, and it never writes over the change.
D=$(fixture "t-plan stale")
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
printf '# hand written identity, do not lose this\n' > "$D/IDENTITY.md"
cp "$D/IDENTITY.md" "$WORK/stale.orig"
run "$SCRIPTS/icm-apply.sh" "$D"
assert_out "apply warns when a row changed since the plan was written" \
    "changed since the plan was written"
assert_same "apply never writes over the file that changed" \
    "$D/IDENTITY.md" "$WORK/stale.orig"
assert_rc "apply reports the collision it found live" 1

# never_write matches at any depth, not only the first path component.
D=$(fixture "t-never write depth")
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
NWTAB=$(printf '\t')
{
    cat "$D/.icm/plan.txt"
    printf 'CREATE%screate%sdocs/sub/node_modules/x.md%s-%snever_write depth\n' \
        "$NWTAB" "$NWTAB" "$NWTAB" "$NWTAB"
    printf 'CREATE%screate%sa/.git/config%s-%snever_write depth\n' \
        "$NWTAB" "$NWTAB" "$NWTAB" "$NWTAB"
} > "$WORK/nw.plan"
run "$SCRIPTS/icm-apply.sh" --plan "$WORK/nw.plan" "$D"
assert_out "a never_write name below the first component is refused" \
    "refusing docs/sub/node_modules/x.md"
assert_out "a never_write name inside a nested path is refused" \
    "refusing a/.git/config"
assert_nofile "the refused nested node_modules path was not created" \
    "$D/docs/sub/node_modules/x.md"
assert_nofile "the refused nested .git path was not created" "$D/a/.git/config"

# ---------------------------------------------------- 21 file modes ICM-08 --

printf '\n%s\n' '-- modes --'

D=$(fixture "t-mode readonly")
printf '# Acme\n\nread only on purpose\n' > "$D/CLAUDE.md"
cp "$D/CLAUDE.md" "$WORK/mode444.orig"
chmod 444 "$D/CLAUDE.md"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
assert_mode "a read-only file keeps its mode through apply" "$D/CLAUDE.md" "-r--r--r--"
run "$SCRIPTS/icm-rollback.sh" "$D"
assert_mode "a read-only file keeps its mode through rollback" "$D/CLAUDE.md" "-r--r--r--"
chmod 644 "$D/CLAUDE.md" 2>/dev/null || true

D=$(fixture "t-mode private")
printf '# private instructions\n\nnot for other accounts\n' > "$D/CLAUDE.md"
chmod 600 "$D/CLAUDE.md"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
assert_mode "a mode 600 file is not widened to 644 by apply" "$D/CLAUDE.md" "-rw-------"
run "$SCRIPTS/icm-rollback.sh" "$D"
assert_mode "a mode 600 file is not widened to 644 by rollback" "$D/CLAUDE.md" "-rw-------"
chmod 644 "$D/CLAUDE.md" 2>/dev/null || true

# ------------------------------------- 22 rollback and existing dirs ICM-09 --

printf '\n%s\n' '-- rollback pruning --'

D=$(fixture "t-prune existing dirs")
mkdir -p "$D/_config" "$D/_log"
printf '# p\n' > "$D/CLAUDE.md"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
run "$SCRIPTS/icm-rollback.sh" "$D"
assert_rc "rollback over pre-existing folders exits clean" 0
assert_dir "rollback kept the _config/ folder the project already had" "$D/_config"
assert_dir "rollback kept the _log/ folder the project already had" "$D/_log"

# ---------------------------------------------------- 23 bad targets ICM-10 --

printf '\n%s\n' '-- target refusals --'

DASHP="$WORK/dash parent"
rm -rf "$DASHP"
mkdir -p "$DASHP"
mkdir -- "$DASHP/-weird proj"
printf '# p\n' > "$DASHP/-weird proj/CLAUDE.md"
OUT=$( cd "$DASHP" && "$SCRIPTS/icm-plan.sh" "-weird proj" 2>&1 )
RC=$?
if { [ "$RC" -eq 0 ] && [ -f "$DASHP/-weird proj/.icm/plan.txt" ]; } \
   || { [ "$RC" -eq 2 ] && printf '%s\n' "$OUT" | grep -q '^FAIL'; }; then
    t_pass "a target whose name starts with a dash either plans or refuses with exit 2"
else
    t_fail "a target whose name starts with a dash either plans or refuses with exit 2" \
        "rc=$RC
$OUT"
fi
assert_not_out "a dash-named target never surfaces a raw shell cd error" "invalid option"
assert_not_out "a dash-named target never surfaces the shell's own cd usage" "usage: cd"

if [ "$AM_ROOT" -eq 0 ]; then
    NOTRAV="$WORK/no traverse"
    rm -rf "$NOTRAV"
    mkdir -p "$NOTRAV"
    chmod 000 "$NOTRAV"
    run "$SCRIPTS/icm-plan.sh" "$NOTRAV"
    assert_rc "a target that cannot be traversed is refused with exit 2" 2
    assert_out "the untraversable target refusal is framed as a FAIL" "FAIL"
    chmod 755 "$NOTRAV"
else
    printf 'note running as root, the untraversable target test was skipped\n'
fi

D=$(fixture "t-icm is a file")
printf 'not a directory\n' > "$D/.icm"
run "$SCRIPTS/icm-plan.sh" "$D"
assert_rc ".icm existing as a regular file is refused with exit 2" 2
assert_out "the .icm refusal is framed as a FAIL" "FAIL"

# ------------------------------- 24 drift and folder names with spaces F4 --

printf '\n%s\n' '-- drift with spaces --'

D=$(fixture "t-drift inside spaces")
mkdir -p "$D/01 - research notes" "$D/FINAL FINAL v3"
printf 'a note\n' > "$D/01 - research notes/a.md"
printf 'a draft\n' > "$D/FINAL FINAL v3/b.md"
printf 'a top level note\n' > "$D/notes.txt"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
run "$SCRIPTS/icm-check.sh" --drift "$D"
assert_rc "the drift check passes on a tree the toolkit generated seconds ago" 0
if printf '%s\n' "$OUT" | grep -q '^warn'; then
    t_fail "a folder name with spaces produces no drift warning" "$OUT"
else
    t_pass "a folder name with spaces produces no drift warning"
fi
assert_not_out "the drift check never reports a folder name truncated at its first space" \
    "not on disk: 01"
assert_not_out "the drift check never reports a truncated capitalised folder name" \
    "not on disk: FINAL"

# ------------------------------------------ 24b a workspace nested in a repo --

# A folder that carries its own IDENTITY.md is a workspace root in its own
# right. Its CONTEXT.md is layer 1, not a job card, and its tree is mapped by
# its own IDENTITY.md. Without that the toolkit could not ship the worked
# example workspaces under examples/ and still grade itself clean.

printf '\n%s\n' '-- nested workspace roots --'

D=$(fixture "t-nested root")
mkdir -p "$D/inner"
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
run "$SCRIPTS/icm-plan.sh" "$D/inner" --quiet
run "$SCRIPTS/icm-apply.sh" "$D/inner"

# The job card folder is created after the inner apply, so the inner map does
# not document it yet and the outer map never should.
mkdir -p "$D/inner/01-stage"
{
    printf '# 01 stage\n\n## Purpose\n\nA job card.\n\n## Inputs\n\n- none\n'
    printf '\n## Process\n\n1. Do it.\n\n## Outputs\n\n- none\n\n## Routing\n\n- done\n'
} > "$D/inner/01-stage/CONTEXT.md"

run "$SCRIPTS/icm-check.sh" --only sections "$D"
assert_rc "the nested root CONTEXT.md is graded as layer 1, not as a job card" 0
assert_not_out "the nested root CONTEXT.md is not asked for a Purpose section" \
    "inner/CONTEXT.md is missing"

run "$SCRIPTS/icm-check.sh" --only drift "$D"
assert_rc "the outer map is not asked to document a nested root's job cards" 0
assert_out "the drift check says the nested root grades itself" "nested workspace root"

run "$SCRIPTS/icm-check.sh" --only drift "$D/inner"
assert_rc "the nested root's own map must still cover its own job card folders" 1
assert_out "the nested root names its own undocumented job card folder" "01-stage"

# --------------------------------------- 25 the built-in bodies win TPL-1/7 --

printf '\n%s\n' '-- bodies --'

TKC="$WORK/toolkit copy"
rm -rf "$TKC"
mkdir -p "$TKC"
cp -R "$ROOT/." "$TKC/" 2>/dev/null || true
rm -rf "$TKC/.git" "$TKC/.icm"

if [ -f "$TKC/scripts/icm-plan.sh" ]; then
    mkdir -p "$TKC/templates"
    : > "$TKC/templates/IDENTITY.md"
    D=$(fixture "t-body empty template")
    run "$TKC/scripts/icm-plan.sh" "$D" --quiet
    run "$TKC/scripts/icm-apply.sh" "$D"
    if [ "$(bytes_of "$D/IDENTITY.md")" -gt 0 ]; then
        t_pass "an empty file in templates/ never ships a zero byte managed file"
    else
        t_fail "an empty file in templates/ never ships a zero byte managed file" \
            "$D/IDENTITY.md is $(bytes_of "$D/IDENTITY.md") bytes"
    fi
    run "$TKC/scripts/icm-check.sh" "$D"
    assert_rc "the workspace built that way still passes the full check" 0

    if [ "$AM_ROOT" -eq 0 ]; then
        printf '# %s\n\nA body.\n' '{{PROJECT_NAME}}' > "$TKC/templates/IDENTITY.md"
        chmod 000 "$TKC/templates/IDENTITY.md"
        D=$(fixture "t-body unreadable template")
        run "$TKC/scripts/icm-plan.sh" "$D"
        assert_rc "an unreadable file in templates/ does not abort the plan" 0
        assert_file "the plan was still written" "$D/.icm/plan.txt"
        assert_not_out "a template problem is never a bare awk error" "awk:"
        chmod 644 "$TKC/templates/IDENTITY.md"
    else
        printf 'note running as root, the unreadable template test was skipped\n'
    fi

    # REC-UNIFY, tested from the outside: deleting the template directory
    # outright must not change one byte of what a workspace receives.
    TKB="$WORK/toolkit bare"
    rm -rf "$TKB"
    mkdir -p "$TKB"
    cp -R "$ROOT/." "$TKB/" 2>/dev/null || true
    rm -rf "$TKB/.git" "$TKB/.icm" "$TKB/templates" "$TKB/interview-templates"
    rm -rf "$WORK/full home" "$WORK/bare home"
    mkdir -p "$WORK/full home/ws" "$WORK/bare home/ws"
    "$SCRIPTS/icm-plan.sh" "$WORK/full home/ws" --quiet > /dev/null 2>&1
    "$SCRIPTS/icm-apply.sh" "$WORK/full home/ws" > /dev/null 2>&1
    "$TKB/scripts/icm-plan.sh" "$WORK/bare home/ws" --quiet > /dev/null 2>&1
    "$TKB/scripts/icm-apply.sh" "$WORK/bare home/ws" > /dev/null 2>&1
    snapshot "$WORK/full home/ws" > "$WORK/tpl.full"
    snapshot "$WORK/bare home/ws" > "$WORK/tpl.bare"
    assert_same "a toolkit with no template directory writes the same bytes" \
        "$WORK/tpl.full" "$WORK/tpl.bare"
else
    t_fail "the toolkit can be copied for the template tests" "no scripts under $TKC"
fi

# ------------------------------------------------ 26 the rule books TPL-2 --

printf '\n%s\n' '-- rule books --'

D=$(fixture "t-rule books")
run "$SCRIPTS/icm-plan.sh" "$D" --quiet
run "$SCRIPTS/icm-apply.sh" "$D"
for RB in conventions glossary voice style; do
    assert_file "apply installs the canonical rule book _config/$RB.md" "$D/_config/$RB.md"
done
assert_nofile "the retired _config/writing-rules.md is not installed" "$D/_config/writing-rules.md"
assert_nofile "the retired _config/grounding-rules.md is not installed" "$D/_config/grounding-rules.md"
run "$SCRIPTS/icm-check.sh" --routes "$D"
assert_rc "every route in the generated CONTEXT.md resolves on disk" 0

# TPL-2 was a vocabulary split, and it has two halves. The two rule books the
# scripts installed were named in zero markdown files anywhere in the repo,
# and the four names the whole documentation set taught were installed by
# nothing. Both halves have to hold, so both are asserted.
#
# This is deliberately not "every _config/*.md named anywhere is canonical":
# spec/layers.md and spec/budgets.md rightly use a sales workspace's own
# _config/objections.md as a worked example, and a project's own rule books
# are its own business. What is under test is the set the toolkit installs.
doc_mentions() {
    find "$ROOT" -name '.git' -prune -o -name '*.md' -print 2>/dev/null \
        | grep -v '/spec/CLI-CONTRACT.md$' \
        | grep -v '/tests/' \
        | while IFS= read -r _dm_f; do
              if grep -q -F -- "$1" "$_dm_f" 2>/dev/null; then
                  printf 'hit\n'
              fi
          done | grep -q hit
}

RBMISS=0
for RB in conventions glossary voice style grounding; do
    if doc_mentions "_config/$RB.md"; then
        :
    else
        RBMISS=$((RBMISS + 1))
        printf '     | installed, but named in no shipped document: _config/%s.md\n' "$RB"
    fi
done
if [ "$RBMISS" -eq 0 ]; then
    t_pass "every rule book the toolkit installs is named in the documentation"
else
    t_fail "every rule book the toolkit installs is named in the documentation" \
        "$RBMISS installed rule book(s) that no document mentions"
fi

RBOLD=0
for RB in writing-rules grounding-rules; do
    if doc_mentions "_config/$RB.md"; then
        RBOLD=$((RBOLD + 1))
        printf '     | retired rule book still named in a document: _config/%s.md\n' "$RB"
    fi
    if grep -r -q -F "_config/$RB.md" "$SCRIPTS" 2>/dev/null; then
        RBOLD=$((RBOLD + 1))
        printf '     | retired rule book still named under scripts/: _config/%s.md\n' "$RB"
    fi
done
if [ "$RBOLD" -eq 0 ]; then
    t_pass "the retired rule book names survive nowhere in the toolkit"
else
    t_fail "the retired rule book names survive nowhere in the toolkit" \
        "$RBOLD surviving mention(s) of a name CLI-CONTRACT section 8 retires"
fi

# ------------------------------------------- 27 one name per artifact F2/F13 --

printf '\n%s\n' '-- artifact names --'

PLANBAD="$WORK/planname.bad"
: > "$PLANBAD"
find "$ROOT" -name '.git' -prune -o -name '*.md' -print 2>/dev/null \
    | grep -v '/spec/CLI-CONTRACT.md$' \
    | while IFS= read -r PNF; do
          if grep -q -F -e '.icm/plan.tsv' -e '.icm/plan.md' -e '.icm/applied-' "$PNF" 2>/dev/null; then
              printf '%s\n' "$PNF"
          fi
      done > "$PLANBAD"
if [ -s "$PLANBAD" ]; then
    t_fail "the only plan and manifest paths named anywhere are the real ones" \
        "$(cat "$PLANBAD")"
else
    t_pass "the only plan and manifest paths named anywhere are the real ones"
fi

D=$(fixture "t-rollback redirect")
run "$SCRIPTS/icm-apply.sh" --rollback "$D"
assert_rc "apply --rollback is refused with exit 2" 2
assert_out "the refusal names the script that does the job" "icm-rollback.sh"

# --------------------------------------------- 28 plan and the git tree F10 --

printf '\n%s\n' '-- plan and git --'

if command -v git >/dev/null 2>&1; then
    D=$(fixture "t-git plan trace")
    printf 'committed work\n' > "$D/a.txt"
    ( cd "$D" \
      && git init -q \
      && git add -A \
      && git -c user.email=t@example.com -c user.name=t commit -qm init ) > /dev/null 2>&1
    run "$SCRIPTS/icm-plan.sh" "$D"
    assert_out "plan says exactly what it left in the working tree" \
        "plan wrote only .icm/plan.txt"
    GST=$( cd "$D" && git status --porcelain )
    assert_eq "plan leaves nothing in the tree but .icm/" "$GST" "?? .icm/"
else
    printf 'note git is not on PATH, the plan trace test was skipped\n'
fi

# ------------------------------------------------------ 29 check ids CLI 3.2 --
#
# CLI-CONTRACT 3.2 fixes the check-id set at twelve and requires --only <id>.
# Default and --all still select only the original eleven. These assertions are
# what stops a phantom id, a phantom flag, or implicit Orchestra selection from
# growing back into a SKILL.md or a generic run.

printf '\n%s\n' '-- check ids --'

ICM_IDS='self frontmatter budgets adapters drift sections routes links fences placeholders evidence orchestra'

run "$SCRIPTS/icm-check.sh" "$ROOT"
assert_rc "default selection still runs the legacy eleven on the toolkit" 0
assert_not_out "default selection emits no Orchestra section" "-- orchestra --"
assert_not_out "default selection emits no Orchestra envelope" "# icm-orchestra-structural-v1"
run "$SCRIPTS/icm-check.sh" --all "$ROOT"
assert_rc "explicit --all still runs the legacy eleven on the toolkit" 0
assert_not_out "explicit --all emits no Orchestra section" "-- orchestra --"
assert_not_out "explicit --all emits no Orchestra envelope" "# icm-orchestra-structural-v1"

for ID in $ICM_IDS; do
    run "$SCRIPTS/icm-check.sh" --only "$ID" "$ROOT"
    if [ "$RC" -eq 0 ] || [ "$RC" -eq 1 ]; then
        t_pass "--only $ID is accepted by icm-check.sh"
    else
        t_fail "--only $ID is accepted by icm-check.sh" "exit $RC
$OUT"
    fi
    run "$SCRIPTS/icm-check.sh" "--$ID" "$ROOT"
    if [ "$RC" -eq 0 ] || [ "$RC" -eq 1 ]; then
        t_pass "--$ID is accepted by icm-check.sh"
    else
        t_fail "--$ID is accepted by icm-check.sh" "exit $RC
$OUT"
    fi
done

run "$SCRIPTS/icm-check.sh" --only no-such-id "$ROOT"
assert_rc "an unknown check id is refused with exit 2" 2
assert_out "the refusal names the id, not the flag" "unknown check id: no-such-id"
assert_out "the refusal lists a valid id" "placeholders"

run "$SCRIPTS/icm-check.sh" --only
assert_rc "--only with no value is refused with exit 2" 2

# Every id in the check-id column of every check table in every SKILL.md must be
# one the script accepts. The table is found by its own header row, so an
# archetype name or a survey verdict elsewhere in the file is not mistaken for a
# check id.
IDBAD="$WORK/idbad.txt"
: > "$IDBAD"
for F in "$ROOT"/skills/*/SKILL.md; do
    awk '
        /^\| *Check *\| *check-id *\|/ { t = 1; next }
        t == 1 && /^\|[ :|-]*$/        { next }
        t == 1 && /^\|/ {
            n = split($0, f, "|")
            if (n >= 3) {
                id = f[3]
                gsub(/[ `]/, "", id)
                if (id != "") { print id }
            }
            next
        }
        { t = 0 }
    ' "$F" | sort -u | while IFS= read -r CID; do
            [ -n "$CID" ] || continue
            case " $ICM_IDS " in
                *" $CID "*) continue ;;
            esac
            printf '%s names a check id the script does not accept: %s\n' \
                "${F#"$ROOT"/}" "$CID" >> "$IDBAD"
        done
done
if [ -s "$IDBAD" ]; then
    t_fail "every check id named in a SKILL.md is one the script accepts" "$(cat "$IDBAD")"
else
    t_pass "every check id named in a SKILL.md is one the script accepts"
fi

# The retired ids must not come back.
IDPH="$WORK/idph.txt"
: > "$IDPH"
for PH in map paths index; do
    grep -rn "\`$PH\`" "$ROOT"/skills/*/SKILL.md 2>/dev/null \
        | grep -E '^\S+: *\| ' >> "$IDPH" || true
done
if [ -s "$IDPH" ]; then
    t_fail "the retired check ids map, paths and index are named in no check table" "$(cat "$IDPH")"
else
    t_pass "the retired check ids map, paths and index are named in no check table"
fi

# ------------------------------------------------------- 30 the links check --

printf '\n%s\n' '-- links --'

D=$(fixture "t-links dead")
printf '# X\n\nSee [the plan](docs/nope.md) and [this one](real.md).\n' > "$D/README.md"
printf 'real\n' > "$D/real.md"
run "$SCRIPTS/icm-check.sh" --only links "$D"
assert_rc "a dead relative link in a plain .md fails the links check" 1
assert_out "the dead link is named in the report" "docs/nope.md"

D=$(fixture "t-links quoted")
printf '# X\n\nCite with `[Title](wiki/topic/article.md)`, project-root-relative.\n' \
    > "$D/README.md"
printf '# Y\n\n```\n[a](nowhere/at/all.md)\n```\n' > "$D/other.md"
run "$SCRIPTS/icm-check.sh" --only links "$D"
assert_rc "a link inside backticks or a fence is not graded" 0

D=$(fixture "t-links external")
printf '# X\n\n[home](https://example.com/a.md) [anchor](#section) [mail](mailto:a@b.c)\n' \
    > "$D/README.md"
run "$SCRIPTS/icm-check.sh" --only links "$D"
assert_rc "http, anchor and mailto targets are skipped" 0

run "$SCRIPTS/icm-check.sh" --only links "$ROOT"
assert_rc "the toolkit's own markdown has no dead relative link" 0

# ------------------------------------------- 31 script resolution CONTRACT --
# spec/CLI-CONTRACT.md section 13.2: "script resolution" and "no bare
# invocation". Both were specified and neither was ever implemented, which is
# how three bare `sh scripts/icm-check.sh` lines shipped in examples/README.md.

printf '\n%s\n' '-- script resolution --'

PREAMBLE='ICM_HOME="${ICM_HOME:-${CLAUDE_PLUGIN_ROOT:-$HOME/src/momentrix-icm-kap-toolkit}}"'

MISSPRE="$WORK/preamble.bad"
: > "$MISSPRE"
for SKF in "$ROOT"/skills/*/SKILL.md; do
    [ -f "$SKF" ] || continue
    if grep -q -F 'scripts/icm-' "$SKF"; then
        if ! grep -q -F -- "$PREAMBLE" "$SKF"; then
            printf '%s\n' "$SKF" >> "$MISSPRE"
        fi
    fi
done
if [ -s "$MISSPRE" ]; then
    t_fail "every SKILL.md that names a script carries the resolution preamble" \
        "$(cat "$MISSPRE")"
else
    t_pass "every SKILL.md that names a script carries the resolution preamble"
fi

# No .md or .tmpl anywhere may invoke a script by a bare relative path. The
# contract file itself is exempt: it quotes the banned form in order to ban it.
BAREINV="$WORK/bare.bad"
: > "$BAREINV"
find "$ROOT" -name '.git' -prune -o \( -name '*.md' -o -name '*.tmpl' \) -print 2>/dev/null \
    | grep -v '/spec/CLI-CONTRACT.md$' \
    | while IFS= read -r BNF; do
          if grep -n -F 'sh scripts/icm-' "$BNF" 2>/dev/null | grep -q -v 'ICM_HOME'; then
              grep -n -F 'sh scripts/icm-' "$BNF" 2>/dev/null \
                  | grep -v 'ICM_HOME' \
                  | sed "s|^|$BNF:|"
          fi
      done > "$BAREINV"
if [ -s "$BAREINV" ]; then
    t_fail "no document invokes a script by a bare relative path" "$(cat "$BAREINV")"
else
    t_pass "no document invokes a script by a bare relative path"
fi


# ------------------------------------------------- CLI-CONTRACT section 13.2 --
# The conformance guards. Every one of these exists because the scripts, the
# skills and the docs once described three different programs. They are cheap
# and they are the only thing that stops that coming back.

printf '\n%s\n' '-- conformance: naming --'

# plan artifact name: one name only, .icm/plan.txt
# spec/CLI-CONTRACT.md and this harness name the banned spellings on purpose,
# because they are what forbids them. Everything else must say plan.txt.
BADPLAN=$(grep -rIn -- '\.icm/plan\.' "$ROOT" \
    --include='*.md' --include='*.tmpl' --include='*.sh' 2>/dev/null \
    | grep -v '\.icm/plan\.txt' \
    | grep -v 'spec/CLI-CONTRACT\.md' \
    | grep -v 'tests/run-tests\.sh' || true)
if [ -z "$BADPLAN" ]; then
    t_pass "the plan artifact is only ever called .icm/plan.txt"
else
    t_fail "the plan artifact is only ever called .icm/plan.txt" "$BADPLAN"
fi

# template demotion: no script may reach into the interview material
BADTPL=$(grep -rIn -- 'interview-templates' "$ROOT/scripts" 2>/dev/null || true)
if [ -z "$BADTPL" ]; then
    t_pass "no script reads interview-templates/"
else
    t_fail "no script reads interview-templates/" "$BADTPL"
fi

printf '\n%s\n' '-- conformance: vocabulary --'

# disposition vocabulary: only the six words, nothing invented
BADDISP=""
for f in "$ROOT"/docs/retrofit.md "$ROOT"/docs/deck-boards.md "$ROOT"/skills/*/SKILL.md; do
    [ -f "$f" ] || continue
    for w in $(grep -v 'There is no' "$f" \
            | grep -v 'not a disposition' \
            | grep -oE '\b(CREATE|ADOPT|COLLIDE|SKIP|REFUSE|SURVEY|PRESENT|MERGE|REPLACE|OVERWRITE)\b' 2>/dev/null | sort -u); do
        case "$w" in
            CREATE|ADOPT|COLLIDE|SKIP|REFUSE|SURVEY) ;;
            *) BADDISP="$BADDISP
$f: $w" ;;
        esac
    done
done
if [ -z "$BADDISP" ]; then
    t_pass "every disposition word in the docs is one of the six"
else
    t_fail "every disposition word in the docs is one of the six" "$BADDISP"
fi

printf '\n%s\n' '-- conformance: flags --'

# flag existence: every --flag a doc shows for a script is in that script's usage
BADFLAG=""
for s in icm-check icm-plan icm-apply icm-rollback icm-loop; do
    USAGE=$("$SCRIPTS/$s.sh" --help 2>&1 || true)
    for fl in $(grep -rhoE "$s\.sh[^\`\"]*" "$ROOT"/skills/*/SKILL.md "$ROOT"/docs/*.md "$ROOT"/README.md "$ROOT"/QUICKSTART.md 2>/dev/null \
            | grep -oE '\-\-[a-z][a-z-]*' | sort -u); do
        printf '%s\n' "$USAGE" | grep -q -- "$fl" || BADFLAG="$BADFLAG
$s.sh does not accept $fl"
    done
done
if [ -z "$BADFLAG" ]; then
    t_pass "every documented flag exists on the script that is shown running it"
else
    t_fail "every documented flag exists on the script that is shown running it" "$BADFLAG"
fi

printf '\n%s\n' '-- conformance: the checker itself --'

# byte count: the checker counts bytes, not characters, so multibyte is honest
BC=$(fixture "bytecount")
printf 'caf\303\251 \342\200\224 \360\237\223\201\n' > "$BC/probe.md"
REALBYTES=$(wc -c < "$BC/probe.md" | tr -d ' ')
LIBBYTES=$(. "$SCRIPTS/icm_lib.sh" >/dev/null 2>&1; icm_chars "$BC/probe.md")
assert_eq "the checker counts bytes, not characters, on multibyte input" "$LIBBYTES" "$REALBYTES"

# locale: a file holding an invalid UTF-8 sequence must not kill the walk.
# Under a UTF-8 locale macOS awk aborts on it ("towc: multibyte conversion
# failure") and the checker died with exit 2 and no summary. icm_lib.sh pins
# LC_ALL=C, so the run below forces the bad locale from outside and expects
# the library to override it. (GitHub issue 5.)
BL=$(fixture "badlocale")
mkdir -p "$BL/_config" "$BL/_log"
printf '# x\n\n## Workspace Map\n\n```\nx/\n├── _config/\n├── _log/\n├── bad.md\n├── CONTEXT.md\n└── IDENTITY.md\n```\n' > "$BL/IDENTITY.md"
printf '# x\n' > "$BL/CONTEXT.md"
printf '# note\n\n| a | b\342\210\n| 2 |\n' > "$BL/bad.md"
run env LC_ALL=en_AU.UTF-8 LANG=en_AU.UTF-8 sh "$SCRIPTS/icm-check.sh" --placeholders --fences --budgets "$BL"
assert_rc "an invalid UTF-8 byte in a .md file does not abort the checker under a UTF-8 locale" 0
assert_out "the walk past a non-UTF-8 file still reaches the summary" "result: clean"
assert_not_out "no awk multibyte conversion failure leaks out" "multibyte conversion failure"

# adapter shape: the adapter icm-scaffold documents must pass --adapters
AD=$(fixture "adaptershape")
run "$SCRIPTS/icm-plan.sh" --quiet "$AD"
run "$SCRIPTS/icm-apply.sh" "$AD"
run "$SCRIPTS/icm-check.sh" --only adapters "$AD"
assert_rc "the adapter this toolkit generates passes its own --adapters check" 0

printf '\n%s\n' '-- conformance: spaces inside the workspace --'

# A space in the fixture ROOT is already covered. This covers a space in a
# folder INSIDE the workspace, which is the case a real user actually hits.
SP=$(fixture "innerspace")
run "$SCRIPTS/icm-plan.sh" --quiet "$SP"
run "$SCRIPTS/icm-apply.sh" "$SP"
mkdir -p "$SP/01 - research notes" "$SP/02_plain"
printf 'a note\n' > "$SP/01 - research notes/note.md"
printf 'plain\n' > "$SP/02_plain/note.md"
run "$SCRIPTS/icm-check.sh" --only drift "$SP"

# Drift is right to flag both: they were added after the map was written. The
# bug this guards is word splitting, which would shred the spaced name into
# "01", "-", "research" and "notes" and report four phantom paths.
if printf '%s\n' "$OUT" | grep -q -F '01 - research notes'; then
    t_pass "a folder name with spaces survives the drift walk as one path"
else
    t_fail "a folder name with spaces survives the drift walk as one path" "$OUT"
fi
for frag in ': 01$' ': research$' ': notes$' ': -$'; do
    if printf '%s\n' "$OUT" | grep -qE "$frag"; then
        t_fail "the spaced folder name is not split into fragments" "$OUT"
        break
    fi
done
printf '%s\n' "$OUT" | grep -qE ': 01$|: research$|: notes$|: -$' \
    || t_pass "the spaced folder name is not split into fragments"

SPACED_N=$(printf '%s\n' "$OUT" | grep -c -F '01 - research notes' || true)
PLAIN_N=$(printf '%s\n' "$OUT" | grep -c -F '02_plain' || true)
assert_eq "a spaced folder is reported exactly as often as a plain one" "$SPACED_N" "$PLAIN_N"

printf '\n%s\n' '-- conformance: routes through folders with spaces (FP-2026-12-06-01) --'

# A routing row that names a folder with a space in it must count as a route.
# Before the fix the token was dropped on sight, so the job card inside the
# folder reported "a job card nothing routes to" while the row sat in plain view.
RS=$(fixture "route spaces")
mkdir -p "$RS/10 SPACE FOLDER/sub dir" "$RS/20-PLAIN"
printf '# T\n\nLayer 0.\n' > "$RS/IDENTITY.md"
{
    printf '# Root\n\n## Routing\n\n| Need | Go to |\n|---|---|\n'
    printf '| plain | `20-PLAIN/CONTEXT.md` |\n'
    printf '| spaced | `10 SPACE FOLDER/CONTEXT.md` |\n'
    printf '| nested | `10 SPACE FOLDER/sub dir/CONTEXT.md` |\n'
    printf '| link | [x](10%%20SPACE%%20FOLDER/CONTEXT.md) |\n'
} > "$RS/CONTEXT.md"
for d in "10 SPACE FOLDER" "10 SPACE FOLDER/sub dir" "20-PLAIN"; do
    printf '# C\n\n## Routing\n\n| a | b |\n' > "$RS/$d/CONTEXT.md"
done
run "$SCRIPTS/icm-check.sh" --only routes "$RS"
assert_rc "a routing row that names a folder with spaces passes the routes check" 0
assert_not_out "no job card in a spaced folder is reported as unrouted" "nothing routes to"
assert_not_out "no spaced route is reported as a path that does not exist" "routes to a path that does not exist"

# A file missing from a real spaced folder is still a dead route.
printf '| gone | `10 SPACE FOLDER/gone.md` |\n' >> "$RS/20-PLAIN/CONTEXT.md"
run "$SCRIPTS/icm-check.sh" --only routes "$RS"
assert_rc "a missing file in a spaced folder fails the routes check" 1
assert_out "the missing spaced path is named whole" "10 SPACE FOLDER/gone.md"

# A backticked phrase of prose is not a route claim.
printf '# C\n\n## Routing\n\n| a | b |\n| prose | `go to Some Place/` and `run the check here` |\n' > "$RS/20-PLAIN/CONTEXT.md"
run "$SCRIPTS/icm-check.sh" --only routes "$RS"
assert_rc "a backticked phrase with spaces is not read as a route" 0

printf '\n%s\n' '-- conformance: malformed block --'

# A CLAUDE.md whose end marker was hand-deleted must COLLIDE and lose nothing.
MB=$(fixture "malformed")
{
    printf '# Acme\n\nHand written rules that must survive.\n\n'
    printf '<!-- icm:begin -->\nsomething that looks managed\n'
} > "$MB/CLAUDE.md"
cp "$MB/CLAUDE.md" "$MB.pre"
run "$SCRIPTS/icm-plan.sh" --quiet "$MB"
assert_out "a CLAUDE.md missing its end marker is classified COLLIDE" "COLLIDE"
run "$SCRIPTS/icm-apply.sh" "$MB"
assert_same "a malformed block loses not one line of the user's file" "$MB/CLAUDE.md" "$MB.pre"


# ------------------------------------------------------------ the loop --
# icm-loop.sh is the librarian. It counts, it never judges, and every verdict
# word it writes is a count a reader can redo by hand. These fixtures pin the
# counts, the kill rules, the starvation check and the one file it may write.

printf '\n%s\n' '-- the loop --'

LP=$(fixture "loop ws")
run "$SCRIPTS/icm-plan.sh" --quiet "$LP"
run "$SCRIPTS/icm-apply.sh" "$LP"
assert_file "apply installs a ledger with the Lines section" "$LP/_log/LOOP-LEDGER.md"
run grep -c '^## Lines' "$LP/_log/LOOP-LEDGER.md"
assert_out "the installed ledger ends with a Lines section to append under" "1"
run grep -c '^## Session Close' "$LP/CONTEXT.md"
assert_out "the installed CONTEXT.md carries the Session Close" "1"
run grep -c 'Session Close' "$LP/CLAUDE.md"
assert_out "the adapter points at the Session Close without copying it" "1"
run "$SCRIPTS/icm-check.sh" --only sections "$LP"
assert_rc "a fresh install passes the sections check with Session Close required" 0

mkdir -p "$LP/skills/icm-context" "$LP/sales"
printf -- '---\nname: icm-context\ndescription: x\n---\n# x\n' > "$LP/skills/icm-context/SKILL.md"
printf '# card\n' > "$LP/sales/CONTEXT.md"
cat >> "$LP/_log/LOOP-LEDGER.md" <<'LOOP_EOF'
| 2026-08-20 | outreach 01 | 2 | cash | 1 | 0/1/0/0 | 0 | none | out.md |
| 2026-08-20 | Use | icm-context | skills/icm-context/SKILL.md | outreach 01 | ok | 1 |
| 2026-08-20 | Miss | 2 | _config/voice.md | em dash in deck copy | ban it in deck copy |
| 2026-08-27 | Miss | 2 | _config/voice.md | em dash in slide subhead | say it covers slides |
| 2026-08-28 | Miss | 3 | none | no rule for saying we do not know | a rule |
| 2026-08-29 | Patched | _config/style.md | FP-2026-08-29-01 |
| 2026-08-30 | Miss | 2 | _config/style.md | RECURRENCE: timecode ambiguity | say beat start |
| 2026-09-01 | Miss | 2 | _config/style.md | RECURRENCE: timecode again | say beat start |
| 2026-09-02 | Miss | 1 | ghosts/old.md | stale | none |
| 2026-09-02 | Miss | 3 | ghosts/sev3.md | wrong path, wrong output | none |
| 2026-09-03 | Patched | _config/glossary.md | FP-2026-09-03-01 |
| 2026-09-03 | Miss | 2 | _config/glossary.md | term still ambiguous after patch | define it |
LOOP_EOF
snapshot "$LP" > "$LP.before"
run "$SCRIPTS/icm-loop.sh" --today 2026-09-04 "$LP"
assert_rc "an index with verdicts waiting exits 1" 1
assert_file "the index is written to _log/SKILL-INDEX.md" "$LP/_log/SKILL-INDEX.md"
assert_out "two sev 2 misses on one rule book is a hole" '`_config/voice.md` | - | - | - | 2 | 2 | 0 | - | hole |'
assert_out "two RECURRENCE misses after a patch is a rewrite" '`_config/style.md` | - | - | - | 2 | 2 | 2 | 2026-08-29 | rewrite |'
assert_out "a sev 3 miss against none is uncovered, not a hole" '| none | none | `none` |'
assert_out "uncovered is the verdict word for none" '| 1 | 3 | 0 | - | uncovered |'
assert_out "a ledger path that is not on disk is a ghost" '`ghosts/old.md` | 0 | 0 | - | 1 | 1 | 0 | - | ghost |'
assert_out "a sev 3 miss against a path not on disk is a ghost, not a hole" '`ghosts/sev3.md` | 0 | 0 | - | 1 | 3 | 0 | - | ghost |'
assert_out "a miss dated the patch day and appended after the patch stays open" '`_config/glossary.md` | - | - | - | 1 | 2 | 0 | 2026-09-03 | ok |'
assert_out "a job card with no lines yet in a young ledger is unlogged" '`sales/CONTEXT.md` | 0 | 0 | - | 0 | 0 | 0 | - | unlogged |'
assert_out "a used skill with its misses logged is ok" '`skills/icm-context/SKILL.md` | 1 | 1 | 2026-08-20 | 0 | 0 | 0 | - | ok |'
snapshot "$LP" | grep -v '^_log/SKILL-INDEX.md' > "$LP.after"
grep -v '^_log/SKILL-INDEX.md' "$LP.before" > "$LP.before2"
assert_same "the index run touched no file other than the index" "$LP.before2" "$LP.after"

printf '| 2026-09-03 | Use | icm-loop | skills/icm-loop/SKILL.md | install | ok | 0 |\n' >> "$LP/_log/LOOP-LEDGER.md"
run "$SCRIPTS/icm-loop.sh" --today 2026-09-04 "$LP"
assert_out "a toolkit skill used from a workspace is found in the toolkit, not called a ghost" '| icm-loop | toolkit skill | `skills/icm-loop/SKILL.md` | 1 | 1 | 2026-09-03 | 0 | 0 | 0 | - | ok |'
run "$SCRIPTS/icm-loop.sh" --today 2026-11-01 "$LP"
assert_out "no use in the archive window on an old ledger is archive" '`skills/icm-context/SKILL.md` | 0 | 0 | 2026-08-20 | 0 | 0 | 0 | - | archive |'

run "$SCRIPTS/icm-loop.sh" --starve --today 2026-08-26 "$LP"
assert_rc "work and a miss in the window is not starved" 0
assert_out "the starvation check says the write back is firing" "the write back is firing"
run "$SCRIPTS/icm-loop.sh" --starve --today 2026-08-22 "$LP"
assert_rc "work and a miss two days apart is not starved" 0
printf '| 2026-09-08 | outreach 02 | 2 | cash | 1 | 0/0/0/0 | 0 | none | out2.md |\n' >> "$LP/_log/LOOP-LEDGER.md"
printf '| 2026-09-08 | Use | icm-context | skills/icm-context/SKILL.md | outreach 02 | ok | 0 |\n' >> "$LP/_log/LOOP-LEDGER.md"
run "$SCRIPTS/icm-loop.sh" --starve --today 2026-09-10 "$LP"
assert_rc "real work and no miss in the window is starved, exit 1" 1
assert_out "starvation names the fix, not a rule book" "STARVED"
assert_nofile "--starve writes no index" "$LP/_log/SKILL-INDEX.md.icm-tmp.$$"

# --- forget and consolidate ---------------------------------------------------
# A planted contradiction becomes a proposal, and no new fact appears: every
# row the proposal quotes is in the file it names, and no file changes.
CO="$WORK/consolidate ws"
cp -R "$ROOT/examples/trade-business" "$CO"
run "$SCRIPTS/icm-loop.sh" --consolidate --today 2026-12-05 "$CO"
assert_rc "the worked example holds no contradiction, exit 0" 0
assert_out "a clean wiki proposes nothing" "0 proposal(s), 1 month(s) rolled up."
assert_out "a month older than the archive window is one roll up row" "| 2026-09 | 8 | 1 | 1 | 0 | 8 | 0 |"
run "$SCRIPTS/icm-loop.sh" --consolidate --today 2026-10-01 "$CO"
assert_out "a month inside the archive window is not rolled up" "| none | 0 | 0 | 0 | 0 | 0 | 0 |"
{
    printf '# Supplier prices, December\n\n> Sources: EXAMPLE supplier price sheet, 2026-12-01\n> Updated: 2026-12-02\n\n'
    printf '## The prices\n\n| Item | Unit | Price |\n|---|---|---|\n'
    printf '| Render mix | 20 kg bag | 15.10 |\n| Washed sand | bulk bag | 68.00 |\n\n'
    printf '## Old note\n\n> **Status: Outdated** (2026-12-02)\n> The delivery zone changed.\n'
} > "$CO/wiki/supplier-prices-december.md"
snapshot "$CO" > "$CO.before"
run "$SCRIPTS/icm-loop.sh" --consolidate --today 2026-12-05 "$CO"
assert_rc "a planted contradiction exits 1" 1
assert_out "the contradiction becomes a proposal" "## FP-2026-12-05-01 | wiki/supplier-prices-december.md"
assert_out "the proposal quotes the new row with its line number" '`wiki/supplier-prices-december.md:10` reads `| Render mix | 20 kg bag | 15.10 |`'
assert_out "the proposal quotes the old row with its line number" '`wiki/supplier-prices.md:17` reads `| Render mix | 20 kg bag | 14.50 |`'
assert_out "the older article is the one to mark" 'pointer to `wiki/supplier-prices-december.md` in the section of `wiki/supplier-prices.md`'
assert_out "an Outdated block with no pointer is its own proposal" "## FP-2026-12-05-02 | wiki/supplier-prices-december.md"
assert_not_out "a row that agrees is not a contradiction" "Washed sand"
assert_not_out "a header row is not a fact" "| Item | Unit | Price |"
snapshot "$CO" > "$CO.after"
assert_same "consolidate changes no file" "$CO.before" "$CO.after"
CO_NEW=0
if grep -F -q '| Render mix | 20 kg bag | 15.10 |' "$CO/wiki/supplier-prices-december.md" \
    && grep -F -q '| Render mix | 20 kg bag | 14.50 |' "$CO/wiki/supplier-prices.md"; then
    CO_NEW=1
fi
assert_eq "every quoted row is in the file the proposal names, no new fact" "1" "$CO_NEW"
printf '\n## FP-2026-12-05-03 | _config/voice.md\n- Status: proposed\n' >> "$CO/_log/FORGE-PROPOSALS.md"
run "$SCRIPTS/icm-loop.sh" --consolidate --today 2026-12-05 "$CO"
assert_out "ids continue from the highest id of the day on file" "## FP-2026-12-05-04 | wiki/supplier-prices-december.md"
{
    printf '# Supplier prices\n\n> Updated: 2026-11-03\n\n## The prices\n\n'
    printf '> **Status: Outdated** (2026-12-02)\n> Superseded by the December sheet. Source: wiki/supplier-prices-december.md.\n\n'
    printf '| Item | Unit | Price |\n|---|---|---|\n| Render mix | 20 kg bag | 14.50 |\n'
} > "$CO/wiki/supplier-prices.md"
printf '# Supplier prices, December\n\n> Updated: 2026-12-02\n\n## The prices\n\n| Item | Unit | Price |\n|---|---|---|\n| Render mix | 20 kg bag | 15.10 |\n' > "$CO/wiki/supplier-prices-december.md"
run "$SCRIPTS/icm-loop.sh" --consolidate --today 2026-12-05 "$CO"
assert_rc "a superseded section with its pointer is retired, exit 0" 0
assert_out "the old value stays on the page and nothing is proposed" "0 proposal(s)"
printf '# A\n\n## T\n\n| Item | Price |\n|---|---|\n| Render Mix | 14.50 |\n' > "$CO/wiki/supplier-prices.md"
printf '# B\n\n## T\n\n| Item | Price |\n|---|---|\n| render mix | 15.10 |\n' > "$CO/wiki/supplier-prices-december.md"
run "$SCRIPTS/icm-loop.sh" --consolidate --today 2026-12-05 "$CO"
assert_rc "two values and no dates still exits 1" 1
assert_out "with no Updated dates the fix is Disputed, never a guess" 'Put a `Status: Disputed` block naming both sources'
run "$SCRIPTS/icm-loop.sh" --consolidate --starve "$CO"
assert_rc "consolidate with a second mode is a usage error" 2

run "$SCRIPTS/icm-loop.sh" --block
assert_rc "--block prints and exits 0 with no target" 0
assert_out "the block opens with its start marker" "<!-- ICM-LOOP:START -->"
assert_out "the block closes with its end marker" "<!-- ICM-LOOP:END -->"
assert_out "the block is the Session Close, not a paraphrase of it" "## Session Close"
BLK_LINES=$(printf '%s\n' "$OUT" | sed '1d;$d' | sed '/^$/d')
CTX_LINES=$(sed -n '/^## Session Close$/,/^## Rule Books$/p' "$LP/CONTEXT.md" | sed '$d' | sed '/^$/d')
assert_eq "the block and the installed Session Close are the same bytes" "$BLK_LINES" "$CTX_LINES"

E=$(fixture "loop empty")
run "$SCRIPTS/icm-loop.sh" "$E"
assert_rc "no ledger is refused with exit 2" 2
assert_out "the refusal names a command that does work" "icm-plan.sh"
run "$SCRIPTS/icm-loop.sh" --index --starve "$LP"
assert_rc "two modes at once is a usage error" 2
run "$SCRIPTS/icm-loop.sh" --today 2026-13-40 "$LP"
assert_rc "a malformed --today date is refused" 2

# One close file per pull request. Two agents that each add their own file
# never write the same path, so their pull requests never collide, and the
# librarian reads the folder and the ledger as one record.
CLS=$(fixture "loop closes")
run "$SCRIPTS/icm-plan.sh" --quiet "$CLS"
run "$SCRIPTS/icm-apply.sh" "$CLS"
run "$SCRIPTS/icm-loop.sh" --today 2026-09-06 "$CLS"
assert_not_out "a workspace with no closes folder prints no Closes line" "Closes:"
mkdir -p "$CLS/_log/closes" "$CLS/ghosts"
printf '| 2026-09-05 | Use | icm-loop | skills/icm-loop/SKILL.md | outreach day | ok | 0 |\n' > "$CLS/_log/closes/2026-09-05-grok-outreach-day.md"
run "$SCRIPTS/icm-loop.sh" --starve --today 2026-09-06 "$CLS"
assert_rc "a use line in a close file and no miss anywhere is starved, exit 1" 1
assert_out "the starvation check counts the close file as work" "1 task or use lines, 0 miss lines"
cat > "$CLS/_log/closes/2026-09-05-claude-sales-brief.md" <<'CLOSE_EOF'
# close, claude, sales brief

Journal: what was done, the decisions and the open items sit here as prose.

| 2026-09-05 | sales brief | 2 | cash | 1 | 0/1/0/0 | 0 | none | out.md |
| 2026-09-05 | Miss | 3 | _config/voice.md | wrong price said in a brief | cite the price rule |
CLOSE_EOF
printf '| 2026-09-05 | Miss | 3 | ghosts/readme-line.md | a README is not a record | none |\n' > "$CLS/_log/closes/README.md"
printf '| 2026-09-05 | Miss | 3 | ghosts/undated-name.md | a name with no date is not a close | none |\n' > "$CLS/_log/closes/notes.md"
printf '| 2026-09-05 | Miss | 3 | ghosts/linked.md | a link is never followed | none |\n' > "$CLS/ghosts/outside.md"
ln -s "$CLS/ghosts/outside.md" "$CLS/_log/closes/2026-09-05-link-outside.md"
cp "$CLS/_log/LOOP-LEDGER.md" "$CLS.ledger.before"
run "$SCRIPTS/icm-loop.sh" --starve --today 2026-09-06 "$CLS"
assert_rc "a miss in a second close file feeds the same window, exit 0" 0
assert_out "two close files by two agents are one record" "2 task or use lines, 1 miss lines"
run "$SCRIPTS/icm-loop.sh" --today 2026-09-06 "$CLS"
assert_rc "a sev 3 miss in a close file is a verdict waiting, exit 1" 1
assert_out "the index says how many close files it read" 'Closes: 2 close files under `_log/closes`'
assert_out "a sev 3 miss in a close file is a hole on its rule book" '`_config/voice.md` | - | - | - | 1 | 3 | 0 | - | hole |'
assert_not_out "a README in the closes folder is never read as a record" "ghosts/readme-line.md"
assert_not_out "a file whose name does not start with a date is not a close" "ghosts/undated-name.md"
assert_not_out "a link in the closes folder is never followed" "ghosts/linked.md"
assert_same "the librarian never writes to the ledger while reading closes" "$CLS/_log/LOOP-LEDGER.md" "$CLS.ledger.before"
printf '{ "log": { "closes": "../outside" } }\n' > "$CLS/icm.defaults.json"
run "$SCRIPTS/icm-loop.sh" --today 2026-09-06 "$CLS"
assert_rc "a closes folder outside the workspace is refused, exit 2" 2
assert_out "the refusal names the key" "key log.closes"
rm -f "$CLS/icm.defaults.json"

# ------------------------------------------------ the 2026-10 defect hunt --
# Each block below is a defect reproduced on ee91520 and fixed on the same
# branch. The fixture is the reproduction; the assertion is the contract line.

printf '\n%s\n' '-- hunt: the ledger is data, never a command --'
HI=$(fixture "hunt inject")
run "$SCRIPTS/icm-plan.sh" --quiet "$HI"
run "$SCRIPTS/icm-apply.sh" --no-check "$HI"
printf '| 2026-10-01 | Miss | 3 | $(touch "%s/PWNED") | what | fix |\n' "$HI" >> "$HI/_log/LOOP-LEDGER.md"
printf '| 2026-10-01 | Use | x | `touch "%s/PWNED2"` | t | o | 0 |\n' "$HI" >> "$HI/_log/LOOP-LEDGER.md"
printf "| 2026-10-01 | Use | q | it's.md | t | o | 0 |\n" >> "$HI/_log/LOOP-LEDGER.md"
touch "$HI/it's.md"
run "$SCRIPTS/icm-loop.sh" --today 2026-10-07 "$HI"
assert_nofile "a \$(...) in a ledger path column is never executed" "$HI/PWNED"
assert_nofile "a backtick command in a ledger path column is never executed" "$HI/PWNED2"
assert_out "a path holding a single quote still resolves on disk" "\`it's.md\` | 1 | 1 | 2026-10-01 | 0 | 0 | 0 | - | ok |"

printf '\n%s\n' '-- hunt: .in_use is tool state (issue 3) --'
HU=$(fixture "hunt inuse")
run "$SCRIPTS/icm-plan.sh" --quiet "$HU"
run "$SCRIPTS/icm-apply.sh" --no-check "$HU"
mkdir "$HU/.in_use"
run "$SCRIPTS/icm-check.sh" --drift "$HU"
assert_rc "a plugin install's .in_use lock directory is not a drift finding" 0
assert_not_out "the drift check never names .in_use" "does not document: .in_use"
if grep -q -x '\.in_use' "$ROOT/spec/excluded-folders.md" && grep -q '"\.in_use"' "$ROOT/icm.defaults.json"; then
    t_pass "excluded_globs and its human rendering both carry .in_use"
else
    t_fail "excluded_globs and its human rendering both carry .in_use" "one side is missing it"
fi

printf '\n%s\n' '-- hunt: drift compares whole names --'
HD=$(fixture "hunt drift names")
run "$SCRIPTS/icm-plan.sh" --quiet "$HD"
run "$SCRIPTS/icm-apply.sh" --no-check "$HD"
mkdir "$HD/log"
run "$SCRIPTS/icm-check.sh" --drift "$HD"
assert_rc "a real log/ is not vouched for by the map's _log/ row" 1
assert_out "the undocumented entry is named whole" "does not document: log"

printf '\n%s\n' '-- hunt: links accept a title and %20 --'
HL=$(fixture "hunt links")
run "$SCRIPTS/icm-plan.sh" --quiet "$HL"
run "$SCRIPTS/icm-apply.sh" --no-check "$HL"
mkdir "$HL/01 - notes"
printf 'See [m](IDENTITY.md "the map"), [n](01%%20-%%20notes/) and [bad](nope.md).\n' > "$HL/README.md"
run "$SCRIPTS/icm-check.sh" --links "$HL"
assert_not_out "a link title is not part of the path" 'IDENTITY.md "the map"'
assert_not_out "%20 in a link is a space on disk" "01%20-%20notes"
assert_out "a dead link still fails" "does not exist: nope.md"

printf '\n%s\n' '-- hunt: wiki links and residual URL forms --'
HW=$(fixture "hunt wiki links")
run "$SCRIPTS/icm-plan.sh" --quiet "$HW"
run "$SCRIPTS/icm-apply.sh" --no-check "$HW"
mkdir -p "$HW/notes/other" "$HW/other" "$HW/assets"
HW_LB='['
printf '# Page\n' > "$HW/notes/Page Name.md"
printf '# Topic one\n' > "$HW/notes/topic.md"
printf '# Topic two\n' > "$HW/other/topic.md"
printf '# Topic three\n' > "$HW/notes/other/topic.md"
printf '# Unicode\n' > "$HW/notes/ café.md"
printf 'png\n' > "$HW/assets/logo.png"
ln -s "notes/Page Name.md" "$HW/alias.md"
ln -s notes "$HW/linked"
cat > "$HW/README.md" <<HW_README
${HW_LB}[Page Name]]
${HW_LB}[Page Name|alias]]
${HW_LB}[Page Name#Heading]]
${HW_LB}[notes/Page Name]]
!${HW_LB}[logo.png]]
${HW_LB}[ café]]
${HW_LB}[#Local heading]]
${HW_LB}[topic]]
${HW_LB}[missing]]
[query ok](notes/Page%20Name.md?tool=a#top)
[fragment ok](notes/Page%20Name.md#top)
[escaped](https\://example.invalid/not-local)
[custom](CUSTOM+v1.2:payload)
[bad](missing.md?tool=a)
\`${HW_LB}[inline-missing]]\`
\`\`${HW_LB}[double-inline-missing]]\`\`
\`${HW_LB}[unmatched-wiki]]
\`\`\`
${HW_LB}[fence-missing]]
\`\`\`
\`\`\`\`
${HW_LB}[outer-fence-missing]]
\`\`\`
${HW_LB}[nested-fence-missing]]
\`\`\`
${HW_LB}[outer-fence-after]]
\`\`\`\`
HW_README
cat > "$HW/notes/index.md" <<HW_INDEX
${HW_LB}[../README]]
${HW_LB}[Page Name]]
${HW_LB}[notes/Page Name.md]]
${HW_LB}[other/topic.md]]
${HW_LB}[alias.md]]
${HW_LB}[linked/Page Name.md]]
${HW_LB}[../../outside]]
HW_INDEX
run "$SCRIPTS/icm-check.sh" --links "$HW"
assert_rc "the wiki and residual link fixture returns its expected failures" 1
assert_out "a missing wiki basename fails" "does not exist: ${HW_LB}[missing]]"
assert_out "a duplicate wiki basename is ambiguous" "ambiguous wiki target: ${HW_LB}[topic]]"
assert_out "a relative and root wiki path collision is ambiguous" "ambiguous wiki target: ${HW_LB}[other/topic.md]]"
assert_out "a wiki path outside the workspace is refused" "wiki target escapes the workspace: ${HW_LB}[../../outside]]"
assert_out "a wiki target behind a file symlink is not indexed" "does not exist: ${HW_LB}[alias.md]]"
assert_out "a wiki target behind a directory symlink is not indexed" "does not exist: ${HW_LB}[linked/Page Name.md]]"
assert_out "an unmatched backtick does not hide a wiki target" "does not exist: ${HW_LB}[unmatched-wiki]]"
assert_out "a query on a missing normal target still fails" "does not exist: missing.md?tool=a"
assert_not_out "a valid wiki basename resolves" "${HW_LB}[Page Name]]"
assert_not_out "a valid wiki alias resolves" "${HW_LB}[Page Name|alias]]"
assert_not_out "a valid wiki heading resolves" "${HW_LB}[Page Name#Heading]]"
assert_not_out "a valid wiki path resolves" "${HW_LB}[notes/Page Name]]"
assert_not_out "a valid wiki path with a suffix resolves" "${HW_LB}[notes/Page Name.md]]"
assert_not_out "a valid parent wiki path resolves" "${HW_LB}[../README]]"
assert_not_out "a valid wiki embed resolves" "${HW_LB}[logo.png]]"
assert_not_out "a valid Unicode wiki basename resolves" "${HW_LB}[ café]]"
assert_not_out "a same-page wiki heading needs no file" "${HW_LB}[#Local heading]]"
assert_not_out "an inline wiki example is ignored" 'inline-missing'
assert_not_out "a double-backtick code span is ignored" 'double-inline-missing'
assert_not_out "a fenced wiki example is ignored" 'fence-missing'
assert_not_out "a nested short fence inside a long fence is ignored" 'nested-fence-missing'
assert_not_out "a short fence does not close a long fence" 'outer-fence-after'
assert_not_out "a long fence body is ignored" 'outer-fence-missing'
assert_not_out "an escaped URI scheme is not a file path" 'example.invalid'
assert_not_out "a general URI scheme is not a file path" 'CUSTOM+v1.2'
assert_not_out "a query on an existing normal target resolves" 'notes/Page%20Name.md?tool=a'
assert_not_out "a fragment on an existing normal target resolves" 'notes/Page%20Name.md#top'

printf '\n%s\n' '-- hunt: path budgets and config refusals --'
HB=$(fixture "hunt path budgets")
run "$SCRIPTS/icm-plan.sh" --quiet "$HB"
run "$SCRIPTS/icm-apply.sh" --no-check "$HB"
mkdir -p "$HB/notes/special" "$HB/wiki/articles"
printf '123456\n' > "$HB/notes/warn.md"
printf '1234567890\n' > "$HB/notes/special/fail.md"
printf '12\n34\n' > "$HB/wiki/articles/lines.md"
printf 'x\n' > "$HB/wiki/articles/other.md"
cat > "$HB/icm.defaults.json" <<'HB_DEFAULTS'
{
  "path_budgets": [
    { "pattern": "notes/*", "target_chars": 5, "ceiling_chars": 10 },
    { "pattern": "notes/special/*", "target_chars": 0, "ceiling_chars": 100 },
    { "pattern": "wiki/articles/*", "target_chars": 0, "ceiling_chars": 20, "ceiling_lines": 1 }
  ]
}
HB_DEFAULTS
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "path budget breaches fail" 1
assert_out "a path target is a warning" "over the path pattern notes/* target of 5"
assert_out "an arbitrary folder gets its path ceiling" "over the path pattern notes/* ceiling of 10"
assert_out "a path line ceiling is enforced" "over the path pattern wiki/articles/* line ceiling of 1"
assert_out "a file inside all path budgets reports clean" "wiki/articles/other.md 2 chars, inside the path pattern wiki/articles/* budget"
assert_out "legacy budgets still run without a matching rule" "inside the IDENTITY.md budget"
assert_not_out "a later matching rule does not override the first" 'path pattern notes/special/*'
printf '12345\n' > "$HB/notes/special/fail.md"
printf '123\n' > "$HB/wiki/articles/lines.md"
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "path budgets pass after the oversized files are fixed" 0
printf '1234567890\n' > "$HB/notes/special/fail.md"
printf '{ "path_budgets": [] }\n' > "$HB/icm.defaults.json"
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "empty path budgets preserve the legacy result" 0
assert_not_out "empty path budgets leave arbitrary notes unchecked" 'path pattern'

cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "../outside", "ceiling_chars": 5 } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "a path pattern outside the workspace is refused" 2
assert_out "the path escape refusal names its key" 'path_budgets.0.pattern'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "notes/*" } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "a path budget without a ceiling is refused" 2
assert_out "the missing ceiling refusal names its key" 'path_budgets.0.ceiling_chars'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "notes/*", "target_chars": 10, "ceiling_chars": 5 } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "a target above its ceiling is refused" 2
assert_out "the inverted budget refusal names its target" 'path_budgets.0.target_chars'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "notes/*", "ceiling_chars": 5, "typo": 1 } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "an unknown path budget field is refused" 2
assert_out "the unknown field is named" 'path_budgets.0.typo'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [
  { "pattern": "notes/*", "ceiling_chars": 5 },
  { "pattern": "notes/*", "ceiling_chars": 10 }
] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "a duplicate path pattern is refused" 2
assert_out "the duplicate pattern refusal is explicit" 'duplicate'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "$(touch PWNED)", "ceiling_chars": 5 } ] }
HB_BAD
cd "$HB"
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
cd "$ROOT"
assert_rc "a path pattern outside the glob alphabet is refused" 2
assert_out "the malicious pattern never reaches evaluation" 'path_budgets.0.pattern'
assert_nofile "the malicious path pattern creates no file" "$HB/PWNED"
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ {} ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "an empty path budget rule is refused" 2
assert_out "the empty rule names its missing pattern" 'path_budgets.0.pattern'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": {} }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "a path budget object is refused when an array is required" 2
assert_out "the wrong container type is named" 'path_budgets'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ {}, { "pattern": "notes/*", "ceiling_chars": 5 } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "an empty first rule cannot hide a later valid rule" 2
assert_out "the empty first rule is rejected before evaluation" 'path_budgets.0.pattern'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": 123, "ceiling_chars": 5 } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "a numeric pattern is refused" 2
assert_out "the numeric pattern type is named" 'path_budgets.0.pattern'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": null, "ceiling_chars": 5 } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "a null pattern is refused" 2
assert_out "the null pattern type is named" 'path_budgets.0.pattern'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "notes/*", "ceiling_chars": "5" } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "a string ceiling is refused" 2
assert_out "the string ceiling type is named" 'path_budgets.0.ceiling_chars'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "notes/*", "ceiling_chars": 5, "target_chars": {} } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "an empty object target is refused" 2
assert_out "the empty object target is named exactly" 'path_budgets.0.target_chars'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "notes/*", "ceiling_chars": 5, "target_chars": [] } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "an empty array target is refused" 2
assert_out "the empty array target is named exactly" 'path_budgets.0.target_chars'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "notes/*", "ceiling_chars": 5, "ceiling_lines": {} } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "an empty object line ceiling is refused" 2
assert_out "the empty object line ceiling is named exactly" 'path_budgets.0.ceiling_lines'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "notes/*", "ceiling_chars": 5, "ceiling_lines": [] } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "an empty array line ceiling is refused" 2
assert_out "the empty array line ceiling is named exactly" 'path_budgets.0.ceiling_lines'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "notes/*", "ceiling_chars": 5, "typo": {} } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "an empty object unknown field is refused" 2
assert_out "the empty object unknown field is named exactly" 'path_budgets.0.typo'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "notes/*", "ceiling_chars": 5, "typo": [] } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "an empty array unknown field is refused" 2
assert_out "the empty array unknown field is named exactly" 'path_budgets.0.typo'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "notes/*", "target_chars": 9007199254740993, "ceiling_chars": 9007199254740992 } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "an integer beyond the portable budget range is refused without rounding" 2
assert_out "the oversized target is named exactly" 'path_budgets.0.target_chars'
cat > "$HB/icm.defaults.json" <<'HB_BAD'
{ "path_budgets": [ { "pattern": "notes/*", "ceiling_chars": 2147483648 } ] }
HB_BAD
run "$SCRIPTS/icm-check.sh" --budgets "$HB"
assert_rc "an oversized ceiling is refused before shell arithmetic" 2
assert_out "the oversized ceiling is named" 'path_budgets.0.ceiling_chars'

printf '\n%s\n' '-- hunt: check and loop refuse what they cannot read --'
# Root lists a mode 0300 folder anyway, so these two only mean something to
# a normal user. CI runs them as one.
if [ "$AM_ROOT" -eq 0 ]; then
    HR=$(fixture "hunt unreadable")
    run "$SCRIPTS/icm-plan.sh" --quiet "$HR"
    run "$SCRIPTS/icm-apply.sh" --no-check "$HR"
    chmod 0300 "$HR"
    run "$SCRIPTS/icm-check.sh" "$HR"
    assert_rc "the checker exits 2 on a target it cannot list, never clean" 2
    run "$SCRIPTS/icm-loop.sh" "$HR"
    assert_rc "the loop exits 2 on a target it cannot list" 2
    chmod 0700 "$HR"
else
    printf 'note running as root, the two unlistable target tests were skipped\n'
fi
HF=$(fixture "hunt icm file")
touch "$HF/.icm"
run "$SCRIPTS/icm-check.sh" "$HF"
assert_rc "a .icm that is a file is a preflight refusal in the checker too" 2

printf '\n%s\n' '-- hunt: the quick map documents only what quick installs --'
HQ=$(fixture "hunt quick map")
run "$SCRIPTS/icm-plan.sh" --quiet "$HQ"
run "$SCRIPTS/icm-apply.sh" --no-check "$HQ"
if grep -q "grounding.md" "$HQ/IDENTITY.md"; then
    t_fail "a quick install's map does not document _config/grounding.md, which it never writes" "$(grep -n grounding "$HQ/IDENTITY.md")"
else
    t_pass "a quick install's map does not document _config/grounding.md, which it never writes"
fi
HQW=$(fixture "hunt wiki map")
run "$SCRIPTS/icm-plan.sh" --quiet --archetype wiki "$HQW"
run "$SCRIPTS/icm-apply.sh" --no-check "$HQW"
if grep -q "grounding.md" "$HQW/IDENTITY.md" && [ -f "$HQW/_config/grounding.md" ]; then
    t_pass "a wiki install's map documents the grounding.md it writes"
else
    t_fail "a wiki install's map documents the grounding.md it writes" "$(grep -n grounding "$HQW/IDENTITY.md"; ls "$HQW/_config")"
fi

printf '\n%s\n' '-- hunt: rollback closes once the kept file is gone --'
HK=$(fixture "hunt rollback kept")
printf 'mine\n' > "$HK/CLAUDE.md"
run "$SCRIPTS/icm-plan.sh" --quiet "$HK"
run "$SCRIPTS/icm-apply.sh" --no-check "$HK"
printf 'edited\n' >> "$HK/IDENTITY.md"
run "$SCRIPTS/icm-rollback.sh" "$HK"
assert_out "the edited file is kept" "kept     IDENTITY.md"
run "$SCRIPTS/icm-rollback.sh" "$HK"
assert_not_out "a file already restored is not reported as edited" "kept     CLAUDE.md"
assert_out "a file already restored is named as such" "CLAUDE.md already holds its pre-image"
rm "$HK/IDENTITY.md"
run "$SCRIPTS/icm-rollback.sh" "$HK"
assert_rc "deleting the kept file by hand closes the run, as the note promises" 0
HK_MARK=$(ls "$HK"/.icm/backup/*/ROLLED-BACK 2>/dev/null | head -n 1)
assert_file "the run carries its ROLLED-BACK marker" "$HK_MARK"

printf '\n%s\n' '-- hunt: open items O2 O3 O4 O6 O7 O8 --'
# O4: a fresh install must not warn on its own rule book
HO=$(fixture "hunt fresh warn")
run "$SCRIPTS/icm-plan.sh" --quiet "$HO"
run "$SCRIPTS/icm-apply.sh" --no-check "$HO"
run "$SCRIPTS/icm-check.sh" --budgets --sections "$HO"
assert_not_out "a fresh install carries no budget warning on its own rule books" "over the rulebook.md target"
HO_MISS=""
for h in "## Quick Reference" "## One Home Per Fact" "## Where A Learned Thing Lives" "## When a rule is wrong"; do
    grep -q -x -F -- "$h" "$HO/_config/conventions.md" || HO_MISS="$HO_MISS $h"
done
if [ -z "$HO_MISS" ]; then
    t_pass "the trimmed conventions book still carries every heading required_sections lists for it"
else
    t_fail "the trimmed conventions book still carries every heading required_sections lists for it" "missing:$HO_MISS"
fi

# O2: the check-write-back threshold comes from icm.defaults.json
CWB=$(icm_json_num "$ROOT/icm.defaults.json" loop.check_write_back_uses 0)
assert_eq "loop.check_write_back_uses exists in icm.defaults.json" "$CWB" "3"
run "$SCRIPTS/icm-loop.sh" --today 2026-10-07 "$HO"
assert_out "the index legend cites the configured check-write-back count" "| check-write-back | 3 or more uses"
if grep -q "uses30\[p\] >= 3" "$SCRIPTS/icm-loop.sh"; then
    t_fail "no verdict threshold is a literal in icm-loop.sh" "$(grep -n 'uses30\[p\] >= 3' "$SCRIPTS/icm-loop.sh")"
else
    t_pass "no verdict threshold is a literal in icm-loop.sh"
fi

# O6: --today and the ledger want a date that exists
run "$SCRIPTS/icm-loop.sh" --starve --today 2026-02-30 "$HO"
assert_rc "--today 2026-02-30 is refused" 2
run "$SCRIPTS/icm-loop.sh" --starve --today 2026-04-31 "$HO"
assert_rc "--today 2026-04-31 is refused" 2
run "$SCRIPTS/icm-loop.sh" --starve --today 2024-02-29 "$HO"
assert_rc "--today 2024-02-29 is a real leap day" 0
printf '| 2026-13-45 | Use | bogus | _config/style.md | t | o | 0 |\n' >> "$HO/_log/LOOP-LEDGER.md"
run "$SCRIPTS/icm-loop.sh" --today 2026-10-07 "$HO"
assert_not_out "a ledger line dated 2026-13-45 is not counted" "2026-13-45"

# O8: a truncated Use line is a private shape, not a row
printf '| 2026-10-05 | Use |\n' >> "$HO/_log/LOOP-LEDGER.md"
run "$SCRIPTS/icm-loop.sh" --today 2026-10-07 "$HO"
assert_not_out "a Use line with no name and no path makes no index row" "|  | ? | \`\` |"

# O7: CRLF is named, not misdiagnosed
HC=$(fixture "hunt crlf")
mkdir -p "$HC/skills/foo"
printf -- '---\r\nname: foo\r\ndescription: "x"\r\nuser-invocable: true\r\n---\r\n# Foo\r\n' > "$HC/skills/foo/SKILL.md"
run "$SCRIPTS/icm-plan.sh" --quiet "$HC"
run "$SCRIPTS/icm-apply.sh" --no-check "$HC"
run "$SCRIPTS/icm-check.sh" --frontmatter "$HC"
assert_out "a CRLF SKILL.md is reported as CRLF" "CRLF line endings"
assert_not_out "a CRLF SKILL.md is not reported as missing frontmatter" "line 1 is not ---"

# O3: the shipped budgets example reads the defaults file, not a memory of it
NEWRAW=$(ls "$ROOT"/examples/raw/*-icm-defaults-budgets.md | sort | tail -n 1)
O3_BAD=""
for k in IDENTITY.md CONTEXT.root.md CONTEXT.stage.md CONTEXT.folder.md rulebook.md wiki_article.md; do
    t=$(icm_json_num "$ROOT/icm.defaults.json" "budgets.$k.target_chars" 0)
    c=$(icm_json_num "$ROOT/icm.defaults.json" "budgets.$k.ceiling_chars" 0)
    grep -q -F -- "- $k: target $t, ceiling $c" "$NEWRAW" || O3_BAD="$O3_BAD $k"
done
ft=$(icm_json_num "$ROOT/icm.defaults.json" loading_budget.fixed_total 0)
grep -q -F -- "fixed_total as $ft" "$NEWRAW" || O3_BAD="$O3_BAD fixed_total"
grep -q -F -- "| Layer 1 routing at a workspace root | $(icm_json_num "$ROOT/icm.defaults.json" budgets.CONTEXT.root.md.target_chars 0) |" "$ROOT/examples/wiki/icm-defaults-budgets.md" || O3_BAD="$O3_BAD wiki-table"
if [ -z "$O3_BAD" ]; then
    t_pass "the newest budgets raw reading and its article match icm.defaults.json"
else
    t_fail "the newest budgets raw reading and its article match icm.defaults.json" "stale:$O3_BAD"
fi
# and spec/budgets.md's table restates nothing the defaults do not say
O3_SPEC=""
for k in IDENTITY.md CONTEXT.root.md CONTEXT.stage.md CONTEXT.folder.md rulebook.md wiki_article.md; do
    t=$(icm_json_num "$ROOT/icm.defaults.json" "budgets.$k.target_chars" 0)
    c=$(icm_json_num "$ROOT/icm.defaults.json" "budgets.$k.ceiling_chars" 0)
    grep -E -q -- "^\| \`$k\` \|.*\| $t \| $c \|" "$ROOT/spec/budgets.md" || O3_SPEC="$O3_SPEC $k"
done
if [ -z "$O3_SPEC" ]; then
    t_pass "every row of the table in spec/budgets.md equals icm.defaults.json"
else
    t_fail "every row of the table in spec/budgets.md equals icm.defaults.json" "drifted:$O3_SPEC"
fi

# ------------------------------------------------ S00 no eval of config --

printf '\n%s\n' '-- S00: no config value reaches eval or find syntax --'
# A workspace icm.defaults.json is committed data that anyone can hand you.
# Each payload is one excluded_globs entry. The third ran code through the
# old eval walker. Every one must now be refused at load, before any walk.
S00_P="$WORK/s00 payloads"
cat > "$S00_P" <<'S00_EOF'
x' -o -exec touch PWNED ; -o -name 'y
$(touch PWNED)
x'$(touch${IFS}PWNED)'y
S00_EOF

# s00_defaults <workspace> <key> <value...>: the toolkit defaults with more
# entries at the head of a list key. No payload holds a quote. awk -v turns
# a doubled backslash into one, so a payload can carry a JSON escape.
s00_defaults() {
    _s0_w="$1"
    _s0_k="$2"
    shift 2
    awk -v k="\"$_s0_k\": [" -v g="$1" '
        index($0, k) { print; printf "    \"%s\",\n", g; next }
        { print }
    ' "$ROOT/icm.defaults.json" > "$_s0_w/icm.defaults.json"
    shift
    for _s0_g in "$@"; do
        awk -v k="\"$_s0_k\": [" -v g="$_s0_g" '
            index($0, k) { print; printf "    \"%s\",\n", g; next }
            { print }
        ' "$_s0_w/icm.defaults.json" > "$WORK/s00 defaults"
        mv "$WORK/s00 defaults" "$_s0_w/icm.defaults.json"
    done
}

# s00_run <dir> <command...>: run from inside a fixture, so a payload that
# does fire lands where the assertion looks.
s00_run() {
    _s0_d="$1"
    shift
    OUT=$( cd "$_s0_d" && "$@" 2>&1 )
    RC=$?
}

S00_N=0
for S00_I in 1 2 3; do
    S00_G=$(sed -n "${S00_I}p" "$S00_P")
    S00_X=$(fixture "s00 payload $S00_I")
    run "$SCRIPTS/icm-plan.sh" --quiet "$S00_X"
    run "$SCRIPTS/icm-apply.sh" --no-check "$S00_X"
    s00_defaults "$S00_X" excluded_globs "$S00_G"
    s00_run "$S00_X" "$SCRIPTS/icm-check.sh" "$S00_X"
    assert_rc "payload $S00_I: icm-check.sh refuses the defaults, exit 2" 2
    assert_out "payload $S00_I: icm-check.sh names the key" "key excluded_globs"
    s00_run "$S00_X" "$SCRIPTS/icm-plan.sh" --quiet "$S00_X"
    assert_rc "payload $S00_I: icm-plan.sh refuses the defaults, exit 2" 2
    assert_out "payload $S00_I: icm-plan.sh names the key" "key excluded_globs"
    s00_run "$S00_X" "$SCRIPTS/icm-loop.sh" --index --today 2026-10-24 "$S00_X"
    assert_rc "payload $S00_I: icm-loop.sh --index refuses the defaults, exit 2" 2
    assert_out "payload $S00_I: icm-loop.sh --index names the key" "key excluded_globs"
    s00_run "$S00_X" "$SCRIPTS/icm-apply.sh" --no-check "$S00_X"
    S00_A=$RC
    s00_run "$S00_X" "$SCRIPTS/icm-rollback.sh" "$S00_X"
    if [ "$S00_A" -eq 2 ] && [ "$RC" -eq 2 ]; then
        t_pass "payload $S00_I: apply and rollback refuse the same defaults"
    else
        t_fail "payload $S00_I: apply and rollback refuse the same defaults" "apply $S00_A, rollback $RC"
    fi
    if [ -e "$S00_X/PWNED" ] || [ -e "$ROOT/PWNED" ]; then
        S00_N=$((S00_N + 1))
    fi
done
if [ "$S00_N" -eq 0 ]; then
    t_pass "no payload created a PWNED file"
else
    t_fail "no payload created a PWNED file" "$S00_N payload(s) ran code"
fi

S00_W=$(fixture "s00 never write")
run "$SCRIPTS/icm-plan.sh" --quiet "$S00_W"
run "$SCRIPTS/icm-apply.sh" --no-check "$S00_W"
s00_defaults "$S00_W" never_write '$(touch PWNED)'
s00_run "$S00_W" "$SCRIPTS/icm-check.sh" "$S00_W"
assert_rc "a never_write entry outside the glob alphabet is refused, exit 2" 2
assert_out "the refusal names never_write" "key never_write"
assert_nofile "the never_write payload never ran" "$S00_W/PWNED"

# A value split by an escaped newline is refused whole, not cut short.
s00_defaults "$S00_W" excluded_globs 'ok\\n$(touch PWNED)'
s00_run "$S00_W" "$SCRIPTS/icm-check.sh" "$S00_W"
assert_rc "an entry carrying a newline is refused, exit 2" 2
assert_out "the newline refusal names the key" "key excluded_globs"

# The walk still honours a wildcard glob, and a glob spelled like a find
# primary is only ever a name.
S00_OK=$(fixture "s00 safe globs")
run "$SCRIPTS/icm-plan.sh" --quiet "$S00_OK"
run "$SCRIPTS/icm-apply.sh" --no-check "$S00_OK"
mkdir -p "$S00_OK/drafts old"
printf 'See [gone](nope.md).\n' > "$S00_OK/drafts old/x.md"
s00_defaults "$S00_OK" excluded_globs 'drafts*'
s00_run "$S00_OK" "$SCRIPTS/icm-check.sh" --links "$S00_OK"
assert_rc "a wildcard entry still prunes its folder from the walk" 0
assert_not_out "the pruned folder is never read" "drafts old"
s00_defaults "$S00_OK" excluded_globs '-delete'
snapshot "$S00_OK" > "$WORK/s00 before"
s00_run "$S00_OK" "$SCRIPTS/icm-check.sh" --links "$S00_OK"
snapshot "$S00_OK" > "$WORK/s00 after"
assert_same "an entry spelled -delete is a name, never a find action" "$WORK/s00 before" "$WORK/s00 after"
assert_out "the walk under an entry spelled -delete still finds the dead link" "nope.md"

# The target's own name is never tested against an entry. A workspace in a
# folder called build is walked, not pruned whole and reported clean.
S00_B=$(fixture "s00 root/build")
run "$SCRIPTS/icm-plan.sh" --quiet "$S00_B"
run "$SCRIPTS/icm-apply.sh" --no-check "$S00_B"
printf 'See [gone](nope.md).\n' > "$S00_B/notes.md"
run "$SCRIPTS/icm-check.sh" --links "$S00_B"
assert_rc "a target named like an excluded entry is still walked" 1
assert_out "its dead link is found" "does not exist: nope.md"
mkdir -p "$S00_B/.hidden"
printf 'See [gone](hidden-gone.md).\n' > "$S00_B/.hidden/y.md"
s00_defaults "$S00_B" excluded_globs '.*'
run "$SCRIPTS/icm-check.sh" --links "$S00_B"
assert_out "an entry .* prunes dot folders but never the root" "does not exist: nope.md"
assert_not_out "the dot folder under an entry .* is never read" "hidden-gone.md"

# An entry is a pattern, never a word list for the shell. Run from a folder
# whose names match the entries, so a reader that lets the shell expand an
# entry against its own cwd would keep the folders the walk prunes.
S00_C=$(fixture "s00 cwd")
mkdir -p "$S00_C/drafts-x"
S00_D=$(fixture "s00 survey")
mkdir -p "$S00_D/.hidden" "$S00_D/drafts old"
printf 'x\n' > "$S00_D/.hidden/a.md"
printf 'y\n' > "$S00_D/drafts old/b.md"
s00_defaults "$S00_D" excluded_globs '.*' 'drafts*'
s00_run "$S00_C" "$SCRIPTS/icm-plan.sh" "$S00_D"
assert_not_out "the plan survey honours an entry .* from any cwd" ".hidden/"
assert_not_out "the plan survey honours an entry drafts* from any cwd" "drafts old/"

# A never_write entry is a pattern on each path component, as the spec says,
# so a wildcard entry refuses its match from any cwd.
S00_V=$(fixture "s00 never write glob")
s00_defaults "$S00_V" never_write 'IDENT?TY.md' '_l*'
s00_run "$S00_V" "$SCRIPTS/icm-plan.sh" "$S00_V"
assert_out "a never_write entry IDENT?TY.md refuses IDENTITY.md" \
    "never_write glob in icm.defaults.json (IDENT?TY.md)"
assert_out "a never_write entry _l* refuses the _log folder" \
    "never_write glob in icm.defaults.json (_l*)"
assert_not_out "nothing under a wildcard never_write entry is created" "ledger and proposals, absent"
if grep -n -E '(^|[^A-Za-z_])eval([^A-Za-z_]|$)' "$SCRIPTS"/*.sh | grep -v '^[^:]*:[0-9]*: *#' | grep -q .; then
    t_fail "no script under scripts/ calls eval" "$(grep -n 'eval' "$SCRIPTS"/*.sh)"
else
    t_pass "no script under scripts/ calls eval"
fi

printf '\n%s\n' '-- S01: CI on three userlands, LF line endings --'
# The gates in CONTEXT.md Session Start ran by hand on one machine. CI runs
# them on every push and pull request under dash, the macOS BSD userland and
# busybox applets first on PATH. These asserts read the workflow as text, so
# they hold offline; the CI run itself is the proof it goes green.
S01_CI="$ROOT/.github/workflows/ci.yml"
assert_file "the CI workflow exists" "$S01_CI"

# s01_has <label> <file> <line>: the file holds the line, whole.
s01_has() {
    if [ -f "$2" ] && grep -q -x -F -- "$3" "$2"; then
        t_pass "$1"
    else
        t_fail "$1" "$2 has no line: $3"
    fi
}

# s01_says <label> <text>: the workflow holds the text somewhere.
s01_says() {
    if [ -f "$S01_CI" ] && grep -q -F -- "$2" "$S01_CI"; then
        t_pass "$1"
    else
        t_fail "$1" "$S01_CI does not contain: $2"
    fi
}

s01_has "CI runs on every push" "$S01_CI" "  push:"
s01_has "CI runs on every pull request" "$S01_CI" "  pull_request:"
s01_has "the CI token is read only" "$S01_CI" "  contents: read"
s01_says "the ubuntu job runs dash as sh" "name: ubuntu (dash)"
s01_says "the ubuntu job runs on ubuntu" "os: ubuntu-latest"
s01_says "the macos job runs the BSD userland" "name: macos (BSD)"
s01_says "the macos job runs on macos" "os: macos-latest"
s01_says "the busybox job exists" "name: busybox"
s01_says "the busybox job links every applet" "busybox --list"
s01_says "the busybox job puts the applets first on PATH" "GITHUB_PATH"
s01_says "every job sweeps example shell bodies too" "find examples -type f"
s01_says "every job runs sh -n and dash -n where present" "for s in sh dash"
s01_says "every job runs the POSIX harness" "sh tests/run-tests.sh"
s01_says "every job runs the python tests when python3 exists" "python3 tests/test_check_evidence.py"
s01_says "every job runs the self check" "sh \"\$ICM_HOME/scripts/icm-check.sh\" ."
if [ -f "$S01_CI" ] && grep -q "$(printf '\t')" "$S01_CI"; then
    t_fail "the workflow holds no tab, YAML refuses one" "$(grep -n "$(printf '\t')" "$S01_CI")"
else
    t_pass "the workflow holds no tab, YAML refuses one"
fi

# A CRLF checkout feeds sh a carriage return on every line. LF everywhere,
# and the paper is binary, never converted.
s01_has ".gitattributes keeps every text file LF" "$ROOT/.gitattributes" "* text=auto eol=lf"
s01_has ".gitattributes keeps the PDF binary" "$ROOT/.gitattributes" "*.pdf binary"
if command -v git >/dev/null 2>&1 && git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1; then
    S01_E=$(git -C "$ROOT" check-attr eol -- scripts/icm_lib.sh 2>&1)
    case "$S01_E" in
        *"eol: lf") t_pass "git checks a script out with LF endings" ;;
        *) t_fail "git checks a script out with LF endings" "$S01_E" ;;
    esac
    S01_B=$(git -C "$ROOT" check-attr binary -- docs/paper/Interpretable-Context-Methodology.pdf 2>&1)
    case "$S01_B" in
        *"binary: set") t_pass "git treats the paper as binary" ;;
        *) t_fail "git treats the paper as binary" "$S01_B" ;;
    esac
else
    printf 'note no git here, the attribute read back was skipped\n'
fi

printf '\n%s\n' '-- S02: defaults merge, the toolkit under the workspace --'
# The toolkit's icm.defaults.json loads first and a workspace's own file
# overlays it key by key. Before S02 the workspace file replaced the toolkit's
# whole, so a workspace written at 1.0.0 never saw a key the toolkit added
# later. The file below is the 1.0.0 icm.defaults.json, verbatim.
S02_OLD="$WORK/s02 defaults 1.0.0.json"
cat > "$S02_OLD" <<'S02_EOF'
{
  "toolkit": "Momentrix ICM KAP Toolkit",
  "slug": "momentrix-icm-kap-toolkit",
  "version": "1.0.0",
  "budgets": {
    "IDENTITY.md":        { "target_chars": 3200, "ceiling_chars": 6000 },
    "CONTEXT.root.md":    { "target_chars": 3200, "ceiling_chars": 8000 },
    "CONTEXT.stage.md":   { "target_chars": 1200, "ceiling_chars": 2000, "ceiling_lines": 80 },
    "CONTEXT.folder.md":  { "target_chars": 1200, "ceiling_chars": 2000 },
    "rulebook.md":        { "target_chars": 2000, "ceiling_chars": 4000 },
    "wiki_article.md":    { "target_chars": 8000, "ceiling_chars": 16000 }
  },
  "loading_budget": {
    "note": "Chars, not tokens. 4 chars ~= 1 token. Layers 0+1+2+3 are the fixed cost.",
    "layer0_identity": 3200,
    "layer1_context": 3200,
    "layer2_stage": 1200,
    "layer3_rulebooks": 4000,
    "fixed_total": 11600,
    "layer4_varies": true
  },
  "excluded_globs": [
    ".git", ".github", ".claude", ".icm",
    "node_modules", "venv", ".venv", "__pycache__", ".pytest_cache",
    "dist", "build", "out", ".next", ".nuxt", ".cache",
    "vendor", "target", ".terraform", "coverage", ".DS_Store"
  ],
  "never_write": [
    ".git", "node_modules", "venv", ".venv", "__pycache__",
    "dist", "build", ".next", ".claude"
  ],
  "asset_extensions": [
    "png", "jpg", "jpeg", "gif", "svg", "webp", "ico", "bmp", "tif", "tiff",
    "mp3", "wav", "m4a", "mp4", "mov", "avi", "webm",
    "zip", "gz", "tgz", "bz2", "7z", "rar",
    "ttf", "otf", "woff", "woff2", "eot",
    "psd", "ai", "sketch", "fig", "dmg", "iso", "bin", "exe"
  ],
  "required_sections": {
    "IDENTITY.md":     ["## Workspace Map", "## Rules"],
    "CONTEXT.root.md": ["## Routing", "## Session Start", "## Rule Books"],
    "CONTEXT.stage.md":["## Purpose", "## Inputs", "## Process", "## Outputs", "## Routing"],
    "_config/conventions.md":     ["## Quick Reference", "## One Home Per Fact", "## When a rule is wrong"],
    "_config/glossary.md":        ["## Workspace Vocabulary", "## Domain Terms", "## When a rule is wrong"],
    "_config/voice.md":           ["## Voice", "## Honesty", "## Hard Constraints", "## When a rule is wrong"],
    "_config/style.md":           ["## Quick Reference", "## Structure", "## Code Fences", "## When a rule is wrong"],
    "_config/grounding.md":       ["## The invariant", "## The rules", "## Article shape", "## What enforces this", "## When a rule is wrong"],
    "wiki/index.md":              ["## How a row gets here", "## Article shape"],
    "wiki/log.md":                ["## Format", "## Entries"],
    "_log/LOOP-LEDGER.md":        ["## Task lines", "## Call lines", "## Weekly review"],
    "_log/FORGE-PROPOSALS.md":    ["## Proposals", "## Authority"]
  },
  "frontmatter": {
    "required_keys": ["name", "description"],
    "banned_keys": ["user_invocable", "allowed_tools"],
    "name_must_equal_dirname": true
  },
  "log": {
    "ledger": "_log/LOOP-LEDGER.md",
    "runlog": "_log/LOOP-RUNLOG-<task>.md",
    "wiki_log": "wiki/log.md",
    "forge_proposals": "_log/FORGE-PROPOSALS.md"
  }
}
S02_EOF

# s02_list <toolkit root> <workspace> <key>: the merged value or list on one
# line, read in a subshell with its own work dir, so the harness cache is
# never touched. Stderr is dropped; s02_load keeps it.
s02_list() {
    (
        ICM_HOME="$1"
        ICM_TMPDIR="$WORK/s02 tmp"
        ICM_JSON_SRC=""
        rm -rf "$ICM_TMPDIR"
        mkdir -p "$ICM_TMPDIR"
        if icm_json_get "$2/icm.defaults.json" "$3" > "$ICM_TMPDIR/one" 2>/dev/null; then
            tr '\n' ' ' < "$ICM_TMPDIR/one"
        else
            icm_json_list "$2/icm.defaults.json" "$3" 2>/dev/null | tr '\n' ' '
        fi
    )
}

# s02_load <toolkit root> <workspace>: every line a load prints, into OUT.
s02_load() {
    OUT=$(
        ICM_HOME="$1"
        ICM_TMPDIR="$WORK/s02 tmp"
        ICM_JSON_SRC=""
        rm -rf "$ICM_TMPDIR"
        mkdir -p "$ICM_TMPDIR"
        icm_json_load "$2/icm.defaults.json" 2>&1
    )
    RC=$?
}

# A workspace at 1.0.0 runs every mode of every script: exit 0 or 1 (a finding
# or a decision waiting), never 2 (refused) and never 3 (aborted).
S02_A=$(fixture "s02 old workspace")
run "$SCRIPTS/icm-plan.sh" --quiet "$S02_A"
run "$SCRIPTS/icm-apply.sh" --no-check "$S02_A"
cp "$S02_OLD" "$S02_A/icm.defaults.json"
s02_mode() {
    _s2_s="$1"
    shift
    run "$SCRIPTS/$_s2_s" "$@" "$S02_A"
    if [ "$RC" -le 1 ]; then
        t_pass "a 1.0.0 workspace defaults file runs $_s2_s $*"
    else
        t_fail "a 1.0.0 workspace defaults file runs $_s2_s $*" "exit $RC
$OUT"
    fi
}
s02_mode icm-check.sh
s02_mode icm-check.sh --self
s02_mode icm-plan.sh
s02_mode icm-plan.sh --quiet --archetype full
s02_mode icm-apply.sh --dry-run
s02_mode icm-apply.sh --no-check
s02_mode icm-rollback.sh --list
s02_mode icm-rollback.sh
s02_mode icm-loop.sh --index --today 2026-10-24
s02_mode icm-loop.sh --starve --today 2026-10-24
s02_mode icm-loop.sh --block

# The keys 1.0.0 never had come from the toolkit, read through the workspace
# file. The 1.0.0 lists replace the toolkit lists whole.
assert_eq "a key 1.0.0 lacks comes from the toolkit: log.skill_index" \
    "$(s02_list "$ROOT" "$S02_A" log.skill_index)" "$(icm_json_get "$ROOT/icm.defaults.json" log.skill_index) "
assert_eq "a key 1.0.0 lacks comes from the toolkit: loop.starve_days" \
    "$(s02_list "$ROOT" "$S02_A" loop.starve_days)" "$(icm_json_get "$ROOT/icm.defaults.json" loop.starve_days) "
assert_eq "a 1.0.0 list replaces the toolkit list whole" \
    "$(s02_list "$ROOT" "$S02_A" required_sections.CONTEXT.root.md)" "## Routing ## Session Start ## Rule Books "
assert_eq "a 1.0.0 number overrides the toolkit number" \
    "$(s02_list "$ROOT" "$S02_A" budgets.CONTEXT.root.md.target_chars)" "3200 "

# A stub toolkit makes the toolkit layer visible through a real script. It is
# this toolkit's scripts beside its own defaults with a different index path
# and a different version.
S02_TK="$WORK/s02 toolkit"
rm -rf "$S02_TK"
mkdir -p "$S02_TK/scripts"
cp "$SCRIPTS"/*.sh "$S02_TK/scripts/"
sed -e 's|"_log/SKILL-INDEX.md"|"_log/STUB-INDEX.md"|' \
    -e 's|"version": "[^"]*"|"version": "9.9.9-stub"|' \
    "$ROOT/icm.defaults.json" > "$S02_TK/icm.defaults.json"
run "$S02_TK/scripts/icm-loop.sh" --index --today 2026-10-24 "$S02_A"
assert_file "the loop writes the index where the toolkit's newer key says" "$S02_A/_log/STUB-INDEX.md"
run "$S02_TK/scripts/icm-check.sh" --self "$S02_A"
assert_out "the version is the toolkit's, never a workspace copy's" "9.9.9-stub"
assert_not_out "a workspace copy of the toolkit's own keys is dropped without a warn" "warn key version"

# A workspace list replaces the toolkit list whole, empty included.
S02_L=$(fixture "s02 list replace")
run "$SCRIPTS/icm-plan.sh" --quiet "$S02_L"
run "$SCRIPTS/icm-apply.sh" --no-check "$S02_L"
mkdir -p "$S02_L/node_modules/pkg" "$S02_L/only-this"
printf 'See [gone](nm-gone.md).\n' > "$S02_L/node_modules/pkg/x.md"
printf 'See [gone](mine-gone.md).\n' > "$S02_L/only-this/y.md"
printf '{ "excluded_globs": ["only-this"], "asset_extensions": [] }\n' > "$S02_L/icm.defaults.json"
assert_eq "a workspace list replaces the toolkit list whole" \
    "$(s02_list "$ROOT" "$S02_L" excluded_globs)" "only-this "
assert_eq "an empty workspace list replaces the toolkit list too" \
    "$(s02_list "$ROOT" "$S02_L" asset_extensions)" ""
assert_eq "a list the workspace leaves out stays the toolkit's" \
    "$(s02_list "$ROOT" "$S02_L" never_write)" "$(icm_json_list "$ROOT/icm.defaults.json" never_write | tr '\n' ' ')"
run "$SCRIPTS/icm-check.sh" --links "$S02_L"
assert_out "the walk follows the workspace list: node_modules is read" "nm-gone.md"
assert_not_out "the walk follows the workspace list: its own entry prunes" "mine-gone.md"

# Protected keys. secrets and the archive lists are union only, warn_first is
# an intersection, share and who are per person. A second stub toolkit holds
# only stub protected keys, so these asserts stay exact when S04, S10 and S19
# add the real keys. Every workspace attempt to get round them is in one file.
S02_TP="$WORK/s02 toolkit protected"
rm -rf "$S02_TP"
mkdir -p "$S02_TP"
cat > "$S02_TP/icm.defaults.json" <<'S02_EOF'
{
  "toolkit": "stub toolkit",
  "version": "9.9.9-stub",
  "excluded_globs": [".git"],
  "never_write": [".git"],
  "secrets": { "patterns": ["AKIA", "BEGIN-KEY"] },
  "archive": { "immutable": ["raw"], "append_only": ["log.ledger"] },
  "checks": { "warn_first": ["stub.one", "stub.two"] }
}
S02_EOF
S02_P=$(fixture "s02 protected")
cat > "$S02_P/icm.defaults.json" <<'S02_EOF'
{
  "version": "0.0.1",
  "secrets": { "patterns": ["MINE", "AKIA"], "mode": "off" },
  "archive": { "immutable": [], "append_only": ["notes", "log.ledger"] },
  "checks": { "warn_first": ["stub.two", "stub.three"] },
  "share": { "dest": "shared-folder", "mode": "folder" },
  "who": "someone"
}
S02_EOF
assert_eq "a workspace adds a secrets pattern and removes none" \
    "$(s02_list "$S02_TP" "$S02_P" secrets.patterns)" "AKIA BEGIN-KEY MINE "
assert_eq "a workspace cannot empty archive.immutable" \
    "$(s02_list "$S02_TP" "$S02_P" archive.immutable)" "raw "
assert_eq "a workspace adds to archive.append_only and keeps the toolkit entry once" \
    "$(s02_list "$S02_TP" "$S02_P" archive.append_only)" "log.ledger notes "
assert_eq "a workspace may drop a warn_first id but never add one" \
    "$(s02_list "$S02_TP" "$S02_P" checks.warn_first)" "stub.two "
assert_eq "a workspace cannot change a scalar under secrets" \
    "$(s02_list "$S02_TP" "$S02_P" secrets.mode)" ""
assert_eq "a committed share.dest never reaches the merged defaults" \
    "$(s02_list "$S02_TP" "$S02_P" share.dest)" ""
assert_eq "a committed who never reaches the merged defaults" \
    "$(s02_list "$S02_TP" "$S02_P" who)" ""
assert_eq "a workspace version never replaces the toolkit's" \
    "$(s02_list "$S02_TP" "$S02_P" version)" "9.9.9-stub "
s02_load "$S02_TP" "$S02_P"
assert_rc "a protected-key attempt is a warn, never a refusal" 0
assert_out "a committed share.dest is ignored with a warn" "warn key share.dest in $S02_P/icm.defaults.json is ignored"
assert_out "a committed who is ignored with a warn" "warn key who in $S02_P/icm.defaults.json is ignored"
assert_out "a scalar under secrets is ignored with a warn" "warn key secrets.mode in $S02_P/icm.defaults.json is ignored"
assert_out "a warn_first id the toolkit enforces stays enforced, with a warn" "lists stub.three"
run "$SCRIPTS/icm-check.sh" --self "$S02_P"
assert_out "a real check run shows the share.dest warn" "warn key share.dest"
assert_rc "the check still runs under a committed share.dest" 0

# The real toolkit too: an id it never holds in warn_first is never added,
# whether or not the toolkit has a warn_first yet.
S02_W=$(fixture "s02 warn first")
printf '{ "checks": { "warn_first": ["stub.never-a-rule"] } }\n' > "$S02_W/icm.defaults.json"
case " $(s02_list "$ROOT" "$S02_W" checks.warn_first)" in
    *" stub.never-a-rule "*) t_fail "the real toolkit never takes a warn_first id from a workspace" "stub.never-a-rule was added" ;;
    *) t_pass "the real toolkit never takes a warn_first id from a workspace" ;;
esac
s02_load "$ROOT" "$S02_W"
assert_out "the ignored warn_first id is named" "lists stub.never-a-rule"

# never_write keeps .git and its kin out of every write, so a workspace may
# add an entry and never remove one.
S02_NW=$(fixture "s02 never write")
printf '{ "never_write": ["drafts"] }\n' > "$S02_NW/icm.defaults.json"
case " $(s02_list "$ROOT" "$S02_NW" never_write)" in
    *" .git "*" drafts "*|*" drafts "*" .git "*) t_pass "a workspace adds to never_write and keeps the toolkit's .git" ;;
    *) t_fail "a workspace adds to never_write and keeps the toolkit's .git" "got: $(s02_list "$ROOT" "$S02_NW" never_write)" ;;
esac

# An unreadable workspace file would flatten to nothing and leave the toolkit
# alone in charge, so it is a refusal. Root reads a mode 000 file anyway.
if [ "$AM_ROOT" -eq 0 ]; then
    S02_U=$(fixture "s02 unreadable")
    printf '{ "excluded_globs": [".git"] }\n' > "$S02_U/icm.defaults.json"
    chmod 000 "$S02_U/icm.defaults.json"
    run "$SCRIPTS/icm-check.sh" "$S02_U"
    assert_rc "an unreadable workspace icm.defaults.json is refused, exit 2" 2
    assert_out "the refusal names the file" "FAIL cannot read $S02_U/icm.defaults.json"
    chmod 644 "$S02_U/icm.defaults.json"
else
    printf 'note running as root, the unreadable defaults test was skipped\n'
fi

# So would a file that is not valid JSON, or it would merge as junk, and the
# self check would still say it parses. Each fault is a refusal naming the file.
S02_J=$(fixture "s02 not json")
s02_bad() {
    printf '%s' "$2" > "$S02_J/icm.defaults.json"
    run "$SCRIPTS/icm-check.sh" --self "$S02_J"
    assert_rc "$1 is refused, exit 2" 2
    assert_out "$1: the refusal names the file" "FAIL $S02_J/icm.defaults.json is not valid JSON"
}
s02_bad "a workspace icm.defaults.json holding not json" 'not json
'
s02_bad "an empty workspace icm.defaults.json" ''
s02_bad "a workspace icm.defaults.json cut off at a list" '{ "a": ['
s02_bad "a workspace icm.defaults.json with text after its last brace" '{ "a": 1 } junk'
s02_bad "a workspace icm.defaults.json missing a comma" '{ "a": 1 "b": 2 }'
s02_bad "a workspace icm.defaults.json with a trailing comma" '{ "a": [1,] }'
s02_bad "a workspace icm.defaults.json with a bare word for a value" '{ "a": yes }'
printf '{\n  "excluded_globs": [\n    ".git"\n    "node_modules"\n  ]\n}\n' > "$S02_J/icm.defaults.json"
run "$SCRIPTS/icm-plan.sh" --quiet "$S02_J"
assert_rc "the plan refuses a workspace icm.defaults.json that is not valid JSON" 2
assert_out "the refusal names the line of the first fault" "line 4: a string where a comma or a closing ] belongs"
assert_nofile "a refused plan wrote nothing" "$S02_J/.icm"
printf '{ "a": [true, false, null, -1, 2.5e3, 0], "b": {}, "c": [], "d": "x\\"y" }\n' > "$S02_J/icm.defaults.json"
s02_load "$ROOT" "$S02_J"
assert_rc "valid JSON of every value shape still loads" 0
assert_eq "every value shape flattens as before" \
    "$(s02_list "$ROOT" "$S02_J" a) $(s02_list "$ROOT" "$S02_J" d)" "true false null -1 2.5e3 0  x\"y "

# The toolkit file is held to the same rule, with or without a workspace file.
S02_TB="$WORK/s02 toolkit broken"
rm -rf "$S02_TB"
mkdir -p "$S02_TB/scripts"
cp "$SCRIPTS"/*.sh "$S02_TB/scripts/"
sed '$d' "$ROOT/icm.defaults.json" > "$S02_TB/icm.defaults.json"
run "$S02_TB/scripts/icm-check.sh" --self "$S02_J"
assert_rc "a toolkit icm.defaults.json that is cut off is refused under a workspace file, exit 2" 2
assert_out "the refusal names the toolkit file" "s02 toolkit broken/icm.defaults.json is not valid JSON (it ends inside an object or a list)"
S02_E=$(fixture "s02 no defaults")
run "$S02_TB/scripts/icm-check.sh" --self "$S02_E"
assert_rc "a toolkit icm.defaults.json that is cut off is refused alone, exit 2" 2
assert_out "the lone refusal names the toolkit file" "s02 toolkit broken/icm.defaults.json is not valid JSON"

# Lists are read one per line, never split or expanded by the shell (G3). An
# asset_extensions entry * once expanded against the cwd, so a file named txt
# there made a folder of .txt files read as assets.
S02_G=$(fixture "s02 asset glob")
mkdir -p "$S02_G/media" "$S02_G/cwd"
printf 'x\n' > "$S02_G/media/a.txt"
printf 'x\n' > "$S02_G/cwd/txt"
printf '{ "asset_extensions": ["*"] }\n' > "$S02_G/icm.defaults.json"
S02_R=$(
    cd "$S02_G/cwd" || exit 1
    ICM_TMPDIR="$WORK/s02 tmp"
    ICM_JSON_SRC=""
    rm -rf "$ICM_TMPDIR"
    mkdir -p "$ICM_TMPDIR"
    icm_init "$S02_G" 2>/dev/null
    if icm_asset_only "$S02_G/media"; then printf 'asset\n'; else printf 'not\n'; fi
)
assert_eq "an asset_extensions entry * is a word, never a glob on the cwd" "$S02_R" "not"

# The four key lists in scripts/icm_lib.sh are the leash. CLI-CONTRACT 3.0
# names every key in them, so the two never drift.
S02_B=$(awk '/Defaults merge\./ { on = 1; print; next } on && /^(- |$|#)/ { exit } on' "$ROOT/spec/CLI-CONTRACT.md")
if [ -n "$S02_B" ] && [ -n "$ICM_OWN_KEYS" ] && [ -n "$ICM_UNION_KEYS" ] \
    && [ -n "$ICM_INTERSECT_KEYS" ] && [ -n "$ICM_PERSON_KEYS" ]; then
    S02_MISS=""
    for S02_K in $ICM_OWN_KEYS $ICM_UNION_KEYS $ICM_INTERSECT_KEYS $ICM_PERSON_KEYS; do
        printf '%s\n' "$S02_B" | grep -q -F -- "\`$S02_K\`" || S02_MISS="$S02_MISS $S02_K"
    done
    assert_eq "CLI-CONTRACT 3.0 names every protected defaults key" "$S02_MISS" ""
else
    t_fail "CLI-CONTRACT 3.0 names every protected defaults key" "no Defaults merge bullet, or a key list in icm_lib.sh is empty"
fi

# ------------------------------------------------------ Orchestra delegation --

printf '\n%s\n' '-- orchestra standalone contract --'
ORCH_OUT="$WORK/orchestra-tests.out"
if [ "$VERBOSE" -eq 1 ]; then
    ICM_ROOT="$ROOT" sh "$ROOT/tests/orchestra-tests.sh" -v > "$ORCH_OUT" 2>&1
else
    ICM_ROOT="$ROOT" sh "$ROOT/tests/orchestra-tests.sh" > "$ORCH_OUT" 2>&1
fi
ORCH_RC=$?
cat "$ORCH_OUT"
if [ "$ORCH_RC" -eq 0 ]; then
    t_pass "the standalone Orchestra contract suite passes"
else
    t_fail "the standalone Orchestra contract suite passes" "exit $ORCH_RC; full child output is relayed above"
fi

# ----------------------------------------------------------- launchd extras --

# Optional suites dropped in as tests/*-extra.sh. Missing files are skipped
# so later PRs can add a suite without editing this hook.
for _EX in "$ROOT/tests/"*-extra.sh; do
    [ -f "$_EX" ] || continue
    # shellcheck disable=SC1090
    . "$_EX"
done
printf '\n%s\n' '-- S02c: path keys are confined to the workspace --'
# icm-loop.sh writes "$TARGET/$INDEX" with INDEX read from log.skill_index,
# and reads "$TARGET/$LEDGER" with LEDGER read from log.ledger. Before S02c a
# committed workspace icm.defaults.json could point either one outside the
# target. Each workspace sits alone in a box, so a write that escapes it lands
# beside it, where the assertion looks.
S02C_TMPX=0
if [ -e /tmp/x.md ]; then
    S02C_TMPX=1
fi
S02C_N=0
for S02C_V in '../outside.md' '/tmp/x.md' 'a/../../x.md'; do
    S02C_N=$((S02C_N + 1))
    S02C_BOX="$WORK/s02c box $S02C_N"
    rm -rf "$S02C_BOX"
    mkdir -p "$S02C_BOX/ws"
    S02C_X="$S02C_BOX/ws"
    run "$SCRIPTS/icm-plan.sh" --quiet "$S02C_X"
    run "$SCRIPTS/icm-apply.sh" --no-check "$S02C_X"
    printf '{ "log": { "skill_index": "%s" } }\n' "$S02C_V" > "$S02C_X/icm.defaults.json"
    run "$SCRIPTS/icm-loop.sh" --index --today 2026-10-24 "$S02C_X"
    assert_rc "log.skill_index $S02C_V: icm-loop.sh --index refuses, exit 2" 2
    assert_out "log.skill_index $S02C_V: icm-loop.sh names the key" "key log.skill_index"
    run "$SCRIPTS/icm-check.sh" "$S02C_X"
    assert_rc "log.skill_index $S02C_V: icm-check.sh refuses, exit 2" 2
    assert_out "log.skill_index $S02C_V: icm-check.sh names the key" "key log.skill_index"
    run "$SCRIPTS/icm-plan.sh" --quiet "$S02C_X"
    assert_rc "log.skill_index $S02C_V: icm-plan.sh refuses, exit 2" 2
    assert_out "log.skill_index $S02C_V: icm-plan.sh names the key" "key log.skill_index"
    run "$SCRIPTS/icm-apply.sh" --no-check "$S02C_X"
    S02C_A=$RC
    run "$SCRIPTS/icm-rollback.sh" "$S02C_X"
    if [ "$S02C_A" -eq 2 ] && [ "$RC" -eq 2 ]; then
        t_pass "log.skill_index $S02C_V: apply and rollback refuse it too"
    else
        t_fail "log.skill_index $S02C_V: apply and rollback refuse it too" "apply $S02C_A, rollback $RC"
    fi
    assert_eq "log.skill_index $S02C_V: no file appears outside the workspace" "$(ls -A "$S02C_BOX")" "ws"
done
if [ "$S02C_TMPX" -eq 0 ]; then
    assert_nofile "log.skill_index /tmp/x.md: nothing lands at /tmp/x.md" /tmp/x.md
else
    printf 'note /tmp/x.md was there before the run, its absence was not checked\n'
fi

# A read escapes the same way: the loop counted whatever ledger the key named.
S02C_R="$WORK/s02c box read"
rm -rf "$S02C_R"
mkdir -p "$S02C_R/ws"
run "$SCRIPTS/icm-plan.sh" --quiet "$S02C_R/ws"
run "$SCRIPTS/icm-apply.sh" --no-check "$S02C_R/ws"
cp "$S02C_R/ws/_log/LOOP-LEDGER.md" "$S02C_R/ledger.md"
printf '{ "log": { "ledger": "../ledger.md" } }\n' > "$S02C_R/ws/icm.defaults.json"
run "$SCRIPTS/icm-loop.sh" --starve --today 2026-10-24 "$S02C_R/ws"
assert_rc "log.ledger ../ledger.md: icm-loop.sh --starve refuses the read, exit 2" 2
assert_out "log.ledger ../ledger.md: the refusal names the key" "key log.ledger"

# Every key under log is a path key, a new one included, and so is each entry
# of a list there. The refusal names the key and says why.
S02C_K=$(fixture "s02c keys")
s02c_bad() {
    printf '%s\n' "$3" > "$S02C_K/icm.defaults.json"
    s02_load "$ROOT" "$S02C_K"
    assert_rc "$1 is refused at load, exit 2" 2
    assert_out "$1: the refusal names the key" "FAIL key $2 in $S02C_K/icm.defaults.json"
}
s02c_bad "a path key starting with -" log.skill_index '{ "log": { "skill_index": "-rf.md" } }'
s02c_bad "a path key holding a newline" log.skill_index '{ "log": { "skill_index": "ok.md\n../x.md" } }'
s02c_bad "a path key holding a space" log.skill_index '{ "log": { "skill_index": "_log/SKILL INDEX.md" } }'
s02c_bad "an empty path key" log.ledger '{ "log": { "ledger": "" } }'
s02c_bad "a path key with < > outside the <task> placeholder" log.runlog '{ "log": { "runlog": "_log/<x>.md" } }'
s02c_bad "a path key with a .. part at its end" log.wiki_log '{ "log": { "wiki_log": "wiki/.." } }'
assert_out "the refusal says why: a .. part" "it holds a .. part"
s02c_bad "a new key under log" log.newer '{ "log": { "newer": "../x.md" } }'
s02c_bad "an entry of a list under log" log.many.1 '{ "log": { "many": ["ok.md", "../x.md"] } }'
s02c_bad "a path key reaching a home folder" log.ledger '{ "log": { "ledger": "~/x.md" } }'

# The documented placeholder and a deeper relative path still load, and the
# loop writes the index where a confined key says.
printf '{ "log": { "runlog": "_log/runs/RUN-<task>.md", "skill_index": "_log/deep/IDX.md" } }\n' > "$S02C_K/icm.defaults.json"
s02_load "$ROOT" "$S02C_K"
assert_rc "a relative path key with the <task> placeholder loads" 0
assert_eq "the placeholder value reads back whole" "$(s02_list "$ROOT" "$S02C_K" log.runlog)" "_log/runs/RUN-<task>.md "
S02C_G=$(fixture "s02c good")
run "$SCRIPTS/icm-plan.sh" --quiet "$S02C_G"
run "$SCRIPTS/icm-apply.sh" --no-check "$S02C_G"
printf '{ "log": { "skill_index": "_log/deep/IDX.md" } }\n' > "$S02C_G/icm.defaults.json"
run "$SCRIPTS/icm-loop.sh" --index --today 2026-10-24 "$S02C_G"
assert_file "a confined log.skill_index still takes the index where it says" "$S02C_G/_log/deep/IDX.md"

# The toolkit file is held to the same rule, and the refusal names it.
S02C_TK="$WORK/s02c toolkit"
rm -rf "$S02C_TK"
mkdir -p "$S02C_TK/scripts"
cp "$SCRIPTS"/*.sh "$S02C_TK/scripts/"
sed 's|"_log/SKILL-INDEX.md"|"../SKILL-INDEX.md"|' "$ROOT/icm.defaults.json" > "$S02C_TK/icm.defaults.json"
S02C_E=$(fixture "s02c no defaults")
run "$S02C_TK/scripts/icm-check.sh" --self "$S02C_E"
assert_rc "a toolkit path key outside the workspace is refused, exit 2" 2
# The toolkit file is named by its physical path: on macOS the temp folder
# sits under /var, a symlink to /private/var.
assert_out "the refusal names the toolkit file" "key log.skill_index in $(cd "$S02C_TK" && pwd -P)/icm.defaults.json"

# Load holds the text of a value. At use the tree under it is held too: a
# committed _log that is a symlink would carry the ledger read and the index
# write outside, and an index under .git would replace a hook and keep its
# mode. The loop refuses each, exit 2, naming the key.
S02C_S="$WORK/s02c box link"
rm -rf "$S02C_S"
mkdir -p "$S02C_S/ws"
run "$SCRIPTS/icm-plan.sh" --quiet "$S02C_S/ws"
run "$SCRIPTS/icm-apply.sh" --no-check "$S02C_S/ws"
mv "$S02C_S/ws/_log" "$S02C_S/elsewhere"
ln -s ../elsewhere "$S02C_S/ws/_log"
run "$SCRIPTS/icm-loop.sh" --index --today 2026-10-24 "$S02C_S/ws"
assert_rc "a symlinked _log is refused at use, exit 2" 2
assert_out "the symlink refusal names the key" "key log.ledger leads outside target"
assert_nofile "no index lands through the symlink" "$S02C_S/elsewhere/SKILL-INDEX.md"
rm -f "$S02C_S/ws/_log"
mv "$S02C_S/elsewhere" "$S02C_S/ws/_log"
mkdir -p "$S02C_S/out"
ln -s ../out "$S02C_S/ws/out"
printf '{ "log": { "skill_index": "out/IDX.md" } }\n' > "$S02C_S/ws/icm.defaults.json"
run "$SCRIPTS/icm-loop.sh" --index --today 2026-10-24 "$S02C_S/ws"
assert_rc "a path key through a symlinked folder is refused, exit 2" 2
assert_out "that refusal names the key" "key log.skill_index leads outside target"
assert_nofile "no index lands in the folder the symlink names" "$S02C_S/out/IDX.md"
mkdir -p "$S02C_S/ws/.git/hooks"
printf '#!/bin/sh\nexit 0\n' > "$S02C_S/ws/.git/hooks/pre-commit"
chmod 755 "$S02C_S/ws/.git/hooks/pre-commit"
cp "$S02C_S/ws/.git/hooks/pre-commit" "$WORK/s02c hook before"
printf '{ "log": { "skill_index": ".git/hooks/pre-commit" } }\n' > "$S02C_S/ws/icm.defaults.json"
run "$SCRIPTS/icm-loop.sh" --index --today 2026-10-24 "$S02C_S/ws"
assert_rc "an index path under never_write is refused, exit 2" 2
assert_out "that refusal names the key and the entry" "key log.skill_index points under the never_write entry .git"
assert_same "the hook is untouched" "$WORK/s02c hook before" "$S02C_S/ws/.git/hooks/pre-commit"
run "$SCRIPTS/icm-loop.sh" --starve --today 2026-10-24 "$S02C_S/ws"
assert_rc "--starve writes nothing, so a never_write index path does not stop it" 0
# On a case-insensitive filesystem, macOS's default, .GIT is .git, so the
# never_write match at use ignores case on both sides. The message names the
# entry as written.
for S02C_V in '.GIT/hooks/pre-commit' '.Git/hooks/pre-commit'; do
    printf '{ "log": { "skill_index": "%s" } }\n' "$S02C_V" > "$S02C_S/ws/icm.defaults.json"
    run "$SCRIPTS/icm-loop.sh" --index --today 2026-10-24 "$S02C_S/ws"
    assert_rc "log.skill_index $S02C_V is refused whatever its case, exit 2" 2
    assert_out "log.skill_index $S02C_V: the refusal names the entry .git" "key log.skill_index points under the never_write entry .git"
    assert_same "log.skill_index $S02C_V: the hook is untouched" "$WORK/s02c hook before" "$S02C_S/ws/.git/hooks/pre-commit"
done
printf '{ "never_write": ["Keep*"], "log": { "skill_index": "keepme/IDX.md" } }\n' > "$S02C_S/ws/icm.defaults.json"
run "$SCRIPTS/icm-loop.sh" --index --today 2026-10-24 "$S02C_S/ws"
assert_rc "a never_write entry with capitals refuses a lower case index path, exit 2" 2
assert_out "that refusal names the entry as written" "key log.skill_index points under the never_write entry Keep*"
assert_nofile "no index lands under that entry" "$S02C_S/ws/keepme/IDX.md"
# The last part of the path is held too. icm_atomic_write ends in mv -f, and
# mv onto a symlink to a folder lands the file inside that folder, so a
# committed link as the last part carried the index outside the workspace or
# under .git. A path key whose last part is a symlink is refused for a read
# and a write, and one that is a folder is refused for a write, exit 2.
rm -f "$S02C_S/ws/icm.defaults.json" "$S02C_S/ws/_log/SKILL-INDEX.md"
mkdir -p "$S02C_S/far"
printf '{ "log": { "skill_index": "out" } }\n' > "$S02C_S/ws/icm.defaults.json"
run "$SCRIPTS/icm-loop.sh" --index --today 2026-10-24 "$S02C_S/ws"
assert_rc "a path key whose last part is a symlink to a folder is refused, exit 2" 2
assert_out "that refusal names the key and the symlink" "key log.skill_index names a symlink"
assert_eq "nothing lands in the folder that last part names" "$(ls -A "$S02C_S/out")" ""
rm -f "$S02C_S/ws/icm.defaults.json"
ln -s ../../far "$S02C_S/ws/_log/SKILL-INDEX.md"
run "$SCRIPTS/icm-loop.sh" --index --today 2026-10-24 "$S02C_S/ws"
assert_rc "a committed _log/SKILL-INDEX.md that is a symlink is refused, exit 2" 2
assert_eq "nothing lands in the folder the default index links to" "$(ls -A "$S02C_S/far")" ""
rm -f "$S02C_S/ws/_log/SKILL-INDEX.md"
S02C_H=$(ls -A "$S02C_S/ws/.git/hooks")
ln -s .git/hooks "$S02C_S/ws/pc"
printf '{ "log": { "skill_index": "pc" } }\n' > "$S02C_S/ws/icm.defaults.json"
run "$SCRIPTS/icm-loop.sh" --index --today 2026-10-24 "$S02C_S/ws"
assert_rc "a last part linking to .git/hooks is refused, exit 2" 2
assert_eq "nothing new lands in .git/hooks" "$(ls -A "$S02C_S/ws/.git/hooks")" "$S02C_H"
rm -f "$S02C_S/ws/pc" "$S02C_S/ws/icm.defaults.json"
mkdir -p "$S02C_S/ws/adir"
printf '{ "log": { "skill_index": "adir" } }\n' > "$S02C_S/ws/icm.defaults.json"
run "$SCRIPTS/icm-loop.sh" --index --today 2026-10-24 "$S02C_S/ws"
assert_rc "a write path key that names a folder is refused, exit 2" 2
assert_out "that refusal names the key and the folder" "key log.skill_index names a folder"
assert_eq "nothing lands inside that folder" "$(ls -A "$S02C_S/ws/adir")" ""
rm -f "$S02C_S/ws/icm.defaults.json"
mv "$S02C_S/ws/_log/LOOP-LEDGER.md" "$S02C_S/far ledger.md"
ln -s "../../far ledger.md" "$S02C_S/ws/_log/LOOP-LEDGER.md"
run "$SCRIPTS/icm-loop.sh" --starve --today 2026-10-24 "$S02C_S/ws"
assert_rc "a ledger that is a symlink is refused before it is read, exit 2" 2
assert_out "that refusal names log.ledger" "key log.ledger names a symlink"
rm -f "$S02C_S/ws/_log/LOOP-LEDGER.md"
mv "$S02C_S/far ledger.md" "$S02C_S/ws/_log/LOOP-LEDGER.md"
run "$SCRIPTS/icm-loop.sh" --starve --today 2026-10-24 "$S02C_S/ws"
assert_rc "the real ledger back in place reads again" 0

# The path key list in scripts/icm_lib.sh and CLI-CONTRACT 3.0 never drift.
S02C_B=$(awk '/Path keys stay inside the workspace\./ { on = 1; print; next } on && /^(- |$|#)/ { exit } on' "$ROOT/spec/CLI-CONTRACT.md")
if [ -n "$S02C_B" ] && [ -n "${ICM_PATH_KEYS:-}" ]; then
    S02C_MISS=""
    for S02C_P in $ICM_PATH_KEYS; do
        printf '%s\n' "$S02C_B" | grep -q -F -- "\`$S02C_P" || S02C_MISS="$S02C_MISS $S02C_P"
    done
    assert_eq "CLI-CONTRACT 3.0 names every path key" "$S02C_MISS" ""
else
    t_fail "CLI-CONTRACT 3.0 names every path key" "no Path keys bullet, or ICM_PATH_KEYS in icm_lib.sh is empty"
fi

# ---------------------------------------------------------------- the tally --

# ------------------------------------------------- one front door (phase 0) --
# Any agent, on any harness, walks in one door and leaves a handoff. The
# install writes the pointers and STATE.md, the check fails an adapter that
# grew rules, warns on a stale handoff or a passed review_by, and the exit
# gate fails a branch that changed files and never closed.

printf '\n%s\n' '-- one front door --'

FD=$(fixture "front door")
run "$SCRIPTS/icm-plan.sh" --quiet "$FD"
run "$SCRIPTS/icm-apply.sh" "$FD"
for FD_A in AGENTS.md GEMINI.md .cursorrules .github/copilot-instructions.md; do
    assert_file "a fresh install writes the $FD_A adapter" "$FD/$FD_A"
    run grep -c 'Session Close' "$FD/$FD_A"
    assert_out "$FD_A points at the Session Close" "1"
done
assert_file "a fresh install writes STATE.md" "$FD/STATE.md"
assert_file "a fresh install writes the goal contract" "$FD/GOAL.md"
run grep -c '^| Irreversible \|^| Anchor breach \|^| Two strikes \|^| Target doubt \|^| Scope fork ' "$FD/GOAL.md"
assert_out "the goal contract lists the five calls to the owner" "5"
run grep -F "Call the owner only on a call it lists" "$FD/CONTEXT.md"
assert_rc "Session Start tells the agent to run to done and not stop to ask" 0
run "$SCRIPTS/icm-check.sh" --drift "$FD"
assert_out "a goal with no done line is said, not failed" "GOAL.md holds no done line yet"
printf '| 1 | the till balances every night | FLOOR | the till report |\n' > "$FD/goal.row"
awk -v f="$FD/goal.row" '{ print } /^\|---\|---\|---\|---\|$/ && done == 0 { while ((getline l < f) > 0) print l; done = 1 }' "$FD/GOAL.md" > "$FD/GOAL.tmp" && mv "$FD/GOAL.tmp" "$FD/GOAL.md"
rm -f "$FD/goal.row"
run "$SCRIPTS/icm-check.sh" --drift "$FD"
assert_out "a done line is counted" "GOAL.md holds 1 done line(s)"
sed 's/^## Calls$/## Phone/' "$FD/GOAL.md" > "$FD/GOAL.tmp" && mv "$FD/GOAL.tmp" "$FD/GOAL.bak" && cp "$FD/GOAL.md" "$FD/GOAL.keep" && mv "$FD/GOAL.bak" "$FD/GOAL.md"
run "$SCRIPTS/icm-check.sh" --drift "$FD"
assert_out "a goal with no Calls section fails" "GOAL.md is missing a required section: ## Calls"
mv "$FD/GOAL.keep" "$FD/GOAL.md"
run grep -c 'STATE.md' "$FD/CONTEXT.md"
assert_out "the installed CONTEXT.md names STATE.md at start and close" "2"
run "$SCRIPTS/icm-check.sh" "$FD"
assert_rc "a fresh install with adapters and STATE.md checks clean" 0
assert_out "a fresh install raises no warning" "warn 0   FAIL 0"

{ cat "$FD/AGENTS.md"; i=0; while [ "$i" -lt 12 ]; do printf 'Rule %s: always do the thing this adapter should never be telling you to do.\n' "$i"; i=$((i + 1)); done; } > "$FD/AGENTS.tmp"
mv "$FD/AGENTS.tmp" "$FD/AGENTS.md"
run "$SCRIPTS/icm-check.sh" --adapters "$FD"
assert_rc "an adapter that grew rules fails the check" 1
assert_out "the grown adapter is named with the ceiling" "adapter ceiling: it holds rules"

printf 'Read IDENTITY.md, then CONTEXT.md.\n' > "$FD/AGENTS.md"
run "$SCRIPTS/icm-check.sh" --adapters "$FD"
assert_rc "an adapter that skips the Session Close fails the check" 1
assert_out "the missing exit pointer is named" "AGENTS.md skips the Session Close pointer"

printf 'Read IDENTITY.md first, then CONTEXT.md. Before your last reply, run the Session Close in CONTEXT.md.\n' > "$FD/AGENTS.md"
run "$SCRIPTS/icm-check.sh" --adapters "$FD"
assert_rc "a two line pointer adapter passes" 0

printf '| 2026-03-02 | Use | icm-log | skills/icm-log/SKILL.md | a task | ok | 0 |\n' >> "$FD/_log/LOOP-LEDGER.md"
run "$SCRIPTS/icm-check.sh" --drift "$FD"
assert_rc "a stale handoff warns, it does not fail" 0
assert_out "a ledger line with no STATE date is called out" "STATE.md carries no Updated date"
sed 's/^- Updated: .*/- Updated: 2026-03-01/' "$FD/STATE.md" > "$FD/STATE.tmp" && mv "$FD/STATE.tmp" "$FD/STATE.md"
run "$SCRIPTS/icm-check.sh" --drift "$FD"
assert_out "a STATE.md older than the ledger is stale" "STATE.md was updated 2026-03-01, the ledger's newest line is 2026-03-02: the handoff is stale"
sed 's/^- Updated: .*/- Updated: 2026-03-02/' "$FD/STATE.md" > "$FD/STATE.tmp" && mv "$FD/STATE.tmp" "$FD/STATE.md"
run "$SCRIPTS/icm-check.sh" --drift "$FD"
assert_out "a STATE.md as new as the ledger is ok" "ok   STATE.md (2026-03-02) is as new as the ledger (2026-03-02)"
assert_out "an up to date handoff raises no warning" "warn 0   FAIL 0"

mkdir -p "$FD/notes"
printf -- '---\nname: old fact\nlast_verified: 2020-01-01\nreview_by: 2020-06-01\n---\n\nAn old fact.\n' > "$FD/notes/old fact.md"
printf -- '---\nname: live fact\nreview_by: 2999-01-01\n---\n\nA live fact.\n' > "$FD/notes/live.md"
run "$SCRIPTS/icm-check.sh" --drift "$FD"
assert_out "a file past its review_by date warns" "warn notes/old fact.md passed its review_by date (2020-06-01)"
assert_not_out "a file inside its review_by date does not warn" "notes/live.md passed"

if command -v git >/dev/null 2>&1; then
    EG=$(fixture "exit gate")
    (
        cd "$EG" || exit 1
        git init -q . && git config user.email t@example.invalid && git config user.name t
        git config commit.gpgsign false
        mkdir _log && printf '# LOOP LEDGER\n\n## Lines\n' > _log/LOOP-LEDGER.md
        printf 'one\n' > work.md
        git add -A && git commit -q -m base && git branch base
        printf 'two\n' >> work.md && git commit -q -am work
    ) >/dev/null 2>&1
    run "$SCRIPTS/icm-exit-gate.sh" base "$EG"
    assert_rc "the exit gate fails a change with no ledger line" 1
    assert_out "the unclosed change is named" "FAIL 1 file(s) changed since base and nothing was added"
    (
        cd "$EG" || exit 1
        printf '| 2026-03-02 | Use | x | y | z | ok | 0 |\n' >> _log/LOOP-LEDGER.md
        git commit -q -am close
    ) >/dev/null 2>&1
    run "$SCRIPTS/icm-exit-gate.sh" base "$EG"
    assert_rc "the exit gate passes once the ledger line is added" 0
    (
        cd "$EG" || exit 1
        git checkout -q -b closes base
        printf 'three\n' >> work.md
        mkdir -p _log/closes && printf '| 2026-03-03 | Use | x | y | z | ok | 0 |\n' > _log/closes/2026-03-03-bot-work.md
        git add -A && git commit -q -m both
    ) >/dev/null 2>&1
    run "$SCRIPTS/icm-exit-gate.sh" base "$EG"
    assert_rc "the exit gate accepts a close file in place of a ledger append" 0
    run "$SCRIPTS/icm-exit-gate.sh" closes "$EG"
    assert_rc "the exit gate passes when nothing changed" 0
    run "$SCRIPTS/icm-exit-gate.sh" no-such-ref "$EG"
    assert_rc "the exit gate exits 2 on a base ref that does not resolve" 2
else
    printf 'note no git here, the exit gate tests were skipped\n'
fi

# The routing graph is closed. A folder a Routing row sends an agent into
# holds a job card; a job card is routed to; a top-level folder nothing routes
# to warns, or fails when routes.unrouted_folder says fail.
RG=$(fixture "closed graph")
run "$SCRIPTS/icm-plan.sh" --quiet "$RG"
run "$SCRIPTS/icm-apply.sh" "$RG"
run "$SCRIPTS/icm-check.sh" --routes "$RG"
assert_rc "a fresh install has a closed routing graph" 0
assert_out "the closed graph is reported" "the routing graph is closed"

mkdir -p "$RG/invoicing" "$RG/quoting" "$RG/_scratch" "$RG/loose folder"
printf 'x\n' > "$RG/loose folder/note.md"
RG_ROW='| Send an invoice | `invoicing/` | - | NEXT |'
awk -v row="$RG_ROW" '{ print } /^\|---\|---\|---\|---\|$/ && done == 0 { print row; done = 1 }' "$RG/CONTEXT.md" > "$RG/CONTEXT.tmp" && mv "$RG/CONTEXT.tmp" "$RG/CONTEXT.md"
run "$SCRIPTS/icm-check.sh" --routes "$RG"
assert_rc "a routed folder with no job card fails" 1
assert_out "the cardless folder is named" "CONTEXT.md sends an agent into invoicing/, a folder with no job card"
assert_out "a top-level folder nothing routes to warns" "warn loose folder/ is on disk and no CONTEXT.md routes to it"
assert_not_out "a folder that starts with an underscore is plumbing" "_scratch"

printf '# invoicing\n\n## Purpose\n\nSend it.\n\n## Inputs\n\n- none\n\n## Process\n\n1. Send.\n\n## Outputs\n\n- an invoice\n\n## Routing\n\n| When | Go to |\n|---|---|\n| Not this | `../CONTEXT.md` |\n' > "$RG/invoicing/CONTEXT.md"
cp "$RG/invoicing/CONTEXT.md" "$RG/quoting/CONTEXT.md"
run "$SCRIPTS/icm-check.sh" --routes "$RG"
assert_rc "a job card nothing routes to fails" 1
assert_out "the unrouted job card is named" "quoting/CONTEXT.md is a job card nothing routes to"
assert_not_out "a routed job card is not called unrouted" "invoicing/CONTEXT.md is a job card nothing routes to"

RG_ROW='| Price a job | `quoting/CONTEXT.md` | - | NEXT |'
awk -v row="$RG_ROW" '{ print } /^\|---\|---\|---\|---\|$/ && done == 0 { print row; done = 1 }' "$RG/CONTEXT.md" > "$RG/CONTEXT.tmp" && mv "$RG/CONTEXT.tmp" "$RG/CONTEXT.md"
run "$SCRIPTS/icm-check.sh" --routes "$RG"
assert_rc "with both cards routed only the loose folder is left, a warning" 0
sed 's/"unrouted_folder": "warn"/"unrouted_folder": "fail"/' "$ROOT/icm.defaults.json" > "$RG/icm.defaults.json"
run "$SCRIPTS/icm-check.sh" --routes "$RG"
assert_rc "routes.unrouted_folder fail turns the loose folder into a failure" 1
assert_out "the loose folder is named as a failure" "FAIL loose folder/ is on disk and no CONTEXT.md routes to it"
rm -rf "$RG/loose folder"
run "$SCRIPTS/icm-check.sh" --routes "$RG"
assert_rc "with the loose folder gone the graph is closed again" 0

# Skill placement. Who uses a skill decides where it lives.
SP=$(fixture "skill placement")
run "$SCRIPTS/icm-plan.sh" --quiet "$SP"
run "$SCRIPTS/icm-apply.sh" "$SP"
sp_card() {
    # sp_card <dept> <extra routing row or empty>
    mkdir -p "$SP/$1"
    {
        printf '# %s\n\n## Purpose\n\nDo it.\n\n## Inputs\n\n- none\n\n## Process\n\n1. Work.\n\n## Outputs\n\n- a result\n\n## Routing\n\n| When | Go to |\n|---|---|\n| Not this | `../CONTEXT.md` |\n' "$1"
        [ -z "$2" ] || printf '%s\n' "$2"
    } > "$SP/$1/CONTEXT.md"
    SP_ROW=$(printf '| Work in %s | `%s/CONTEXT.md` | - | NEXT |' "$1" "$1")
    grep -q -F "$SP_ROW" "$SP/CONTEXT.md" || {
        awk -v row="$SP_ROW" '{ print } /^\|---\|---\|---\|---\|$/ && done == 0 { print row; done = 1 }' "$SP/CONTEXT.md" > "$SP/CONTEXT.tmp" && mv "$SP/CONTEXT.tmp" "$SP/CONTEXT.md"
    }
}
sp_skill() {
    mkdir -p "$SP/$1"
    printf -- '---\nname: %s\ndescription: "This skill should be used when the user asks to do the thing."\n---\n\nDo the thing.\n' "$(basename "$1")" > "$SP/$1/SKILL.md"
}
sp_card invoicing '| Send one | `skills/send-invoice/SKILL.md` |'
sp_card marketing ''
sp_skill invoicing/skills/send-invoice
run "$SCRIPTS/icm-check.sh" --routes "$SP"
assert_rc "a department skill listed on its own job card passes" 0
assert_out "skill placement is reported" "skill placement holds: 1 department skill(s)"

sp_skill invoicing/skills/chase-debt
run "$SCRIPTS/icm-check.sh" --routes "$SP"
assert_rc "a department skill no job card lists fails" 1
assert_out "the unlisted skill is named" "invoicing/skills/chase-debt is on disk and no job card in invoicing/ names it"
rm -rf "$SP/invoicing/skills/chase-debt"

sp_card marketing '| Bill a sponsor | `../invoicing/skills/send-invoice/SKILL.md` |'
run "$SCRIPTS/icm-check.sh" --routes "$SP"
assert_rc "a department using another department's skill fails" 1
assert_out "the borrowed skill is sent to the root" "marketing/CONTEXT.md uses invoicing/skills/send-invoice, a skill that belongs to invoicing/"

rm -rf "$SP/invoicing/skills"
sp_skill skills/send-invoice
sp_card invoicing '| Send one | `../skills/send-invoice/SKILL.md` |'
sp_card marketing '| Bill a sponsor | `../skills/send-invoice/SKILL.md` |'
run "$SCRIPTS/icm-check.sh" --routes "$SP"
assert_rc "a root skill two departments use passes" 0

sp_card marketing ''
run "$SCRIPTS/icm-check.sh" --routes "$SP"
assert_rc "a root skill only one department uses fails" 1
assert_out "the single user root skill is sent into the department" "skills/send-invoice is a root skill only invoicing/ uses"

sp_card marketing '| Bill a sponsor | `../skills/send-invoice/SKILL.md` |'
sp_skill marketing/skills/send-invoice
sp_card marketing '| Bill a sponsor | `../skills/send-invoice/SKILL.md` |
| Local copy | `skills/send-invoice/SKILL.md` |'
run "$SCRIPTS/icm-check.sh" --routes "$SP"
assert_rc "one skill name in two places fails" 1
assert_out "the duplicate name is listed with both places" "the skill name send-invoice exists in more than one place"

# The auto patch. The forge may change a skill with no approval, and only a
# skill. Every AP- patched line is fenced and undoable, a workspace can turn
# the grant off, and a miss after an auto patch gives the verdict revert.
AP=$(fixture "auto patch")
run "$SCRIPTS/icm-plan.sh" --quiet "$AP"
run "$SCRIPTS/icm-apply.sh" "$AP"
mkdir -p "$AP/skills/send-invoice" "$AP/_log/skill-versions"
printf -- '---\nname: send-invoice\ndescription: "This skill should be used when the user asks to send an invoice."\n---\n\nSend it.\n' > "$AP/skills/send-invoice/SKILL.md"
cp "$AP/_log/LOOP-LEDGER.md" "$WORK/ap.ledger"
printf '| 2026-03-02 | Patched | skills/send-invoice/SKILL.md | AP-2026-03-02-01 |\n' >> "$AP/_log/LOOP-LEDGER.md"
run "$SCRIPTS/icm-check.sh" --drift "$AP"
assert_rc "an auto patch with no saved version fails" 1
assert_out "the missing undo copy is named" "auto patch AP-2026-03-02-01 has no saved prior version"
printf 'old body\n' > "$AP/_log/skill-versions/AP-2026-03-02-01.prev"
run "$SCRIPTS/icm-check.sh" --drift "$AP"
assert_out "an auto patch on a skill with its undo copy passes" "all 1 auto patch(es) stayed inside the fence and can be undone"

printf '| 2026-03-02 | Patched | _config/voice.md | AP-2026-03-02-02 |\n' >> "$AP/_log/LOOP-LEDGER.md"
printf 'old\n' > "$AP/_log/skill-versions/AP-2026-03-02-02.prev"
run "$SCRIPTS/icm-check.sh" --drift "$AP"
assert_rc "an auto patch on a rule book fails" 1
assert_out "the rule book edit is named as outside the fence" "auto patch AP-2026-03-02-02 changed _config/voice.md, which is outside the fence"

cp "$WORK/ap.ledger" "$AP/_log/LOOP-LEDGER.md"
printf '| 2026-03-02 | Patched | skills/send-invoice/SKILL.md | AP-2026-03-02-01 |\n' >> "$AP/_log/LOOP-LEDGER.md"
sed 's/"enabled": true/"enabled": false/' "$ROOT/icm.defaults.json" > "$AP/icm.defaults.json"
run "$SCRIPTS/icm-check.sh" --drift "$AP"
assert_rc "an auto patch fails where the grant is turned off" 1
assert_out "the turned off grant is named" "forge.auto_patch.enabled is not true"
rm -f "$AP/icm.defaults.json"

run "$SCRIPTS/icm-loop.sh" --index --today 2026-03-05 "$AP"
run grep -c 'SKILL.md` .* revert |$' "$AP/_log/SKILL-INDEX.md"
assert_out "no index row carries the revert verdict yet" "0"
printf '| 2026-03-04 | Miss | 2 | skills/send-invoice/SKILL.md | the new wording sent the invoice to the wrong contact | none yet |\n' >> "$AP/_log/LOOP-LEDGER.md"
run "$SCRIPTS/icm-loop.sh" --index --today 2026-03-05 "$AP"
run grep -c 'SKILL.md` .* revert |$' "$AP/_log/SKILL-INDEX.md"
assert_out "a miss dated after an auto patch gives the verdict revert" "1"
printf '| 2026-03-05 | Patched | skills/send-invoice/SKILL.md | RV-2026-03-02-01 |\n' >> "$AP/_log/LOOP-LEDGER.md"
run "$SCRIPTS/icm-loop.sh" --index --today 2026-03-05 "$AP"
run grep -c 'SKILL.md` .* revert |$' "$AP/_log/SKILL-INDEX.md"
assert_out "the revert line clears the verdict" "0"

# --- the business interview: the answers decide the folders -------------------
# Nothing in the toolkit knows what a business does. A bakery does not quote and
# a builder does not bake; each gets the rows on its own answer sheet.
biz_build() {
    run "$SCRIPTS/icm-business.sh" "$1"
    assert_rc "$2: the answer sheet builds" 0
    run "$SCRIPTS/icm-plan.sh" --quiet "$1"
    run "$SCRIPTS/icm-apply.sh" "$1"
    assert_rc "$2: apply runs around the function folders" 0
    run "$SCRIPTS/icm-check.sh" "$1"
    assert_rc "$2: the full check exits clean" 0
    assert_out "$2: the full check has no FAIL" "FAIL 0"
    run "$SCRIPTS/icm-check.sh" --routes "$1"
    assert_out "$2: the routing graph is closed" "the routing graph is closed"
}

BK=$(fixture "the bakery")
cat > "$BK/BUSINESS.md" <<'BIZ_EOF'
# EXAMPLE Bakery - Business

## Functions

| Folder | Purpose | Trigger | Owner | Judged on |
|---|---|---|---|---|
| `baking/` | Bake the day's bread | 4am every trading day | head baker | loaves wasted |
| `counter-sales/` | Sell over the counter | a customer walks in | shop staff | daily takings |
| `wholesale/orders/` | Take cafe orders | an order arrives | owner | orders filled on time |
| `wholesale/accounts/` | Bill the cafes and chase them | Friday | owner | days to get paid |
BIZ_EOF
biz_build "$BK" "bakery"
assert_file "bakery: a function gets its job card" "$BK/baking/CONTEXT.md"
assert_file "bakery: a function gets its procedure" "$BK/counter-sales/SOP.md"
assert_file "bakery: a department gets its own card" "$BK/wholesale/CONTEXT.md"
assert_file "bakery: a function sits one folder inside its department" "$BK/wholesale/accounts/SOP.md"
assert_nofile "bakery: no quoting folder, a bakery does not quote" "$BK/quoting/CONTEXT.md"
run grep -c "accounts/" "$BK/IDENTITY.md"
assert_out "bakery: the map names the functions inside a department" "1"
run grep -F "BUSINESS.md" "$BK/CONTEXT.md"
assert_out "bakery: the root routes to the business index" "Running a function of the business"

BD=$(fixture "the builder")
cat > "$BD/BUSINESS.md" <<'BIZ_EOF'
# EXAMPLE Builder - Business

## Functions

| Folder | Purpose | Trigger | Owner | Judged on |
|---|---|---|---|---|
| `leads/` | Answer every enquiry | an enquiry arrives | office | minutes to first reply |
| `quoting/` | Price the job and send the quote | a site visit is done | estimator | quotes won |
| `scheduling/` | Book crews and materials | a quote is accepted | supervisor | jobs started on the day promised |
| `invoicing/` | Bill each stage and chase it | a stage is signed off | office | days to get paid |
BIZ_EOF
biz_build "$BD" "builder"
assert_file "builder: quoting exists because the builder listed it" "$BD/quoting/SOP.md"
assert_nofile "builder: no baking folder" "$BD/baking/CONTEXT.md"
run grep -F "Call the owner only on a call the root" "$BD/quoting/SOP.md"
assert_rc "builder: a procedure sends the agent to the goal's calls, not to approval" 0
run grep -F "quotes won" "$BD/quoting/SOP.md"
assert_rc "builder: the procedure carries the number the function is judged on" 0

# The business index is held to its word.
assert_file "builder: the scorecard is written" "$BD/SCORECARD.md"
run grep -c '^| `' "$BD/SCORECARD.md"
assert_out "builder: one scorecard row per function" "4"
cat >> "$BD/BUSINESS.md" <<'BIZ_EOF'

## Connections

| System | Used for | Functions | Status |
|---|---|---|---|
| EXAMPLE accounts package | invoices and payments | `invoicing` | connected |
| EXAMPLE calendar | crew bookings | `scheduling`, `leads` | connected |

## Roles

| Role | Who | Functions |
|---|---|---|
| office | EXAMPLE agent | `leads`, `invoicing` |
| estimator | EXAMPLE person | `quoting` |
| supervisor | EXAMPLE person | `scheduling` |
BIZ_EOF
run "$SCRIPTS/icm-check.sh" --routes "$BD"
assert_rc "builder: connections and roles that agree with the functions pass" 0
assert_out "builder: the index is reported as holding" "the business index holds: 4 function(s) built"
cp "$BD/BUSINESS.md" "$BD/BUSINESS.keep"
printf '| EXAMPLE till | card payments | `counter-sales` | connected |\n' > "$BD/row.tmp"
awk -v f="$BD/row.tmp" '{ print } /EXAMPLE calendar/ { while ((getline l < f) > 0) print l }' "$BD/BUSINESS.keep" > "$BD/BUSINESS.md"
run "$SCRIPTS/icm-check.sh" --routes "$BD"
assert_rc "a connection to a function nobody listed fails" 1
assert_out "the stray connection is named" "the connection EXAMPLE till names the function counter-sales"
sed '/^| estimator | EXAMPLE person/d' "$BD/BUSINESS.keep" > "$BD/BUSINESS.md"
run "$SCRIPTS/icm-check.sh" --routes "$BD"
assert_out "an owner with no role row fails" "the owner estimator runs a function and is not a row in Roles"
cp "$BD/BUSINESS.keep" "$BD/BUSINESS.md"
printf '| `warranty/` | Fix what comes back | a customer reports a defect | supervisor | days to close |\n' > "$BD/row.tmp"
awk -v f="$BD/row.tmp" '{ print } /^\| `invoicing\/` / { while ((getline l < f) > 0) print l }' "$BD/BUSINESS.keep" > "$BD/BUSINESS.md"
run "$SCRIPTS/icm-check.sh" --routes "$BD"
assert_out "a listed function that is not built fails" "lists the function warranty and it is not built"
run "$SCRIPTS/icm-business.sh" "$BD"
assert_out "a second run builds the new function" "ok   created  warranty/SOP.md"
assert_out "a second run appends the scorecard row" "ok   scorecard row added for warranty"
assert_out "a second run adds the new folder to the map" "IDENTITY.md map: the new folders were added"
assert_not_out "a procedure's text is never run as a command" "not found"
run grep -c 'GOAL.md' "$BD/warranty/SOP.md"
assert_out "the procedure names the goal contract" "1"
run "$SCRIPTS/icm-business.sh" "$BD"
assert_not_out "a third run leaves the map alone" "IDENTITY.md map"
run grep -c '^| `' "$BD/SCORECARD.md"
assert_out "the scorecard grew by one row, nothing rewritten" "5"
rm -f "$BD/row.tmp" "$BD/BUSINESS.keep"
run "$SCRIPTS/icm-plan.sh" --quiet "$BD"
run "$SCRIPTS/icm-apply.sh" "$BD"
run "$SCRIPTS/icm-check.sh" "$BD"
assert_out "builder: the grown business still checks clean" "FAIL 0"

# A shared skills folder added by hand lands on the map too.
mkdir -p "$BD/skills"
run "$SCRIPTS/icm-business.sh" "$BD"
assert_out "a new top level folder is added to the map" "IDENTITY.md map: the new folders were added"
run grep -c '── skills/$' "$BD/IDENTITY.md"
assert_out "the map names the shared skills folder" "1"
run grep -c '\.icm' "$BD/IDENTITY.md"
assert_out "the toolkit's scratch folder never lands on the map" "1"
rmdir "$BD/skills"
sed '/── skills\/$/d' "$BD/IDENTITY.md" > "$BD/ID.tmp" && mv "$BD/ID.tmp" "$BD/IDENTITY.md"

# The worked business example is built by the same script and holds.
run "$SCRIPTS/icm-check.sh" "$ROOT/examples/trade-business"
assert_rc "the worked trade business checks clean" 0
assert_out "the worked trade business has no warning and no FAIL" "warn 0   FAIL 0"
run "$SCRIPTS/icm-business.sh" --dry-run "$ROOT/examples/trade-business"
assert_not_out "the worked trade business is complete: a dry run would create nothing" "would create"

# Every worked example carries a raw and wiki layer, and holds its own evidence.
EX_PY=0
if command -v python3 >/dev/null 2>&1 && python3 -c 'import sys; sys.exit(sys.version_info < (3, 10))' 2>/dev/null; then
    EX_PY=1
fi
for EX_N in trade-business architect-company content-pipeline orchestra-pipeline; do
    EX_D="$ROOT/examples/$EX_N"
    assert_file "$EX_N has a knowledge index" "$EX_D/wiki/index.md"
    run find "$EX_D/raw" -type f -name '2*.md'
    assert_out "$EX_N holds a dated raw capture" "$EX_D/raw/"
    run grep -rl '^> Raw: \[' "$EX_D/wiki"
    assert_out "$EX_N holds an article with a Raw link" "$EX_D/wiki/"
    run "$SCRIPTS/icm-check.sh" "$EX_D"
    assert_rc "$EX_N checks clean with its knowledge layer" 0
    assert_not_out "$EX_N has no unverifiable article" "an article cannot be verified"
    if [ "$EX_PY" -eq 1 ]; then
        assert_out "$EX_N passes the deep evidence check" "check_evidence.py found no evidence errors"
    fi
done
run grep -c 'wiki/supplier-prices.md' "$ROOT/examples/trade-business/quoting/skills/price-job/SKILL.md"
assert_out "the trade example's pricing skill reads the cited prices" "1"

# Floor line 5 of GOAL.md: one money loop across seven dated days in the worked
# example, the owner called at most twice a day. A task line has nine columns,
# a call line five.
EX_LED="$ROOT/examples/trade-business/_log/LOOP-LEDGER.md"
run awk -F '|' '/^\| 20[0-9][0-9]-/ && NF == 11 { d[$2] = 1 } END { n = 0; for (k in d) n++; print (n >= 7) ? "days ok" : "days short " n }' "$EX_LED"
assert_out "the worked example runs its money loop across seven dated days" "days ok"
run awk -F '|' '/^\| 20[0-9][0-9]-/ && NF == 7 { c[$2]++ } END { m = 0; for (k in c) if (c[k] > m) m = c[k]; print (m <= 2) ? "calls ok" : "calls over " m }' "$EX_LED"
assert_out "the worked example calls the owner at most twice a day" "calls ok"
run grep -c 'paid' "$EX_LED"
assert_not_out "the worked example reaches paid" "^0$"
run grep -c 'Job closed' "$EX_LED"
assert_out "the worked example closes the job it opened" "1"

# A standing approval is a yes with an end date.
printf '| send a payment reminder | owner, 2026-01-05 | one a week per customer | 2099-01-01 |\n' > "$BD/row.tmp"
awk -v f="$BD/row.tmp" '{ print } /^\| Class \| Signed/ { getline; print; while ((getline l < f) > 0) print l }' "$BD/GOAL.md" > "$BD/GOAL.tmp" && mv "$BD/GOAL.tmp" "$BD/GOAL.md"
run "$SCRIPTS/icm-check.sh" --drift "$BD"
assert_out "a live standing approval is reported" "standing approval runs to 2099-01-01: send a payment reminder"
sed 's/| 2099-01-01 |$/| 2020-02-01 |/' "$BD/GOAL.md" > "$BD/GOAL.tmp" && mv "$BD/GOAL.tmp" "$BD/GOAL.md"
run "$SCRIPTS/icm-check.sh" --drift "$BD"
assert_out "an ended standing approval is a call again" "a standing approval ended on 2020-02-01 and is a call to the owner again"
sed 's/| 2020-02-01 |$/| when it feels right |/' "$BD/GOAL.md" > "$BD/GOAL.tmp" && mv "$BD/GOAL.tmp" "$BD/GOAL.md"
run "$SCRIPTS/icm-check.sh" --drift "$BD"
assert_rc "a standing approval with no end date fails" 1
assert_out "the dateless approval is named" "a standing approval has no end date"
sed '/send a payment reminder/d' "$BD/GOAL.md" > "$BD/GOAL.tmp" && mv "$BD/GOAL.tmp" "$BD/GOAL.md"
rm -f "$BD/row.tmp"

# The decisions queue: a question for the owner waits with a default and a date.
cp "$BD/STATE.md" "$BD/STATE.keep"
run grep -c 'then `Default:` what happens on silence' "$BD/STATE.md"
assert_out "a fresh handoff states the shape of a decision" "1"
run grep -c 'A call that can wait does not stop the work' "$BD/GOAL.md"
assert_out "the goal contract says queue it and carry on" "1"
dq_set() {
    awk -v l="$1" '{ print } /^## Decisions Waiting/ { print ""; print l }' "$BD/STATE.keep" > "$BD/STATE.md"
}
dq_set '- Change the supplier. Default: stay with the current one. By: 2099-01-01.'
run "$SCRIPTS/icm-check.sh" --drift "$BD"
assert_out "a queued decision is reported with its date" "ok   STATE.md: a decision waits until 2099-01-01: Change the supplier"
dq_set '- Change the supplier.'
run "$SCRIPTS/icm-check.sh" --drift "$BD"
assert_out "a decision with no default is caught" "warn STATE.md: a decision waits with no Default, so it waits forever. Say what happens on silence: Change the supplier"
dq_set '- Change the supplier. Default: stay with the current one.'
run "$SCRIPTS/icm-check.sh" --drift "$BD"
assert_out "a decision with no date is caught" "warn STATE.md: a decision has no By date (YYYY-MM-DD), so nothing ever ends the wait: Change the supplier"
dq_set '- Change the supplier. Default: stay with the current one. By: 2020-02-01.'
run "$SCRIPTS/icm-check.sh" --drift "$BD"
assert_out "a decision past its date hands the agent its default" "a decision passed its date 2020-02-01 unanswered. Its default applies now: take it, log a call line, clear the row: Change the supplier"
dq_set '- Sign the lease. Default: none, only the owner can. By: 2020-02-01.'
run "$SCRIPTS/icm-check.sh" --drift "$BD"
assert_out "a decision only the owner can make is raised again, never taken" "a decision only the owner can make passed its date 2020-02-01. Raise it again: Sign the lease"
assert_not_out "an owner only decision never has a default applied" "Its default applies now"
mv "$BD/STATE.keep" "$BD/STATE.md"
run "$SCRIPTS/icm-check.sh" --drift "$BD"
assert_not_out "an empty queue says nothing" "a decision"

printf 'edited by hand\n' > "$BD/quoting/SOP.md"
run "$SCRIPTS/icm-business.sh" "$BD"
assert_out "a second run keeps what is there" "note kept     quoting/SOP.md"
run cat "$BD/quoting/SOP.md"
assert_out "a second run never rewrites a procedure" "edited by hand"

BX=$(fixture "bad rows")
cat > "$BX/BUSINESS.md" <<'BIZ_EOF'
# EXAMPLE - Business

## Functions

| Folder | Purpose | Trigger | Owner | Judged on |
|---|---|---|---|---|
| `a/b/c/` | too deep | - | - | - |
| `01-sales/` | a number in front | - | - | - |
| `skills/` | a reserved name | - | - | - |
| `fine/` | fine | - | - | - |
BIZ_EOF
run "$SCRIPTS/icm-business.sh" "$BX"
assert_rc "a refused row fails the run" 1
assert_out "three folders deep is refused" "a/b/c is more than two folders deep"
assert_out "a number in front is refused" "01-sales is not a usable folder name"
assert_out "a reserved name is refused" "skills is not a usable folder name"
assert_file "the good row is still built" "$BX/fine/CONTEXT.md"
BN=$(fixture "no sheet")
run "$SCRIPTS/icm-business.sh" "$BN"
assert_rc "no answer sheet is a usage error" 2
run "$SCRIPTS/icm-business.sh" --dry-run "$BX"
assert_out "a dry run writes nothing new" "note kept     fine/SOP.md"

# A skill one department alone uses carries the same frontmatter as a root one.
mkdir -p "$BD/quoting/skills/price-job"
printf 'no frontmatter here\n' > "$BD/quoting/skills/price-job/SKILL.md"
run "$SCRIPTS/icm-check.sh" --frontmatter "$BD"
assert_rc "a department skill with no frontmatter fails" 1
assert_out "the department skill is named by its path" "quoting/skills/price-job/SKILL.md does not open with frontmatter"

# --- industry packs: a starting sheet, never a fixed list ---------------------
# A pack is an answer sheet on disk. The list of packs is the folder listing,
# and every pack builds into a workspace that checks clean.
run "$SCRIPTS/icm-business.sh" --packs
assert_rc "--packs lists and exits 0" 0
assert_out "the trades pack is listed" "trades"
assert_out "the bakery pack is listed" "bakery"
for PK_D in "$ROOT"/examples/packs/*/; do
    PK_N=${PK_D%/}
    PK_N=${PK_N##*/}
    PK_W=$(fixture "pack $PK_N")
    run "$SCRIPTS/icm-business.sh" --pack "$PK_N" "$PK_W"
    assert_rc "pack $PK_N: the sheet is copied and built" 0
    assert_file "pack $PK_N: the answer sheet lands in the workspace" "$PK_W/BUSINESS.md"
    run "$SCRIPTS/icm-plan.sh" --quiet "$PK_W"
    run "$SCRIPTS/icm-apply.sh" "$PK_W"
    run "$SCRIPTS/icm-check.sh" "$PK_W"
    assert_rc "pack $PK_N: the full check exits clean" 0
    assert_out "pack $PK_N: the full check has no FAIL" "FAIL 0"
done
PK_T="$WORK/pack trades"
for PK_F in leads quoting scheduling delivery invoicing; do
    assert_file "trades pack: $PK_F has its procedure, quote to payment" "$PK_T/$PK_F/SOP.md"
done
assert_nofile "bakery pack: a bakery does not quote" "$WORK/pack bakery/quoting/CONTEXT.md"
run "$SCRIPTS/icm-business.sh" --pack bakery "$PK_T"
assert_rc "a pack never replaces a sheet that exists, exit 2" 2
assert_out "the refusal says the sheet is kept" "already holds a BUSINESS.md, which is kept"
run grep -c "quoting" "$PK_T/BUSINESS.md"
assert_not_out "the kept sheet is still the trades sheet" "^0$"
run "$SCRIPTS/icm-business.sh" --pack ../trades "$WORK"
assert_rc "a pack name with a slash is refused" 2
run "$SCRIPTS/icm-business.sh" --pack no-such-pack "$WORK"
assert_rc "an unknown pack is refused" 2
assert_out "the refusal points at the list" "List them with --packs"
PK_DRY=$(fixture "pack dry")
run "$SCRIPTS/icm-business.sh" --dry-run --pack bakery "$PK_DRY"
assert_rc "--dry-run with a pack exits 0" 0
assert_nofile "--dry-run with a pack writes no sheet" "$PK_DRY/BUSINESS.md"

# One company, one workspace: a link into another company's workspace fails.
printf '\nSee [their sheet](../../pack%%20bakery/BUSINESS.md).\n' >> "$PK_T/quoting/SOP.md"
run "$SCRIPTS/icm-check.sh" --links "$PK_T"
assert_rc "a planted cross-company link fails" 1
assert_out "the failure names the other workspace" "quoting/SOP.md links into another workspace, pack bakery"
: > "$WORK/loose note.md"
printf '\nSee [a note](../../loose%%20note.md).\n' >> "$WORK/pack online-store/orders/SOP.md"
run "$SCRIPTS/icm-check.sh" --links "$WORK/pack online-store"
assert_not_out "a link to a loose file outside any workspace is not a cross-company link" "another workspace"

# --- skill lint: a mode offered is a mode written ------------------------------
SL=$(fixture "skill lint")
mkdir -p "$SL/skills/a-skill" "$SL/skills/b-skill" "$SL/skills/c-skill"
printf -- '---\nname: a-skill\ndescription: "x"\nuser-invocable: true\nargument-hint: "plan | ship"\n---\n\n# A\n\n## Mode: plan\n\nDo it.\n' > "$SL/skills/a-skill/SKILL.md"
printf -- '---\nname: b-skill\ndescription: "x"\nuser-invocable: true\nargument-hint: "notes"\n---\n\nJust prose.\n' > "$SL/skills/b-skill/SKILL.md"
printf -- '---\nname: c-skill\ndescription: "x"\nuser-invocable: true\nargument-hint: "draft <topic> | send"\n---\n\n# C\n\n| Mode | Does |\n|---|---|\n| `draft` | writes |\n| `send` | sends |\n' > "$SL/skills/c-skill/SKILL.md"
run "$SCRIPTS/icm-check.sh" --frontmatter "$SL"
assert_out "a mode in the hint the body never names warns" "skills/a-skill/SKILL.md offers the mode ship in argument-hint and the body never names it"
assert_not_out "a mode with its own heading passes" "offers the mode plan"
assert_out "a skill with no heading after its frontmatter warns" "skills/b-skill/SKILL.md has no heading after its frontmatter"
assert_out "modes named in backticks pass, and an argument is not a mode" "skills/c-skill/SKILL.md frontmatter is clean"
run "$SCRIPTS/icm-check.sh" --frontmatter "$ROOT"
assert_out "skill lint passes on every toolkit skill" "warn 0   FAIL 0"
run "$SCRIPTS/icm-check.sh" --frontmatter "$ROOT/examples/trade-business"
assert_out "skill lint passes on the worked example's skills" "warn 0   FAIL 0"

# --- init: one command from an empty folder to a checked workspace -------------
IN_W="$WORK/init ws/new co"
IN_T0=$(date +%s)
run "$SCRIPTS/icm-init.sh" --pack trades "$IN_W"
IN_T1=$(date +%s)
assert_rc "init with a pack on a folder that does not exist yet exits 0" 0
assert_out "init ends on a clean check" "FAIL 0"
assert_out "init says what to open next" "installed and checked. Open IDENTITY.md"
assert_file "init: the map is written" "$IN_W/IDENTITY.md"
assert_file "init: the goal contract is written" "$IN_W/GOAL.md"
assert_file "init: the pack's last function has its procedure" "$IN_W/invoicing/SOP.md"
IN_FAST=0
[ $((IN_T1 - IN_T0)) -lt 600 ] && IN_FAST=1
assert_eq "init finishes well inside ten minutes" "1" "$IN_FAST"
run "$SCRIPTS/icm-init.sh" "$IN_W"
assert_rc "init run again on its own workspace changes nothing and exits 0" 0
IN_P=$(fixture "init plain")
run "$SCRIPTS/icm-init.sh" --archetype wiki "$IN_P"
assert_rc "init with no sheet and an archetype exits 0" 0
assert_file "init: the wiki archetype brings its index" "$IN_P/wiki/index.md"
IN_L=$(fixture "init live")
printf '# Mine\n\nMy own routing.\n' > "$IN_L/CONTEXT.md"
run "$SCRIPTS/icm-init.sh" "$IN_L"
assert_rc "init on a folder with a colliding file stops before the apply, exit 1" 1
assert_out "init names the plan to read" "the plan needs a decision, so nothing was applied"
assert_nofile "init applied nothing over a collision" "$IN_L/IDENTITY.md"
run grep -c "My own routing." "$IN_L/CONTEXT.md"
assert_out "init left the user's file byte for byte" "1"
run "$SCRIPTS/icm-init.sh" --pack no-such-pack "$WORK/init ws/none"
assert_rc "init with an unknown pack exits 2" 2
run "$SCRIPTS/icm-init.sh" --bogus "$IN_P"
assert_rc "init with an unknown flag exits 2" 2
run "$SCRIPTS/icm-init.sh" --help
assert_rc "init --help exits 0" 0

# --- self running: rehearse the procedures, replay the record ------------------
run "$SCRIPTS/icm-business.sh" --sops "$ROOT/examples/trade-business"
assert_rc "the dry run of the example's procedures exits 0" 0
assert_out "the dry run works on more than three procedures" "4 procedure(s) can run, 0 cannot"
assert_out "a run sheet names the trigger" "trigger  a site visit is done"
assert_out "a run sheet names the number and its last reading" "judged   quotes won out of quotes sent. target 1 in 2, last 1 in 1, as of 2026-09-12"
assert_out "a run sheet prints each step as written" 'would    2. Price it with `skills/price-job/SKILL.md`'
assert_out "a run sheet says nothing was done" "Nothing was written and no step was done."
SR="$WORK/self running"
cp -R "$ROOT/examples/trade-business" "$SR"
snapshot "$SR" > "$SR.before"
run "$SCRIPTS/icm-business.sh" --sop quoting/ "$SR"
assert_rc "one procedure rehearsed alone exits 0" 0
assert_not_out "one procedure alone prints no other" "-- leads --"
run "$SCRIPTS/icm-loop.sh" --replay --today 2026-12-06 "$SR"
assert_rc "replay of the example month passes" 0
assert_out "replay counts the month" "replay ok: 18 line(s) across 9 day(s), 2026-09-01 to 2026-09-24, 0 break(s)"
assert_out "replay checks every scorecard reading" "4 scorecard reading(s) checked against the record."
snapshot "$SR" > "$SR.after"
assert_same "rehearsal and replay change no file" "$SR.before" "$SR.after"
awk '{ print } /^4\. / { print "5. Then read `no-such-file.md`." }' "$SR/leads/SOP.md" > "$SR/s.tmp" && mv "$SR/s.tmp" "$SR/leads/SOP.md"
sed 's/^1\. .*/1. Not written yet. Write the steps./' "$SR/scheduling/SOP.md" > "$SR/s.tmp" && mv "$SR/s.tmp" "$SR/scheduling/SOP.md"
run "$SCRIPTS/icm-business.sh" --sops "$SR"
assert_rc "a procedure that cannot run exits 1" 1
assert_out "a step naming a missing path is caught" 'FAIL a step names no-such-file.md, which is not on disk'
assert_out "an unwritten procedure is caught" "scheduling/SOP.md cannot run: its steps are not written yet"
assert_out "the count says how many can run" "2 procedure(s) can run, 2 cannot"
run "$SCRIPTS/icm-business.sh" --sop nope "$SR"
assert_rc "a folder the sheet does not list is refused" 2
sed 's/| 22 | 2026-09-12 |/| 22 | 2026-09-13 |/' "$SR/SCORECARD.md" > "$SR/s.tmp" && mv "$SR/s.tmp" "$SR/SCORECARD.md"
{
    printf '| 2026-09-25 | Use | x | leads/CONTEXT.md | t | fine | 0 |\n'
    printf '| 2026-02-30 | a task | 2 | a | 1 | 0/0/0/0 | 0 | none | x |\n'
    printf '| 2026-09-25 | Miss | 9 | leads/SOP.md | w | f |\n'
    printf '| 2026-09-02 | a late line | 2 | a | 1 | 0/0/0/0 | 0 | none | x |\n'
} >> "$SR/_log/LOOP-LEDGER.md"
run "$SCRIPTS/icm-loop.sh" --replay --today 2026-12-06 "$SR"
assert_rc "a record with breaks exits 1" 1
assert_out "a scorecard reading with no line that day is a break" 'SCORECARD.md reads `leads/` as 22 on 2026-09-13, and the record holds no line that day'
assert_out "a Use line with an unknown outcome is a break" "is a Use line with outcome fine"
assert_out "a date that is not a day is a break" "is dated 2026-02-30, which is not a calendar date"
assert_out "a Miss line with a sev out of range is a break" "is a Miss line with sev 9"
assert_out "a line out of time order is shown, not failed" "warn _log/LOOP-LEDGER.md:"
assert_out "replay counts its breaks" "4 break(s)"
run "$SCRIPTS/icm-loop.sh" --replay --today 2026-09-10 "$ROOT/examples/trade-business"
assert_out "a line dated after today is a break" "after today, 2026-09-10"

# --- synthesise: the handoff held to account -----------------------------------
# STATE.md is written by hand. The synthesis is derived, quotes what it read,
# and marks every In Flight and Next Action line HELD or STALE.
SY="$WORK/synthesis"
cp -R "$ROOT/examples/trade-business" "$SY"
run "$SCRIPTS/icm-loop.sh" --synthesise --today 2026-09-24 "$SY"
assert_rc "the synthesis of the example exits 0" 0
assert_out "the synthesis says it is derived and names its record" "DERIVED 2026-09-24 by icm-loop.sh --synthesise from \`_log/LOOP-LEDGER.md\`, \`STATE.md\`, \`wiki/index.md\`. Record: 18 line(s) through 2026-09-24."
assert_out "an open handoff line is HELD with its reason" 'HELD `STATE.md:7` In Flight: "EXAMPLE job 15, a pergola: quoted, waiting on the customer." <- no record line names job 15'
assert_out "the first move is the next action, quoted with its line" '- quoting: follow up the job 15 quote once, at day five. (`STATE.md:11`)'
assert_out "use is counted from the record" "invoicing/CONTEXT.md: 4 use line(s), last 2026-09-24 (\`_log/LOOP-LEDGER.md:67\`)"
assert_same "the example's committed synthesis is what the mode writes" "$SY/SYNTHESIS.md" "$ROOT/examples/trade-business/SYNTHESIS.md"
SY_MAX=$(sed -n 's/.*"synthesis_max_lines": *\([0-9]*\).*/\1/p' "$ROOT/icm.defaults.json")
if [ "$(wc -l < "$SY/SYNTHESIS.md")" -le "$SY_MAX" ]; then
    t_pass "the synthesis stays inside its line ceiling"
else
    t_fail "the synthesis stays inside its line ceiling" "$(wc -l < "$SY/SYNTHESIS.md") lines, ceiling $SY_MAX"
fi
run "$SCRIPTS/icm-check.sh" --drift "$SY"
assert_out "the check accepts a synthesis that matches the record" "SYNTHESIS.md matches the record (18 line(s) through 2026-09-24) and marks every handoff line HELD"

# A shipped thing named as in flight. Job 14 closed on the record.
sed 's/^- EXAMPLE job 15, a pergola: quoted, waiting on the customer\./- EXAMPLE job 14, the deck: stage two under way./' \
    "$ROOT/examples/trade-business/STATE.md" > "$SY/STATE.md"
run "$SCRIPTS/icm-loop.sh" --synthesise --today 2026-09-24 "$SY"
assert_rc "a stale handoff line exits 1" 1
assert_out "the planted stale line is caught with its evidence quoted" 'STALE `STATE.md:7` In Flight: "EXAMPLE job 14, the deck: stage two under way." <- job 14 was last seen at _log/LOOP-LEDGER.md:67 and _log/LOOP-LEDGER.md:66 says closed'
assert_out "a stale handoff makes the rewrite the first move" 'Rewrite `STATE.md`: 1 line(s) below are STALE.'
assert_out "the line beside it is still HELD" 'HELD `STATE.md:11` Next Action'
run "$SCRIPTS/icm-check.sh" --drift "$SY"
assert_out "the check warns on a synthesis that marks the handoff stale" "SYNTHESIS.md marks the handoff STALE"

# A version that is already a tag on disk. Read off the disk, no git binary.
cp "$ROOT/examples/trade-business/STATE.md" "$SY/STATE.md"
mkdir -p "$SY/.git/refs/tags"
: > "$SY/.git/refs/tags/v9.9.9"
sed 's/^- quoting: follow up the job 15 quote once, at day five\./- Tag `v9.9.9` on the merge commit, if the tag is not there yet./' \
    "$ROOT/examples/trade-business/STATE.md" > "$SY/STATE.md"
run "$SCRIPTS/icm-loop.sh" --synthesise --today 2026-09-24 "$SY"
assert_rc "a next action naming a tag that exists exits 1" 1
assert_out "the tag on disk is the evidence" '<- tag v9.9.9 is on disk'
rm -f "$SY/.git/refs/tags/v9.9.9"
rmdir "$SY/.git/refs/tags" "$SY/.git/refs" "$SY/.git"

# A handoff older than the record.
sed 's/^- Updated: 2026-09-24/- Updated: 2026-09-20/' "$ROOT/examples/trade-business/STATE.md" > "$SY/STATE.md"
run "$SCRIPTS/icm-loop.sh" --synthesise --today 2026-09-24 "$SY"
assert_rc "a handoff dated before the newest record line exits 1" 1
assert_out "the old Updated date is marked STALE" 'STALE `STATE.md:25` Updated 2026-09-20 <- the newest record line is 2026-09-24'

# The record moves on and the synthesis is not rebuilt.
cp "$ROOT/examples/trade-business/STATE.md" "$SY/STATE.md"
run "$SCRIPTS/icm-loop.sh" --synthesise --today 2026-09-24 "$SY"
assert_rc "the restored handoff is clean again" 0
printf '| 2026-09-24 | Use | quoting | quoting/CONTEXT.md | EXAMPLE job 15 follow up | ok | 0 |\n' >> "$SY/_log/LOOP-LEDGER.md"
run "$SCRIPTS/icm-check.sh" --drift "$SY"
assert_out "the check warns when the record is newer than the synthesis" "SYNTHESIS.md was built from a record of 18 line(s) through 2026-09-24, the record now holds 19 line(s) through 2026-09-24: it is older than the newest ledger line"

# A page a person wrote is never replaced.
printf '# my own notes\n' > "$SY/SYNTHESIS.md"
run "$SCRIPTS/icm-loop.sh" --synthesise --today 2026-09-24 "$SY"
assert_rc "a hand written file at the synthesis path is refused" 2
assert_out "the refusal says whose file it is" "does not carry the DERIVED line, so it is yours. nothing was written"
run cat "$SY/SYNTHESIS.md"
assert_out "the hand written file is untouched" "# my own notes"

# --- secrets: no key, token or password reaches a commit ----------------------
# Every planted value is built from halves, so this file never matches itself.
SX=$(fixture "has secrets")
printf 'key = %s\n' "AKIA""ABCDEFGHIJKLMNOP" > "$SX/a.txt"
printf 'pass''word = "%s"\n' "abcdefghijklmnop1234" > "$SX/b.env"
printf -- '-----BEGIN RSA PRIV''ATE KEY-----\n' > "$SX/c.pem"
printf 'tok''en: "%s"  # icm:not-a-secret\n' "abcdefghijklmnop1234" > "$SX/d.md"
printf 'plain text, the word password and nothing else\n' > "$SX/f.md"
run "$SCRIPTS/icm-secrets.sh" "$SX"
assert_rc "a planted key fails the scan" 1
assert_out "the access key is named by file, line and pattern" "FAIL a.txt line 1 looks like a secret (aws-access-key)"
assert_out "an assigned password is caught" "FAIL b.env line 1 looks like a secret (assigned-secret)"
assert_out "a private key header is caught" "FAIL c.pem line 1 looks like a secret (private-key)"
assert_not_out "a marked line is allowed" "d.md"
assert_not_out "plain prose is not a secret" "f.md"
assert_not_out "the scan never prints the value it found" "ABCDEFGHIJKLMNOP"
rm -f "$SX/a.txt" "$SX/b.env" "$SX/c.pem"
run "$SCRIPTS/icm-secrets.sh" "$SX"
assert_rc "a clean tree passes the scan" 0
run "$SCRIPTS/icm-secrets.sh" "$ROOT"
assert_rc "the toolkit itself holds no secret shaped line" 0
if command -v git >/dev/null 2>&1; then
    ( cd "$SX" && git init -q . && git add f.md ) >/dev/null 2>&1
    printf 'key = %s\n' "AKIA""ABCDEFGHIJKLMNOP" > "$SX/a.txt"
    run "$SCRIPTS/icm-secrets.sh" --staged "$SX"
    assert_rc "an unstaged secret does not fail a staged scan" 0
    ( cd "$SX" && git add a.txt ) >/dev/null 2>&1
    run "$SCRIPTS/icm-secrets.sh" --staged "$SX"
    assert_rc "a staged secret fails the staged scan" 1
    run "$SCRIPTS/icm-secrets.sh" --install-hook "$SX"
    assert_out "the hook installs" "ok   pre-commit hook installed"
    ( cd "$SX" && git -c user.email=example@example.invalid -c user.name=EXAMPLE commit -q -m x ) >/dev/null 2>&1
    RC=$?
    assert_rc "the hook blocks a commit that stages a secret" 1
    run "$SCRIPTS/icm-secrets.sh" --install-hook "$SX"
    assert_out "an existing hook is kept, never overwritten" "already exists and was kept"
fi

run "$SCRIPTS/icm-rollback.sh" --plan x "$WORK"
assert_rc "rollback refuses apply's --plan flag as a usage error" 2
run "$SCRIPTS/icm-rollback.sh" --dry-run "$WORK"
assert_rc "rollback refuses apply's --dry-run flag as a usage error" 2

# --- built and, until now, unasserted: docs/audit/build-items.md --------------
UB=$(fixture "unasserted behaviours")
mkdir -p "$UB/src"
printf 'x\n' > "$UB/src/a.py"
run "$SCRIPTS/icm-plan.sh" "$UB"
assert_out "plan prints the survey table header" "| Folder                         | Verdict  | Files | Stage signal | Suggested next step"
assert_out "plan prints a survey row from the real tree" "| src/                           | none     |     1 | no           | needs classification, ask the user"
run "$SCRIPTS/icm-apply.sh" "$UB"
assert_out "apply says it ran the check on the result" "ok   icm-check.sh ran on the result:"
assert_out "apply prints the check summary" "     -- summary --"
UBSTAMP=$(ls "$UB/.icm/backup" | head -n 1)
run "$SCRIPTS/icm-rollback.sh" --stamp "$UBSTAMP" "$UB"
assert_rc "the run rolls back clean" 0
assert_not_out "rollback's hint never offers a git clean" "git clean"
assert_nofile "rollback removed what apply created" "$UB/IDENTITY.md"
assert_file "rollback left the user's own file alone" "$UB/src/a.py"

# A stamp is a UTC second plus the pid. To force a collision the date is pinned
# by a stub on PATH and the backup folder is made by the same pid that then
# becomes apply, through exec.
SC=$(fixture "stamp collision")
mkdir -p "$SC/ws/src" "$SC/bin"
printf 'x\n' > "$SC/ws/src/a.py"
printf '# mine\n' > "$SC/ws/CLAUDE.md"
run "$SCRIPTS/icm-plan.sh" "$SC/ws"
SC_DATE=$(command -v date)
{
    printf '#!/bin/sh\n'
    printf 'case "$*" in\n'
    printf '    *%%Y%%m%%dT%%H%%M%%SZ*) echo 20200101T000000Z ;;\n'
    printf '    *) exec "%s" "$@" ;;\n' "$SC_DATE"
    printf 'esac\n'
} > "$SC/bin/date"
chmod +x "$SC/bin/date"
run sh -c 'mkdir -p "$1/.icm/backup/20200101T000000Z-$$"; PATH="$2:$PATH"; export PATH; exec sh "$3" "$1"' x "$SC/ws" "$SC/bin" "$SCRIPTS/icm-apply.sh"
assert_rc "apply refuses a backup stamp that already exists" 2
assert_out "the refusal says two runs are never merged" "refusing to merge two runs into one backup"
assert_nofile "the refused apply wrote nothing" "$SC/ws/IDENTITY.md"

# A manifest with two rows for one path is corrupt. Rollback stops on that path
# at its first FAIL and still undoes the rest.
run "$SCRIPTS/icm-apply.sh" "$SC/ws"
assert_rc "a second apply with a free stamp runs" 0
SC_ST=$(ls "$SC/ws/.icm/backup" | grep -v '^20200101T000000Z-' | head -n 1)
printf 'MODIFIED\tCLAUDE.md\tabc\tabc\t0644\nMODIFIED\tCLAUDE.md\tabc\tabc\t0644\n' >> "$SC/ws/.icm/backup/$SC_ST/manifest.txt"
run "$SCRIPTS/icm-rollback.sh" --stamp "$SC_ST" "$SC/ws"
assert_rc "rollback reports a corrupt manifest as incomplete" 1
assert_out "rollback stops on a path after its first FAIL" "FAIL CLAUDE.md appears twice in this manifest; that manifest is corrupt, stopping on it"
assert_out "rollback counts both bad rows" "warn 2 row(s) could not be undone safely. nothing was guessed at."
assert_nofile "the good rows were still undone" "$SC/ws/IDENTITY.md"
run cat "$SC/ws/CLAUDE.md"
assert_out "the user's file is back to its original" "# mine"
assert_not_out "the marked block is gone from the user's file" "icm"

# The pattern is built from halves so this file does not match itself.
PP_PAT="drop""box|mac""book|man""nion"
run grep -rniE "$PP_PAT" "$ROOT/scripts" "$ROOT/launchd" "$ROOT/tests" "$ROOT/docs" "$ROOT/README.md" "$ROOT/QUICKSTART.md"
assert_rc "no personal path, machine name or owner name is left in the repo" 1

printf '\n%s\n' '-- summary --'
printf 'PASS %s / FAIL %s\n' "$PASSN" "$FAILN"

if [ "$FAILN" -gt 0 ]; then
    exit 1
fi
exit 0
