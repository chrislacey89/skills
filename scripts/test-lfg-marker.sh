#!/usr/bin/env bash
# test-lfg-marker.sh — the classification-marker set is declared in five places,
# and until this suite nothing made the five agree.
#
# THE DRIFT CLASS. `/execute` Step 3 creates one classification marker, the
# hook's first clause accepts any of them, Step 6 removes them, two
# `.gitignore` surfaces keep them out of a commit, and `/execute` Step 0's
# staleness gate decides whether an installed hook is old enough to need
# re-scaffolding. Five independent lists of the same set, none derived from
# another. Add a marker to the hook and miss one of the other four and the
# failure is silent in both directions that matter:
#
#   missed in Step 6's `rm -f`  -> the marker outlives the branch's review stamp,
#                                  so the state the post-review edit lock is
#                                  built for — stamped AND markerless — never
#                                  occurs, and clause 1 answers every post-review
#                                  write under a message naming the wrong route.
#   missed in a `.gitignore`    -> the marker is committable, and a committed one
#                                  holds the classification gate open across
#                                  every future branch in that repo.
#
# THE INCIDENT BEHIND IT. Research for `/lfg` (2026-09-16,
# ~/.claude/research/chrislacey89-skills/lfg-skill-2026-09-16.md, § Summary
# "The marker is the expensive part of the small batch") enumerated the touch
# points a third marker would need and found that **nothing today asserts the
# count of markers Step 6 removes**. `scripts/test-post-review-edit-lock.sh` runs
# the hook and the removal line against each other, which closes the first
# direction above; it says nothing about either reserved list, which is the
# second. This suite is the reserved lists' half, plus the exact-equality edge
# the lock suite drives only as a side effect of its round trip.
#
# WHAT IS EQUALITY HERE AND WHAT IS CONTAINMENT, stated because a reader who
# assumes "all four sets are equal" would be assuming something false about two
# of them. The subject is M, the CLASSIFICATION-MARKER set: the `.claude/` paths
# the hook's first clause tests, less the post-review lock's stamp flag, which
# sits in that clause as a stand-down term and is not a marker.
#
#   M == Step 6's `rm -f`            exact, both directions. A marker the hook
#                                    accepts and the removal misses breaks the
#                                    lock; a marker the removal names and the
#                                    hook never tests is dead text.
#   M subset of /init-pipeline § 6   containment only. That block legitimately
#                                    reserves more than M — the lock's two flags
#                                    and `.claude/.ralph-checked`, none of which
#                                    is a classification marker.
#   M subset of this repo's .gitignore   same reason.
#   clause 1's paths subset of /execute Step 0's gate
#                                    containment only, and over clause 1 WHOLE
#                                    rather than over M: the gate's job is to
#                                    recognize an installed hook that predates a
#                                    term, and the stand-down flag is the term
#                                    the gate was built around. A marker the
#                                    hook accepts and the gate never greps for
#                                    is a marker no existing install is ever
#                                    upgraded to understand — #370 shipped
#                                    exactly that, and #385 is the incident.
#   this repo's .claude/ entries subset of /init-pipeline § 6
#                                    the edge that keeps the two containments
#                                    from being satisfiable by one over-broad
#                                    list: anything this repo learned to ignore
#                                    must also be taught to downstream projects.
#
# WHAT THIS DOES NOT PIN, so nobody over-trusts it. It reads the text these
# skills document; it cannot see whether any downstream project installed that
# text, which is a property of that project and not of this repo. The gate row
# is the narrowest of the five for that reason: it pins that the gate asks the
# question, never that any install answered it. And it says
# nothing about WHICH skill creates which marker — `/tdd` writes one by harness
# preprocessing and `/lfg` writes another, and neither creation site is
# reachable from a marker's name.

set -euo pipefail

# A caller that reached this suite via a git hook (pre-push, run from a
# worktree) has GIT_DIR/GIT_WORK_TREE/GIT_INDEX_FILE set in its environment.
# Section 4's `git init -q "$reserved_repo"` would inherit them and
# re-initialize whatever they point at instead of the scratch directory,
# writing `core.bare=true` into the real repo's shared config. Unset before
# any git call, and before repo_root's own `cd`.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

pass=0
fail=0

section() { printf '\n=== %s ===\n' "$1"; }
ok()  { printf '  ok   %s\n' "$1"; pass=$((pass + 1)); }
bad() {
    printf '  FAIL %s\n' "$1"
    if [ "$#" -gt 1 ]; then printf '       %s\n' "$2"; fi
    fail=$((fail + 1))
}
fatal() { printf '\nFATAL: %s\n' "$1" >&2; exit 2; }

# --- One reader per shape, called by the live checks and by section 7 --------
#
# Both are pure filters over a file path: they print, and they never abort. A
# helper that calls `fatal` from inside a command substitution exits only the
# subshell and leaves the caller holding an empty string with a summary line
# that still says everything passed (scripts/test-guards-can-fire.sh detector
# C), so emptiness is a value the CALLER decides the meaning of.

# Every fenced block in <file> whose opening fence is ```<lang> and whose body
# matches <regex>, concatenated. An empty <lang> matches a bare ``` fence.
#
# It tracks EVERY fence rather than only the ones it wants. A reader that opened
# on `$0 == "```" lang` alone never enters a ```bash block, so that block's
# CLOSING fence — a bare ``` — reads as the opening of a bare-fenced one, and
# every subsequent block is captured inverted. Toggling on all fences and
# filtering by the recorded info string is what makes an empty <lang> mean
# "a fence with no language" instead of "any ``` line at all".
#
# A fence may open at any indentation, not only column 0 — `/lfg`'s tiny path
# sits both of its fences under a numbered list item. The anchor allows leading
# whitespace and `match()` finds where the backticks actually start, so the info
# string is read from just past them regardless of how far in the fence sits.
# Body lines are read as-is, indentation included; nothing downstream of this
# reader cares about a body line's leading whitespace.
fenced_blocks() {  # $1 = file, $2 = fence language (may be empty), $3 = ERE
    awk -v lang="$2" -v re="$3" '
        /^[[:space:]]*```/ {
            if (inblock) { if (info == lang && buf ~ re) printf "%s", buf; inblock = 0 }
            else         { match($0, /^[[:space:]]*```/)
                           info = substr($0, RSTART + RLENGTH); gsub(/[[:space:]]/, "", info)
                           buf = ""; inblock = 1 }
            next
        }
        inblock { buf = buf $0 "\n" }
    ' "$1"
}

# Every `.claude/<name>` path in stdin, in source order, duplicates kept. Reads
# `"$CLAUDE_PROJECT_DIR/.claude/.tdd-active"` and a bare `.claude/.tdd-active`
# alike, because the four sources write it both ways. Order is preserved because
# section 2 asks which path comes FIRST; callers wanting a set use path_set.
claude_paths() {
    { grep -o '\.claude/\.[A-Za-z0-9._-]*' || true; }
}

path_set() { claude_paths | sort -u; }

# The markers <file>'s fenced bash blocks create with `touch` or a `> "…"`
# redirect (the skip marker carries a record, so it is written, not touched) that no fenced bash
# block in it removes with `rm -f`, one per line. Empty output means every marker
# the file creates, it also removes. Only marker-set members count: `$markers`
# must already be bound, so a skill touching a lock flag it never owns is not
# read as a leak.
unremoved_markers() {  # $1 = file
    local blocks touched removed
    blocks="$(fenced_blocks "$1" bash '.')"
    touched="$(set_intersect "$(grep -E 'touch |> "' <<<"$blocks" | path_set)" "$markers")"
    removed="$(grep 'rm -f' <<<"$blocks" | path_set)"
    set_minus "$touched" "$removed"
}

# --- Set algebra, one implementation, used live and in the self-test ---------
#
# Both operands are newline-separated and already sorted by claude_paths.
set_equal()  { [ "$1" = "$2" ]; }
# Every line of $1 that is absent from $2; empty output means $1 is a subset.
# Blank lines are dropped so that an empty operand is the empty SET rather than
# a set holding one empty string, which `comm` would otherwise report as a
# difference and which would make an empty-vs-empty comparison say "differs".
set_minus() { comm -23 <(printf '%s\n' "$1" | awk 'NF') <(printf '%s\n' "$2" | awk 'NF'); }
# The members $1 and $2 share.
set_intersect() { comm -12 <(printf '%s\n' "$1" | awk 'NF') <(printf '%s\n' "$2" | awk 'NF'); }

# Whether git itself — not a grep over the text — would refuse to track
# <path> under the ignore list <list-text>. The list is copied into a FRESH
# scratch repo created with an EMPTY template, and git is asked there, so
# nothing else on the machine can answer for a missing entry: not the real
# repo's `.git/info/exclude` (#375), not a git template directory's
# `info/exclude`, and, with `-c core.excludesFile=/dev/null`, not a global
# excludes file naming `.claude/`. Asking the real repo instead would let any
# of those pass the check here while it fails on a clean clone.
marker_ignored() {  # $1 = scratch repo dir, $2 = path relative to it
    git -C "$1" -c core.excludesFile=/dev/null check-ignore -q -- "$2"
}

# Every member of $2 (newline-separated markers) that git refuses to ignore
# under the ignore list $1, space-joined. Empty output means every marker is
# actually ignored there, not merely named in a .gitignore-shaped file, which
# grep alone cannot tell apart from a marker that is commented out, mistyped,
# or simply absent.
unignored_markers() {  # $1 = ignore-list text, $2 = newline-separated markers
    local repo_dir marker result="" empty_template="$scratch/empty-template"
    mkdir -p "$empty_template"
    repo_dir="$(mktemp -d "$scratch/ignore-probe.XXXXXX")" || { echo "FATAL: could not make a scratch repo dir" >&2; return 1; }
    git init -q --template="$empty_template" "$repo_dir" || { echo "FATAL: could not git init a scratch repo" >&2; return 1; }
    printf '%s' "$1" > "$repo_dir/.gitignore"
    while IFS= read -r marker; do
        [ -n "$marker" ] || continue
        if ! marker_ignored "$repo_dir" "$marker"; then
            result="$result$marker "
        fi
    done <<<"$2"
    printf '%s' "$result"
}

# Lines in <file> that name two or more members of the marker set but not all of
# it. A sentence describing the set is a prose contract with an operative reader,
# and an additive edit to the set leaves every such sentence quietly false — see
# docs/restated-claims.md. Prints `<lineno>:<named…>` per offender, and nothing
# for a line that names one marker (a legitimate reference to a single one) or
# all of them.
partial_enumerations() {  # $1 = file. $markers must already be bound.
    local numbered lineno text named
    while IFS= read -r numbered; do
        [ -n "$numbered" ] || continue
        lineno="${numbered%%:*}"
        text="${numbered#*:}"
        named="$(set_intersect "$(path_set <<<"$text")" "$markers")"
        if [ "$(grep -c . <<<"$named" || true)" -ge 2 ] && ! set_equal "$named" "$markers"; then
            printf '%s:%s\n' "$lineno" "$(tr '\n' ' ' <<<"$named")"
        fi
    done < <(grep -n '\.claude/\.' "$1" || true)
}

# --- The five sources -------------------------------------------------------

hook_block="$(fenced_blocks init-pipeline/SKILL.md bash 'IMPL_PATTERNS')"
[ -n "$hook_block" ] || fatal "no IMPL_PATTERNS hook body found in init-pipeline/SKILL.md — the hook moved or its fence changed"

# Clause 1 is the classification gate: the only `if [ ! -f` line in the body.
# Clause 2, the lock, opens `if [ -f` and is deliberately out of scope here.
clause_one="$(grep -n '^if \[ ! -f' <<<"$hook_block" || true)"
[ -n "$clause_one" ] || fatal "no classification clause (\`if [ ! -f\`) found in the hook body"
[ "$(grep -c '' <<<"$clause_one")" -eq 1 ] || fatal "the hook body holds more than one \`if [ ! -f\` line — clause 1 is no longer identifiable by that anchor"
clause_one="${clause_one#*:}"

# The stand-down flag, read out of /pre-merge's own `touch` rather than typed,
# so a rename there moves this suite's idea of "not a marker" in lockstep.
stamp_block="$(fenced_blocks pre-merge/SKILL.md bash 'review-stamped')"
[ -n "$stamp_block" ] || fatal "no stamp block found in pre-merge/SKILL.md"
stamp_rel="$(path_set <<<"$(sed -n 's|.*> "\([^"]*\)".*|\1|p' <<<"$stamp_block")")"
[ -n "$stamp_rel" ] || fatal "could not read a .claude/ stamp-flag path out of /pre-merge's flag write"
[ "$(grep -c '' <<<"$stamp_rel")" -eq 1 ] || fatal "/pre-merge's block touches more than one .claude/ path — the stand-down flag is ambiguous"

clause_paths="$(path_set <<<"$clause_one")"
markers="$(set_minus "$clause_paths" "$stamp_rel")"

step6_block="$(fenced_blocks execute/SKILL.md bash 'rm -f.*tdd-active')"
[ -n "$step6_block" ] || fatal "no marker-removal block found in execute/SKILL.md Step 6"
# Its `rm -f` lines only: the block also moves a stamp release's record aside
# (a `mv`, under a name the hook does not read), and that is not a removal.
step6_markers="$(path_set <<<"$(grep '^[[:space:]]*rm -f ' <<<"$step6_block" || true)")"

reserved_block="$(fenced_blocks init-pipeline/SKILL.md '' '\.claude/\.tdd-active')"
[ -n "$reserved_block" ] || fatal "no reserved-marker block found in init-pipeline/SKILL.md § 6"
reserved="$(path_set <<<"$reserved_block")"

[ -f .gitignore ] || fatal "this repo has no .gitignore"
repo_ignored="$(path_set < .gitignore)"

# /execute Step 0's staleness gate. Anchored on the verdict it prints rather
# than on a marker name, so the anchor does not move when the set it tests does.
gate_block="$(fenced_blocks execute/SKILL.md bash 'hooks-stale')"
[ -n "$gate_block" ] || fatal "no staleness-gate block found in execute/SKILL.md Step 0"
gate_terms="$(path_set <<<"$gate_block")"

printf 'markers (hook clause 1, less the stand-down flag):\n%s\n' "$markers"
printf 'stand-down flag: %s\n' "$stamp_rel"

# One scratch root for the whole suite (section 4's downstream-gitignore probe
# and section 7's fixtures both live under it), one trap, created early so
# section 4 can use it before section 7 would otherwise have created its own —
# a second `trap … EXIT` here would silently replace this one and stop
# section 7's directory from being cleaned up.
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

# -----------------------------------------------------------------------------

section "1. the five sources are findable and none of them is empty"

# Each FATAL above turns a moved anchor into a loud stop. These rows are the
# other half: an anchor that still matches but yields nothing would sail past
# every comparison below, because two empty sets are equal and the empty set is
# a subset of everything. That is the vacuous pass this family exists to abolish.

for named in "hook clause 1:$markers" \
             "/execute Step 6's rm -f:$step6_markers" \
             "/init-pipeline § 6's reserved list:$reserved" \
             "this repo's .gitignore:$repo_ignored" \
             "/execute Step 0's staleness gate:$gate_terms"; do
    label="${named%%:*}"
    value="${named#*:}"
    if [ -n "$value" ]; then
        ok "$label names $(grep -c '' <<<"$value") .claude/ path(s)"
    else
        bad "$label yielded no .claude/ paths" \
            "the extractor still matched its anchor but read nothing out of it."
    fi
done

# -----------------------------------------------------------------------------

section "2. clause 1 still leads with the stand-down flag"

# A convention, not a semantic: the clause is a conjunction of negated tests, so
# reordering it cannot change what the hook decides. It is pinned because the
# term's POSITION is what a reader adding the next marker looks at to decide
# where to put it, and because PRD #369 § Rabbit Holes ("Hook ordering") makes
# leaving it first an explicit condition of this work. This row says the
# condition still holds; it makes no claim that violating it would break the hook.

first_path="$(claude_paths <<<"$clause_one" | sed -n 1p)"
if [ "$first_path" = "$stamp_rel" ]; then
    ok "the first .claude/ path in clause 1 is the stand-down flag $stamp_rel"
else
    bad "clause 1 leads with $first_path, not the stand-down flag $stamp_rel" \
        "PRD #369 § Rabbit Holes requires the stamp flag to stay clause 1's first term."
fi

# -----------------------------------------------------------------------------

section "3. Step 6 removes exactly the markers the hook accepts"

if set_equal "$markers" "$step6_markers"; then
    ok "/execute Step 6's \`rm -f\` names exactly the hook's classification markers"
else
    bad "the hook's marker set and /execute Step 6's \`rm -f\` disagree" \
        "accepted but not removed: $(set_minus "$markers" "$step6_markers" | tr '\n' ' ')
removed but not accepted: $(set_minus "$step6_markers" "$markers" | tr '\n' ' ')"
fi

# -----------------------------------------------------------------------------

section "4. every marker is reserved, downstream and here"

# Both checks below ask git itself whether a marker is ignored
# (scripts/test-post-review-edit-lock.sh's ~line 1030 is the precedent, for the
# lock's own two flags), not whether its name merely appears in the text. Text
# containment is necessary but not sufficient — a marker whose line is
# commented out, mistyped, or otherwise inert still shows up in a `grep`, and a
# suite that stops at `grep` reports the marker safe while `git` would still
# track it into a commit.

# /init-pipeline § 6's block is documentation: the literal lines a downstream
# project pastes into ITS OWN .gitignore, not this repo's. The only way to ask
# git whether that paste would work is to perform it — so unignored_markers
# writes the block verbatim into a fresh scratch repo's .gitignore and checks
# there; this repo's own .gitignore is checked the same way, as copied text.
unreserved="$(unignored_markers "$reserved_block" "$markers")" || fatal "unignored_markers could not build its scratch repo"
if [ -z "$unreserved" ]; then
    ok "/init-pipeline § 6 reserves every classification marker"
else
    bad "/init-pipeline § 6 does not reserve every classification marker" \
        "not ignored when that block is pasted verbatim into a .gitignore: $unreserved
a downstream project scaffolded from that block can commit the marker, which holds the gate open on every future branch there."
fi

unignored_here="$(unignored_markers "$(cat .gitignore)" "$markers")" || fatal "unignored_markers could not build its scratch repo"
if [ -z "$unignored_here" ]; then
    ok "this repo's .gitignore ignores every classification marker"
else
    bad "this repo's .gitignore does not ignore every classification marker" \
        "unignored: $unignored_here"
fi

# The edge that keeps the two containments above from being satisfiable by one
# over-broad reserved list. Without it, `.claude/*` in § 6 would pass both.
untaught="$(set_minus "$repo_ignored" "$reserved")"
if [ -z "$untaught" ]; then
    ok "every .claude/ path this repo ignores is also reserved by /init-pipeline § 6"
else
    bad "this repo ignores .claude/ paths /init-pipeline never teaches a downstream project about" \
        "untaught: $(tr '\n' ' ' <<<"$untaught")"
fi

# -----------------------------------------------------------------------------

section "5. no prose describes the marker set as a proper subset of itself"

# The sites above are LISTS a mechanism reads. These are SENTENCES a person
# reads, and they go stale the same way: "Step 6 removes both markers", "the
# hook checks for either X or Y", a worktree checklist item naming the two
# markers that must be absent. Each is an operative site — a reader acts on it —
# and an additive edit to the set leaves every one of them false while it still
# reads fluently. Nothing counts.
#
# WHAT IS SCANNED, and what is excluded and why, since a scan that silently
# skips a file reports a coverage it does not have:
#
#   scanned    every tracked .md outside the exclusions below, bundled copies
#              included — a stale copy is as readable as a stale source. No
#              bundled copy holds a multi-marker line today, so that half of the
#              selection is untested against the corpus; what actually keeps the
#              copies honest is scripts/sync-skill-references.sh --check.
#   CHANGELOG.md          excluded. A past entry describing the set as it was is
#                         correct as written; rewriting it would be a lie.
#   docs/solutions/       excluded. Incident records, same reason.
#   scripts/              excluded. These suites quote marker names as fixtures
#                         and as controls, deliberately in partial sets.
#
# A line naming exactly one marker is not an offender: a reference to one member
# is not a claim about the set. Only two-or-more-but-not-all is.

prose_files="$(git ls-files '*.md' | grep -v -e '^scripts/' -e '^CHANGELOG\.md$' -e '^docs/solutions/' || true)"
[ -n "$prose_files" ] || fatal "the prose-file scan selected no files at all — the exclusion list or git ls-files changed shape"

scanned=0
offenders=""
while IFS= read -r prose_file; do
    [ -f "$prose_file" ] || continue
    scanned=$((scanned + 1))
    while IFS= read -r hit; do
        [ -n "$hit" ] || continue
        offenders="$offenders$prose_file:$hit"$'\n'
    done <<<"$(partial_enumerations "$prose_file")"
done <<<"$prose_files"

MIN_PROSE_FILES=20
if [ "$scanned" -ge "$MIN_PROSE_FILES" ]; then
    ok "scanned $scanned markdown file(s) for partial enumerations (floor: $MIN_PROSE_FILES)"
else
    bad "scanned only $scanned markdown file(s), below the floor of $MIN_PROSE_FILES" \
        "the selection stopped matching the repo, so a clean result here means nothing."
fi

if [ -z "$(awk 'NF' <<<"$offenders")" ]; then
    ok "no sentence names part of the marker set as though it were the whole"
else
    bad "prose names some of the classification markers where it means all of them" \
        "$(awk 'NF' <<<"$offenders")
each line names two or more markers but not every one; adding a marker made it false."
fi

# -----------------------------------------------------------------------------

section "6. extra sources name no marker the set does not hold"

# The extension point. CI and lefthook invoke this suite with `lfg/SKILL.md`, and
# every `.claude/` path in that skill's fenced bash blocks has to be one the four
# sources above already know about — which is
# how a typo'd `.lfg-actve`, or a marker invented in a skill and registered
# nowhere, becomes a red run instead of a gate that silently never engages.
#
# Known = the markers, the stand-down flag, and everything § 6 reserves; a skill
# may legitimately touch the lock's flags or `.ralph-checked` as well as a marker.
known="$(printf '%s\n%s\n%s\n' "$markers" "$stamp_rel" "$reserved" | sort -u)"

if [ "$#" -eq 0 ]; then
    ok "no extra sources given (invoke as \`$0 <file>…\` to scan one)"
else
    for extra in "$@"; do
        [ -f "$extra" ] || fatal "extra source $extra does not exist"
        found="$(path_set <<<"$(fenced_blocks "$extra" bash '.')")"
        # A file passed here is a claim that it participates in the marker
        # protocol. Zero paths means the claim is false or the fences moved,
        # and either way a silent pass would be the wrong answer.
        if [ -z "$found" ]; then
            bad "$extra names no .claude/ path in any fenced bash block" \
                "it was passed to this suite as a marker-protocol source; if it is not one, stop passing it."
            continue
        fi
        unknown="$(set_minus "$found" "$known")"
        if [ -z "$unknown" ]; then
            ok "$extra names only known markers ($(tr '\n' ' ' <<<"$found"))"
        else
            bad "$extra names .claude/ paths no source declares" \
                "unknown: $(tr '\n' ' ' <<<"$unknown")"
        fi
        # A marker a skill creates and never removes outlives the run, and the
        # next review stamp lands on a branch still carrying it — the state
        # Step 6's equality above exists to prevent, reached by a different door.
        leaked="$(unremoved_markers "$extra")"
        if [ -z "$(awk 'NF' <<<"$leaked")" ]; then
            ok "$extra removes every classification marker it creates"
        else
            bad "$extra creates a classification marker it never removes" \
                "touched with no \`rm -f\` in any fenced bash block: $(tr '\n' ' ' <<<"$leaked")"
        fi
    done
fi

# -----------------------------------------------------------------------------

section "7. the staleness gate greps for every path clause 1 names"

# THE ROW #370 NEEDED AND DID NOT HAVE. /execute Step 0 decides whether an
# installed hook predates the pack's current enforcement, and it decides by
# grepping the hook for terms it names literally. A term the gate does not name
# is a boundary the gate cannot see: every project installed before that term
# shipped keeps reporting current, forever, and the marker it was given is inert
# there. Step 0's own prose has always said so and prescribed the remedy — "give
# the boundary it introduces its own term, in the commit that introduces it" —
# which is a rule held in the next author's memory. 2c12eca added .lfg-active to
# clause 1 and not to the gate, and nothing failed. This row is that rule moved
# out of memory and into the suite.
#
# Containment, over clause 1 whole rather than over M (the marker set, derived
# above as `markers=` from clause 1 less the stand-down flag): the stand-down flag is a
# legitimate gate term (it is the boundary the gate was built for), so the gate
# naming it is right, not an extra. The gate may also name terms from neither
# set — section 6's extension point is where an invented path is caught.

gate_missing="$(set_minus "$clause_paths" "$gate_terms")"
if [ -z "$(awk 'NF' <<<"$gate_missing")" ]; then
    ok "/execute Step 0 greps for every path the hook's clause 1 tests ($(tr '\n' ' ' <<<"$gate_terms"))"
else
    bad "/execute Step 0's staleness gate names no term for a path clause 1 tests" \
        "missing: $(tr '\n' ' ' <<<"$gate_missing") — an install predating any of these reports \`hooks-lock-present\` and is never re-scaffolded, so the marker stands down nothing there."
fi

# -----------------------------------------------------------------------------

section "8. apparatus: the readers read, and the comparisons can fail"

# Every check above is a comparison between two derived sets, and its healthy
# state is silence. scripts/test-guards-can-fire.sh's Prevention #2 is the rule
# followed here: a detector whose healthy state is zero hits needs a self-test
# rather than a floor. So the SAME two readers and the SAME two set operators
# run against planted fixtures whose answers are known — not copies of them,
# because a self-test exercising its own copy proves nothing about the reader the
# suite runs (scripts/test-duplicate-guard-programs.sh).
#
# $scratch itself was created before section 4, which needs it too; see the
# comment there.

cat > "$scratch/fixture.md" <<'FIXTURE'
Prose that mentions .claude/.decoy-in-prose and must not be read.

```bash
IMPL_PATTERNS=("*.ts")
if [ ! -f "$CLAUDE_PROJECT_DIR/.claude/.alpha" ] && [ ! -f "$CLAUDE_PROJECT_DIR/.claude/.beta" ]; then
  exit 2
fi
```

```
.claude/.alpha
.claude/.beta
.claude/.gamma
```
FIXTURE

fixture_hook="$(fenced_blocks "$scratch/fixture.md" bash 'IMPL_PATTERNS')"
fixture_clause="$(path_set <<<"$fixture_hook")"
if [ "$fixture_clause" = ".claude/.alpha
.claude/.beta" ]; then
    ok "fenced_blocks + claude_paths read a bash fence and nothing around it"
else
    bad "the bash-fence reader did not read the planted fixture" \
        "expected .alpha and .beta, got: $(tr '\n' ' ' <<<"$fixture_clause")"
fi

fixture_reserved="$(path_set <<<"$(fenced_blocks "$scratch/fixture.md" '' '\.claude/\.gamma')")"
if [ "$fixture_reserved" = ".claude/.alpha
.claude/.beta
.claude/.gamma" ]; then
    ok "…and a fence with no language, selected by its own content"
else
    bad "the bare-fence reader did not read the planted fixture" \
        "expected .alpha .beta .gamma, got: $(tr '\n' ' ' <<<"$fixture_reserved")"
fi

# The prose decoy is the control for both rows above: a reader that scanned the
# whole file rather than the fences would have picked it up and both would still
# have looked plausible.
if [ -z "$(set_minus '.claude/.decoy-in-prose' "$fixture_reserved")" ]; then
    bad "the readers picked up a .claude/ path written outside any fence" \
        "the fixture plants .claude/.decoy-in-prose in prose; a whole-file grep would read it."
else
    ok "…and neither reader picks up a .claude/ path written in prose"
fi

# The near-miss this suite itself lacked (#377 Review Notes): a fence indented
# under a list item, the exact shape lfg/SKILL.md's tiny path uses for
# `.claude/.tdd-skipped`. A reader anchored to column 0 alone reads nothing
# here — docs/solutions/testing-patterns/mechanism-generality-lags-the-pattern-2026-08-23.md
# Prevention #2 is why this is a planted case and not left to the live check.
cat > "$scratch/indented.md" <<'INDENTED'
1. Create the marker:
   ```bash
   touch "$CLAUDE_PROJECT_DIR/.claude/.delta"
   ```
INDENTED

fixture_indented="$(path_set <<<"$(fenced_blocks "$scratch/indented.md" bash '.')")"
if [ "$fixture_indented" = ".claude/.delta" ]; then
    ok "fenced_blocks reads a fence indented under a list item"
else
    bad "fenced_blocks did not read the fence indented under a list item" \
        "expected .claude/.delta, got: ${fixture_indented:-nothing}"
fi

# Same shape, no removal anywhere in the file: unremoved_markers has to see the
# indented `touch` to have anything to flag as a leak.
real_markers="$markers"
markers=".claude/.delta"
indented_leaked="$(unremoved_markers "$scratch/indented.md")"
markers="$real_markers"

if [ "$indented_leaked" = ".claude/.delta" ]; then
    ok "unremoved_markers flags a marker touched only inside an indented fence"
else
    bad "unremoved_markers did not flag the indented leak fixture" \
        "expected .claude/.delta alone; got: ${indented_leaked:-nothing}"
fi

if set_equal "$fixture_clause" "$fixture_clause"; then
    ok "set_equal holds on two identical sets"
else
    bad "set_equal reported two identical sets unequal" "the comparison in section 3 cannot pass."
fi

if set_equal "$fixture_clause" "$fixture_reserved"; then
    bad "set_equal reported a two-member set equal to a three-member superset" \
        "section 3's equality check cannot fail, so it is not checking anything."
else
    ok "…and fails on a set missing a member, which is section 3's failure"
fi

# set_minus backs section 4's "untaught" edge and section 7's gate containment;
# section 4's two ignore rows ask git (unignored_markers), and are proved below.
if [ -n "$(set_minus "$fixture_reserved" "$fixture_clause")" ]; then
    ok "set_minus reports the member a containment check is missing"
else
    bad "set_minus found nothing missing from a strict subset" \
        "section 4's untaught-paths edge and section 7's gate containment cannot fail."
fi

if [ -z "$(set_minus "$fixture_clause" "$fixture_reserved")" ]; then
    ok "…and reports nothing when containment holds"
else
    bad "set_minus reported a member missing from a superset that holds it" \
        "section 4's untaught-paths edge and section 7's gate containment cannot pass."
fi

# The git-based ignore check (section 4's two ignore rows): its healthy state is
# "nothing found", so it needs planted failures of its own. An empty ignore list
# must report EVERY marker; a list ignoring one marker must report the others,
# and not that one.
planted_unignored="$(unignored_markers "" "$markers")" || fatal "unignored_markers could not build its scratch repo"
if [ "$(tr ' ' '\n' <<<"$planted_unignored" | awk 'NF' | sort)" = "$(awk 'NF' <<<"$markers" | sort)" ]; then
    ok "unignored_markers reports every marker for an empty ignore list"
else
    bad "unignored_markers did not report every marker for an empty ignore list" \
        "section 4's ignore rows would pass vacuously. got: ${planted_unignored:-nothing}"
fi

first_marker="$(awk 'NF' <<<"$markers" | head -n1 || true)"
partial_unignored="$(unignored_markers "$first_marker" "$markers")" || fatal "unignored_markers could not build its scratch repo"
case " $partial_unignored" in
    *" $first_marker "*) bad "unignored_markers reported a marker the list ignores" "got: $partial_unignored" ;;
    *) if [ "$(awk 'NF' <<<"$markers" | wc -l | tr -d ' ')" -le 1 ] || [ -n "$partial_unignored" ]; then
           ok "unignored_markers drops a marker the list ignores and keeps the rest"
       else
           bad "unignored_markers reported nothing for a list ignoring one marker of several"
       fi ;;
esac

# #375: a git template directory whose info/exclude names every marker must not
# mask an empty list. GIT_TEMPLATE_DIR is what a plain `git init` would read;
# the scratch repo's explicit empty --template overrides it.
masking_template="$scratch/masking-template"
mkdir -p "$masking_template/info"
awk 'NF' <<<"$markers" > "$masking_template/info/exclude"
masked_unignored="$(GIT_TEMPLATE_DIR="$masking_template" unignored_markers "" "$markers")" || fatal "unignored_markers could not build its scratch repo"
if [ "$(tr ' ' '\n' <<<"$masked_unignored" | awk 'NF' | sort)" = "$(awk 'NF' <<<"$markers" | sort)" ]; then
    ok "unignored_markers is not masked by a template directory's info/exclude"
else
    bad "unignored_markers let a template directory's info/exclude answer for an empty list" \
        "got: ${masked_unignored:-nothing}"
fi

# --- the partial-enumeration detector, on a set whose answers are known ------
#
# Section 5's healthy state is an empty offender list, which is also what a
# detector reading nothing produces. `$markers` is rebound to a fixture set and
# the SAME function is called, so what is validated is the reader the suite runs
# rather than a copy of it (scripts/test-duplicate-guard-programs.sh).

real_markers="$markers"
markers=".claude/.alpha
.claude/.beta
.claude/.gamma"
cat > "$scratch/prose.md" <<'PROSE'
one member only, which is a reference and not a claim: .claude/.alpha
all three, which is the whole set: .claude/.alpha .claude/.beta .claude/.gamma
two of the three: .claude/.alpha and .claude/.beta
a path that is not a marker at all: .claude/.delta
PROSE
fixture_offenders="$(partial_enumerations "$scratch/prose.md")"
markers="$real_markers"

if [ "$fixture_offenders" = "3:.claude/.alpha .claude/.beta " ]; then
    ok "partial_enumerations flags the two-of-three line and only that line"
else
    bad "partial_enumerations did not read the planted prose fixture" \
        "expected line 3 alone; got: ${fixture_offenders:-nothing}
a single-marker line, a whole-set line, and a non-marker path are all controls here."
fi

# --- the create-without-remove detector, same rebinding -----------------------

real_markers="$markers"
markers=".claude/.alpha
.claude/.beta"
cat > "$scratch/leak.md" <<'LEAK'
```bash
touch "$CLAUDE_PROJECT_DIR/.claude/.alpha"
touch "$CLAUDE_PROJECT_DIR/.claude/.beta"
touch "$CLAUDE_PROJECT_DIR/.claude/.not-a-marker"
```

Prose that removes it does not count: rm -f .claude/.beta

```bash
rm -f "$CLAUDE_PROJECT_DIR/.claude/.alpha"
```
LEAK
fixture_leaked="$(unremoved_markers "$scratch/leak.md")"
markers="$real_markers"

if [ "$fixture_leaked" = ".claude/.beta" ]; then
    ok "unremoved_markers flags a marker removed only in prose, and ignores a non-marker"
else
    bad "unremoved_markers did not read the planted leak fixture" \
        "expected .claude/.beta alone; got: ${fixture_leaked:-nothing}"
fi

# -----------------------------------------------------------------------------

section "9. load-time markers are hook terms, and every review exit clears the set (#579)"

# Two skills create a marker from a `!` line the harness runs when the skill
# loads: /tdd's classification marker and /fix-findings' lock-opening flag. A
# path in one of those lines that the hook never tests is a marker nothing
# reads, and the gate it was meant to open stays shut (or, for the lock, never
# opens). And only /execute Step 6 used to clear the classification set, so a
# session that reached /pre-merge or /fix-findings by a side-route carried a
# marker past the review. Both review exits now clear the whole set, and each
# clear is held to M exactly, the same equality section 3 holds Step 6 to.

# shellcheck disable=SC2016  # the backticks are the markdown being matched, not a command substitution
load_line() { sed -n 's/^!`\(.*\)`$/\1/p' "$1"; }
clause_two="$(grep '^if \[ -f' <<<"$hook_block" || true)"
[ -n "$clause_two" ] || fatal "no lock clause (\`if [ -f\`) found in the hook body"
lock_paths="$(path_set <<<"$clause_two")"

tdd_load="$(path_set <<<"$(grep -o 'touch [^&]*' <<<"$(load_line tdd/SKILL.md)" || true)")"
if [ -n "$tdd_load" ] && [ -z "$(set_minus "$tdd_load" "$markers")" ]; then
    ok "/tdd's load-time line creates a marker the hook's clause 1 accepts ($tdd_load)"
else
    bad "/tdd's load-time line creates no marker the hook accepts" "created: ${tdd_load:-nothing}; markers: $(tr '\n' ' ' <<<"$markers")"
fi

ff_load="$(path_set <<<"$(grep -o '> "[^"]*"' <<<"$(load_line fix-findings/SKILL.md)" || true)")"
if [ -n "$ff_load" ] && [ -z "$(set_minus "$ff_load" "$lock_paths")" ] && [ -z "$(set_intersect "$ff_load" "$markers")" ]; then
    ok "/fix-findings' load-time line creates the flag the lock clause tests ($ff_load)"
else
    bad "/fix-findings' load-time line does not create a lock-clause flag" "created: ${ff_load:-nothing}; lock clause tests: $(tr '\n' ' ' <<<"$lock_paths")"
fi

# clears <label> <text> — each `rm -f` line in <text> that names a marker must
# name exactly M, and there must be at least <n> of them.
clears() {  # $1 = label, $2 = expected count, $3 = text
    local line got n=0 wrong=""
    while IFS= read -r line; do
        got="$(path_set <<<"$line")"
        [ -n "$(set_intersect "$got" "$markers")" ] || continue
        n=$((n + 1))
        set_equal "$got" "$markers" || wrong="${wrong}[$(tr '\n' ' ' <<<"$got")] "
    done < <(grep '^[[:space:]]*rm -f ' <<<"$3" || true)
    if [ "$n" -eq "$2" ] && [ -z "$wrong" ]; then
        ok "$1 clears exactly the marker set ($n site(s))"
    else
        bad "$1 does not clear exactly the marker set" "sites found: $n (expected $2); wrong sets: ${wrong:-none}"
    fi
}
clears "/pre-merge Phase 4 (both stamp blocks)" 2 "$(fenced_blocks pre-merge/SKILL.md bash 'by=%s.*review-stamped')"
clears "/fix-findings' report step" 1 "$(fenced_blocks fix-findings/SKILL.md bash 'rm -f.*tdd-active')"

# -----------------------------------------------------------------------------

section "10. the gate names every hook sentinel, and Path C's span carries them (#592)"

# Section 7 sees a boundary only when it is a new path in clause 1. The clause
# that keeps the hook off files outside $CLAUDE_PROJECT_DIR (#578) added no path,
# so every hook installed before it held every GATE_TERMS term, reported
# `hooks-lock-present`, and kept refusing out-of-project writes. A clause like
# that carries a `# gate: <name>` sentinel line in the hook body, and the gate
# greps for each name in GATE_SENTINELS. Equality both ways: a sentinel the gate
# does not list is a boundary it cannot see, and a listed name the hook does not
# carry makes every install, the current one included, report stale forever.
# GATE_TERMS stays clause 1's paths alone, so section 7 is untouched.

hook_sentinels="$(sed -n 's/^# gate: \(.*\)$/\1/p' <<<"$hook_block" | sort -u)"
gate_sentinels="$(awk '
    /^GATE_SENTINELS="/ { on = 1; sub(/^GATE_SENTINELS="/, "") }
    on { done = sub(/".*$/, ""); n = split($0, w, /[[:space:]]+/); for (i = 1; i <= n; i++) if (w[i] != "") print w[i]; if (done) exit }
' <<<"$gate_block" | sort -u)"
if [ -n "$hook_sentinels" ] && set_equal "$hook_sentinels" "$gate_sentinels"; then
    ok "/execute Step 0's GATE_SENTINELS names exactly the hook's sentinels ($(tr '\n' ' ' <<<"$hook_sentinels"))"
else
    bad "/execute Step 0's GATE_SENTINELS and the hook's sentinel lines differ" \
        "hook: $(tr '\n' ' ' <<<"${hook_sentinels:-none}"); gate: $(tr '\n' ' ' <<<"${gate_sentinels:-none}")"
fi
if [ -z "$(path_set <<<"$(grep '^GATE_SENTINELS=' <<<"$gate_block")")" ]; then
    ok "GATE_SENTINELS names no .claude/ path, so clause 1's paths stay in GATE_TERMS alone"
else
    bad "GATE_SENTINELS names a .claude/ path" "a path belongs in GATE_TERMS, where section 7 pins it"
fi

# Path C replaces the span from `# Check for classification markers` through
# the final `exit 0`. A sentinel outside it would not be installed by a
# `hooks-stale` re-scaffold, and the gate would fire on every run after it.
span="$(awk '/^# Check for classification markers/ { on = 1 } on { buf = buf $0 "\n"; if ($0 == "exit 0") last = buf } END { printf "%s", last }' <<<"$hook_block")"
[ -n "$span" ] || bad "Path C's replacement span is findable in the hook body" "no '# Check for classification markers' … 'exit 0' span"
outside=""
while IFS= read -r sname; do
    [ -n "$sname" ] || continue
    grep -qxF -- "# gate: $sname" <<<"$span" || outside="$outside $sname"
done <<<"$hook_sentinels"
if [ -n "$span" ] && [ -z "$outside" ]; then
    ok "every sentinel sits inside Path C's replacement span"
else
    bad "a sentinel sits outside Path C's replacement span" "outside:${outside:- (no span)}"
fi
# shellcheck disable=SC2016  # the needles are the hook's literal text
if [ "$(grep -A1 -xF '# gate: project-scope' <<<"$span" | sed -n 2p)" = 'if [ -n "$CLAUDE_PROJECT_DIR" ]; then' ] \
    && grep -qF 'cd -P "$CLAUDE_PROJECT_DIR"' <<<"$span"; then
    ok "the span carries the project-scope clause, opening on the line after its sentinel"
else
    bad "the project-scope sentinel is not beside the scope clause inside the span" \
        "expected '# gate: project-scope' directly above 'if [ -n \"\$CLAUDE_PROJECT_DIR\" ]; then'"
fi

# The row the issue asks for: today's hook with a sentinel's clause cut out
# holds every GATE_TERMS term, and must still report stale, naming that sentinel
# alone. Run for every sentinel, so each clause added after #592 (the skip
# marker's record, the ignored-path exemption) is pinned the same way. A clause
# is cut from its sentinel line through the next top-level `fi`.
sproj="$scratch/sentinel-project"
mkdir -p "$sproj/.claude/hooks"
git init -q "$sproj" >/dev/null 2>&1 || fatal "could not init the sentinel fixture repo"
run_sgate() {  # $1 = gate block; verdict on stdout, stderr in $scratch/sgate.err
    ( cd "$sproj" && CLAUDE_PROJECT_DIR="$sproj" bash -c "$1" 2>"$scratch/sgate.err" )
}
printf '%s' "$hook_block" > "$sproj/.claude/hooks/enforce-classification.sh"
v="$(run_sgate "$gate_block")"
if [ "$v" = "hooks-lock-present" ]; then
    ok "the shipped hook body reports hooks-lock-present"
else
    bad "the shipped hook body does not report hooks-lock-present" "got [$v]; stderr: $(cat "$scratch/sgate.err")"
fi
cut="$sproj/.claude/hooks/enforce-classification.sh"
while IFS= read -r sname; do
    [ -n "$sname" ] || continue
    awk -v s="# gate: $sname" '$0 == s { skip = 1 } skip { if ($0 == "fi") skip = 0; next } { print }' \
        <<<"$hook_block" > "$cut"
    if ! grep -qxF -- "# gate: $sname" "$cut" && [ "$(grep -c '' < "$cut")" -lt "$(grep -c '' <<<"$hook_block")" ] \
        && [ -z "$(set_minus "$clause_paths" "$(path_set < "$cut")")" ] && bash -n "$cut"; then
        ok "the fixture lacks the $sname clause, keeps every clause 1 path, and still parses"
    else
        bad "the fixture without $sname is not the hook the row needs" "its clause is still present, a clause 1 path was lost, or it does not parse"
    fi
    v="$(run_sgate "$gate_block")"
    if [ "$v" = "hooks-stale" ] && [ "$(sed -n 's/^missing: *//p' "$scratch/sgate.err")" = "gate:$sname" ]; then
        ok "a hook with today's marker terms and no $sname clause reports hooks-stale, naming gate:$sname alone"
    else
        bad "a hook without the $sname clause is not reported stale by its sentinel alone" "verdict [$v]; stderr: $(cat "$scratch/sgate.err")"
    fi
    # Apparatus: the same row with GATE_SENTINELS emptied must go back to the
    # pre-#592 answer, or the row above is not measuring the list.
    v="$(run_sgate "$(awk '/^GATE_SENTINELS="/ { on = 1; print "GATE_SENTINELS=\"\"" } on { if (/"$/) on = 0; next } { print }' <<<"$gate_block")")"
    if [ "$v" = "hooks-lock-present" ]; then
        ok "apparatus: with GATE_SENTINELS emptied, the fixture without $sname reads current again"
    else
        bad "apparatus: emptying GATE_SENTINELS did not change the verdict for the fixture without $sname" "got [$v]"
    fi
done <<<"$hook_sentinels"

printf '\n---\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
