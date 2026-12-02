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
# WHAT IT PINS, each side extracted from the real files rather than restated
# here (a list in this file would be a fourth copy of the thing under test):
#   1. /fix-findings' outcome table against the words /pre-merge accepts, both
#      directions, and each word against its use elsewhere in /fix-findings.
#   2. The outcome line's seven cells against the columns of /pre-merge's block
#      template, and that template's example outcome against the table.
#   2a. The two `Chosen by` values /fix-findings defines against the two
#      /pre-merge accepts, both directions, and the template's example rows
#      against them.
#   3. state-backend.md's table has the block's row, its row count matches the
#      sentence that counts it, and the two skills cite that section.
#   4. test-guest-footprint.sh carries the block's heading in its marker set.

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
    s = substr($0, index($0, a) + length(a)); s = substr(s, index(s, "— ") + length("— ")); s = substr(s, 1, index(s, " —") - 1);
    while (match(s, /`[^`]+`/)) { print substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH) }
}')"
assert_eq "$(sort <<<"$ff_vocab")" "$(sort <<<"$pm_vocab")" "/pre-merge accepts exactly the words /fix-findings defines"

# -----------------------------------------------------------------------------
section "the line's shape"

# The shape line: seven cells, written once, in /fix-findings.
shape="$(grep -E '^\| <run id> \| <n> \| ' "$FF" || true)"
assert_eq 1 "$(grep -c . <<<"$shape" || true)" "/fix-findings states the line's shape once"
cells() { awk -F'|' '{ print NF - 2 }' <<<"$1"; }
assert_eq 7 "$(cells "$shape")" "the shape has seven cells: run, finding, claim, outcome, commit, breaker, chosen by"

# /pre-merge's block template has the same seven columns, under the heading.
pm_header="$(awk -v h="$HEADING" '$0 == h { on = 1; next } on && /^\| / { print; exit }' "$PM")"
assert_eq "$(cells "$shape")" "$(cells "$pm_header")" "/pre-merge's block template has as many columns as the line has cells"
pm_row="$(awk -v h="$HEADING" '$0 == h { on = 1; next } on && /^\|---/ { getline; print; exit }' "$PM")"
pm_row_outcome="$(awk -F'|' '{ v = $5; gsub(/^ +| +$/, "", v); print v }' <<<"$pm_row")"
assert_eq 1 "$(grep -cxF -- "$pm_row_outcome" <<<"$ff_vocab" || true)" "/pre-merge's example row uses an outcome word ('$pm_row_outcome')"

# -----------------------------------------------------------------------------
section "the Chosen by values"

# /fix-findings: the backticked values in the sentence that defines the cell,
# less the flag it names. /pre-merge: the backticked values between the two
# em-dashes after its anchor, read as the outcome words are.
# shellcheck disable=SC2016  # the backticks are markdown being matched, not a command substitution
ff_chosen="$(tr '\n' ' ' <"$FF" | tr -s ' ' | awk -v a='`<chosen by>` is ' -v b='`<outcome>` is exactly' '{
    i = index($0, a); if (!i) exit
    s = substr($0, i + length(a)); s = substr(s, 1, index(s, b) - 1)
    while (match(s, /`[^`]+`/)) { v = substr(s, RSTART + 1, RLENGTH - 2); if (v !~ /^-/) print v; s = substr(s, RSTART + RLENGTH) }
}' | sort -u)"
assert_eq 2 "$(grep -c . <<<"$ff_chosen" || true)" "/fix-findings defines two Chosen by values"
# shellcheck disable=SC2016
c_anchor='chosen-by cell is one of the two values that step defines'
pm_chosen="$(printf '%s\n' "$pm_line" | awk -v a="$c_anchor" '{
    i = index($0, a); if (!i) exit
    s = substr($0, i + length(a)); s = substr(s, index(s, "— ") + length("— ")); s = substr(s, 1, index(s, " —") - 1);
    while (match(s, /`[^`]+`/)) { print substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH) }
}' | sort -u)"
assert_eq 1 "$([ -n "$pm_chosen" ] && echo 1 || echo 0)" "/pre-merge names the Chosen by values it accepts"
assert_eq "$ff_chosen" "$pm_chosen" "/pre-merge accepts exactly the Chosen by values /fix-findings defines"
pm_rows_chosen="$(awk -v h="$HEADING" '$0 == h { on = 1; next } on && /^\|---/ { rows = 1; next } rows && /^\|/ { n = split($0, c, "|"); v = c[n - 1]; gsub(/^ +| +$/, "", v); print v; next } rows { exit }' "$PM" | sort -u)"
assert_eq 1 "$([ -n "$pm_rows_chosen" ] && echo 1 || echo 0)" "/pre-merge's example rows have a Chosen by cell to check"
assert_eq "" "$(comm -23 <(printf '%s\n' "$pm_rows_chosen") <(printf '%s\n' "$ff_chosen"))" "/pre-merge's example rows use only Chosen by values ($(tr '\n' ',' <<<"$pm_rows_chosen" | sed 's/,$//'))"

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

# -----------------------------------------------------------------------------
section "a guest repo never gets the block on its PR"

assert_eq 1 "$(grep -cF -- "'$HEADING'" "$GF" || true)" "test-guest-footprint.sh puts '$HEADING' in its marker set"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
