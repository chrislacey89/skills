#!/usr/bin/env bash
# test-tdd-red-contract.sh — /tdd says what counts as red, and what to do when
# the test runner cannot start.
#
# THE DRIFT CLASS. A step a skill names but does not define. /tdd's cycle reads
# "RED: write test → test fails", and a runner that cannot start also exits
# nonzero, so the line alone does not separate a missing service or a broken
# config from an assertion failing on missing behavior. The pack drew that line
# only in narrower places: tdd/refactoring.md for a type-first migration, and
# tdd/tests.md for names that claim a relationship (#185). With no rule for a
# runner that is down, a test and its code can be written together and run
# once the runner is back, pass on their first run, and never have been red.
#
# WHAT THIS PINS, read from the real files:
#   1. /tdd § 2 defines red as a test that ran and failed on its assertion, and
#      names the three outcomes that are not red. Its two pointers resolve.
#   2. /tdd § 3 carries the branch for a runner that cannot start: restore it,
#      list the tests written without an observed red, confirm each by running
#      it without the code that passes it, and hand the rest to /execute.
#   3. The Review Notes label that branch names exists in /execute's template,
#      and the template shows a test that was never seen red under it.
#   4. The Checklist Per Cycle carries the row, and the paragraph under the
#      checklist that names "the first two rows" still names the first two.
#
# WHAT THIS DOES NOT PIN. Whether a test was really seen red; that is the
# author's act, recorded in the Review Notes for the reviewer to re-run. The
# mutation rung in docs/mutation-at-consumption.md (#322) asks a different
# question and is not touched here.

set -u
repo_root="$(cd "$(dirname "$0")/.." && pwd -P)"
cd "$repo_root" || exit 1

tdd=tdd/SKILL.md
execute=execute/SKILL.md

pass=0
fail=0
ok()  { printf '  ok   %s\n' "$1"; pass=$((pass + 1)); }
bad() { printf '  FAIL %s\n' "$1"; [ "$#" -lt 2 ] || printf '       %s\n' "$2"; fail=$((fail + 1)); }
section() { printf '\n=== %s ===\n' "$1"; }
has() {  # $1 = text, $2 = fixed string, $3 = label
    if grep -qF -- "$2" <<<"$1"; then ok "$3"; else bad "$3" "missing: $2"; fi
}

# The text between one heading and the next heading of the same or higher level.
between() {  # $1 = file, $2 = start heading (exact line), $3 = next heading prefix
    awk -v s="$2" -v e="$3" '
        $0 == s { on = 1; next }
        on && index($0, e) == 1 { exit }
        on { print }
    ' "$1"
}

tracer="$(between "$tdd" '### 2. Tracer Bullet' '### ')"
loop="$(between "$tdd" '### 3. Incremental Loop' '### ')"
[ -n "$tracer" ] || bad "$tdd has a § 2 Tracer Bullet section"
[ -n "$loop" ] || bad "$tdd has a § 3 Incremental Loop section"

section "/tdd § 2 defines red"
red_para="$(printf '%s\n' "$tracer" | grep -F '**Red means the test ran and failed on its assertion**')"
if [ -n "$red_para" ]; then ok "§ 2 opens a paragraph defining red"; else bad "§ 2 opens a paragraph defining red"; fi
has "$red_para" 'A runner error, a crash before any test ran, or a run that executed no tests is not red' "the definition names the three outcomes that are not red"
has "$red_para" '[refactoring.md](refactoring.md) § *A broken build is not a red bar*' "it points at refactoring.md for the migration case"
has "$red_para" '[tests.md](tests.md) § *A test name is a claim the assertion must be able to falsify*' "it points at tests.md for the relational-name case"
if grep -qF '**A broken build is not a red bar.**' tdd/refactoring.md; then ok "the refactoring.md pointer resolves"; else bad "the refactoring.md pointer resolves"; fi
if grep -qxF '## A test name is a claim the assertion must be able to falsify' tdd/tests.md; then ok "the tests.md pointer resolves"; else bad "the tests.md pointer resolves"; fi

section "/tdd § 3 carries the branch for a runner that cannot start"
down_para="$(printf '%s\n' "$loop" | grep -F '**If the test runner cannot start, restore it first.**')"
if [ -n "$down_para" ]; then ok "§ 3 opens a paragraph for a runner that cannot start"; else bad "§ 3 opens a paragraph for a runner that cannot start"; fi
has "$down_para" 'list each test written without an observed red' "it keeps a list of tests written without an observed red"
has "$down_para" 'run each listed test with the code that passes it temporarily removed, confirm it is red as § 2 defines it, and put the code back' "it confirms each listed test red once the runner is back, and restores the code"
has "$down_para" 'A cycle is not done until then.' "an unconfirmed cycle does not count as done"
label='*Verification skipped, and why*'
has "$down_para" "$label" "it hands unconfirmed tests to /execute's Review Notes label"

section "/execute's Review Notes carry the tests never seen red"
if grep -qxF "**${label//\*/}**" "$execute"; then ok "the label /tdd names exists in $execute"; else bad "the label /tdd names exists in $execute" "no line **${label//\*/}**"; fi
skipped="$(between "$execute" "**${label//\*/}**" '**')"
has "$skipped" '- RED not observed for ' "the template lists a test never seen red under that label"

section "the checklist carries the row"
checklist="$(awk '
    $0 == "## Checklist Per Cycle" { on = 1; next }
    on && /^```$/ { if (inb) exit; inb = 1; next }
    on && inb { print }
' "$tdd")"
has "$checklist" '[ ] Saw this test fail on its assertion, without the code that passes it' "Checklist Per Cycle has the red row"
first_two="$(printf '%s\n' "$checklist" | sed -n '1,2p')"
has "$first_two" 'Test describes behavior, not implementation' "the first row is still the WHAT-vs-HOW row"
has "$first_two" 'Test name claims no constraint the assertion cannot falsify' "the second row is still the name-vs-assertion row"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
