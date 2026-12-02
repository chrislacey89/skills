#!/usr/bin/env bash
# test-review-currency-marker.sh — cross-skill contract test for the
# `<!-- reviewed-at: <sha> -->` review-currency stamp.
#
# /pre-merge Phase 4 WRITES the marker into the PR body. /closeout Step 2 READS
# it back and compares it to `headRefOid` before merging, and the git guardrail
# hook performs the SAME read at `gh pr merge`, so a merge that never goes
# through /closeout cannot skip it (#327, Lock 2). Three files, one string, and
# no shared definition of the string's shape — which is exactly the drift class
# docs/solutions/architecture-decisions/staleness-gate-intermediate-writers-2026-08-06.md
# named under Prevention → Code-level. Two readers make it worse than the
# original two-party case: a change made to one reader and not the other leaves
# the two gates disagreeing about the same PR, and neither of them wrong on its
# own terms.
#
# The contract is: the marker carries a full 40-character OID. `headRefOid` is
# always 40 characters, so a short SHA reaching the marker would parse fine and
# then compare unequal forever — /closeout would report divergence on a PR whose
# head never moved. A gate that cries wolf on an unchanged commit is a gate that
# gets clicked through.
#
# These tests extract the real sed script from closeout/SKILL.md and the real
# marker template from pre-merge/SKILL.md rather than restating either. That is
# the point: the suite fails when either half drifts from the other, which a
# hand-copied regex could not detect.
#
# THE SECOND CONTRACT: ONE WRITER. /pre-merge is the only skill licensed to
# write the marker. /fix-findings (#327) commits fixes that deliberately move
# the head past the stamp and must hand off to a /pre-merge re-run to
# re-stamp; a skill that stamped its own fixes would certify as reviewed the one
# commit nothing independent read, and #292's provenance fix — the stamp records
# the SHA a review actually read — would be bypassed in silence. Nothing else in
# the repo would notice a second writer appearing, so the last section below
# greps every other SKILL.md for the writer template.

set -euo pipefail

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
closeout_skill="$repo_root/closeout/SKILL.md"
premerge_skill="$repo_root/pre-merge/SKILL.md"
guard_script="$repo_root/git-guardrails-claude-code/scripts/block-dangerous-git.sh"

pass=0
fail=0

section() { printf '\n=== %s ===\n' "$1"; }

assert_eq() {
    local expected="$1" actual="$2" label="$3"
    if [[ "$expected" == "$actual" ]]; then
        printf '  ok   %s\n' "$label"
        pass=$((pass + 1))
    else
        printf '  FAIL %s\n       expected: %q\n       got:      %q\n' "$label" "$expected" "$actual"
        fail=$((fail + 1))
    fi
}

# --- Pull both halves of the contract out of the skills themselves -----------

# The full reader line from /closeout Step 2, which this suite splits into the
# sed script and the filter applied after it.
reader_line="$(grep "sed -n 's/[^']*reviewed-at" "$closeout_skill" | head -1 || true)"

# The sed script /closeout Step 2 pipes the PR body through.
reader_expr="$(printf '%s' "$reader_line" \
    | grep -o "sed -n 's/[^']*reviewed-at[^']*'" \
    | sed "s/^sed -n '//; s/'\$//" || true)"

# /pre-merge Phase 1 step 4 reads the same marker to decide its scope (#347).
# Two readers of one marker are a drift pair; this pulls the second one out the
# same way and § below asserts the two sed scripts are byte-identical.
premerge_reader_line="$(grep "sed -n 's/[^']*reviewed-at" "$premerge_skill" | head -1 || true)"
premerge_reader_expr="$(printf '%s' "$premerge_reader_line" \
    | grep -o "sed -n 's/[^']*reviewed-at[^']*'" \
    | sed "s/^sed -n '//; s/'\$//" || true)"

# Whatever /closeout pipes the sed output into — everything past the sed
# script's closing quote, minus the trailing ")" of the command substitution.
reader_filter="$(printf '%s' "$reader_line" \
    | sed "s/.*'[[:space:]]*|[[:space:]]*//; s/)[[:space:]]*\$//")"

# The marker template /pre-merge Phase 4 substitutes the reviewed SHA into.
# Scoped to Phase 4, where the writer lives. Since #347 the skill also carries a
# READER of the marker in Phase 1 step 4 — the same sed as /closeout's — and an
# unscoped first-match grep picked that regex up as the template, which made
# every round-trip check below run the reader against itself.
writer_template="$(awk '/^### Phase 4/ { on = 1 } on' "$premerge_skill" | grep -o '<!-- reviewed-at: [^ ]* -->' | head -1 || true)"

# The second reader: the same extraction, inside the git guardrail hook. Pulled
# out with the same two expressions used on /closeout above, so a reader that
# stops having this shape fails the FATAL below rather than passing vacuously.
guard_line="$(grep "sed -n 's/[^']*reviewed-at" "$guard_script" | head -1 || true)"

guard_expr="$(printf '%s' "$guard_line" \
    | grep -o "sed -n 's/[^']*reviewed-at[^']*'" \
    | sed "s/^sed -n '//; s/'\$//" || true)"

guard_filter="$(printf '%s' "$guard_line" \
    | sed "s/.*'[[:space:]]*|[[:space:]]*//; s/)[[:space:]]*\$//")"

if [[ -z "$reader_expr" ]]; then
    printf 'FATAL: no sed -n reviewed-at extraction found in %s\n' "$closeout_skill" >&2
    printf '       Either the reader moved or its shape changed; update this suite with it.\n' >&2
    exit 2
fi
if [[ -z "$writer_template" ]]; then
    printf 'FATAL: no reviewed-at marker template found in %s\n' "$premerge_skill" >&2
    printf '       Either the writer moved or its shape changed; update this suite with it.\n' >&2
    exit 2
fi
if [[ -z "$guard_expr" ]]; then
    printf 'FATAL: no sed -n reviewed-at extraction found in %s\n' "$guard_script" >&2
    printf '       The guard hook is the second reader of this marker (#327, Lock 2). If the\n' >&2
    printf '       refusal was removed on purpose, delete this section; if not, it has drifted\n' >&2
    printf '       into a shape this suite can no longer compare.\n' >&2
    exit 2
fi

printf 'reader (closeout/SKILL.md):   %s\n' "$reader_expr"
printf 'reader filter:                %s\n' "$reader_filter"
printf 'reader (guardrail hook):      %s\n' "$guard_expr"
printf 'reader filter (guardrail):    %s\n' "$guard_filter"
printf 'writer (pre-merge/SKILL.md):  %s\n' "$writer_template"

# read_marker <<< body — run /closeout's own extraction over a PR body on stdin.
# The `| tail -1` is the one part of the reader not expressible inside the sed
# script, so it is replicated here rather than extracted. That replication is a
# restatement, which is exactly what this suite exists to avoid — so the first
# assertion below pins $reader_filter against it. Without that pin, switching
# the skill to `head -1` would leave the "newer stamp wins" test green while
# describing the opposite reader, and a stale SHA is the dangerous answer.
read_marker() { sed -n "$reader_expr" | tail -1; }

# pr_body <marker-line>... — a realistic PR body with prose either side of the
# stamp, so the reader is exercised against a whole body rather than one line.
# The bare "<!-- -->" on the first line is a deliberate decoy: real PR bodies
# contain other HTML comments, and the reader must not latch onto them.
#
# shellcheck disable=SC2016  # backticks here are literal markdown, not command substitution
pr_body() {
    printf '## Summary\n\nSome PR description with a <!-- --> comment nearby.\n\n## Review Currency\n\n'
    printf '%s\n' "$@"
    printf 'Reviewed by `/pre-merge`.\n\n## Test plan\n\n- ran it\n'
}

full_sha='0123456789abcdef0123456789abcdef01234567'   # 40 hex chars, like headRefOid

# -----------------------------------------------------------------------------

section "the reader is fully accounted for"

assert_eq 'tail -1' "$reader_filter" \
    "the post-sed filter is still 'tail -1', which read_marker replicates"

# -----------------------------------------------------------------------------

section "both readers of the marker extract it the same way"

# The guardrail hook and /closeout read the same stamp on the same PR at
# almost the same moment. If the two expressions diverge, one gate reports a
# stale stamp and the other reports none, on a PR neither of them is wrong
# about in isolation — and the divergence is invisible in both files, because
# each one reads correctly on its own.
#
# Byte equality, not equivalence: this suite cannot decide whether two
# different regexes accept the same language, so it requires the cheaper
# property it can actually check. Every round-trip assertion below then
# covers both readers, because they are the same string.
assert_eq "$reader_expr" "$guard_expr" \
    "the guardrail hook's sed is byte-identical to /closeout's"
assert_eq "$reader_filter" "$guard_filter" \
    "the guardrail hook applies the same post-sed filter"

# -----------------------------------------------------------------------------

section "writer declares a full-SHA placeholder"

# Also covers the substitution itself: an unsubstituted template still contains
# the literal "<full-sha>" and cannot equal the expected marker, so a swapped or
# renamed placeholder fails here rather than surfacing later as a parse miss.
marker="${writer_template//<full-sha>/$full_sha}"
assert_eq "<!-- reviewed-at: $full_sha -->" "$marker" \
    "the <full-sha> placeholder substitutes into a well-formed marker"

# -----------------------------------------------------------------------------

section "round trip: what the writer emits is what the reader extracts"

extracted="$(pr_body "$marker" | read_marker)"
assert_eq "$full_sha" "$extracted" "reader returns exactly the SHA the writer wrote"
assert_eq 40 "${#extracted}" "extracted value is a full 40-character OID"

# -----------------------------------------------------------------------------

section "short SHAs are rejected, not silently accepted"

# A short SHA can never equal a 40-character headRefOid. Rejecting it routes
# /closeout to the graceful "no stamp found" branch instead of the "divergence"
# branch, which interrupts the user over a commit that never moved.
for width in 7 8 12 39; do
    short_marker="${writer_template//<full-sha>/${full_sha:0:$width}}"
    extracted="$(pr_body "$short_marker" | read_marker)"
    assert_eq "" "$extracted" "a ${width}-character SHA is not accepted as a stamp"
done

# -----------------------------------------------------------------------------

section "over-long and non-hex markers are rejected"

long_marker="${writer_template//<full-sha>/${full_sha}f}"   # 41 hex chars
extracted="$(pr_body "$long_marker" | read_marker)"
assert_eq "" "$extracted" "a 41-character value is rejected rather than truncated to 40"

junk_marker="${writer_template//<full-sha>/not-a-sha}"
extracted="$(pr_body "$junk_marker" | read_marker)"
assert_eq "" "$extracted" "a non-hex value is rejected"

extracted="$(pr_body 'No stamp here at all.' | read_marker)"
assert_eq "" "$extracted" "a body with no marker yields the empty 'no stamp found' result"

# -----------------------------------------------------------------------------

section "a duplicated stamp resolves to the newer SHA, never the stale one"

# /pre-merge specifies exactly one stamp per PR, but if a second is ever
# appended the reader must not settle on the earlier — a stale SHA is the
# dangerous answer, because it reports divergence that was already reviewed.
newer_sha='fedcba9876543210fedcba9876543210fedcba98'
stale_marker="$marker"
newer_marker="${writer_template//<full-sha>/$newer_sha}"
extracted="$(pr_body "$stale_marker" "$newer_marker" | read_marker)"
assert_eq "$newer_sha" "$extracted" "the last stamp in the body wins"

# -----------------------------------------------------------------------------

section "the stamp records the SHA Phase 3 read, not HEAD at write time (#292)"

# The incident: a round-2 review read F1, a fix landed as F2, and Phase 4's
# `REVIEWED_SHA=$(git rev-parse HEAD)` stamped F2, a commit no review read.
# /closeout then saw stamp == head and passed silently. So Phase 3 prints the
# SHA the review reads, and both Phase 4 blocks take it as a filled-in literal.
# This pins the prose, not a session's runtime: it cannot show that an agent
# filled in the right value, only that no block computes the value at write time.
# test-post-review-edit-lock.sh runs the filled-in blocks with a later commit on top.
phase3="$(awk '/^### Phase 3/ { on = 1; next } /^### Phase 4/ { exit } on' "$premerge_skill")"
phase3_prints="$(awk '/^```bash$/ { on = 1; next } on && /^```$/ { on = 0 } on' <<<"$phase3" | grep -cE '^git rev-parse HEAD([[:space:]]|$)' || true)"
assert_eq 1 "$phase3_prints" "Phase 3 has one fenced block line that prints git rev-parse HEAD"
phase4_stamp_blocks=""
for needle in 'stamp write' 'gh pr edit <pr-number>'; do
    blk="$(awk -v n="$needle" '
        /^### Phase 4/ { p4 = 1 } /^### Phase 5/ { p4 = 0 }
        p4 && /^```bash$/ { buf = ""; on = 1; next }
        on && /^```$/ { if (index(buf, n) && index(buf, "review-stamped")) { printf "%s", buf; exit } on = 0; next }
        on { buf = buf $0 "\n" }
    ' "$premerge_skill")"
    [[ -n "$blk" ]] || { printf 'FATAL: no Phase 4 stamp block holding %s and review-stamped\n' "$needle" >&2; exit 2; }
    phase4_stamp_blocks+="$blk"$'\n'
    # shellcheck disable=SC2016  # the pattern is the skill's literal text
    assert_eq 1 "$(grep -cE '^REVIEWED_SHA="<[^"]*>"' <<<"$blk" || true)" \
        "the Phase 4 block holding '$needle' assigns REVIEWED_SHA once, from a filled-in placeholder"
done
# Every spelling of the write-time read: $(git rev-parse HEAD), `git rev-parse HEAD`,
# and with options between (`rev-parse --verify HEAD`).
assert_eq "" "$(grep -nE 'rev-parse([[:space:]]+-[-a-z]+)*[[:space:]]+"?HEAD"?([[:space:]]|\)|$)' <<<"$phase4_stamp_blocks" || true)" \
    "neither Phase 4 stamp block evaluates git rev-parse HEAD"

section "exactly one skill writes the stamp"

# The template is extracted above from pre-merge/SKILL.md, so this searches for
# whatever that file actually declares rather than for a restated literal. A
# fixed-string search (-F) because the template contains no regex metacharacters
# by design and a future one should not silently become a pattern.
#
# Scoped to */SKILL.md: a skill's reference files are prose about the marker
# (closeout/SKILL.md's own reader line lives in the skill body and is matched by
# the reader extraction above, not here). What must stay unique is the WRITER —
# the substituted template with a real 40-character SHA in it, and the
# unsubstituted template it comes from.
writers="$(grep -lF "$writer_template" -- */SKILL.md | sort || true)"
assert_eq "pre-merge/SKILL.md" "$writers" \
    "the writer template appears in pre-merge/SKILL.md and no other SKILL.md"

# The same check one level down: no skill emits a *substituted* marker either,
# which is what a second writer would most plausibly look like — a literal
# 40-hex stamp pasted into a skill body rather than the placeholder form.
substituted="$(grep -lE '<!-- reviewed-at: [0-9a-f]{40} -->' -- */SKILL.md | sort || true)"
assert_eq "" "$substituted" \
    "no SKILL.md carries a substituted 40-character marker"

# The sidecar stamp backend (#521) has its own writer, `sidecar.sh stamp
# write`, and the same rule holds for it: /pre-merge is the only skill whose
# body invokes it. Matched as an invocation: the verb after a sidecar.sh path,
# or after a variable holding one, braced or bare, quoted or not. #533 widened
# the match from the quoted "$SC" form to the braced and bare ones before any
# skill used them. Prose that names "the stamp write" in passing does not count.
# Not matched, and used by no skill today (#540): a backslash line continuation
# before the verb, a single-quoted path, a "${SC:-x}" default, and quoted verb
# words ("stamp" "write"). Widen when one is written, with a planted case below.
# The other way round, prose that spells the call, such as "the $SC stamp write
# call", counts as a writer. That fails loudly in the assertion below, so the
# author sees it and rewords, and the matcher is not narrowed for it.
stamp_writer_re='(sidecar\.sh"?|"?\$\{?[A-Za-z_][A-Za-z0-9_]*\}?"?)[[:space:]]+stamp[[:space:]]+write'
# Self-test: each spelling the matcher claims must hit, and the prose near-miss
# must not, so narrowing the pattern reddens here even while no skill uses the
# wider spellings.
writer_probe="$(mktemp -d)"
# shellcheck disable=SC2016  # the planted lines are literal skill text
{
    printf '%s\n' 'bash "$SC" stamp write "$B" "$SHA"' > "$writer_probe/quoted.md"
    printf '%s\n' 'bash "${SC}" stamp write "$B" "$SHA"' > "$writer_probe/braced-quoted.md"
    printf '%s\n' 'bash $SC stamp write "$B" "$SHA"' > "$writer_probe/bare.md"
    printf '%s\n' 'bash ${SC} stamp write "$B" "$SHA"' > "$writer_probe/braced.md"
    printf '%s\n' 'bash "/x/references/sidecar.sh" stamp write "$B" "$SHA"' > "$writer_probe/path.md"
    printf '%s\n' 'Phase 4 is the only caller of the stamp write, and the sidecar.sh stamp is read here.' > "$writer_probe/prose.md"
}
assert_eq "bare.md braced-quoted.md braced.md path.md quoted.md" \
    "$(cd "$writer_probe" && { grep -lE "$stamp_writer_re" -- *.md || true; } | sort | tr '\n' ' ' | sed 's/ $//')" \
    "the stamp-writer matcher hits every spelling it claims and not the prose near-miss"
rm -rf "$writer_probe"
sidecar_writers="$(grep -lE "$stamp_writer_re" -- */SKILL.md | sort || true)"
assert_eq "pre-merge/SKILL.md" "$sidecar_writers" \
    "sidecar.sh stamp write is invoked in pre-merge/SKILL.md and no other SKILL.md"

# A work item's reviewed_sha is a copy of the stamped head that outlives the
# stamp. It is the item's history: a skill that read it could be judging review
# currency from a record no merge gate maintains. So the field has one writer
# among the skill bodies and no reader, and every line that names it is that
# write.
# shellcheck disable=SC2016  # the needle is the skill's literal text
reviewed_sha_other="$(grep -nE 'reviewed_sha' -- */SKILL.md | grep -vF 'work set "$W" reviewed_sha "$REVIEWED_SHA"' || true)"
assert_eq "" "$reviewed_sha_other" \
    "no SKILL.md names a work item's reviewed_sha except to write it"
reviewed_sha_writers="$(grep -lE 'reviewed_sha' -- */SKILL.md | sort || true)"
assert_eq "pre-merge/SKILL.md" "$reviewed_sha_writers" \
    "a work item's reviewed_sha is written in pre-merge/SKILL.md and no other SKILL.md"

# The rule binds a skill's whole directory, not only its SKILL.md: a skill's
# own reference files (pre-merge/review-checklist.md, tdd/tests.md, …) are read
# by the same agents. That includes the files under references/ written by hand
# (lfg/references/tracer-test.md, hackathon/references/dossier-template.md, …).
# The references/ copies the manifest generates are left out: they come from
# docs/, the canonical text where the rule is stated, and sync-skill-references
# --check holds them to it. `sidecar.sh trace` prints the field as "last
# reviewed <sha>" without its name, so that phrase is held to the same rule, in
# any letter case, since a sentence can open with it: a skill that quoted it
# would be reading the history as if it were currency. The field name itself is
# matched as written, so a shell variable like $REVIEWED_SHA is not a mention.
generated_refs="$(grep -vE '^(#|$)' scripts/skill-references.manifest | awk '{n = split($1, p, "/"); print $2 "/references/" p[n]}')"
skill_files=()
for f in */*.md */references/*.md; do
    case "$f" in */SKILL.md|docs/*) continue ;; esac
    grep -qxF "$f" <<<"$generated_refs" && continue
    skill_files+=("$f")
done
[ "${#skill_files[@]}" -gt 0 ] || { echo "FATAL: no skill files found to scan" >&2; exit 2; }
grep -qxF 'lfg/references/tracer-test.md' < <(printf '%s\n' "${skill_files[@]}") \
    || { echo "FATAL: the scan does not reach hand-written references/ files" >&2; exit 2; }
reviewed_sha_siblings="$( { grep -nE 'reviewed_sha' -- "${skill_files[@]}"; grep -niE 'last reviewed' -- "${skill_files[@]}"; } || true)"
assert_eq "" "$reviewed_sha_siblings" \
    "no skill file other than SKILL.md, hand-written references/ included, names reviewed_sha or 'last reviewed'"
last_reviewed_skill="$(grep -niE 'last reviewed' -- */SKILL.md || true)"
assert_eq "" "$last_reviewed_skill" \
    "no SKILL.md names trace's 'last reviewed' line"

# -----------------------------------------------------------------------------

section "the step that re-stamps names a mode /pre-merge actually defines"

# THE DRIFT THIS CATCHES. /fix-findings (#327) shipped its entire handoff — five
# sentences in its own body, two rows in SYSTEM-OVERVIEW, a clause in
# /init-pipeline's hook rationale, this file's own header, and both of
# /pre-merge's own next-step menu labels — terminating in a "/pre-merge delta
# pass over everything past the stamp." No such thing existed. § Modes defines
# three modes; none takes a range, none scopes itself to what is past a stamp,
# and `git grep "delta pass"` at the branch point was empty, so the term was
# invented by the same change that depended on it. The single-writer contract
# above is only worth what the handoff that closes it is worth, and a handoff
# terminating in a mode nobody implemented closes nothing — which is what makes
# this suite's business.
#
# Both halves of the vocabulary are derived, never typed here: the mode names
# come out of /pre-merge § Modes, and the two pass-qualifiers /fix-findings is
# entitled to use for its OWN passes come out of its § Cap sentence.

premerge_modes="$(sed -n '/^## Modes$/,/^## When to Use$/p' "$premerge_skill" \
    | sed -n 's/^- \*\*\([A-Za-z][A-Za-z-]*\)-mode.*/\1/p' \
    | tr '[:upper:]' '[:lower:]' | sort -u)"
if [[ -z "$premerge_modes" ]]; then
    printf 'FATAL: no "- **X-mode**" bullets found under %s § Modes\n' "$premerge_skill" >&2
    exit 2
fi

fixfindings_skill="$repo_root/fix-findings/SKILL.md"
# /fix-findings' § Cap sentence is the one place its own two passes are named.
own_passes="$(sed -n 's/.*One \([a-z]*\) pass and one \([a-z]*\) pass per finding.*/\1\n\2/p' "$fixfindings_skill" | sort -u)"
if [[ -z "$own_passes" ]]; then
    printf 'FATAL: no "One <x> pass and one <y> pass per finding" sentence found in %s\n' "$fixfindings_skill" >&2
    exit 2
fi

allowed_qualifiers="$(printf '%s\n%s\n' "$premerge_modes" "$own_passes" | sort -u)"
printf 'modes (pre-merge/SKILL.md):   %s\n' "$(tr '\n' ' ' <<<"$premerge_modes")"
printf 'own passes (fix-findings):    %s\n' "$(tr '\n' ' ' <<<"$own_passes")"

# unresolved <noun-alternation> <text> — every "<qualifier> pass" (and, where
# the caller asks for it, "<qualifier>-mode") in <text> that is neither a
# /pre-merge mode nor one of /fix-findings' own passes. Both boundary classes
# are load-bearing: without the trailing one "disable-model-invocation" reads as
# a "-mode" and "password" as a "pass", and without the leading one
# "**Reviewer-mode**" yields the qualifier "eviewer". The text is lowercased and
# space-padded first so both boundaries can be plain character classes.
unresolved() {
    local nouns="$1" qualifier out=""
    while IFS= read -r qualifier; do
        [[ -n "$qualifier" ]] || continue
        grep -qxF "$qualifier" <<<"$allowed_qualifiers" || out+="$qualifier"$'\n'
    done < <(printf ' %s ' "$2" | tr '[:upper:]' '[:lower:]' \
        | grep -oE "[^a-z-][a-z][a-z-]*[ -]($nouns)[^a-z-]" \
        | sed -E "s/^.//; s/[ -]($nouns)[^a-z-]\$//" | sort -u)
    printf '%s' "$out"
}

# The three files the drift has to pass through to reach a reader, folded to one
# line each: these paragraphs are hard-wrapped, and the phrase straddles line
# breaks. A trailing space keeps the boundary class satisfied at end of text.
fold() { tr '\n' ' ' < "$1"; }

# Detector 1 — a pass or mode hung directly off a skill mention, which is the
# form the invented term took in every file but /fix-findings' own body:
# "`/pre-merge` delta pass". Immediate adjacency only; "/pre-merge runs in one
# of three modes" and "acting on the previous pass" are ordinary prose and must
# not fire.
attributed=""
for f in "$repo_root"/SYSTEM-OVERVIEW.md "$repo_root"/*/SKILL.md; do
    hits="$(fold "$f" | grep -oE '/(pre-merge|fix-findings)`? +[a-z][a-z-]*[ -](pass|mode)[^a-z-]' || true)"
    [[ -n "$hits" ]] || continue
    bad="$(unresolved 'pass|mode' "$hits")"
    [[ -z "$bad" ]] || attributed+="${f#"$repo_root"/}: $(tr '\n' ' ' <<<"$bad")"$'\n'
done
assert_eq "" "$attributed" \
    "no skill hangs a pass or mode off /pre-merge or /fix-findings that neither defines"

# Detector 2 — /fix-findings' own body, where the term also appears with no
# skill name beside it ("The delta pass is the review."). Scoped to that one
# file because "<word> pass" is ordinary English elsewhere — pre-merge/SKILL.md
# alone carries "second pass", "focused pass", "previous pass", none of which
# names a mode. In this file every such noun is a procedure step, so the
# vocabulary is closed and checkable. Detectors 2 and 3 ask about "pass" only:
# "<determiner> mode" is unavoidable English ("no mode takes a range", "which
# mode you are in"), and mode names are already covered by detector 1, where the
# skill mention beside them makes the window tight enough to be decidable.
assert_eq "" "$(unresolved 'pass' "$(fold "$fixfindings_skill")" | tr '\n' ' ' | sed 's/ $//')" \
    "/fix-findings names no pass but the two it defines"

# Detector 3 — the paragraphs elsewhere that route a reader INTO /fix-findings:
# SYSTEM-OVERVIEW's handoff row and default-map bullet, and /pre-merge's own two
# next-step menu labels. Those labels are where the reader meets the term first,
# and they name /fix-findings without naming /pre-merge beside the pass, so
# detector 1 cannot see them. Paragraph-scoped (awk RS="") to keep the window
# tight enough that ordinary "second pass" prose stays out of it.
routing=""
for f in "$repo_root"/SYSTEM-OVERVIEW.md "$repo_root"/*/SKILL.md; do
    paras="$(awk 'BEGIN { RS = "" } /\/fix-findings/ { gsub(/\n/, " "); print }' "$f")"
    [[ -n "$paras" ]] || continue
    bad="$(unresolved 'pass' "$paras")"
    [[ -z "$bad" ]] || routing+="${f#"$repo_root"/}: $(tr '\n' ' ' <<<"$bad")"$'\n'
done
assert_eq "" "$routing" \
    "no paragraph routing a reader into /fix-findings names an unresolvable pass"

# Detector 4 — the positive claim the handoff rests on, as of #347: author-mode
# reads `$SCOPE_FROM...HEAD`, where Phase 1 step 4 sets `$SCOPE_FROM` from the
# stamp. Before #347 this detector pinned the opposite ("author-mode still
# reviews the whole branch, so the re-run needs no range"), and that pin was
# correct for the text it guarded: /fix-findings' handoff said no range existed,
# and it did not. #347 built the scope, so the pin follows the text. Read out of
# Phase 3's author-mode bullet rather than restated.
# shellcheck disable=SC2016  # both the pattern and the expected value are the skill's literal text — `$SCOPE_FROM` and the backticks are markdown being matched, not expansions
author_diff="$(grep -oE '^- \*\*Author-mode\*\* — the local `git diff "[^"]*"`' "$premerge_skill" | head -1 || true)"
# shellcheck disable=SC2016
assert_eq '- **Author-mode** — the local `git diff "$SCOPE_FROM...HEAD"`' "$author_diff" \
    "author-mode reads \$SCOPE_FROM...HEAD — the stamp decides the scope, so the re-run needs no range handed to it"

# The variable the bullet names has to be the one Phase 1 step 4 assigns, and it
# may take exactly three values: the slice's left end (the whole slice, which is
# the base ref unless the work item records a start — #599), the stamped SHA
# (delta), and HEAD (a history-only rewrite of the reviewed tree, nothing to
# review — #566). Any fourth assignment is a scope nobody specified. The match
# takes unquoted values too: #566's first draft wrote `SCOPE_FROM=HEAD`, which a
# quotes-only pattern could not see.
scope_assignments="$(grep -oE '^ *SCOPE_FROM=("[^"]*"|[^ ;]+)' "$premerge_skill" | sed 's/^ *//' | LC_ALL=C sort -u | tr '\n' ' ' | sed 's/ $//')"
# shellcheck disable=SC2016
assert_eq 'SCOPE_FROM="$REVIEWED_SHA" SCOPE_FROM="$SLICE_FROM" SCOPE_FROM="HEAD"' "$scope_assignments" \
    "SCOPE_FROM is assigned from exactly the slice's left end, the stamped SHA, and HEAD"
# And the slice's left end comes from sidecar.sh range and nowhere else.
slice_assignments="$(grep -E '^ *(SLICE_FROM|RANGE)=' "$premerge_skill" | sed 's/^ *//; s/ *|| .*//' | LC_ALL=C sort -u | tr '\n' ' ' | sed 's/ $//')"
# shellcheck disable=SC2016
assert_eq 'RANGE="$(bash "$SC" range ${W:+"$W"})" SLICE_FROM="${RANGE%%..*}"' "$slice_assignments" \
    "SLICE_FROM is the left end of sidecar.sh range, assigned once"

# Two readers, one marker. /pre-merge's Phase 1 reader and /closeout's Step 2
# reader must be the same sed script, or the scope decision and the merge gate
# can disagree about which SHA was reviewed.
resolver_reader_expr="$(grep -m1 "sed -n 's/[^']*reviewed-at" "$repo_root/init-pipeline/scripts/sidecar.sh" \
    | grep -o "sed -n 's/[^']*reviewed-at[^']*'" \
    | sed "s/^sed -n '//; s/'\$//" || true)"
assert_eq "$reader_expr" "$resolver_reader_expr" \
    "sidecar.sh stamp release reads the stamp with closeout's exact sed script"
# The resolver reads that marker and never emits one: `stamp release` is not a
# second writer (#807).
assert_eq 0 "$(grep -cF "$writer_template" "$repo_root/init-pipeline/scripts/sidecar.sh" || true)" \
    "sidecar.sh carries no marker template to write"

assert_eq "$reader_expr" "$premerge_reader_expr" \
    "pre-merge Phase 1 step 4 reads the stamp with closeout's exact sed script (two readers, byte-identical)"

# -----------------------------------------------------------------------------

section "/closeout Step 2 shows the same delta on either stamp backend"

# #521: on the sidecar backend /closeout reads the stamp with `stamp read` and
# the head from the branch's upstream, then runs the same delta commands and
# the same prompt. The claim is that nothing below the read can tell the
# backends apart. So the read block and the delta block are both extracted from
# closeout/SKILL.md and run twice against one fixture: once with no sidecar and
# a `gh` stub serving the PR-body marker and headRefOid, once with a sidecar
# stamp and no `gh` at all. The two delta readouts must be identical, and must
# name the post-stamp commits.

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
sidecar_sh="$repo_root/init-pipeline/scripts/sidecar.sh"
read_block="$(awk '
    /^```bash$/ { buf = ""; inblock = 1; next }
    inblock && /^```$/ { if (buf ~ /stamp read/ && buf ~ /headRefOid/) { printf "%s", buf; exit } inblock = 0; next }
    inblock { buf = buf $0 "\n" }
' "$closeout_skill")"
delta_block="$(awk '
    /^  ```bash$/ { buf = ""; inblock = 1; next }
    inblock && /^  ```$/ { if (buf ~ /git diff --stat "\$REVIEWED_SHA"/) { printf "%s", buf; exit } inblock = 0; next }
    inblock { sub(/^  /, ""); buf = buf $0 "\n" }
' "$closeout_skill")"
if [[ -z "$read_block" || -z "$delta_block" ]]; then
    printf 'FATAL: no stamp read block or no delta block found in %s\n' "$closeout_skill" >&2
    exit 2
fi
read_block="${read_block//<this skill\'s directory>\/references\/sidecar.sh/$sidecar_sh}"
read_block="${read_block//<number>/1}"

fx="$(mktemp -d)"
trap 'rm -rf "$fx"' EXIT
export GIT_CONFIG_GLOBAL="$fx/gitconfig" GIT_CONFIG_NOSYSTEM=1
git config --file "$GIT_CONFIG_GLOBAL" user.name "Currency Tester"
git config --file "$GIT_CONFIG_GLOBAL" user.email "currency@example.com"
export SKILL_KIT_RESEARCH_ARCHIVE="$fx/archive"
(
    set -e
    git init -q -b main "$fx/origin.git" --bare
    git init -q -b main "$fx/proj"
    cd "$fx/proj"
    git commit -q --allow-empty -m base
    git switch -q -c feature
    printf 'reviewed\n' > reviewed.txt && git add reviewed.txt && git commit -q -m 'reviewed work'
    git rev-parse HEAD > "$fx/stamp_sha"
    printf 'late\n' > late.txt && git add late.txt && git commit -q -m 'fix-up after the review'
    git remote add origin "$fx/origin.git"
    git push -q -u origin feature 2>/dev/null
)
# The subshell's status is not checked: `set -e` is suppressed under `||`, so
# the fixture's RESULT is checked instead — three commits, the stamp two back
# from the head, and an upstream that names the head.
stamp_sha="$(cat "$fx/stamp_sha" 2>/dev/null || true)"
fx_head="$(git -C "$fx/proj" rev-parse HEAD 2>/dev/null || true)"
if [[ "$(git -C "$fx/proj" rev-list --count HEAD 2>/dev/null)" != 3 \
      || "$stamp_sha" != "$(git -C "$fx/proj" rev-parse HEAD~1 2>/dev/null)" \
      || "$fx_head" != "$(git -C "$fx/proj" rev-parse '@{u}' 2>/dev/null)" ]]; then
    printf 'FATAL: could not build the closeout fixture\n' >&2
    exit 2
fi

mkdir -p "$fx/bin"
cat > "$fx/bin/gh" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$fx/gh.log"
case "\$*" in
    "pr view 1 --json body -q .body") printf '## Summary\n\n<!-- reviewed-at: $stamp_sha -->\n' ;;
    "pr view 1 --json headRefOid -q .headRefOid") printf '%s\n' "$fx_head" ;;
    *) exit 9 ;;
esac
STUB
chmod +x "$fx/bin/gh"

# closeout_readout <sidecar-root> — run the read block, then the delta block,
# in the fixture; print the two SHAs and the delta readout.
closeout_readout() {
    (cd "$fx/proj" && PATH="$fx/bin:$PATH" SKILL_KIT_SIDECAR_ROOT="$1" bash -c "
        $read_block
        printf 'reviewed=%s head=%s\n' \"\$REVIEWED_SHA\" \"\$HEAD_SHA\"
        $delta_block" 2>&1)
}

: > "$fx/gh.log"
github_readout="$(closeout_readout "$fx/no-sidecars")"
(cd "$fx/proj" && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" init --name currency --mode guest \
    --write sidecar --in-tree-path none --no-migrate-archive >/dev/null 2>&1 \
    && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" stamp write feature "$stamp_sha" >/dev/null 2>&1) \
    || { printf 'FATAL: could not stamp the closeout fixture in a sidecar\n' >&2; exit 2; }
: > "$fx/gh.log"
sidecar_readout="$(closeout_readout "$fx/sidecars")"

assert_eq "reviewed=$stamp_sha head=$fx_head" "$(head -1 <<<"$github_readout")" \
    "PR-body backend: the read block yields the stamped SHA and the PR head"
assert_eq "$github_readout" "$sidecar_readout" \
    "sidecar backend: the read and delta readout are identical to the PR-body backend's"
case "$sidecar_readout" in
    *late.txt*"fix-up after the review"*) assert_eq ok ok "the delta readout names the post-review commit and its file" ;;
    *) assert_eq "names late.txt and the fix-up commit" "$sidecar_readout" "the delta readout names the post-review commit and its file" ;;
esac
assert_eq "" "$(cat "$fx/gh.log")" "sidecar backend: the read never called gh"
assert_eq "" "$(git -C "$fx/proj" status --porcelain)" "sidecar backend: the project tree is untouched"

section "/closeout Step 3 clears the merged PR's stamp, not the current checkout's"

# `gh pr merge --delete-branch` deletes the local branch and, in a plain
# checkout, switches to the base first, so `git branch --show-current` names
# the base by the time the clear runs and the merged branch's stamp survives to
# be read by a later branch reusing the name. The block is extracted from
# closeout/SKILL.md and run AFTER the fixture has switched to base and dropped
# the feature branch, with a `gh` stub that serves the PR's head ref. The
# stamp written above for `feature` must be there before and gone after.
clear_block="$(awk '
    /^```bash$/ { buf = ""; inblock = 1; next }
    inblock && /^```$/ { if (buf ~ /stamp clear/) { printf "%s", buf; exit } inblock = 0; next }
    inblock { buf = buf $0 "\n" }
' "$closeout_skill")"
if [[ -z "$clear_block" ]]; then
    printf 'FATAL: no stamp clear block found in %s\n' "$closeout_skill" >&2
    exit 2
fi
clear_block="${clear_block//<this skill\'s directory>\/references\/sidecar.sh/$sidecar_sh}"
clear_block="${clear_block//<number>/1}"
# #531: the block takes the merged PR's local branch name as a
# filled-in literal, the way it takes <number>, because no earlier block's shell
# variable reaches it. fill_branch <name> is the block with that line filled.
branch_line_re='^BRANCH="<[^"]*>"'
grep -qE "$branch_line_re" <<<"$clear_block" \
    || { printf 'FATAL: the stamp clear block in %s has no BRANCH="<...>" placeholder line\n' "$closeout_skill" >&2; exit 2; }
clear_template="$clear_block"
fill_branch() { sed -E "s|${branch_line_re}|BRANCH=\"$1\"|" <<<"$clear_template"; }
clear_block="$(fill_branch "")"

cat > "$fx/bin/gh" <<STUB
#!/usr/bin/env bash
case "\$*" in
    "pr view 1 --json headRefName -q .headRefName") printf 'feature\n' ;;
    *) exit 9 ;;
esac
STUB
(cd "$fx/proj" && git switch -q main && git branch -q -D feature) \
    || { printf 'FATAL: could not switch the closeout fixture to base\n' >&2; exit 2; }
assert_eq main "$(git -C "$fx/proj" branch --show-current)" "fixture: the checkout is on base, as after gh pr merge --delete-branch"
assert_eq "$stamp_sha" "$(cd "$fx/proj" && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" stamp read feature)" \
    "control: the merged branch's stamp exists before the clear block runs"
# A second branch's stamp, which the clear must leave alone (#531 item 2): a
# clear that removed every stamp also passes the assertion on `feature` below.
other_sha='0123456789abcdef0123456789abcdef01234567'
(cd "$fx/proj" && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" stamp write other-branch "$other_sha" >/dev/null 2>&1) \
    || { printf 'FATAL: could not stamp a second branch in the closeout fixture\n' >&2; exit 2; }
assert_eq "$other_sha" "$(cd "$fx/proj" && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" stamp read other-branch)" \
    "control: a second branch's stamp exists before the clear block runs"
# Started on an already-merged PR whose local branch is gone: the placeholder
# is empty and the block falls back to the PR's head name.
(cd "$fx/proj" && PATH="$fx/bin:$PATH" SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" CLAUDE_PROJECT_DIR="$fx/proj" bash -c "$clear_block" >/dev/null 2>&1)
assert_eq "" "$(cd "$fx/proj" && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" stamp read feature)" \
    "local branch gone, placeholder empty: the clear falls back to the PR's head name and the stamp is gone"
assert_eq "$other_sha" "$(cd "$fx/proj" && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" stamp read other-branch)" \
    "after the clear block, a second branch's stamp is still there"

# #531 item 1: the local name and the PR's head name differ (pushed with
# `git push origin local-feature:feature`). /pre-merge wrote the stamp under the
# local name, so that is the one to clear; a stamp under the head name belongs
# to some other local branch and stays, as does any other branch's.
local_sha='89abcdef0123456789abcdef0123456789abcdef'
(cd "$fx/proj" && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" stamp write local-feature "$local_sha" >/dev/null 2>&1 \
    && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" stamp write feature "$stamp_sha" >/dev/null 2>&1) \
    || { printf 'FATAL: could not stamp the renamed-branch fixture\n' >&2; exit 2; }
assert_eq "$local_sha" "$(cd "$fx/proj" && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" stamp read local-feature)" \
    "control: the stamp under the local branch name exists before the clear block runs"
(cd "$fx/proj" && PATH="$fx/bin:$PATH" SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" CLAUDE_PROJECT_DIR="$fx/proj" \
    bash -c "$(fill_branch local-feature)" >/dev/null 2>&1)
assert_eq "" "$(cd "$fx/proj" && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" stamp read local-feature)" \
    "local name differs from the PR's head name: the stamp under the local name is cleared"
assert_eq "$stamp_sha" "$(cd "$fx/proj" && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" stamp read feature)" \
    "local name differs from the PR's head name: a stamp under the head name is left alone"
assert_eq "$other_sha" "$(cd "$fx/proj" && SKILL_KIT_SIDECAR_ROOT="$fx/sidecars" bash "$sidecar_sh" stamp read other-branch)" \
    "local name differs from the PR's head name: a second branch's stamp is still there"

section "/closeout Steps 2 and 3 abort on a failed backend rather than taking the gh path"

# #530: `backend stamp` that exits nonzero prints nothing, and a block written
# as `if [ "$(backend)" = sidecar ]; then … else <gh> fi` reads that as github.
# Both blocks run under a sidecar root whose only sidecar.json is corrupt, so
# `backend` really refuses; each must exit 1 without calling gh at all.
mkdir -p "$fx/broken/broken"
printf '{"keys": [' > "$fx/broken/broken/sidecar.json"
cat > "$fx/bin/gh" <<STUB
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$fx/gh.log"
case "\$*" in
    "pr view 1 --json body -q .body") printf '<!-- reviewed-at: $stamp_sha -->\n' ;;
    "pr view 1 --json headRefOid -q .headRefOid") printf '%s\n' "$fx_head" ;;
    "pr view 1 --json headRefName -q .headRefName") printf 'feature\n' ;;
    *) exit 9 ;;
esac
STUB
assert_eq 1 "$(cd "$fx/proj" && SKILL_KIT_SIDECAR_ROOT="$fx/broken" bash "$sidecar_sh" backend stamp >/dev/null 2>&1; echo $?)" \
    "fixture precondition: backend stamp exits 1 under the broken root"
# shellcheck disable=SC2016  # the appended line runs inside `bash -c`, where $REVIEWED_SHA is the block's own
reviewed_probe='printf "reviewed=%s\n" "$REVIEWED_SHA"'
for blk in read clear; do
    if [[ "$blk" == read ]]; then body="$read_block"$'\n'"$reviewed_probe"; else body="$clear_block"; fi
    : > "$fx/gh.log"
    blk_rc=0
    blk_out="$(cd "$fx/proj" && PATH="$fx/bin:$PATH" SKILL_KIT_SIDECAR_ROOT="$fx/broken" CLAUDE_PROJECT_DIR="$fx/proj" \
        bash -c "$body" 2>&1)" || blk_rc=$?
    assert_eq 1 "$blk_rc" "failed backend: the $blk block exits 1"
    assert_eq "" "$(cat "$fx/gh.log")" "failed backend: the $blk block never called gh"
    case "$blk_out" in
        *reviewed=*) assert_eq "no reviewed= line" "$blk_out" "failed backend: the $blk block stopped before its caller's next line" ;;
        *"backend stamp failed"*) assert_eq ok ok "failed backend: the $blk block names the failure on stderr" ;;
        *) assert_eq "backend stamp failed ..." "$blk_out" "failed backend: the $blk block names the failure on stderr" ;;
    esac
done

# -----------------------------------------------------------------------------

section "the human picks the findings: an unweighted multi-select (#580)"

# THE DRIFT THIS CATCHES. The stamp's single writer is half of #190's boundary;
# the other half is that the human, not the model, picks which findings
# /fix-findings fixes. Phase 4 used to ask for the numbers as free text straight
# after the model's own review, which invites "S1 to S3?" from the model and a
# yes from the human: the letter of the gate met, the choice the model's. The
# rules that close it are prose an agent obeys, so they are pinned as prose:
# the follow-up sentence is extracted from Phase 4's next-step menu and must
# keep every rule, and the menu's own labels must carry no finding number.

menu_para="$(grep -m1 '^\*\*Next-step menu\.\*\*' "$premerge_skill" || true)"
if [[ -z "$menu_para" ]]; then
    printf 'FATAL: no "**Next-step menu.**" paragraph found in %s\n' "$premerge_skill" >&2
    exit 2
fi
followup="$(sed -n 's/.*\(When the human picks \*\*Fix a finding on this branch first\*\*.*this skill'"'"'s\.\).*/\1/p' <<<"$menu_para")"
if [[ -z "$followup" ]]; then
    printf 'FATAL: no "When the human picks **Fix a finding on this branch first** ... this skill'"'"'s." sentence in the menu paragraph\n' >&2
    exit 2
fi

has() { if grep -qF -- "$1" <<<"$followup"; then printf yes; else printf no; fi; }
assert_eq yes "$(has 'multiSelect')" "the follow-up is asked as a multiSelect"
assert_eq yes "$(has 'one option per open finding')" "…with one option per open finding"
assert_eq yes "$(has 'Pre-select nothing')" "…nothing pre-selected"
assert_eq yes "$(has 'mark no option recommended')" "…no option marked recommended"
assert_eq yes "$(has 'propose no set')" "…and no set proposed before it"
# `all` is a word the human types after seeing the findings,
# not an option the skill offers: the question's text names it, and the rules
# above still hold beside it.
# shellcheck disable=SC2016  # the backticks are markdown being matched, not a command substitution
assert_eq yes "$(has 'the human may type `all` through "Other" to name every open finding')" "the follow-up names all as an answer the human may type"
assert_eq yes "$(has 'exactly the findings this follow-up lists as options')" "…meaning exactly the findings listed as options"
assert_eq yes "$(has 'adds no option and pre-selects nothing')" "…and naming it adds no option and pre-selects nothing"
# shellcheck disable=SC2016  # the backticks are markdown being matched, not a command substitution
assert_eq yes "$(has '`survived` breaker verdict')" "a surviving breaker verdict is its own option"
assert_eq yes "$(has 'exactly the numbers they select')" "/fix-findings gets exactly the numbers selected"
assert_eq no "$(has 'which finding numbers to fix')" "the free-text 'which finding numbers' question is gone"
assert_eq no "$(has '(recommended')" "the follow-up carries no '(recommended' label"

# Every bold label in the menu paragraph, one per line. A label naming a
# finding (S1, #3, F2, a bare digit) would let the menu choice carry a set into
# the follow-up; `<numbers>` is the placeholder, not a number.
labels="$(grep -oE '\*\*[^*]+\*\*' <<<"$menu_para" || true)"
numbered="$(grep -E '(^|[^A-Za-z0-9<])([SF#]?[0-9]+)([^A-Za-z0-9>]|$)' <<<"$labels" || true)"
assert_eq "" "$numbered" "no next-step menu label names a finding number"

printf '\n---\n%d passed, %d failed\n' "$pass" "$fail"
[[ "$fail" -eq 0 ]] || exit 1
