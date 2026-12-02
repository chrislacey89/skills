#!/usr/bin/env bash
# test-fix-round-outcomes.sh — cross-skill contract test for the outcome lines
# a /fix-findings round prints and the `## Fix Round Outcomes` block /pre-merge
# writes from them.
#
# THE DRIFT CLASS. One record, three sites, no parser. /fix-findings Step 3
# DEFINES the outcome line's shape and its closed set of outcome words.
# /pre-merge Phase 4 RECORDS the lines a re-run is handed, and accepts only
# those words. docs/state-backend.md § Where the review's records live says
# WHERE the block lives on each backend. A word added to /fix-findings and not
# to /pre-merge is printed and never recorded; a row missing from the table
# leaves a skill guessing where to write, and on a guest repo the guess that
# costs most is the PR body.
#
# The incident behind it: a finding a fixer reports `refuted` makes no commit,
# and only commits were recorded, so the share of findings that do not survive
# a check was missing by construction, which is the measure the entry
# condition for an acting review loop asks for (chrislacey89/skills#190).
#
# The assertions EXTRACT the vocabulary from both skill files and compare
# them, rather than restating it here; a list in this file would be a fourth
# copy of the thing under test.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
FF="$repo_root/fix-findings/SKILL.md"
PM="$repo_root/pre-merge/SKILL.md"
SB="$repo_root/docs/state-backend.md"
GF="$repo_root/scripts/test-guest-footprint.sh"
for f in "$FF" "$PM" "$SB" "$GF"; do [ -f "$f" ] || { printf 'FATAL %s is missing\n' "$f"; exit 1; }; done

HEADING='## Fix Round Outcomes'
SECTION="Where the review's records live"

pass=0
fail=0
section() { printf '\n=== %s ===\n' "$1"; }
assert_eq() {
    if [ "$1" = "$2" ]; then printf '  ok   %s\n' "$3"; pass=$((pass + 1))
    else printf '  FAIL %s\n       expected: %s\n       got:      %s\n' "$3" "$1" "$2"; fail=$((fail + 1)); fi
}
assert_contains() {
    if [[ "$1" == *"$2"* ]]; then printf '  ok   %s\n' "$3"; pass=$((pass + 1))
    else printf '  FAIL %s\n       missing: %s\n' "$3" "$2"; fail=$((fail + 1)); fi
}

# -----------------------------------------------------------------------------
section "the vocabulary /fix-findings defines"

# The first column of the table whose header row starts `| Outcome |`.
ff_vocab="$(awk '
    /^\| Outcome \|/ { on = 1; next }
    on && /^\|---/ { next }
    on && /^\|/ { split($0, c, "|"); v = c[2]; gsub(/^ *`|` *$/, "", v); print v; next }
    on { exit }
' "$FF")"
assert_eq 1 "$([ -n "$ff_vocab" ] && echo 1 || echo 0)" "/fix-findings has an outcome table"
assert_eq 1 "$(grep -cxF refuted <<<"$ff_vocab" || true)" "the vocabulary has 'refuted' (the outcome with no commit)"
assert_eq 1 "$(grep -cxF fixed <<<"$ff_vocab" || true)" "the vocabulary has 'fixed'"
assert_eq "$(printf '%s\n' "$ff_vocab" | wc -l | tr -d ' ')" "$(printf '%s\n' "$ff_vocab" | sort -u | wc -l | tr -d ' ')" "no outcome word is listed twice"

# Every word is an outcome the skill already has: it appears in /fix-findings
# outside the table too (a verdict, an after-state, or a report heading).
# A word that joins two (`fixed, widened by human`) is checked part by part.
while IFS= read -r w; do
    [ -n "$w" ] || continue
    for part in $(printf '%s\n' "$w" | sed 's/, /\n/g' | tr ' ' '_'); do
        part="$(tr '_' ' ' <<<"$part")"
        n="$(grep -F -- "$part" "$FF" | grep -vc '^| `' || true)"
        assert_eq 1 "$([ "$n" -gt 0 ] && echo 1 || echo 0)" "'$part' is used by /fix-findings outside the outcome table"
    done
done <<<"$ff_vocab"

# -----------------------------------------------------------------------------
section "the vocabulary /pre-merge accepts"

# The backticked words between the sentence's two em-dashes.
# shellcheck disable=SC2016  # the backticks are markdown being matched, not a command substitution
anchor='one of the words `/fix-findings` Step 3 defines'
pm_line="$(grep -F -- "$anchor" "$PM" || true)"
assert_eq 1 "$([ -n "$pm_line" ] && echo 1 || echo 0)" "/pre-merge names the words it accepts"
pm_vocab="$(printf '%s\n' "$pm_line" | awk -v a="$anchor" '{
    s = substr($0, index($0, a) + length(a)); s = substr(s, index(s, "— ") + 4); s = substr(s, 1, index(s, " —") - 1);
    while (match(s, /`[^`]+`/)) { print substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH) }
}')"
assert_eq "$(sort <<<"$ff_vocab")" "$(sort <<<"$pm_vocab")" "/pre-merge accepts exactly the words /fix-findings defines"

# -----------------------------------------------------------------------------
section "the line's shape"

# The shape line: six cells, written once, in /fix-findings.
shape="$(grep -E '^\| <run id> \| <n> \| ' "$FF" || true)"
assert_eq 1 "$(grep -c . <<<"$shape" || true)" "/fix-findings states the line's shape once"
cells() { awk -F'|' '{ print NF - 2 }' <<<"$1"; }
assert_eq 6 "$(cells "$shape")" "the shape has six cells: run, finding, claim, outcome, commit, breaker"

# /pre-merge's block template has the same six columns, under the heading.
pm_header="$(awk -v h="$HEADING" '$0 == h { on = 1; next } on && /^\| / { print; exit }' "$PM")"
assert_eq 6 "$(cells "$pm_header")" "/pre-merge's block template has six columns"
pm_row="$(awk -v h="$HEADING" '$0 == h { on = 1; next } on && /^\|---/ { getline; print; exit }' "$PM")"
pm_row_outcome="$(awk -F'|' '{ v = $5; gsub(/^ +| +$/, "", v); print v }' <<<"$pm_row")"
assert_eq 1 "$(grep -cxF -- "$pm_row_outcome" <<<"$ff_vocab" || true)" "/pre-merge's example row uses an outcome word ('$pm_row_outcome')"

# -----------------------------------------------------------------------------
section "where the block lives"

table="$(awk -v s="## $SECTION" '$0 == s { on = 1; next } on && /^## / { exit } on && /^\| / { print }' "$SB")"
row="$(grep -F -- "\`$HEADING\`" <<<"$table" || true)"
assert_eq 1 "$(grep -c . <<<"$row" || true)" "state-backend.md's table has a '$HEADING' row"
assert_contains "$row" "a block in the PR body" "its github cell is a PR-body block"
assert_contains "$row" "the newest comment on the work item whose first line is \`$HEADING\`" "its sidecar cell is the newest work-item comment"

nrows=$(( $({ grep -c . <<<"$table" || true; }) - 1 ))   # less the header row; the |--- row does not match "| "
# shellcheck disable=SC2016  # the backticks are markdown being matched, not a command substitution
word="$(sed -n 's/^`backend stamp` decides all \([a-z]*\) rows\..*/\1/p' "$SB")"
num="$(printf 'two 2\nthree 3\nfour 4\nfive 5\nsix 6\nseven 7\n' | awk -v w="$word" '$1 == w { print $2 }')"
assert_eq "$nrows" "${num:-[$word]}" "the sentence counting the table's rows matches the table"

ff_para="$(awk '/^\*\*Then print one outcome line per finding/ { on = 1 } on && /^$/ { exit } on { print }' "$FF")"
assert_contains "$ff_para" "$SECTION" "/fix-findings' outcome-line paragraph cites § $SECTION"
pm_para="$(grep -F -- "$anchor" "$PM" || true)"
assert_contains "$pm_para" "$SECTION" "/pre-merge's block paragraph cites § $SECTION"
# shellcheck disable=SC2016  # the backticks are markdown being matched, not a command substitution
sb_para="$(grep -F -- '`/fix-findings` records each fix run' "$SB" || true)"
assert_contains "$sb_para" "$HEADING" "the fix-run paragraph says where a finding's outcome is recorded"

# -----------------------------------------------------------------------------
section "who writes it, and what happens when nobody can"

assert_contains "$(tr '\n' ' ' <"$FF" | tr -s ' ')" "It produces no stamp, no PR edit, and no merge." "/fix-findings still produces no PR edit"
assert_contains "$pm_para" "were not handed over" "/pre-merge says what it prints when the lines were not handed over"
assert_contains "$pm_para" "Never rebuild them from commit messages or memory" "/pre-merge never reconstructs a round's outcomes"
assert_contains "$pm_para" "no skill gates on it" "/pre-merge says nothing reads the block"
assert_contains "$pm_para" "earlier rows are never rewritten" "rows are appended, never rewritten"
ff_handoff="$(awk '/^## Handoff/ { on = 1 } on { print }' "$FF" | tr '\n' ' ' | tr -s ' ')"
assert_contains "$ff_handoff" "outcome lines" "/fix-findings § Handoff hands the outcome lines to the re-run"
assert_contains "$ff_handoff" "recorded only by a re-run in this session" "the menu says Stop here leaves this round's lines unrecorded"
why="$(awk '/^#### Why the loop does not fix/ { on = 1; next } on && /^#### / { exit } on { print }' "$PM")"
assert_contains "$why" "$HEADING" "§ Why the loop does not fix points at the block"

# -----------------------------------------------------------------------------
section "a guest repo never gets the block on its PR"

assert_eq 1 "$(grep -cF -- "'$HEADING'" "$GF" || true)" "test-guest-footprint.sh puts '$HEADING' in its marker set"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
