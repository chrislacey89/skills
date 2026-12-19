#!/usr/bin/env bash
# test-prose-fix-disposition.sh — /fix-findings' after-state vocabulary and the
# report block that prints it must agree, and every citation of a section of
# docs/restated-claims.md must name a section that exists.
#
# THE INCIDENT (chrislacey89/skills#358, child of #357). A /pre-merge finding
# about a sentence was fixed by rewording the sentence. The post-fix /pre-merge
# re-run takes the fix commits as its subject, so it reviewed the new sentence,
# and round two raised more Concerns than round one — three of its four written
# by round one's fixes. #358 gave /fix-findings a closed action set for a
# finding about what a sentence claims (delete it, or point it at the canonical
# statement), an after-state the controller reads off the fix and the Step 3
# report block prints, and a list in docs/restated-claims.md of the kinds of
# text that are not prose contracts, cited by /fix-findings Step 1 and by
# /pre-merge's Severity Classification.
#
# WHAT IT PINS, each side extracted from the real files:
#   1. The first column of fix-findings/SKILL.md's `| After-state |` table
#      against the after-states printed on the `Finding N — ` lines of Step 3's
#      report block. A cell with no `<placeholder>` must equal a printed
#      after-state; a cell ending in one must be printed as its stem, a space,
#      and text. Both directions: every cell is printed, and every printed
#      after-state is a cell.
#   2. Every `restated-claims.md § *X*` citation in the tracked-plus-untracked
#      markdown (CHANGELOG.md and docs/solutions/ excluded as dated history)
#      names a `## ` heading of docs/restated-claims.md, and the two files #358
#      made cite the kinds section still do.
#   3. A detector: no scanned line contains two or more of the kinds section's
#      bullets as case-insensitive fixed strings.
#
#   4. Step 1's footprint check (#804): the one-line call of
#      fix-findings/scripts/footprint.sh that Step 1 carries, run as written
#      under bash and zsh on planted fixes inside and outside their findings.
#      A call that moves below Step 1, past the breaker, is not found and
#      fails the suite, and so does a Step 1 that carries the mechanics again.
#   5. Step 1's supplied-text block (#805), run as written under bash and zsh:
#      a fix passes only as the parent file with that one sentence replaced.
#   6. The fixer's numbered brief in Step 1, item by item: each rule that
#      bounds what a fixer may do is still in the item that states it. Item 4
#      allows only constructs the repo already uses (#829 is one fix round
#      that added a check its finding never asked for). Item 5 rules out
#      `git stash`: refs/stash is not a per-worktree ref, so a pop can apply
#      another worktree's entry (#334 left push and pop allowed in the guard).
#      Item 6 commits through the repo's hooks and reports a refused commit as
#      `blocked` (#803; /pre-merge leaves lint and tests to the hooks).
#   7. Step 3's sibling block (#856), run as written under bash and zsh on a
#      branch stacked on a sibling, with the base moved on since. It prints the
#      number of sibling lines and marks each site by whether this branch
#      changed its file. A mark read from the wrong base is wrong on every site
#      and looks right, so each wrong base has a case that goes red. The
#      question beside it still recommends neither option and keeps every site.
#
# NOT PINNED: the number of kinds. A count here would be a second statement of
# the list.
#
# HELD BY REVIEW, NOT BY THIS SUITE: whether a fixer refrains from rewording,
# whether a fixer obeys the rules section 8 finds in its brief, whether the
# controller runs the word-diff check and reverts, whether a
# reviewer applies the Suggestion cap, and a restatement of the list in other
# words. Each is a property of what prose instructs or means, which a string
# comparison cannot decide — see
# docs/solutions/testing-patterns/prose-contract-tests-are-restated-claims-2026-08-27.md
# and docs/solutions/testing-patterns/a-planted-term-cannot-discriminate-meaning-2026-09-04.md.
#
# PORTABILITY: re-execs under /bin/bash when available, as
# test-restated-review-operatives.sh does, so every macOS run exercises bash
# 3.2. No bash-4 builtins.
if [ -z "${PROSE_FIX_DISPOSITION_REEXEC:-}" ] && [ -x /bin/bash ]; then
    PROSE_FIX_DISPOSITION_REEXEC=1 exec /bin/bash "$0" "$@"
fi

set -euo pipefail
export LC_ALL=C

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$repo_root"

fix_findings_skill="$repo_root/fix-findings/SKILL.md"
restated_claims="$repo_root/docs/restated-claims.md"
review_checklist="$repo_root/pre-merge/review-checklist.md"
manifest="$repo_root/scripts/skill-references.manifest"
self_rel="scripts/test-prose-fix-disposition.sh"

pass=0
fail=0

section() { printf '\n=== %s ===\n' "$1"; }
ok() { printf '  ok   %s\n' "$1"; pass=$((pass + 1)); }
bad() {
    printf '  FAIL %s\n' "$1"
    if [ $# -ge 2 ]; then printf '       %s\n' "$2"; fi
    fail=$((fail + 1))
}
fatal() { printf 'FATAL: %s\n' "$1" >&2; exit 2; }

[ -f "$fix_findings_skill" ] || fatal "not found: $fix_findings_skill"
[ -f "$restated_claims" ] || fatal "not found: $restated_claims"
[ -f "$review_checklist" ] || fatal "not found: $review_checklist"
[ -f "$manifest" ] || fatal "not found: $manifest"

# ============================================================================
# Shared extractors — every one of these is called by BOTH a live check below
# AND a self-test in section 4, on the same real extracted text. Duplicating
# any of these into a second copy for the self-tests is exactly the shape
# scripts/test-duplicate-guard-programs.sh exists to fail.
# ============================================================================

# extract_afterstate_table <file> — the raw markdown table (header, separator,
# and body rows), verbatim, whose header row starts "| After-state |".
extract_afterstate_table() {
    awk '
        /^\| *After-state *\|/ { intable = 1 }
        intable {
            if ($0 !~ /^\|/) exit
            print
        }
    ' "$1"
}

# extract_afterstate_stems <table_text> — one "stem<TAB>mode" record per body
# row (the header and the |---| separator are rows 1 and 2 and are skipped):
# the first column with backticks stripped. A cell ending in " <placeholder>"
# has it stripped and is matched as a prefix; any other cell is matched exactly,
# so a cell renamed to a prefix of the printed word (`delete` for `deleted`)
# still disagrees.
extract_afterstate_stems() {
    # shellcheck disable=SC2016  # the backticks are literal markdown, not a command substitution
    printf '%s\n' "$1" | awk '
        NR <= 2 { next }
        /^\|/ {
            cell = $0
            sub(/^\|[ \t]*/, "", cell)
            sub(/\|.*/, "", cell)
            gsub(/^[ \t]+|[ \t]+$/, "", cell)
            gsub(/^`|`$/, "", cell)
            mode = "exact"
            if (sub(/ <[^>]*>$/, "", cell)) mode = "prefix"
            print cell "\t" mode
        }
    '
}

# extract_step3_block <file> — the plain ``` fenced block (never ```bash)
# inside the "### Step 3" section, up to the next ## or ### heading, whose
# body contains at least one "Finding N — " line. Fence lines excluded from
# the printed text.
extract_step3_block() {
    awk '
        /^### Step 3/ { insection = 1; next }
        insection && !inblock && /^(##|###) / { insection = 0 }
        insection && /^```$/ {
            if (!inblock) { inblock = 1; buf = ""; hasfinding = 0; next }
            if (hasfinding) { printf "%s", buf; exit }
            inblock = 0; next
        }
        insection && inblock {
            buf = buf $0 "\n"
            if ($0 ~ /^Finding [0-9]+ — /) hasfinding = 1
        }
    ' "$1"
}

# extract_used_token_records <block_text> — one "raw_line<TAB>token" record per
# Finding line that contributes a used token, per the rule this suite's header
# states:
#   `fixed at <sha>, X`  -> X
#   `Y at <sha>`, Y != "fixed" -> Y
#   a bare `fixed at <sha>` -> nothing (no record)
# raw_line is the original "Finding N — …" line verbatim — section 4's mutation
# needs the whole line, not just the token, to target the right occurrence
# when the token text also appears elsewhere in the block as ordinary prose.
# Pure bash regex — no awk/sed here, and no pipe into an early-exiting reader.
extract_used_token_records() {
    local block="$1"
    local pat_finding='^Finding [0-9]+ — (.*)$'
    local pat1='^fixed at [0-9a-f]+, (.+)$'
    local pat2='^([^,]+) at [0-9a-f]+'
    local line remainder
    while IFS= read -r line; do
        [[ "$line" =~ $pat_finding ]] || continue
        remainder="${BASH_REMATCH[1]}"
        if [[ "$remainder" =~ $pat1 ]]; then
            printf '%s\t%s\n' "$line" "${BASH_REMATCH[1]}"
        elif [[ "$remainder" =~ $pat2 ]] && [ "${BASH_REMATCH[1]}" != "fixed" ]; then
            printf '%s\t%s\n' "$line" "${BASH_REMATCH[1]}"
        fi
    done <<< "$block"
}

# extract_used_tokens <block_text> — the token column of extract_used_token_records.
extract_used_tokens() {
    extract_used_token_records "$1" | cut -f2
}

# stem_matches <stem> <mode> <token> — exact: the token is the stem. prefix:
# the token is the stem, a space, and at least one more character. Substring
# expansion rather than a case pattern, so a stem is compared as text and never
# read as a glob.
stem_matches() {
    local stem="$1" mode="$2" tok="$3"
    if [ "$mode" = "prefix" ]; then
        [ "${#tok}" -gt "$((${#stem} + 1))" ] && [ "${tok:0:$((${#stem} + 1))}" = "$stem " ]
    else
        [ "$tok" = "$stem" ]
    fi
}

# vocab_mismatches <table_text> <block_text> — one line per direction of
# disagreement between the writer's stems and the reader's used tokens.
# Silent (no output) when they agree. Internally re-derives stems and tokens
# from the two text blobs via the extractors above, so a mutation of either
# blob is read by the SAME parsing the live check uses.
vocab_mismatches() {
    local table_text="$1" block_text="$2"
    local stems tokens stem mode tok matched
    stems="$(extract_afterstate_stems "$table_text")"
    tokens="$(extract_used_tokens "$block_text")"
    while IFS=$'\t' read -r stem mode; do
        [ -n "$stem" ] || continue
        matched=0
        while IFS= read -r tok; do
            [ -n "$tok" ] || continue
            if stem_matches "$stem" "$mode" "$tok"; then matched=1; break; fi
        done <<< "$tokens"
        if [ "$matched" -eq 0 ]; then
            printf 'stem %s (After-state table) has no matching token in the Step 3 report block\n' "$stem"
        fi
    done <<< "$stems"
    while IFS= read -r tok; do
        [ -n "$tok" ] || continue
        matched=0
        while IFS=$'\t' read -r stem mode; do
            [ -n "$stem" ] || continue
            if stem_matches "$stem" "$mode" "$tok"; then matched=1; break; fi
        done <<< "$stems"
        if [ "$matched" -eq 0 ]; then
            printf 'token %s (Step 3 report block) matches no stem in the After-state table\n' "$tok"
        fi
    done <<< "$tokens"
}

# extract_headings <file> — the "## " heading texts, one per line, verbatim.
extract_headings() {
    grep -E '^## ' "$1" | sed -E 's/^## //'
}

# extract_citations <file> — one "line<TAB>section" record per match of the
# ERE  restated-claims\.md\)? § \*[^*]+\*  found in the file.
extract_citations() {
    grep -noE 'restated-claims\.md\)? § \*[^*]+\*' "$1" \
        | sed -E 's/^([0-9]+):.*§ \*([^*]+)\*.*$/\1\t\2/'
}

# find_unresolved_citations <headings_text> <citations_text> — <citations_text>
# is "loc<TAB>section" records (one per line); prints the ones whose section is
# not an exact match against a heading in <headings_text>.
find_unresolved_citations() {
    local headings="$1" citations="$2"
    local loc sec
    while IFS=$'\t' read -r loc sec; do
        [ -n "$sec" ] || continue
        if ! grep -qxF -- "$sec" <<< "$headings"; then
            printf '%s\t%s\n' "$loc" "$sec"
        fi
    done <<< "$citations"
}

# WIANPC_HEADING names one specific docs/restated-claims.md heading, used both
# to scope section 3's bullet extraction below and to pin section 2's
# set-membership check. It is a literal because nothing else in the tree can
# select "which of several headings" is meant — but it is written exactly
# ONCE, here, and every use below reads this variable rather than re-typing
# the string. If the heading is ever renamed, extract_kind_bullets's own FATAL
# (zero kinds extracted) fires before anything downstream reports a false
# clean run.
WIANPC_HEADING="What is not a prose contract"

# extract_kind_bullets <file> — the "- " bullet texts under
# "## $WIANPC_HEADING", up to the next "## " heading.
extract_kind_bullets() {
    awk -v heading="## $WIANPC_HEADING" '
        $0 == heading { insection = 1; next }
        insection && /^## / { exit }
        insection && /^- / { sub(/^- /, ""); print }
    ' "$1"
}

# bundled_restated_claims_copies <manifest_file> — every skill's bundled copy
# path for docs/restated-claims.md, derived from the manifest rather than
# hand-listed (today: tdd, pre-merge, execute, fix-findings — but this reads
# whatever the manifest currently says).
bundled_restated_claims_copies() {
    awk '!/^#/ && NF == 2 && $1 == "docs/restated-claims.md" { print $2 "/references/restated-claims.md" }' "$1"
}

# kind_restatement_hits <kinds_joined_by_SOH> <file> — "file:line" for every
# physical line in <file> carrying two or more of the joined kind phrases,
# case-insensitive, as fixed strings.
SOH="$(printf '\001')"
kind_restatement_hits() {
    awk -v kinds="$1" -v SOH="$SOH" '
        BEGIN {
            nk = split(kinds, karr, SOH)
            for (i = 1; i <= nk; i++) karr[i] = tolower(karr[i])
        }
        {
            line = tolower($0)
            cnt = 0
            for (i = 1; i <= nk; i++) if (index(line, karr[i]) > 0) cnt++
            if (cnt >= 2) printf "%s:%d\n", FILENAME, FNR
        }
    ' "$2"
}

# ============================================================================
section "1. After-state vocabulary — writer (Step 1 table) vs reader (Step 3 block)"
# ============================================================================

real_table_text="$(extract_afterstate_table "$fix_findings_skill")"
[ -n "$real_table_text" ] || fatal "no markdown table with a header row starting '| After-state |' found in $fix_findings_skill — the table this suite pins is shaped differently than expected; report this rather than editing the subject file to fit."

real_stems="$(extract_afterstate_stems "$real_table_text")"
stem_count="$(printf '%s\n' "$real_stems" | grep -c . || true)"
[ "$stem_count" -ge 1 ] || fatal "extracted 0 after-state stems from the table in $fix_findings_skill. Refusing to report a vacuous pass."
printf 'writer stems (%d): %s\n' "$stem_count" "$(printf '%s\n' "$real_stems" | cut -f1 | tr '\n' '|')"

real_block_text="$(extract_step3_block "$fix_findings_skill")"
[ -n "$real_block_text" ] || fatal "no plain \`\`\` fenced block inside '### Step 3' containing a 'Finding N — ' line found in $fix_findings_skill — the report block this suite pins is shaped differently than expected; report this rather than editing the subject file to fit."

real_tokens="$(extract_used_tokens "$real_block_text")"
token_count="$(printf '%s\n' "$real_tokens" | grep -c . || true)"
[ "$token_count" -ge 1 ] || fatal "extracted 0 used after-state tokens from the Step 3 block in $fix_findings_skill. Refusing to report a vacuous pass."
printf 'reader tokens (%d): %s\n' "$token_count" "$(printf '%s' "$real_tokens" | tr '\n' '|')"

mismatches="$(vocab_mismatches "$real_table_text" "$real_block_text")"
if [ -z "$mismatches" ]; then
    ok "every After-state cell is printed in the Step 3 block, and every after-state printed there is a cell (exact, or stem-space-text for a <placeholder> cell)"
else
    bad "the After-state table and the Step 3 report block disagree on vocabulary" "$mismatches"
fi

# The `fixed` verdict's named field for skipped leftovers (#686 box 3): the
# fixer's report rule names the field, and the Step 3 report block prints it.
# The field name is read off the rule, so renaming it in one place reddens this.
report_rule="$(awk '/^The fixer reports back:/ { on = 1 } on { print } on && /Nothing else\./ { exit }' "$fix_findings_skill")"
[ -n "$report_rule" ] || fatal "no 'The fixer reports back:' paragraph found in $fix_findings_skill"
# shellcheck disable=SC2016  # the backticks are literal markdown being matched
leftover_field="$(printf '%s\n' "$report_rule" | { grep -oE '`[a-z]+:` field' || true; } | head -1 | sed -E 's/^`([a-z]+:)` field$/\1/')"
if [ -z "$leftover_field" ]; then
    bad "the fixer's report rule names a field for skipped leftovers" "no \`name:\` field in: $report_rule"
elif grep -qE "^ +$leftover_field " <<<"$real_block_text"; then
    ok "the fixer's report rule names a $leftover_field field, and the Step 3 report block prints one"
else
    bad "the Step 3 report block prints no $leftover_field line, though the fixer's report rule names that field"
fi

# ============================================================================
section "2. Every restated-claims.md § *Section* citation names a real heading"
# ============================================================================

md_population="$(git ls-files --cached --others --exclude-standard -- '*.md' \
    | grep -vxF 'CHANGELOG.md' \
    | grep -v '^docs/solutions/' || true)"
md_pop_count="$(printf '%s\n' "$md_population" | grep -c . || true)"
[ "$md_pop_count" -ge 50 ] || fatal "markdown population is $md_pop_count file(s); expected at least 50. git ls-files or the exclusion filtering broke. Refusing to report a vacuous pass."

real_headings="$(extract_headings "$restated_claims")"
heading_count="$(printf '%s\n' "$real_headings" | grep -c . || true)"
[ "$heading_count" -ge 1 ] || fatal "extracted 0 '## ' headings from $restated_claims. Refusing to report a vacuous pass."

all_citations=""
while IFS= read -r f; do
    [ -n "$f" ] || continue
    [ -f "$f" ] || continue
    while IFS=$'\t' read -r ln sec; do
        [ -n "$sec" ] || continue
        all_citations="$all_citations$f:$ln"$'\t'"$sec"$'\n'
    done < <(extract_citations "$f")
done <<< "$md_population"

citation_count="$(printf '%s' "$all_citations" | grep -c . || true)"
[ "$citation_count" -ge 1 ] || fatal "found 0 'restated-claims.md § *Section*' citations across $md_pop_count markdown files. Refusing to report a vacuous pass."
printf 'citations found: %d, across %d markdown files, %d headings in the canon\n' "$citation_count" "$md_pop_count" "$heading_count"

unresolved="$(find_unresolved_citations "$real_headings" "$all_citations")"
if [ -z "$unresolved" ]; then
    ok "every citation of the form restated-claims.md § *Section* names a heading that exists in $restated_claims"
else
    bad "some citations name a heading that does not exist in the canon" "$unresolved"
fi

wianpc_citers="$(printf '%s' "$all_citations" | awk -F'\t' -v sec="$WIANPC_HEADING" '$2 == sec { split($1, a, ":"); print a[1] }' | sort -u)"
# coverage: enumerated — the two files #358 wrote a citation of this section
# into. Not derivable: the set is "the sites that must keep citing it", a
# property of the change, not of the tree. A new citer is checked above.
for required in "fix-findings/SKILL.md" "pre-merge/review-checklist.md"; do
    if grep -qxF -- "$required" <<< "$wianpc_citers"; then
        ok "$required is among the files citing § *$WIANPC_HEADING*"
    else
        bad "$required does not cite § *$WIANPC_HEADING*" "citers found: $(printf '%s' "$wianpc_citers" | tr '\n' ' ')"
    fi
done

# ============================================================================
section "3. Verbatim-restatement detector for the 'what is not a prose contract' kinds"
# ============================================================================

real_kinds="$(extract_kind_bullets "$restated_claims")"
kind_count="$(printf '%s\n' "$real_kinds" | grep -c . || true)"
[ "$kind_count" -ge 1 ] || fatal "extracted 0 kind bullets from '## $WIANPC_HEADING' in $restated_claims. Refusing to report a vacuous pass."
# Deliberately not printed as "$kind_count kinds: ..." anywhere a reader could
# treat it as a pin — this suite states the detector's reach, never the list's
# size, per docs/solutions/testing-patterns/prose-contract-tests-are-restated-claims-2026-08-27.md.

kinds_joined="$(printf '%s' "$real_kinds" | tr '\n' "$SOH")"
kinds_joined="${kinds_joined%"$SOH"}"

exclude_list="$(mktemp)"
trap 'rm -f "$exclude_list"' EXIT
{
    printf 'docs/restated-claims.md\n'
    printf 'CHANGELOG.md\n'
    printf '%s\n' "$self_rel"
    bundled_restated_claims_copies "$manifest"
} > "$exclude_list"

corpus_population="$(git ls-files --cached --others --exclude-standard \
    | grep -v '^docs/solutions/' \
    | grep -vxFf "$exclude_list" || true)"
corpus_pop_count="$(printf '%s\n' "$corpus_population" | grep -c . || true)"
[ "$corpus_pop_count" -ge 50 ] || fatal "corpus population is $corpus_pop_count file(s); expected at least 50. git ls-files or the exclusion filtering broke. Refusing to report a vacuous pass."

restatement_hits=""
scanned_text_files=0
while IFS= read -r f; do
    [ -n "$f" ] || continue
    [ -f "$f" ] || continue
    if grep -Iq '' -- "$f" 2>/dev/null; then
        scanned_text_files=$((scanned_text_files + 1))
        h="$(kind_restatement_hits "$kinds_joined" "$f")"
        if [ -n "$h" ]; then
            restatement_hits="$restatement_hits$h"$'\n'
        fi
    fi
done <<< "$corpus_population"

if [ -z "$restatement_hits" ]; then
    ok "no line in $scanned_text_files scanned files contains two or more of the list's bullets verbatim (case-insensitive)"
else
    bad "some lines restate two or more kinds verbatim" "$restatement_hits"
fi

# ============================================================================
section "4. Self-tests — the assertions above can go red"
# ============================================================================

# --- 1. Drop the table row whose stem is the first derived stem ------------
first_stem="$(printf '%s\n' "$real_stems" | head -n1 | cut -f1 || true)"
first_body_row="$(printf '%s\n' "$real_table_text" | awk 'NR==3')"
[ -n "$first_body_row" ] || fatal "self-test setup: could not read the first body row of the After-state table."
mutated_table_text="$(printf '%s\n' "$real_table_text" | grep -vxF -- "$first_body_row")"
[ "$mutated_table_text" != "$real_table_text" ] || fatal "self-test setup: dropping the first body row did not change the table text."
self1="$(vocab_mismatches "$mutated_table_text" "$real_block_text")"
if [ -n "$self1" ]; then
    ok "self-test: dropping the '$first_stem' row from the table makes vocab_mismatches non-empty"
else
    bad "self-test FAILED: dropping the '$first_stem' row left vocab_mismatches empty — the check cannot see a missing table row"
fi

# --- 1b. Rename an exact cell to a prefix of the word the block prints -----
# A prefix comparison passes this (`delete` prefixes `deleted`); exact matching
# must not. The cell is rewritten inside the real table text.
first_exact_stem="$(printf '%s\n' "$real_stems" | awk -F'\t' '$2 == "exact" { print $1; exit }')"
[ "${#first_exact_stem}" -ge 2 ] || fatal "self-test setup: no exact After-state cell of two or more characters to shorten."
bt="$(printf '\140')"
cell_old="$bt$first_exact_stem$bt"
cell_new="$bt${first_exact_stem%?}$bt"
shortened_table_text="${real_table_text/$cell_old/$cell_new}"
[ "$shortened_table_text" != "$real_table_text" ] || fatal "self-test setup: shortening the '$first_exact_stem' cell did not change the table text."
self1b="$(vocab_mismatches "$shortened_table_text" "$real_block_text")"
if [ -n "$self1b" ]; then
    ok "self-test: renaming the '$first_exact_stem' cell to '${first_exact_stem%?}' makes vocab_mismatches non-empty"
else
    bad "self-test FAILED: a cell renamed to a prefix of the printed word left vocab_mismatches empty — the match is a prefix match"
fi

# --- 2. Replace the first used token's text with "removed" -----------------
# Scoped to the specific Finding LINE that produced the first token, not a
# bare whole-block substring swap: the token text can also occur as ordinary
# prose elsewhere in the block (here, "deleted" appears in Finding 3's breaker
# narration before it appears as Finding 4's token), and a naive
# ${block/token/removed} would silently mutate the wrong occurrence.
first_record="$(extract_used_token_records "$real_block_text")"
first_record="${first_record%%$'\n'*}"
[ -n "$first_record" ] || fatal "self-test setup: extract_used_token_records produced no record to mutate."
first_token_line="${first_record%%$'\t'*}"
first_token="${first_record#*$'\t'}"
mutated_token_line="${first_token_line/$first_token/removed}"
[ "$mutated_token_line" != "$first_token_line" ] || fatal "self-test setup: replacing '$first_token' inside its own Finding line did not change that line."
mutated_block_text="${real_block_text/$first_token_line/$mutated_token_line}"
[ "$mutated_block_text" != "$real_block_text" ] || fatal "self-test setup: replacing the first used token's Finding line did not change the block text."
self2="$(vocab_mismatches "$real_table_text" "$mutated_block_text")"
if [ -n "$self2" ]; then
    ok "self-test: replacing the first used token ('$first_token' -> 'removed') makes vocab_mismatches non-empty"
else
    bad "self-test FAILED: replacing the first used token left vocab_mismatches empty — the check cannot see a reworded report line"
fi

# --- 3. A citation to a heading with one character changed -----------------
mutated_heading="${WIANPC_HEADING}s"
grep -qxF -- "$mutated_heading" <<< "$real_headings" && fatal "self-test setup: the mutated heading '$mutated_heading' unexpectedly already exists as a real heading."
self3_citations="$(printf 'selftest:0\t%s\n' "$mutated_heading")"
self3="$(find_unresolved_citations "$real_headings" "$self3_citations")"
if [ -n "$self3" ]; then
    ok "self-test: a citation to '$mutated_heading' (one character changed) is flagged unresolved"
else
    bad "self-test FAILED: a citation to a nonexistent heading was not flagged"
fi

# --- 4. Restatement detector: planted positive and near-miss ----------------
kind1="$(printf '%s\n' "$real_kinds" | sed -n '1p')"
kind2="$(printf '%s\n' "$real_kinds" | sed -n '2p')"
if [ -z "$kind1" ] || [ -z "$kind2" ]; then
    fatal "self-test setup: fewer than 2 kinds extracted; cannot plant a two-kind positive."
fi

plant_dir="$(mktemp -d)"
trap 'rm -f "$exclude_list"; rm -rf "$plant_dir"' EXIT

positive_file="$plant_dir/positive.txt"
nearmiss_file="$plant_dir/nearmiss.txt"
printf 'This line joins %s and %s in one restated sentence.\n' "$kind1" "$kind2" > "$positive_file"
printf 'This line mentions only %s, nothing else from the list.\n' "$kind1" > "$nearmiss_file"

self4_hit="$(kind_restatement_hits "$kinds_joined" "$positive_file")"
if [ -n "$self4_hit" ]; then
    ok "self-test: a planted line joining '$kind1' and '$kind2' is flagged by the restatement detector"
else
    bad "self-test FAILED: the planted two-kind line was not flagged"
fi

self4_miss="$(kind_restatement_hits "$kinds_joined" "$nearmiss_file")"
if [ -z "$self4_miss" ]; then
    ok "self-test: a near-miss line carrying only '$kind1' stays silent"
else
    bad "self-test FAILED: the near-miss line (one kind only) was flagged" "$self4_miss"
fi

# ============================================================================
section "5. The controller's instruction check, run against planted fixes"
# ============================================================================

# INSTRUCTION_CHECK_HEAD is the first line of the fenced block in Step 1 that
# this section runs. Written once; the extractor and its FATAL both read it.
INSTRUCTION_CHECK_HEAD="# Did the words this fix removed include a code span? Then the sentence carried an instruction."

# extract_step_block <file> <n> <head> — the body of the ```bash block in Step
# <n> whose first line is <head>, fences excluded. It stops at the next
# heading, so a Step 1 check that moved past the breaker's spawn is not found.
extract_step_block() {
    awk -v start="### Step $2." -v head="$3" '
        !instep { if (index($0, start) == 1) instep = 1; next }
        !infence && /^###? / { exit }
        /^```bash$/ { infence = 1; first = 1; next }
        infence && first { first = 0; if ($(0) == head) { taking = 1; print; next } }
        infence && /^```$/ { if (taking) exit; infence = 0; next }
        taking { print }
    ' "$1"
}
extract_step1_block() { extract_step_block "$1" 1 "$2"; }

check_block="$(extract_step1_block "$fix_findings_skill" "$INSTRUCTION_CHECK_HEAD")"
[ -n "$check_block" ] || fatal "no \`\`\`bash block starting '$INSTRUCTION_CHECK_HEAD' found in $fix_findings_skill — the controller's instruction check is shaped differently than expected; report this rather than editing the subject file to fit."
for placeholder in 'FIX_SHA="<the SHA the fixer reported>"' 'FILE="<the finding'"'"'s file>"'; do
    grep -qxF -- "$placeholder" <<< "$check_block" || fatal "the instruction check no longer binds its input as: $placeholder"
done

# run_instruction_check <repo> <sha> <file> — the real block, its two
# placeholder lines bound to the fixture, run with the fixture as cwd. Prints
# stdout then "exit=<n>".
run_instruction_check() {
    local repo="$1" sha="$2" file="$3" script rc
    script="$(printf '%s\n' "$check_block" \
        | sed -e "s|^FIX_SHA=\"<the SHA the fixer reported>\"\$|FIX_SHA=\"$sha\"|" \
              -e "s|^FILE=\"<the finding's file>\"\$|FILE=\"$file\"|")"
    rc=0
    (cd "$repo" && bash -c "$script" 2>/dev/null) || rc=$?
    printf 'exit=%s\n' "$rc"
}

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
fixture="$(mktemp -d)"
trap 'rm -f "$exclude_list"; rm -rf "$plant_dir" "$fixture"' EXIT
export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL="$fixture/gitconfig"
git config --file "$GIT_CONFIG_GLOBAL" user.name "Disposition Tester"
git config --file "$GIT_CONFIG_GLOBAL" user.email "tester@example.com"
git config --file "$GIT_CONFIG_GLOBAL" commit.gpgsign false
repo="$fixture/repo"
git init -q "$repo"

# fixture_fix <before> <after> — commits <before> as doc.md, then <after>,
# and prints the second commit's SHA.
fixture_fix() {
    printf '%s\n' "$1" > "$repo/doc.md"
    git -C "$repo" add doc.md
    git -C "$repo" commit -q -m before
    printf '%s\n' "$2" > "$repo/doc.md"
    git -C "$repo" commit -q -am fix
    git -C "$repo" rev-parse HEAD
}

bt="$(printf '\140')"
# PR #708's O2: a pointer replaced a clause that carried `-m`.
o2_sha="$(fixture_fix \
    "Commit with ${bt}git commit --fixup=<sha>${bt}; give ${bt}-m${bt} the message and trailer above. Then check the fold." \
    "Commit with ${bt}git commit --fixup=<sha>${bt}; item 5 states the commit message for each backend. Then check the fold.")"
o2_out="$(run_instruction_check "$repo" "$o2_sha" doc.md)"
if grep -qxF 'instruction check: rejected: carries an instruction' <<< "$o2_out" && grep -qxF 'exit=0' <<< "$o2_out"; then
    ok "a pointer whose removed words include a code span (PR #708's O2) is rejected: carries an instruction"
else
    bad "the O2-shaped pointer was not rejected" "$o2_out"
fi

# PR #708's O1: a false claim with no code span, deleted whole.
o1_sha="$(fixture_fix \
    "Intro line.

The brief says which backend Step 0 found.

Outro line." \
    "Intro line.

Outro line.")"
o1_out="$(run_instruction_check "$repo" "$o1_sha" doc.md)"
if grep -qxF 'instruction check: no code span removed' <<< "$o1_out" && grep -qxF 'exit=0' <<< "$o1_out"; then
    ok "a plain claim deletion with no code span passes the instruction check"
else
    bad "a plain claim deletion was not passed" "$o1_out"
fi

# A pointer that ADDS a code span and removes none: only removed words count.
ptr_sha="$(fixture_fix \
    "Lead. The stamp has one writer. Tail." \
    "Lead. See ${bt}docs/state-backend.md${bt}. Tail.")"
ptr_out="$(run_instruction_check "$repo" "$ptr_sha" doc.md)"
if grep -qxF 'instruction check: no code span removed' <<< "$ptr_out"; then
    ok "a pointer that adds a code span but removes none passes"
else
    bad "a code span on the added side tripped the check" "$ptr_out"
fi

# Fails closed: an unresolvable SHA, and a fix that does not touch the file.
bad_out="$(run_instruction_check "$repo" "0000000000000000000000000000000000000000" doc.md)"
if ! grep -qxF 'exit=0' <<< "$bad_out" && ! grep -q '^instruction check: ' <<< "$bad_out"; then
    ok "an unresolvable SHA aborts the check with no verdict"
else
    bad "an unresolvable SHA produced a verdict or exit 0" "$bad_out"
fi
miss_out="$(run_instruction_check "$repo" "$o2_sha" other.md)"
if ! grep -qxF 'exit=0' <<< "$miss_out" && ! grep -q '^instruction check: ' <<< "$miss_out"; then
    ok "a fix that changes nothing in the named file aborts the check with no verdict"
else
    bad "a fix outside the named file produced a verdict or exit 0" "$miss_out"
fi

# ============================================================================
section "6. The controller's footprint check, called as Step 1 writes it, under bash and zsh (#804)"
# ============================================================================

# FOOTPRINT_CHECK_HEAD is the first line of the fenced block this section runs.
# The check's mechanics live in fix-findings/scripts/footprint.sh, and Step 1
# carries only the one-line call. The call is what a controller copies, so it
# is what runs here, under each shell, with its placeholders bound.
FOOTPRINT_CHECK_HEAD="# Did this fix stay inside what its finding named?"
footprint_script="$repo_root/fix-findings/scripts/footprint.sh"
[ -f "$footprint_script" ] || fatal "not found: $footprint_script"
footprint_block="$(extract_step1_block "$fix_findings_skill" "$FOOTPRINT_CHECK_HEAD")"
[ -n "$footprint_block" ] || fatal "no \`\`\`bash block starting '$FOOTPRINT_CHECK_HEAD' found in Step 1 of $fix_findings_skill, above the breaker"
footprint_call="$(grep -vE '^[[:space:]]*(#|$)' <<< "$footprint_block" || true)"
footprint_dir_ph="<this skill's directory>"
footprint_sha_ph="<the SHA the fixer reported>"
footprint_named_ph='"<first path the finding names>" "<each further path, as its own quoted argument>"'
if [ "$(grep -c . <<< "$footprint_call")" -eq 1 ] && grep -qF -- "\"$footprint_dir_ph/scripts/footprint.sh\"" <<< "$footprint_call"; then
    ok "Step 1 calls scripts/footprint.sh in one line and carries none of its mechanics"
else
    bad "Step 1's footprint block is not one call of scripts/footprint.sh" "$footprint_call"
fi
for placeholder in "$footprint_dir_ph" "\"$footprint_sha_ph\"" "$footprint_named_ph"; do
    grep -qF -- "$placeholder" <<< "$footprint_call" || fatal "the footprint call no longer binds its input as: $placeholder"
done

# sq <text> — <text> as one single-quoted word, for bash and zsh alike.
sq() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

BLOCKED_LINE="footprint: blocked: needs decision"
INSIDE_LINE="footprint: inside"
# The report reaches the human in the verdict's own words.
blocked_token="${BLOCKED_LINE#footprint: }"
if grep -qxF -- "$blocked_token" <<< "$real_tokens"; then
    ok "the Step 3 report block prints the verdict the footprint check blocks with"
else
    bad "the Step 3 report block prints no '$blocked_token'" "tokens: $(printf '%s' "$real_tokens" | tr '\n' '|')"
fi
# The human's yes to the wider change is its own after-state, printed with the
# outside paths, so the /pre-merge re-run can read the decision.
WIDENED_STEM="widened by human:"
if grep -q "^$WIDENED_STEM ." <<< "$real_tokens"; then
    ok "the Step 3 report block prints '$WIDENED_STEM' followed by the outside paths"
else
    bad "the Step 3 report block prints no '$WIDENED_STEM <paths>' after-state" "tokens: $(printf '%s' "$real_tokens" | tr '\n' '|')"
fi

shells=("$BASH")
if command -v zsh >/dev/null 2>&1; then
    shells+=("zsh")
elif [ -n "${CI:-}" ]; then
    bad "zsh arm: zsh is not on PATH and CI is set, so the footprint call was not run under zsh"
else
    printf '  SKIP zsh arm: zsh is not on PATH, so the footprint call was not run under zsh\n'
fi

fp_base="$fixture/footprint-base"
git init -q "$fp_base"
mkdir -p "$fp_base/src" "$fp_base/tests/helpers" "$fp_base/db/migrations"
for f in "src/guard.ts" "src/other.ts" "src/two words.ts" "src/café.ts" "src/guard.spec.ts" "tests/guard.test.ts" "tests/helpers/setup.ts" "tests/data.csv" "package.json" "pnpm-lock.yaml" "schema.sql" "db/migrations/001_init.sql"; do
    printf 'before\n' > "$fp_base/$f"
done
git -C "$fp_base" add -A
git -C "$fp_base" commit -q -m "footprint base"

# footprint_case <shell> <expected line, or "abort"> <label> <named paths> <path written by the fix>...
# A leading "-" deletes the path. A leading "+" appends a line to it and
# removes none. A leading "%" rewrites it as a binary file. Any other path is
# rewritten, which removes its one line. "abort" makes one more commit after
# the fix, so the fix is no longer HEAD. When FP_ALSO is set, the block's
# output must also hold that exact line.
FP_ALSO=
footprint_case() {
    local sh="$1" want="$2" label="$3" named="$4" work f sha script out args rc=0
    shift 4
    work="$(mktemp -d "$fixture/fp.XXXXXX")"
    git clone -q "$fp_base" "$work/repo"
    work="$work/repo"
    for f in "$@"; do
        if [ "${f#-}" != "$f" ]; then
            git -C "$work" rm -q -- "${f#-}"
        elif [ "${f#+}" != "$f" ]; then
            printf 'added\n' >> "$work/${f#+}"
            git -C "$work" add -- "${f#+}"
        elif [ "${f#%}" != "$f" ]; then
            printf 'bin\000ary\n' > "$work/${f#%}"
            git -C "$work" add -- "${f#%}"
        else
            mkdir -p "$(dirname "$work/$f")"
            printf 'after\n' > "$work/$f"
            git -C "$work" add -- "$f"
        fi
    done
    git -C "$work" commit -q -m fix
    sha="$(git -C "$work" rev-parse HEAD)"
    if [ "$want" = abort ]; then
        printf 'later\n' > "$work/src/guard.ts"
        git -C "$work" commit -q -am later
    fi
    args=
    while IFS= read -r f; do args="$args $(sq "$f")"; done <<< "$named"
    script="${footprint_call/"$footprint_dir_ph"/$repo_root/fix-findings}"
    script="${script/"$footprint_sha_ph"/$sha}"
    script="${script/"$footprint_named_ph"/$args}"
    if [ "$sh" = zsh ]; then
        out="$(cd "$work" && zsh -f -c "$script" 2>/dev/null)" || rc=$?
    else
        out="$(cd "$work" && "$sh" -c "$script" 2>/dev/null)" || rc=$?
    fi
    label="${sh##*/}: $label"
    if [ "$want" = abort ]; then
        if [ "$rc" -ne 0 ] && ! grep -q '^footprint: ' <<< "$out"; then ok "$label"; else bad "$label" "exit=$rc: $out"; fi
    elif [ "$rc" -eq 0 ] && grep -qxF -- "$want" <<< "$out" && grep -qE 'files? changed' <<< "$out" \
        && { [ -z "$FP_ALSO" ] || grep -qxF -- "$FP_ALSO" <<< "$out"; }; then
        ok "$label"
    else
        bad "$label" "exit=$rc: $out"
    fi
}

for sh in "${shells[@]}"; do
    footprint_case "$sh" "$INSIDE_LINE" "a fix to the one named file is inside" "src/guard.ts" src/guard.ts
    footprint_case "$sh" "$INSIDE_LINE" "a test file added for the fix is inside" "src/guard.ts" src/guard.ts tests/regression.test.ts
    # tests/regression.test.ts matches both of TEST_FILE's readings, so each
    # reading gets a new file that only it admits.
    footprint_case "$sh" "$INSIDE_LINE" "a new plain-named file under a test directory is inside" "src/guard.ts" src/guard.ts tests/helpers/factory.ts
    footprint_case "$sh" "$INSIDE_LINE" "a new test-named file outside any test directory is inside" "src/guard.ts" src/guard.ts src/regression.spec.ts
    footprint_case "$sh" "$INSIDE_LINE" "two named paths, one with a space and one not ASCII, are inside" $'src/two words.ts\nsrc/café.ts' "src/two words.ts" "src/café.ts"
    footprint_case "$sh" "$INSIDE_LINE" "deleting a named path is inside" "src/other.ts" -src/other.ts
    footprint_case "$sh" "$BLOCKED_LINE" "a second path the finding did not name is outside" "src/guard.ts" src/guard.ts src/other.ts
    footprint_case "$sh" "$BLOCKED_LINE" "a path that only contains a named one is outside" "src/other.ts.bak" src/other.ts
    footprint_case "$sh" "$BLOCKED_LINE" "deleting an unnamed test is outside" "src/guard.ts" src/guard.ts -tests/guard.test.ts
    footprint_case "$sh" "$BLOCKED_LINE" "a new non-test file is outside, even when named" "src/helper.ts" src/helper.ts
    footprint_case "$sh" "$BLOCKED_LINE" "a new file that only contains the word test is outside" "src/guard.ts" src/guard.ts src/latest-news.ts
    footprint_case "$sh" "$BLOCKED_LINE" "a named dependency manifest is outside" "package.json" package.json
    footprint_case "$sh" "$BLOCKED_LINE" "a named lockfile is outside" "pnpm-lock.yaml" pnpm-lock.yaml
    footprint_case "$sh" "$BLOCKED_LINE" "a named schema is outside" "schema.sql" schema.sql
    footprint_case "$sh" "$BLOCKED_LINE" "a named migration is outside" "db/migrations/001_init.sql" db/migrations/001_init.sql
    footprint_case "$sh" "$BLOCKED_LINE" "a new migration is outside, even under a test directory" "src/guard.ts" src/guard.ts tests/migrations/002_add.sql
    footprint_case "$sh" abort "a fix that is no longer HEAD gets no verdict" "src/guard.ts" src/guard.ts
    # A test added to an existing test file the finding did not name (#804's
    # follow-up): inside when the fix removes no line from it, outside when it
    # removes or rewrites one, or cannot be counted.
    footprint_case "$sh" "$INSIDE_LINE" "tests appended to an unnamed existing test file are inside" "src/guard.ts" src/guard.ts +tests/guard.test.ts
    footprint_case "$sh" "$BLOCKED_LINE" "a line appended to an unnamed non-test file is outside" "src/guard.ts" src/guard.ts +src/other.ts
    # An existing file is read by its NAME: a test directory alone does not
    # make a helper or a data file a test. tests/guard.test.ts above matches
    # both the directory and the name, so it cannot tell the two readings apart.
    footprint_case "$sh" "$BLOCKED_LINE" "a line appended to an unnamed helper under a test directory is outside" "src/guard.ts" src/guard.ts +tests/helpers/setup.ts
    footprint_case "$sh" "$BLOCKED_LINE" "a line appended to an unnamed data file under a test directory is outside" "src/guard.ts" src/guard.ts +tests/data.csv
    footprint_case "$sh" "$INSIDE_LINE" "tests appended to an unnamed test-named file outside a test directory are inside" "src/guard.ts" src/guard.ts +src/guard.spec.ts
    FP_ALSO="  existing test changed, not only added to: tests/guard.test.ts"
    footprint_case "$sh" "$BLOCKED_LINE" "an unnamed existing test file with a removed line is outside, under its own label" "src/guard.ts" src/guard.ts tests/guard.test.ts
    footprint_case "$sh" "$BLOCKED_LINE" "an unnamed existing test file rewritten as binary is outside" "src/guard.ts" src/guard.ts %tests/guard.test.ts
    FP_ALSO=
    footprint_case "$sh" "$INSIDE_LINE" "a named existing test file with a removed line is inside" "tests/guard.test.ts" tests/guard.test.ts
done

# ============================================================================
section "7. The controller's supplied-text check, as written, under bash and zsh (#805)"
# ============================================================================

# SUPPLIED_CHECK_HEAD is the first line of the fenced block this section runs.
SUPPLIED_CHECK_HEAD="# Is the committed sentence the supplied one, character for character?"
supplied_block="$(extract_step1_block "$fix_findings_skill" "$SUPPLIED_CHECK_HEAD")"
[ -n "$supplied_block" ] || fatal "no \`\`\`bash block starting '$SUPPLIED_CHECK_HEAD' found in Step 1 of $fix_findings_skill, above the breaker"
supplied_sha_ph='FIX_SHA="<the SHA the fixer reported>"'
supplied_file_ph="FILE=\"<the finding's file>\""
supplied_old_ph='<the sentence the finding anchors on, as it stood before the fix>'
supplied_new_ph="<the replacement sentence, copied from the finding or the human's instruction>"
for placeholder in "$supplied_sha_ph" "$supplied_file_ph" "$supplied_old_ph" "$supplied_new_ph"; do
    grep -qxF -- "$placeholder" <<< "$supplied_block" || fatal "the supplied-text check no longer binds its input as: $placeholder"
done

# The after-state a passing check reports is one the table and the report know.
SUPPLIED_LINE="supplied check: supplied"
DIFFERS_LINE="supplied check: rejected: reworded"
for line in "$SUPPLIED_LINE" "$DIFFERS_LINE"; do
    state="${line#supplied check: }"
    if grep -qxF -- "$state" <<< "$real_tokens"; then
        ok "the Step 3 report block prints '$state', which the supplied-text check gives"
    else
        bad "the Step 3 report block prints no '$state'" "tokens: $(printf '%s' "$real_tokens" | tr '\n' '|')"
    fi
done

# supplied_case <shell> <expected line, or "abort"> <label> <before> <after> <old> <new> [other file]
# [other file] makes the fix commit change a second path as well.
supplied_case() {
    local sh="$1" want="$2" label="$3" before="$4" after="$5" old="$6" new="$7" other="${8:-}"
    local work sha script out rc=0
    work="$(mktemp -d "$fixture/supplied.XXXXXX")"
    git init -q "$work"
    printf '%s\n' "$before" > "$work/doc.md"
    git -C "$work" add doc.md
    git -C "$work" commit -q -m before
    printf '%s\n' "$after" > "$work/doc.md"
    if [ -n "$other" ]; then printf 'extra\n' > "$work/$other"; git -C "$work" add -- "$other"; fi
    git -C "$work" commit -q -am fix
    sha="$(git -C "$work" rev-parse HEAD)"
    script="${supplied_block/"$supplied_sha_ph"/FIX_SHA=$sha}"
    script="${script/"$supplied_file_ph"/FILE=doc.md}"
    script="${script/"$supplied_old_ph"/$old}"
    script="${script/"$supplied_new_ph"/$new}"
    if [ "$sh" = zsh ]; then
        out="$(cd "$work" && zsh -f -c "$script" 2>/dev/null)" || rc=$?
    else
        out="$(cd "$work" && "$sh" -c "$script" 2>/dev/null)" || rc=$?
    fi
    label="${sh##*/}: $label"
    if [ "$want" = abort ]; then
        if [ "$rc" -ne 0 ] && ! grep -q '^supplied check: ' <<< "$out"; then ok "$label"; else bad "$label" "exit=$rc: $out"; fi
    elif [ "$rc" -eq 0 ] && grep -qxF -- "$want" <<< "$out"; then
        ok "$label"
    else
        bad "$label" "exit=$rc: $out"
    fi
}

# The text carries what a shell or awk would rewrite if the block let it: a
# code span, a dollar sign, a backslash, an apostrophe, a glob, and non-ASCII.
sup_old="Run ${bt}deploy --now${bt}, it's safe * always."
sup_new="Run ${bt}deploy --dry-run \$HOME \\n${bt} first — it's [not] safe."
for sh in "${shells[@]}"; do
    supplied_case "$sh" "$SUPPLIED_LINE" "the supplied sentence, verbatim, is supplied" \
        "Lead. $sup_old Tail." "Lead. $sup_new Tail." "$sup_old" "$sup_new"
    supplied_case "$sh" "$SUPPLIED_LINE" "a sentence wrapped over two lines is supplied" \
        $'Lead. One\ntwo. Tail.' $'Lead. Three\nfour. Tail.' $'One\ntwo.' $'Three\nfour.'
    supplied_case "$sh" "$DIFFERS_LINE" "one different character is rejected" \
        "Lead. $sup_old Tail." "Lead. ${sup_new%.}! Tail." "$sup_old" "$sup_new"
    supplied_case "$sh" "$DIFFERS_LINE" "a doubled space is rejected" \
        "Lead. One two. Tail." "Lead. Three  four. Tail." "One two." "Three four."
    supplied_case "$sh" "$DIFFERS_LINE" "the supplied sentence with words added after it is rejected" \
        "Lead. One two. Tail." "Lead. Three four. Mostly. Tail." "One two." "Three four."
    supplied_case "$sh" "$DIFFERS_LINE" "a second edit elsewhere in the file is rejected" \
        "Lead. One two. Tail." "Head. Three four. Tail." "One two." "Three four."
    supplied_case "$sh" "$DIFFERS_LINE" "a second file in the commit is rejected" \
        "Lead. One two. Tail." "Lead. Three four. Tail." "One two." "Three four." other.md
    supplied_case "$sh" abort "an old sentence the parent does not hold gets no verdict" \
        "Lead. One two. Tail." "Lead. Three four. Tail." "Never there." "Three four."
    supplied_case "$sh" abort "an old sentence the parent holds twice gets no verdict" \
        "One two. One two." "Three four. One two." "One two." "Three four."
done

# ============================================================================
section "8. The fixer's brief: the rules each numbered item carries"
# ============================================================================

# BRIEF_HEAD is the line that opens the fixer's numbered instructions in Step 1.
BRIEF_HEAD="The fixer's instructions, in order:"
grep -qxF -- "$BRIEF_HEAD" "$fix_findings_skill" || fatal "no line '$BRIEF_HEAD' in $fix_findings_skill"

# extract_brief_item <file> <n> — the text of item <n> of the fixer's numbered
# instructions, from its "<n>. " line to the next item, the fixer's report, or
# Step 2, fenced blocks included.
extract_brief_item() {
    awk -v head="$BRIEF_HEAD" -v n="$2" '
        /^### Step 2\./ { exit }
        $(0) == head { inbrief = 1; next }
        !inbrief { next }
        /^The fixer reports back:/ { exit }
        $(0) ~ "^" (n + 1) "\\. " { exit }
        $(0) ~ "^" n "\\. " { taking = 1 }
        taking { print }
    ' "$1"
}

# brief_item_has <n> <label> <fixed string>... — every string is in item <n>.
# With BRIEF_LEAD set, only the item's text above its first fenced block counts.
BRIEF_LEAD=
brief_item_has() {
    local n="$1" label="$2" text s missing=
    shift 2
    text="$(extract_brief_item "$fix_findings_skill" "$n")"
    if [ -n "$BRIEF_LEAD" ]; then text="$(printf '%s\n' "$text" | awk '/^ *```/ { exit } { print }')"; fi
    [ -n "$text" ] || fatal "item $n of the fixer's brief not found in $fix_findings_skill"
    text="$(printf '%s\n' "$text" | tr '\n' ' ' | tr -s ' ')"
    for s in "$@"; do
        grep -qF -- "$s" <<< "$text" || missing="$missing [$s]"
    done
    if [ -z "$missing" ]; then ok "$label"; else bad "$label" "item $n lacks:$missing"; fi
}

brief_item_has 4 "item 4 bounds the fix by kind: existing constructs only, every other site of a changed literal listed, blocked otherwise" \
    "constructs that already appear in the repo" "its finding did not ask for" "literal limit or contract value" "needs a new construct"
brief_item_has 5 "item 5 rules out the stash, which every worktree of the repo shares, and names the git archive copy instead" \
    "\`git stash\`" "\`git archive\`"
# Item 6's own commit, above the fixup blocks: a refused commit has an outcome
# there, and the fold trial's "Report any nonzero exit as \`blocked\`" below
# it does not count for it.
BRIEF_LEAD=1
brief_item_has 6 "item 6 commits through the hooks, and a refused commit is reported blocked" \
    "\`--no-verify\`" "\`blocked\`"
BRIEF_LEAD=

# ============================================================================
section "9. Step 3's sibling count and marks, as written, under bash and zsh (#856)"
# ============================================================================

# SIBLING_HEAD is the first line of the fenced block this section runs.
SIBLING_HEAD="# How many sibling sites, and which are in files this branch changed?"
sibling_block="$(extract_step_block "$fix_findings_skill" 3 "$SIBLING_HEAD")"
[ -n "$sibling_block" ] || fatal "no \`\`\`bash block starting '$SIBLING_HEAD' found in Step 3 of $fix_findings_skill"
sibling_sc_ph="SC=\"<this skill's directory>/references/sidecar.sh\""
sibling_base_ph='BASE_BRANCH="<sibling slice branch for a stacked PR, else empty>"'
sibling_sites_ph="<every \`sibling:\` line this run's fixers reported, copied, one per line>"
for placeholder in "$sibling_sc_ph" "$sibling_base_ph" "$sibling_sites_ph"; do
    grep -qF -- "$placeholder" <<< "$sibling_block" || fatal "the sibling block no longer binds its input as: $placeholder"
done

# The fixture. origin/main holds every file. slice-1 changes one; feature, cut
# from slice-1, changes more; a fix commit on feature is the first to touch one
# file, and a second fix is reverted. Then main moves on. src/i.ts is changed
# and src/[id].ts is not, so a path read as a glob marks the wrong one.
sib="$fixture/sibling"
git init -q --bare -b main "$sib.git"
git clone -q "$sib.git" "$sib" 2>/dev/null
git -C "$sib" switch -q -c main 2>/dev/null || true
mkdir -p "$sib/src"
# sib_change <message> <file>... — one commit that changes each file.
sib_change() {
    local msg="$1" f
    shift
    for f in "$@"; do printf '%s\n' "$msg" >> "$sib/$f"; git -C "$sib" add -- "$f"; done
    git -C "$sib" commit -q -m "$msg"
}
sib_change base src/old.ts src/landed.ts src/stacked.ts "src/two words.ts" src/café.ts src/i.ts "src/[id].ts" src/fixer.ts src/reverted.ts
git -C "$sib" push -q origin main 2>/dev/null
git -C "$sib" remote set-head origin main >/dev/null
git -C "$sib" switch -q -c slice-1
sib_change "slice 1" src/stacked.ts
git -C "$sib" switch -q -c feature
sib_change "the branch's own work" "src/two words.ts" src/café.ts src/i.ts
sib_change "a fix" src/fixer.ts
sib_change "a fix that reached outside" src/reverted.ts
git -C "$sib" revert --no-edit HEAD >/dev/null
git -C "$sib" switch -q main
sib_change "landed on main since" src/landed.ts
git -C "$sib" push -q origin main 2>/dev/null
git -C "$sib" switch -q feature

# run_siblings <shell> <BASE_BRANCH value> <sites> [dir] — the real block with
# its placeholders bound. Prints both streams, then "exit=<n>".
run_siblings() {
    local sh="$1" script rc=0
    script="${sibling_block/"$sibling_sc_ph"/SC=$(sq "$repo_root/fix-findings/references/sidecar.sh")}"
    script="${script/"$sibling_base_ph"/BASE_BRANCH=$2}"
    script="${script/"$sibling_sites_ph"/$3}"
    if [ "$sh" = zsh ]; then set -- "$1" "$2" "$3" "${4:-$sib}" zsh -f -c; else set -- "$1" "$2" "$3" "${4:-$sib}" "$sh" -c; fi
    (cd "$4" && shift 4 && env -u BASE_REF -u BASE_BRANCH SKILL_KIT_SIDECAR_ROOT="$fixture/no-sidecars" "$@" "$script" 2>&1) || rc=$?
    printf 'exit=%s\n' "$rc"
}

# sibling_mark <label> <output> <site> <mark> — that site's line carries that mark.
sibling_mark() {
    if grep -qxF -- "  sibling: $3 ($4)" <<< "$2"; then ok "$1"; else bad "$1" "wanted [$3 ($4)] in: $2"; fi
}

sib_sites="  sibling: src/old.ts:1
  sibling: src/landed.ts:1
  sibling: src/stacked.ts:1
  sibling: src/two words.ts:2
  sibling: src/café.ts:2
  sibling: src/[id].ts:1
  sibling: src/fixer.ts:1
  sibling: src/reverted.ts:1
  sibling: src/gone.ts:9"
for sh in "${shells[@]}"; do
    n="${sh##*/}"
    out="$(run_siblings "$sh" "" "$sib_sites")"
    if grep -q '^sibling lines: 9, ' <<< "$out" && [ "$(grep -c '^  sibling: ' <<< "$out")" -eq 9 ] && grep -qxF 'exit=0' <<< "$out"; then
        ok "$n: the count is printed and every site stays listed"
    else
        bad "$n: the count is printed and every site stays listed" "$out"
    fi
    sibling_mark "$n: a file the branch never changed is outside" "$out" src/old.ts:1 "outside branch"
    sibling_mark "$n: a file changed only on the base since the branch began is outside" "$out" src/landed.ts:1 "outside branch"
    sibling_mark "$n: with no stacked base, the sibling branch's file is in the branch" "$out" src/stacked.ts:1 "in branch"
    sibling_mark "$n: a changed path with a space is in the branch" "$out" "src/two words.ts:2" "in branch"
    sibling_mark "$n: a changed path that is not ASCII is in the branch" "$out" src/café.ts:2 "in branch"
    sibling_mark "$n: a bracketed path is read as a name, not as a glob" "$out" "src/[id].ts:1" "outside branch"
    sibling_mark "$n: a file only this run's fix touched is in the branch" "$out" src/fixer.ts:1 "in branch"
    sibling_mark "$n: a file whose only change was reverted is outside" "$out" src/reverted.ts:1 "outside branch"
    sibling_mark "$n: a path that is not a tracked file gets no mark" "$out" src/gone.ts:9 "no mark: not a tracked file"
    out="$(run_siblings "$sh" slice-1 "$sib_sites" "$sib/src")"
    sibling_mark "$n: stacked on slice-1, run from a subdirectory, slice-1's file is outside" "$out" src/stacked.ts:1 "outside branch"
    sibling_mark "$n: stacked on slice-1, this branch's file is still in the branch" "$out" "src/two words.ts:2" "in branch"
    out="$(run_siblings "$sh" no-such-branch "$sib_sites")"
    if ! grep -qxF 'exit=0' <<< "$out" && ! grep -q '^  sibling: ' <<< "$out" && grep -q '^sibling marks aborted: ' <<< "$out"; then
        ok "$n: a base that does not resolve stops the block, with no site marked"
    else
        bad "$n: a base that does not resolve stops the block, with no site marked" "$out"
    fi
done

# The marks price the question; they do not answer it.
sibling_prose="$(awk '/^\*\*When a fixer reports siblings/ { on = 1 } on && /^The archived SHA/ { exit } on { print }' "$fix_findings_skill" | tr '\n' ' ' | tr -s ' ')"
for s in "Mark neither recommended" "The mark is information" "every site stays listed"; do
    if grep -qF -- "$s" <<< "$sibling_prose"; then ok "Step 3's sibling question still says: $s"; else bad "Step 3's sibling question no longer says: $s"; fi
done

# ============================================================================

printf '\n---\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ] || exit 1
