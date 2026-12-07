#!/usr/bin/env bash
# test-fix-loop-stop.sh — contract test for the unattended rounds `--rounds`
# starts (/fix-findings § Unattended rounds, /pre-merge § Handoff's
# "When the unattended rounds end").
#
# THE DRIFT CLASS. An exception that outgrows the rule it sits beside. The pack
# says in several places that a model never selects findings
# (chrislacey89/skills#190). The unattended rounds move that boundary by one
# stated step: rounds 2 and 3 fix the Concerns a re-review raised that
# /pre-merge Phase 4's check found supported by the tree, up to a cap of three
# fix rounds. The incident behind it: the owner runs /pre-merge, fixes nearly
# every finding, and re-runs the review, answering the same questions each
# round. The mode was added by the owner's decision before #190's evidence
# exists.
#
# WHAT IT PINS, each side extracted from the real files rather than restated
# here:
#   1. The cap: the number /fix-findings' mode states, the ROUNDS threshold it
#      tests, the number /pre-merge's end rule, its readout example and its
#      § Why the loop does not fix state, and every "rounds 2 and N" in
#      fix-findings, pre-merge, CLAUDE.md, README.md and SYSTEM-OVERVIEW.md,
#      are one number. The round-count block from /fix-findings § Handoff is
#      RUN under bash and zsh against a fixture branch with rounds from before
#      the mode, and reaches that number after the mode's round 1.
#   2. Every section /pre-merge cites as `/fix-findings` § <name> is one
#      heading in /fix-findings, and the disposal label the mode names is one
#      bullet of /pre-merge Phase 4's check and the label /pre-merge's end rule
#      names.
#   3. The outcome words the mode lists as waiting on the human are exactly
#      /fix-findings' outcome table minus the words § Handoff's automatic
#      re-run condition accepts, and the breaker verdicts it lists are exactly
#      the ones that condition refuses, each a verdict Step 3 defines.
#   4. The states /pre-merge's readout paragraph names are exactly the states
#      its example rows use, and the example block has no match for
#      clean|score|N/N.
#   5. Scoped absence: --rounds and "unattended rounds" (any case) do not occur
#      in /pre-merge's Phase 3 section or its delta re-run paragraph, and no
#      bold span in /pre-merge's next-step menu paragraph or /fix-findings
#      § Handoff's menu paragraphs contains --rounds.
#   6. Loop-mode's hand-back: /pre-merge Phase 5 Step 3 says only a human
#      starts a fix, a session with no human to ask fixes nothing, and its one
#      fix-route sentence names /fix-findings and no other skill; the
#      "Not an auto-fixer" row points there. A controller holding the ledger
#      is otherwise left a route around the fix round's checks (#190). The
#      rule is about fixing only: neither passage says the operator is a
#      human, because /lfg records and rolls up the ledger unattended.
#   7. "Fix one anyway": its label is one bold span in /pre-merge's menu
#      paragraph; the record clause after it names the variable the
#      round-count block sets, as round <that + 1>, and its template carries no
#      finding number (#190); /fix-findings hands that variable to every
#      re-run, not only under the unattended rounds (#347, #803).
#   8. /fix-findings § Handoff's menu paragraphs name --rounds in exactly one
#      sentence, about the Fix another finding option, saying it adds no
#      option and recommends nothing (#832: the flag is the human's to type).
#   Each detector in 4 to 7 whose healthy result is zero hits is first run on
#   a planted hit (it must fire) and a near miss (it must not), on text built
#   here, before its zero on the real files is trusted
#   (docs/solutions/testing-patterns/mechanism-generality-lags-the-pattern-2026-08-23.md).

set -uo pipefail

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE CLAUDE_PROJECT_DIR

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FF="$repo_root/fix-findings/SKILL.md"
PM="$repo_root/pre-merge/SKILL.md"
CM="$repo_root/CLAUDE.md"
RM="$repo_root/README.md"
SO="$repo_root/SYSTEM-OVERVIEW.md"
SC_SH="$repo_root/init-pipeline/scripts/sidecar.sh"
for f in "$FF" "$PM" "$CM" "$RM" "$SO" "$SC_SH"; do [ -f "$f" ] || { printf 'FATAL %s is missing\n' "$f"; exit 1; }; done

FLAG='--rounds'
HEADING='## Unattended rounds'

pass=0
fail=0
section() { printf '\n=== %s ===\n' "$1"; }
ok() { printf '  ok   %s\n' "$1"; pass=$((pass + 1)); }
bad() { printf '  FAIL %s\n       %s\n' "$1" "$2"; fail=$((fail + 1)); }
assert_eq() { if [ "$1" = "$2" ]; then ok "$3"; else bad "$3" "expected: $1 / got: $2"; fi; }
# need <value> <what> — an extraction the assertions after it depend on.
need() { [ -n "$1" ] || { printf 'FATAL could not extract %s\n' "$2"; exit 1; }; }

# A file folded to one line, so a phrase that straddles a hard wrap is one string.
fold() { tr '\n' ' ' <"$1" | tr -s ' '; }
# ticks_between <text> <start> <end> — the backticked spans between the first
# <start> and the next <end>, one per line. Offsets come from index() and
# length(), never a byte count, so gawk's character counting agrees.
ticks_between() {
    awk -v a="$2" -v b="$3" '{
        i = index($0, a); if (!i) exit
        s = substr($0, i + length(a)); j = index(s, b); if (!j) exit
        s = substr(s, 1, j - 1)
        while (match(s, /`[^`]+`/)) { print substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH) }
    }' <<<"$1"
}
word_num() { case "$1" in one) echo 1 ;; two) echo 2 ;; three) echo 3 ;; four) echo 4 ;; five) echo 5 ;; *) echo "$1" ;; esac; }

ff_fold="$(fold "$FF")"
mode="$(awk -v h="$HEADING" 'index($0, h) == 1 { on = 1; print; next } on && /^## / { exit } on { print }' "$FF" | tr '\n' ' ' | tr -s ' ')"
need "$mode" "/fix-findings $HEADING"
handoff="$(awk '/^## Handoff/ { on = 1 } on { print }' "$PM")"
end_para="$(grep -m1 '^\*\*When the unattended rounds end' <<<"$handoff" || true)"
need "$end_para" "/pre-merge § Handoff's end-rule paragraph"
example="$(awk '/^\*\*When the unattended rounds end/ { on = 1; next } on && /^```$/ { if (inb) exit; inb = 1; next } inb { print }' "$PM")"
need "$example" "/pre-merge's readout example block"
why="$(awk '/^#### Why the loop does not fix/ { on = 1; next } on && /^#### / { exit } on { print }' "$PM")"
need "$why" "/pre-merge § Why the loop does not fix"

# -----------------------------------------------------------------------------
section "the cap is one number wherever it is stated"

cap_word="$(grep -oE '\*\*The cap is [a-z]+ fix rounds\*\*' <<<"$mode" | awk '{ print $4 }')"
need "$cap_word" "the mode's cap"
cap="$(word_num "$cap_word")"
# shellcheck disable=SC2016  # the backticks are markdown being matched, not a command substitution
assert_eq "$cap" "$(grep -oE '`ROUNDS` is [0-9]+ or more' <<<"$mode" | awk '{ print $3 }')" "the ROUNDS threshold the mode tests is its cap ($cap)"
assert_eq "$cap" "$(word_num "$(grep -oE 'outcome lines is below [a-z]+' <<<"$end_para" | awk '{ print $NF }')")" "/pre-merge's end rule starts a round only below the same cap"
assert_eq "$cap" "$(grep -oE 'ended after round [0-9]+, the cap' <<<"$example" | awk '{ print $4 }' | tr -d ',')" "/pre-merge's readout example ends at the same cap"
assert_eq "$cap" "$(word_num "$(grep -oE 'for at most [a-z]+ fix rounds' <<<"$why" | awk '{ print $4 }')")" "§ Why the loop does not fix states the same cap"
rounds_n="$(for f in "$FF" "$PM" "$CM" "$RM" "$SO"; do fold "$f"; printf '\n'; done | grep -oE 'rounds 2 and [0-9]+' | awk '{ print $4 }' | sort -u)"
need "$rounds_n" "any 'rounds 2 and N'"
assert_eq "$cap" "$rounds_n" "every 'rounds 2 and N' in the five files names the cap as N"

# The round-count block, extracted whole as test-delta-review-scope.sh does,
# and run under each shell against a branch whose rounds are known.
rounds_block="$(awk '
    /^```bash$/ { buf = ""; on = 1; next }
    on && /^```$/ { on = 0; if (index(buf, "round count aborted: sidecar.sh range failed")) { printf "%s", buf; exit } next }
    on { buf = buf $0 "\n" }
' "$FF")"
[ -n "$rounds_block" ] || { printf 'FATAL no round-count block in %s\n' "$FF"; exit 1; }
rounds_block="${rounds_block//<this skill\'s directory>\/references\/sidecar.sh/$SC_SH}"
rounds_block="$(printf '%s\n' "$rounds_block" | sed 's/^W="<the slice[^"]*>"$/W=""/')"
[[ "$rounds_block" == *"$SC_SH"* && "$rounds_block" == *'W=""'* ]] || { printf 'FATAL could not fill the round-count block\n'; exit 1; }

sandbox="$(mktemp -d)"
trap 'rm -rf "$sandbox"' EXIT
export SKILL_KIT_SIDECAR_ROOT="$sandbox/sidecars" SKILL_KIT_RESEARCH_ARCHIVE="$sandbox/archive"
export GIT_CONFIG_GLOBAL="$sandbox/gitconfig" GIT_CONFIG_NOSYSTEM=1
repo="$sandbox/repo"
mkdir -p "$repo"
(
    cd "$repo" || exit 1
    git init -q -b main .
    git config user.email t@example.com && git config user.name t
    printf 'base\n' > base.txt && git add base.txt && git commit -q -m base
    git switch -q -c feature
    printf 'one\n' > one.txt && git add one.txt && git commit -q -m 'feature: one'
    # Two attended rounds before the mode started.
    printf 'a\n' > a.txt && git add a.txt && git commit -q -m "$(printf 'fix: finding 1\n\nFix-Findings-Run: 20261201T090000Z')"
    printf 'b\n' > b.txt && git add b.txt && git commit -q -m "$(printf 'fix: finding 2\n\nFix-Findings-Run: 20261201T100000Z')"
)
[ "$(git -C "$repo" log --format=%B main..feature | grep -c '^Fix-Findings-Run: ' || true)" = 2 ] \
    || { printf 'FATAL fixture setup did not commit two fix rounds\n'; exit 1; }

shells="bash"
if command -v zsh >/dev/null 2>&1; then shells="bash zsh"
elif [ -n "${CI:-}" ]; then bad "zsh is on PATH for the zsh arm" "zsh missing and CI is set"
else printf '  SKIP zsh arm: zsh is not on PATH\n'; fi

# run_rounds <shell> — the round-count block in that shell, printing ROUNDS.
run_rounds() { (cd "$repo" && "$1" -c "$rounds_block"$'\n'"printf '%s' \"\$ROUNDS\"" 2>/dev/null); }
for sh in $shells; do
    assert_eq 2 "$(run_rounds "$sh")" "$sh: the block counts the two rounds from before the mode"
done
(cd "$repo" && printf 'c\n' > c.txt && git add c.txt && git commit -q -m "$(printf 'fix: finding 4\n\nFix-Findings-Run: 20261201T110000Z')")
[ "$(git -C "$repo" log --format=%B main..feature | grep -c '^Fix-Findings-Run: ' || true)" = 3 ] \
    || { printf 'FATAL fixture did not commit the third fix round\n'; exit 1; }
for sh in $shells; do
    assert_eq "$cap" "$(run_rounds "$sh")" "$sh: after the mode's round 1 the block's ROUNDS equals the cap"
done

# -----------------------------------------------------------------------------
section "the names the mode cites resolve"

assert_eq 1 "$(grep -c "^$HEADING\$" "$FF" || true)" "'$HEADING' is one heading in /fix-findings"
# Each citation is the text after "§ " up to the next backtick; it resolves
# when exactly one /fix-findings `## ` heading is a prefix of it that ends at a
# word boundary ("§ Handoff's menu" cites Handoff).
# shellcheck disable=SC2016  # the backticks are markdown being matched, not a command substitution
cited="$(grep -oE '`/fix-findings` § [A-Z][^`]*' "$PM" | sed 's/^`\/fix-findings` § //' | sort -u)"
need "$cited" "the /fix-findings sections /pre-merge cites"
ff_heads="$(sed -n 's/^## //p' "$FF")"
need "$ff_heads" "the /fix-findings ## headings"
while IFS= read -r c; do
    n=0 m=""
    while IFS= read -r h; do
        case "$c" in "$h" | "$h"[!A-Za-z0-9]*) n=$((n + 1)) m="$h" ;; esac
    done <<<"$ff_heads"
    assert_eq 1 "$n" "a citation of \`/fix-findings\` § ${m:-$c} names exactly one ## heading"
done <<<"$cited"
label="$(awk '{ i = index($0, "Phase 4'\''s check marked "); if (!i) exit; s = substr($0, i); if (match(s, /\*\*[^*]+\*\*/)) print substr(s, RSTART, RLENGTH) }' <<<"$mode")"
need "$label" "the disposal label the mode names"
assert_eq 1 "$(grep -cF -- "- $label " "$PM" || true)" "the mode's label $label is one bullet of /pre-merge Phase 4's check"
end_label="$(awk '{ i = index($0, "Phase 4'\''s check marked a Concern "); if (!i) exit; s = substr($0, i); if (match(s, /\*\*[^*]+\*\*/)) print substr(s, RSTART, RLENGTH) }' <<<"$end_para")"
need "$end_label" "the label /pre-merge's end rule names"
assert_eq "$label" "$end_label" "/pre-merge's end rule names the mode's label"

# -----------------------------------------------------------------------------
section "what waits on the human is the outcome table less what the re-run accepts"

ff_vocab="$(awk '
    /^\| Outcome \|/ { on = 1; next }
    on && /^\|---/ { next }
    on && /^\|/ { split($0, c, "|"); v = c[2]; gsub(/^ *`|` *$/, "", v); print v; next }
    on { exit }
' "$FF" | sort -u)"
need "$ff_vocab" "/fix-findings' outcome table"
# shellcheck disable=SC2016
breaker_vocab="$(ticks_between "$ff_fold" 'is the first word of the block'\''s `breaker:` line (' ')' | sort -u)"
need "$breaker_vocab" "the breaker verdicts Step 3 defines"
no_decision="$(ticks_between "$ff_fold" "Nothing needs a decision when every finding's outcome in Step 3's outcome table is" "; item 5's" | sort -u)"
need "$no_decision" "the outcomes § Handoff's re-run condition accepts"
refused_verdicts="$(ticks_between "$ff_fold" "no breaker verdict is" "; and none of" | sort -u)"
need "$refused_verdicts" "the breaker verdicts § Handoff's re-run condition refuses"
waiting="$(ticks_between "$mode" "in the readout at the end:" "Sibling sites a fixer reported" | sort -u)"
need "$waiting" "the mode's waiting-on-the-human list"

expect_out="$(comm -23 <(printf '%s\n' "$ff_vocab") <(printf '%s\n' "$no_decision"))"
got_out="$(comm -12 <(printf '%s\n' "$waiting") <(printf '%s\n' "$ff_vocab"))"
assert_eq "$expect_out" "$got_out" "the mode's waiting outcomes are exactly the outcome table less the re-run condition's"
assert_eq "" "$(comm -23 <(printf '%s\n' "$no_decision") <(printf '%s\n' "$ff_vocab"))" "every outcome the re-run condition accepts is an outcome-table word"
got_verdicts="$(comm -23 <(printf '%s\n' "$waiting") <(printf '%s\n' "$ff_vocab"))"
assert_eq "$refused_verdicts" "$got_verdicts" "the mode's waiting breaker verdicts are exactly the ones the re-run condition refuses"
assert_eq "" "$(comm -23 <(printf '%s\n' "$refused_verdicts") <(printf '%s\n' "$breaker_vocab"))" "each of those is a breaker verdict Step 3 defines"

# -----------------------------------------------------------------------------
section "the readout example uses the states its paragraph names"

# "... with its state: fixed, with its commit; refuted by its fixer, ...; or open."
states="$(awk '{
    a = "with its state: "; i = index($0, a); if (!i) exit
    s = substr($0, i + length(a)); s = substr(s, 1, index(s, ".") - 1)
    n = split(s, p, "; ")
    for (k = 1; k <= n; k++) { t = p[k]; sub(/^or /, "", t); c = index(t, ","); if (c) t = substr(t, 1, c - 1); print t }
}' <<<"$end_para" | sort -u)"
need "$states" "the readout paragraph's states"
rows="$(awk '/^Every finding of the run/ { on = 1; next } on && !NF { exit } on { print }' <<<"$example")"
need "$rows" "the readout example's finding rows"
used="$(while IFS= read -r row; do
    rest="${row#*)}"
    printf '%s\n' "$rest" | sed 's/^ *//' | awk -F '; ' '{ for (k = 1; k <= NF; k++) print $k }'
done <<<"$rows" | while IFS= read -r part; do
    hit=""
    while IFS= read -r st; do case "$part" in "$st"*) hit="$st" ;; esac; done <<<"$states"
    printf '%s\n' "${hit:-UNKNOWN: $part}"
done | sort -u)"
assert_eq "$states" "$used" "the example rows use exactly the states the paragraph names"
# banned_in_example <text> — lines matching clean|score|N/N. Its healthy count
# is zero, so it is run on a planted hit and a near miss before its zero on the
# real block is trusted.
banned_in_example() { grep -ciE 'clean|score|[0-9]+ ?/ ?[0-9]+' <<<"$1" || true; }
for planted in 'Round 3: clean' 'Score: 4' '3/5 findings fixed' '3 / 5 fixed'; do
    assert_eq 1 "$(banned_in_example "$planted")" "self-test: the clean|score|N/N detector fires on '$planted'"
done
assert_eq 0 "$(banned_in_example "$(printf '3 (Concern) fixed at a1b2c3d\n5 (Concern) refuted by its fixer: path:12\n3 of 5 rounds')")" "self-test: the clean|score|N/N detector is silent on a readout with no such word"
assert_eq 0 "$(banned_in_example "$example")" "the readout example block has no match for clean|score|N/N"

# -----------------------------------------------------------------------------
section "scoped absence of the flag"

phase3="$(awk '/^### Phase 3: Architectural Review/ { on = 1 } on && /^### Phase 4/ { exit } on { print }' "$PM")"
need "$phase3" "/pre-merge Phase 3"
delta_para="$(grep -F -- '**On a delta re-run, the delta is the subject and the tree is still readable.**' "$PM" || true)"
need "$delta_para" "/pre-merge's delta re-run paragraph"
# term_hits <term> <text> — lines holding <term>, any case. Healthy is zero, so
# each term is first run on a planted hit and a near miss.
term_hits() { grep -ciF -- "$1" <<<"$2" || true; }
assert_eq 1 "$(term_hits "$FLAG" 'type /fix-findings all --ROUNDS after the numbers')" "self-test: the $FLAG detector fires on a planted flag in another case"
assert_eq 0 "$(term_hits "$FLAG" 'run /pre-merge --loop for more rounds')" "self-test: the $FLAG detector is silent on '--loop ... rounds'"
assert_eq 1 "$(term_hits 'unattended rounds' 'While the Unattended Rounds run, the brief is unchanged')" "self-test: the 'unattended rounds' detector fires on a planted phrase in another case"
assert_eq 0 "$(term_hits 'unattended rounds' 'an unattended round of fixes')" "self-test: the 'unattended rounds' detector is silent on 'unattended round of'"
for t in "$FLAG" "unattended rounds"; do
    assert_eq 0 "$(term_hits "$t" "$phase3")" "no '$t' (any case) in /pre-merge Phase 3"
    assert_eq 0 "$(term_hits "$t" "$delta_para")" "no '$t' (any case) in /pre-merge's delta re-run paragraph"
done
pm_menu="$(grep -m1 '^\*\*Next-step menu\.\*\*' "$PM" || true)"
need "$pm_menu" "/pre-merge's next-step menu paragraph"
ff_menu="$(awk '/^## Handoff/ { h = 1 } h && /^\*\*Next-step menu\.\*\*/ { on = 1 } on && /runtime handoff line/ { exit } on { print }' "$FF" | tr '\n' ' ' | tr -s ' ')"
need "$ff_menu" "/fix-findings § Handoff's menu paragraphs"
# bold_flag_hits <text> — bold spans in <text> that contain the flag. Healthy
# is zero, so it is first run on a planted label and a near miss.
bold_flag_hits() {
    local spans
    spans="$(grep -oE '\*\*[^*]+\*\*' <<<"$1" || true)"
    grep -cF -- "$FLAG" <<<"$spans" || true
}
assert_eq 1 "$(bold_flag_hits "**Fix all unattended (\`/fix-findings all $FLAG\`)**, **Stop here**")" "self-test: the bold-span detector fires on a planted label carrying $FLAG"
assert_eq 0 "$(bold_flag_hits "**Fix a finding on this branch first**: typing $FLAG after the numbers is the human's")" "self-test: the bold-span detector is silent on $FLAG outside a bold span"
need "$(printf '%s\n%s\n' "$pm_menu" "$ff_menu" | grep -oE '\*\*[^*]+\*\*' || true)" "the menus' bold spans"
assert_eq 0 "$(bold_flag_hits "$(printf '%s\n%s\n' "$pm_menu" "$ff_menu")")" "no bold span in either menu contains $FLAG"

# -----------------------------------------------------------------------------
section "loop-mode's hand-back names one fix route"

step3="$(awk '/^#### Step 3 — Write the ledger and hand back/ { on = 1; next } on && /^#### / { exit } on { print }' "$PM" | tr '\n' ' ' | tr -s ' ')"
need "$step3" "/pre-merge Phase 5 Step 3"
assert_eq 1 "$(grep -cF '**Only a human starts a fix.**' <<<"$step3" || true)" "Phase 5 Step 3 says only a human starts a fix"
# route_sentence <text> — the one sentence holding "fix route", split on ". ".
route_sentence() { awk '{ n = split($0, s, /\. /); for (k = 1; k <= n; k++) if (index(s[k], "fix route")) print s[k] }' <<<"$1"; }
# skills_named <text> — the backticked /skill names in <text>, one per line, sorted.
# shellcheck disable=SC2016  # the backticks are markdown being matched, not a command substitution
skills_named() { grep -oE '`/[a-z][a-z-]*`' <<<"$1" | sort -u || true; }
# shellcheck disable=SC2016
assert_eq '`/fix-findings` `/qa`' "$(skills_named "$(route_sentence 'Intro. A fix goes through `/fix-findings` or `/qa`; anything else is not a fix route. Outro')" | tr '\n' ' ' | sed 's/ $//')" "self-test: the route detector reports a second skill planted in the sentence"
route="$(route_sentence "$step3")"
need "$route" "the fix-route sentence in Phase 5 Step 3"
assert_eq 1 "$(printf '%s\n' "$route" | grep -c . || true)" "Phase 5 Step 3 has exactly one fix-route sentence"
# shellcheck disable=SC2016
assert_eq '`/fix-findings`' "$(skills_named "$route")" "the fix-route sentence names /fix-findings and no other skill"
assert_eq 1 "$(grep -cF 'A session with no human to ask fixes nothing.' <<<"$step3" || true)" "a session with no human to ask fixes nothing"
not_row="$(grep -m1 '^- \*\*Not an auto-fixer\.\*\*' "$PM" || true)"
need "$not_row" "/pre-merge's Not an auto-fixer row"
assert_eq 1 "$(grep -cF 'Phase 5 Step 3 names the only fix route' <<<"$not_row" || true)" "the Not an auto-fixer row points at Phase 5 Step 3's fix route"
assert_eq 0 "$(printf '%s\n%s\n' "$step3" "$not_row" | grep -ciF 'operator is a human' || true)" "neither passage says the operator is a human (/lfg acts on the ledger unattended)"

# -----------------------------------------------------------------------------
section "\"Fix one anyway\" carries the branch's own record"

# The label is pinned here for the first time: one bold span, in the menu paragraph.
anyway="$(grep -oE '\*\*Fix one anyway \([^*]+\)\*\*' <<<"$pm_menu" || true)"
need "$anyway" "the Fix one anyway label in /pre-merge's menu paragraph"
assert_eq 1 "$(printf '%s\n' "$anyway" | grep -c . || true)" "the menu paragraph has one Fix one anyway label"
# The variable the round-count block sets in both backend arms.
block_var="$(grep -oE '^ +[A-Z_]+=' <<<"$rounds_block" | tr -d ' =' | sort | uniq -d)"
need "$block_var" "the variable the round-count block sets in both arms"
# The record clause: the sentence after the label that holds a backticked "round <...>" template.
record="$(awk '{ i = index($0, "**Fix one anyway ("); if (!i) exit; s = substr($0, i); n = split(s, p, /\. /); for (k = 1; k <= n; k++) if (index(p[k], "`round <")) { print p[k]; exit } }' <<<"$pm_menu")"
need "$record" "the record clause after the Fix one anyway label"
# shellcheck disable=SC2016  # the backticks are markdown being matched, not a command substitution
assert_eq "$block_var" "$(grep -oE '`[A-Z_]+`' <<<"$record" | tr -d '`' | sort -u)" "the record clause names the ROUNDS variable the round-count block sets ($block_var)"
# shellcheck disable=SC2016
template="$(grep -oE '`round <[^`]+`' <<<"$record" || true)"
need "$template" "the record template"
# no_finding_number <text> — digits left once <placeholders> are removed. Healthy
# is zero, so it is first run on a planted finding number and a near miss.
no_finding_number() { printf '%s\n' "$1" | sed 's/<[^>]*>//g' | grep -cE '[0-9]' || true; }
# shellcheck disable=SC2016
assert_eq 1 "$(no_finding_number '`round <N>; finding 3 was raised on round <N>`')" "self-test: the finding-number detector fires on a planted number"
# shellcheck disable=SC2016
assert_eq 0 "$(no_finding_number '`round <ROUNDS + 1>; <X> of <Y>`')" "self-test: the finding-number detector is silent on numbers inside placeholders"
assert_eq 0 "$(no_finding_number "$template")" "the record template carries no finding number"
assert_eq 1 "$(grep -cE "round <$block_var \\+ 1>" <<<"$template" || true)" "the record states the next round as $block_var + 1"
# The record appears at the threshold /fix-findings' own menu leads with handing
# off (#347), read from both files rather than restated here.
ff_at="$(grep -oE '\*\*At [a-z]+ or more\*\*' <<<"$ff_menu" | head -1 | sed -E 's/^\*\*At ([a-z]+) or more\*\*$/\1/' || true)"
need "$ff_at" "the threshold in /fix-findings' menu (**At <n> or more**)"
pm_at="$(grep -oE "handed this run a \`$block_var\` of [a-z]+ or more" <<<"$pm_menu" | sed -E 's/.* of ([a-z]+) or more$/\1/' || true)"
need "$pm_at" "the threshold before the record clause in /pre-merge's menu"
assert_eq "$ff_at" "$pm_at" "the record is added at the threshold /fix-findings' menu leads with hand-off ($ff_at or more)"
# A re-review that raised no findings has its own wording, not "0 of 0".
# shellcheck disable=SC2016
zero="$(awk '{ i = index($0, "**Fix one anyway ("); if (!i) exit; s = substr($0, i); n = split(s, p, /\. /); for (k = 1; k <= n; k++) if (index(p[k], "raised no findings")) { print p[k]; exit } }' <<<"$pm_menu")"
need "$zero" "the record's wording for a re-review that raised no findings"
# shellcheck disable=SC2016
assert_eq 1 "$(grep -cE "\`round <$block_var \\+ 1>; this re-review raised no findings\`" <<<"$zero" || true)" "a re-review with no findings reads round <$block_var + 1>; this re-review raised no findings"
# /fix-findings hands ROUNDS to every re-run, not only under the unattended rounds.
ff_comes="$(awk '/^## Handoff/ { h = 1 } h && /^- \*\*Comes next by default:\*\*/ { on = 1 } on && /^$/ { exit } on { print }' "$FF" | tr '\n' ' ' | tr -s ' ')"
need "$ff_comes" "/fix-findings § Handoff's Comes next by default bullet"
# shellcheck disable=SC2016
hand="$(awk '{ n = split($0, p, /\. /); for (k = 1; k <= n; k++) if (index(p[k], "hand it the `ROUNDS`") || index(p[k], "Hand it the `ROUNDS`")) print p[k] }' <<<"$ff_comes")"
need "$hand" "the sentence handing ROUNDS to the re-run"
# shellcheck disable=SC2016
case "${hand# }" in
    'Hand it the `ROUNDS`'*'on every run'*) ok "/fix-findings hands ROUNDS to the re-run on every run, not only under the unattended rounds" ;;
    *) bad "/fix-findings hands ROUNDS to the re-run on every run, not only under the unattended rounds" "got: $hand" ;;
esac

# -----------------------------------------------------------------------------
section "/fix-findings' own menu names $FLAG in one clause, as no option"

# Every sentence of /fix-findings § Handoff's menu paragraphs that names the flag.
ff_flag="$(awk '{ n = split($0, p, /\. /); for (k = 1; k <= n; k++) if (index(p[k], "--rounds")) print p[k] }' <<<"$ff_menu")"
need "$ff_flag" "a sentence naming $FLAG in /fix-findings § Handoff's menu paragraphs"
assert_eq 1 "$(printf '%s\n' "$ff_flag" | grep -c . || true)" "one sentence of /fix-findings' menu names $FLAG"
assert_eq 1 "$(grep -cF '**Fix another finding**' <<<"$ff_flag" || true)" "that sentence is about the Fix another finding option"
assert_eq 1 "$(grep -cF 'adds no option and recommends nothing' <<<"$ff_flag" || true)" "that sentence says naming it adds no option and recommends nothing"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
