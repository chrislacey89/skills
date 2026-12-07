#!/usr/bin/env bash
# test-guest-footprint.sh — a guest repo's PR carries no pack text (#526).
#
# THE DRIFT CLASS. On a repo whose `forge.write` lacks `prs`, the pack may open
# a PR but may not write its own content into it: no pack headings, no
# `Closes #`, no `W-` ids, no review stamp (PRD #407, "Footprint"). That
# promise is made in prose in three places, and the text that would break it
# is a fenced block an agent runs in a client's repository. The failure is
# silent in the worst direction: the PR opens, the merge succeeds, and the
# client's history carries the pack's bookkeeping forever.
#
# So the two blocks that hand text to the forge are extracted and RUN, in
# order, against a stubbed `gh` that records every title and body it is
# passed: /pre-merge Phase 2's sidecar block (`gh pr create`) and /closeout
# Step 3's merge block (`gh pr merge --body-file`). Everything they passed is
# grepped for the pack's markers, and the pack's PR headings are read out of
# /pre-merge's own github-backend templates rather than listed here, so a
# heading added there is checked here.
#
# Both blocks are run on a work item and on "none" (no work item to record the
# PR on), and the Phase 2 and Phase 1 lineage blocks are run against a backend
# that answers github and one that refuses: a refusal must stop them before any
# gh call, never fall through to the github templates.
#
# On a forge gh cannot reach (forge.kind not github, #582), Phase 2's block
# prints the plain title and description and saves them in the sidecar instead
# of calling gh, and a second block records the URL the human gives. Both run
# on a GitLab remote, guest and owned, and the printed and saved text go
# through the same marker scan.
#
# /lfg has no sidecar arm for its writes, so its backend gate (#584) is run
# too: a guest sidecar, an owned GitLab sidecar, and a refusing backend must
# stop it before any gh call; an owned GitHub sidecar and no sidecar proceed.
#
# Commit messages are the other half (#585). On the sidecar backend
# /fix-findings records each fix run with `sidecar.sh fixrun` instead of a
# trailer, and `sidecar.sh footprint` scans a range's commit messages for
# fixup!/squash!/amend! subjects, Fix-Findings-Run:/Review-Thread: lines, W-
# ids, and /<skill> names. Both verbs are run here, and so are the two blocks
# that use them on a guest branch: /fix-findings' record block and the gate at
# the top of /pre-merge Phase 2's sidecar block. Planted commits turn it red.
#
# The detector is itself mutation-tested below: the same blocks run with a
# marker planted in the description must turn the check red.
#
# Fixtures are built after unsetting the inherited git environment, with a
# private global config (scratch-git-repos-inherit-the-hook-git-dir-2026-09-17.md).

set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
repo_root="$(cd "$(dirname "$0")/.." && pwd -P)"
SC="$repo_root/init-pipeline/scripts/sidecar.sh"
PM="$repo_root/pre-merge/SKILL.md"
CO="$repo_root/closeout/SKILL.md"
LFG="$repo_root/lfg/SKILL.md"
FF="$repo_root/fix-findings/SKILL.md"
for f in "$SC" "$PM" "$CO" "$LFG" "$FF"; do [ -f "$f" ] || { printf 'FATAL %s is missing\n' "$f"; exit 1; }; done

tmp="$(mktemp -d)"
tmp="$(cd "$tmp" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT

export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL="$tmp/gitconfig"
git config --file "$GIT_CONFIG_GLOBAL" user.name "Footprint Tester"
git config --file "$GIT_CONFIG_GLOBAL" user.email "tester@example.com"
git config --file "$GIT_CONFIG_GLOBAL" init.defaultBranch main
export SKILL_KIT_SIDECAR_ROOT="$tmp/sidecars"
export SKILL_KIT_RESEARCH_ARCHIVE="$tmp/archive"

pass=0
fail=0
ok()  { printf '  ok   %s\n' "$1"; pass=$((pass + 1)); }
bad() { printf '  FAIL %s\n' "$1"; printf '       %s\n' "$2"; fail=$((fail + 1)); }
section() { printf '\n=== %s ===\n' "$1"; }
check() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1" "expected [$2], got [$3]"; fi; }

# block <file> <literal> — the first fenced bash block containing <literal>,
# with the fence's own indent (a block inside a list item) stripped.
block() {
    awk -v want="$2" '
        /^ *```bash$/ { buf = ""; on = 1; ind = index($0, "`") - 1; next }
        on && /^ *```$/ { on = 0; if (index(buf, want)) { printf "%s", buf; exit } next }
        on { buf = buf substr($0, ind + 1) "\n" }
    ' "$1"
}

# -----------------------------------------------------------------------------
section "the markers"

# The pack's PR headings: every heading in /pre-merge's github-backend body
# templates, plus the four blocks it writes into a PR body on that backend,
# each of which must still be named in /pre-merge's text.
headings="$(awk '
    /^\*\*PR body template/ { t = 1; next }
    t && /^```markdown$/ { on = 1; next }
    on && /^```$/ { on = 0; t = 0; next }
    on && /^## / { print }
' "$PM" | LC_ALL=C sort -u)"
for h in '## Review Currency' '## Review Disposition Ledger' '## Review Notes' '## Fix Round Outcomes'; do
    check "/pre-merge still names the '$h' block" 1 "$(grep -cF -- "$h" "$PM" | awk '{print ($1 > 0)}')"
    headings="$headings
$h"
done
for h in '## PRD' '## Slices' '## Summary'; do
    check "the marker set reads '$h' from /pre-merge's templates" 1 "$(grep -cxF -- "$h" <<<"$headings")"
done

# footprint <file> — print each pack marker the file carries, one per line.
footprint() {
    # `#[0-9]+` covers every closing keyword (Closes, Fixes, Resolves) and a bare
    # reference, any of which points at the client's tracker.
    grep -oE 'reviewed-at|#[0-9]+|W-[0-9]+|loop-pass|loop-judge|review-notes:' "$1"
    while IFS= read -r h; do
        [ -n "$h" ] && grep -xF -- "$h" "$1"
    done <<<"$headings"
    true
}

printf 'Plain words.\n\nCloses #12\n\n## Review Currency\n' > "$tmp/planted"
check "the detector fires on a planted body (Closes # and a pack heading)" 2 "$(footprint "$tmp/planted" | grep -c .)"
printf 'Fix the totals.\n\nThe report summed refunds twice.\n' > "$tmp/plain"
check "the detector is silent on a plain body" "" "$(footprint "$tmp/plain")"
for k in 'Fixes #12' 'resolves #3' 'see #4'; do
    printf 'Plain words. %s\n' "$k" > "$tmp/planted"
    check "the detector fires on [$k]" 1 "$(footprint "$tmp/planted" | grep -c .)"
done

# -----------------------------------------------------------------------------
section "the stubbed gh"

mkdir -p "$tmp/bin" "$tmp/gh"
cat > "$tmp/bin/gh" <<'STUB'
#!/usr/bin/env bash
# Records every call, and the file behind every --body-file, under $GH_STUB.
printf '%s\n' "$*" >> "$GH_STUB/calls"
bodyfile=""; prev=""
for a in "$@"; do [ "$prev" = --body-file ] && bodyfile="$a"; prev="$a"; done
case "$1 $2" in
    "pr list") [ -f "$GH_STUB/url" ] && cat "$GH_STUB/url" || echo "" ;;
    "pr create")
        cp "$bodyfile" "$GH_STUB/pr-body"
        echo "Creating pull request for feat into main" >&2
        echo "https://github.com/acme/guest/pull/7" | tee "$GH_STUB/url" ;;
    "pr view") cat "$GH_STUB/pr-body" ;;
    "pr merge") cp "$bodyfile" "$GH_STUB/merge-body" ;;
    *) echo "stub gh: unexpected call: $*" >&2; exit 1 ;;
esac
STUB
chmod +x "$tmp/bin/gh"

# shellcheck disable=SC2016  # the needles are the skills' literal text
{
pm_block="$(block "$PM" 'work set "$W" pr')"
co_block="$(block "$CO" 'gh pr merge <number> --squash --delete-branch --body-file "$BODY_FILE"')"
}
[ -n "$pm_block" ] || bad "pre-merge/SKILL.md Phase 2 carries the sidecar PR block" "not found"
[ -n "$co_block" ] || bad "closeout/SKILL.md Step 3 carries the merge block" "not found"
check "the Phase 2 block carries exactly one description placeholder" 1 \
    "$(grep -c 'Nothing below adds to it\.' <<<"$pm_block")"

# mkguest <label> <init|noinit> [host] [mode] — a fresh project on its own
# remote in $P (github.com unless host is given), with a sidecar (guest unless
# mode is given) and one slice work item (W-1) unless noinit.
n=0
mkguest() {
    n=$((n + 1))
    P="$tmp/proj$n"; export GH_STUB="$tmp/gh$n"; mkdir -p "$GH_STUB"
    git init -q "$P"
    git -C "$P" commit -q --allow-empty -m "root $P"
    git -C "$P" remote add origin "https://${3:-github.com}/acme/guest$n.git"
    git -C "$P" checkout -q -b feat
    [ "$2" = noinit ] && return 0
    (cd "$P" && bash "$SC" init --name "guest$n" --mode "${4:-guest}" --write sidecar --in-tree-path none --no-migrate-archive >/dev/null 2>&1) \
        || bad "$1: init the guest sidecar" "init failed"
    printf '## Parent PRD\n\nnone\n' > "$tmp/slice.md"
    (cd "$P" && bash "$SC" work create --kind slice --body-file "$tmp/slice.md" >/dev/null 2>&1) \
        || bad "$1: create the work item" "work create failed"
    check "$1: backend stamp answers sidecar on a ${4:-guest} repo" sidecar "$(cd "$P" && bash "$SC" backend stamp)"
}

# run_pm <W value> <sidecar.sh path> <extra description line or empty> — Phase
# 2's block (the BASE_BRANCH placeholder is filled with $PM_BASE, a stacked-PR
# sibling by default; PM_BASE="" leaves it empty, as an agent does for a PR that
# targets the base) in $P with the stubbed gh; stdout in $pm_out, exit in $pm_rc.
run_pm() {
    printf 'Fix the totals.\n\nThe report summed refunds twice.\n' > "$tmp/desc"
    [ -z "$3" ] || printf '%s\n' "$3" >> "$tmp/desc"
    local b="${pm_block//<this skill\'s directory>\/references\/sidecar.sh/$2}"
    b="${b//W=\"W-<n>\"/W=\"$1\"}"
    b="${b//TITLE=\"<plain title>\"/TITLE=\"Fix the report totals\"}"
    b="${b//BASE_BRANCH=\"<sibling slice branch for a stacked PR, else empty>\"/BASE_BRANCH=\"${PM_BASE-slice-1-branch}\"}"
    b="$(awk 'index($0, "Nothing below adds to it.") { print "cat \"$DESC_SRC\" > \"$DESC_FILE\""; next } 1' <<<"$b")"
    pm_out="$(cd "$P" && DESC_SRC="$tmp/desc" PATH="$tmp/bin:$PATH" bash -c "$b" 2>"$tmp/stderr")"; pm_rc=$?
}

# run_chain <label> <W value> <extra description line or empty> — a fresh guest
# project, then Phase 2's block and Step 3's merge with the stubbed gh.
run_chain() {
    mkguest "$1" init
    run_pm "$2" "$SC" "$3"
    local c="${co_block//<number>/7}"
    (cd "$P" && PATH="$tmp/bin:$PATH" bash -c "$c" >/dev/null 2>>"$tmp/stderr"); co_rc=$?
}

# -----------------------------------------------------------------------------
section "a guest PR, opened and merged, carries no pack text"

run_chain "plain" W-1 ""
check "Phase 2's block exits 0" 0 "$pm_rc"
check "Phase 2's block prints the PR URL" "https://github.com/acme/guest/pull/7" "$pm_out"
check "Phase 2's block keeps a stacked-PR BASE_BRANCH override as --base" 1 "$(grep -c -- '^pr create --base slice-1-branch ' "$GH_STUB/calls")"
check "Step 3's merge block exits 0" 0 "$co_rc"
check "the work item's pr field holds the PR URL" "https://github.com/acme/guest/pull/7" \
    "$(cd "$P" && bash "$SC" work view W-1 --json | jq -r .pr)"
check "the work item's branch field holds the branch the PR was opened from" feat \
    "$(cd "$P" && bash "$SC" work view W-1 --json | jq -r .branch)"
check "the PR body carries no pack marker" "" "$(footprint "$GH_STUB/pr-body")"
check "the squash body carries no pack marker" "" "$(footprint "$GH_STUB/merge-body")"
check "the squash body is the PR's own description" "$(cat "$GH_STUB/pr-body")" "$(cat "$GH_STUB/merge-body")"
grep -E '^pr (create|merge)' "$GH_STUB/calls" > "$tmp/args"
check "no argument to gh pr create or merge carries a pack marker" "" "$(footprint "$tmp/args")"
check "nothing edits the PR body" 0 "$(grep -c '^pr edit' "$GH_STUB/calls")"
check "the project tree is untouched" "" "$(git -C "$P" status --porcelain)"

# A re-run against the PR that now exists records it again and leaves its body alone.
cp "$GH_STUB/pr-body" "$tmp/before"
b="${pm_block//<this skill\'s directory>\/references\/sidecar.sh/$SC}"
b="${b//W=\"W-<n>\"/W=\"W-1\"}"
b="${b//BASE_BRANCH=\"<sibling slice branch for a stacked PR, else empty>\"/BASE_BRANCH=\"\"}"
(cd "$P" && PATH="$tmp/bin:$PATH" bash -c "$b" >/dev/null 2>&1)
check "a re-run creates no second PR" 1 "$(grep -c '^pr create' "$GH_STUB/calls")"
check "a re-run leaves the existing PR body as it was" "$(cat "$tmp/before")" "$(cat "$GH_STUB/pr-body")"

# The placeholder left empty is the common run: the block must ask base-ref for
# the base, and stop when base-ref refuses.
mkguest "empty base" init
git -C "$P" branch develop
# origin/develop resolves, so base-ref (origin/develop) and base-ref --name
# (develop) print different things, and a block calling the wrong form fails
# the --base check below (#605).
git -C "$P" update-ref refs/remotes/origin/develop develop
(cd "$P" && bash "$SC" config set base_ref develop >/dev/null 2>&1) || bad "empty base: declare base_ref" "config set failed"
PM_BASE="" run_pm W-1 "$SC" ""
check "an empty BASE_BRANCH placeholder exits 0" 0 "$pm_rc"
check "an empty BASE_BRANCH placeholder takes the declared base as --base" 1 "$(grep -c -- '^pr create --base develop ' "$GH_STUB/calls")"

cat > "$tmp/no-base-ref-sc.sh" <<NOBASE
#!/usr/bin/env bash
[ "\$1" = base-ref ] && { echo "base-ref refused" >&2; exit 1; }
exec bash "$SC" "\$@"
NOBASE
mkguest "empty base, refused" init
PM_BASE="" run_pm W-1 "$tmp/no-base-ref-sc.sh" ""
check "an empty BASE_BRANCH with base-ref refusing exits nonzero" 1 "$pm_rc"
check "…and opens no PR" 0 "$(grep -hs '^pr create' "$GH_STUB/calls" | grep -c .)"
check "…and says base-ref failed" 1 "$(grep -c 'base-ref failed' "$tmp/stderr")"

# -----------------------------------------------------------------------------
section "no work item: the PR opens, is recorded nowhere, and carries no pack text"

run_chain "none" "" ""
check "with no work item, Phase 2's block exits 0" 0 "$pm_rc"
check "with no work item, it says the PR is recorded nowhere" 1 "$(grep -c 'recorded nowhere' "$tmp/stderr")"
check "with no work item, W-1's pr field stays empty" "" "$(cd "$P" && bash "$SC" work view W-1 --json | jq -r '.pr // empty')"
check "with no work item, the PR body carries no pack marker" "" "$(footprint "$GH_STUB/pr-body")"
check "with no work item, the squash body carries no pack marker" "" "$(footprint "$GH_STUB/merge-body")"

# A work item that does not exist: the branch write fails, and a history field
# must never block opening the PR.
run_chain "missing item" W-99 ""
# The block still stops at the pr write (it exits 1 there by design), so what
# this pins is that the branch write's failure is not what stops it.
check "with a work item that does not exist, it says the branch is not recorded" 1 "$(grep -c 'branch feat is not recorded on W-99' "$tmp/stderr")"
check "with a work item that does not exist, the PR is still created" 1 "$(grep -c '^pr create' "$GH_STUB/calls")"
check "with a work item that does not exist, it runs on to the pr write" 1 "$(grep -c 'PR opened, but .* is not recorded on W-99' "$tmp/stderr")"

# -----------------------------------------------------------------------------
section "the backend decides: github skips the block, a refusal stops it"

mkguest "github" noinit
check "with no sidecar, backend stamp answers github" github "$(cd "$P" && bash "$SC" backend stamp)"
run_pm W-1 "$SC" ""
check "on github, Phase 2's sidecar block exits 0" 0 "$pm_rc"
check "on github, it calls no gh at all" 0 "$(grep -hs . "$GH_STUB/calls" | grep -c .)"

# A sidecar.sh whose backend verb refuses (nonzero, nothing printed), the way a
# corrupt sidecar.json makes the real one refuse.
cat > "$tmp/refusing-sc.sh" <<REFUSE
#!/usr/bin/env bash
[ "\$1" = backend ] && { echo "backend refused" >&2; exit 1; }
exec bash "$SC" "\$@"
REFUSE
mkguest "refusing" init
run_pm W-1 "$tmp/refusing-sc.sh" ""
check "on a refused backend, Phase 2's block exits nonzero" 1 "$pm_rc"
check "on a refused backend, it calls no gh at all" 0 "$(grep -hs . "$GH_STUB/calls" | grep -c .)"
check "on a refused backend, it says it is not guessing" 1 "$(grep -c 'not guessing' "$tmp/stderr")"

# -----------------------------------------------------------------------------
section "a forge gh cannot reach: the PR text is printed and saved, never sent (#582)"

# shellcheck disable=SC2016  # the needle is the skill's literal text
url_block="$(block "$PM" 'PR_URL="<the URL the human gave>"')"
[ -n "$url_block" ] || bad "pre-merge/SKILL.md Phase 2 carries the URL-recording block" "not found"
run_url() {  # <W value> <URL> — the URL block in $P; exit in $url_rc
    local b="${url_block//<this skill\'s directory>\/references\/sidecar.sh/$SC}"
    b="${b//W=\"W-<n>\"/W=\"$1\"}"
    b="${b//PR_URL=\"<the URL the human gave>\"/PR_URL=\"$2\"}"
    (cd "$P" && PATH="$tmp/bin:$PATH" bash -c "$b" >/dev/null 2>"$tmp/stderr"); url_rc=$?
}
paste_file() { find "$(cd "$P" && bash "$SC" resolve)/prs" -name '*.md' 2>/dev/null | head -n 1; }

for mode in guest owned; do
    mkguest "gitlab $mode" init gitlab.com "$mode"
    check "gitlab $mode: forge.kind reads gitlab" gitlab "$(cd "$P" && bash "$SC" config get forge.kind)"
    run_pm W-1 "$SC" ""
    check "gitlab $mode: Phase 2's block exits 0" 0 "$pm_rc"
    check "gitlab $mode: it calls no gh at all" 0 "$(grep -hs . "$GH_STUB/calls" | grep -c .)"
    check "gitlab $mode: it prints the title" 1 "$(grep -cxF 'Fix the report totals' <<<"$pm_out")"
    check "gitlab $mode: it prints the description" 1 "$(grep -cxF 'The report summed refunds twice.' <<<"$pm_out")"
    pf="$(paste_file)"
    check "gitlab $mode: the text is saved under the sidecar's prs/" 1 "$([ -f "$pf" ] && echo 1 || echo 0)"
    case "$pf" in */prs/feat.md) ok "gitlab $mode: the saved file is named for the branch" ;; *) bad "gitlab $mode: the saved file is named for the branch" "got [$pf]" ;; esac
    check "gitlab $mode: the saved text is committed to the sidecar" "" "$(git -C "$(dirname "$(dirname "$pf")")" status --porcelain 2>&1)"
    check "gitlab $mode: the printed text carries no pack marker" "" "$(printf '%s\n' "$pm_out" | sed 1d > "$tmp/printed"; footprint "$tmp/printed")"
    check "gitlab $mode: the saved text carries no pack marker" "" "$(footprint "$pf")"
    check "gitlab $mode: the project tree is untouched" "" "$(git -C "$P" status --porcelain)"
    run_url W-1 "https://gitlab.com/acme/guest$n/-/merge_requests/3"
    check "gitlab $mode: the URL block exits 0" 0 "$url_rc"
    check "gitlab $mode: the work item's pr field holds the URL" "https://gitlab.com/acme/guest$n/-/merge_requests/3" \
        "$(cd "$P" && bash "$SC" work view W-1 --json | jq -r .pr)"
done
run_url "" "https://gitlab.com/acme/x/-/merge_requests/4"
check "with no work item, the URL block exits 0" 0 "$url_rc"
check "with no work item, it says the URL is recorded nowhere" 1 "$(grep -c 'recorded nowhere' "$tmp/stderr")"
run_url W-1 "not yet"
check "an answer that is not a URL is refused" 1 "$url_rc"
check "…and leaves the recorded URL as it was" "https://gitlab.com/acme/guest$n/-/merge_requests/3" \
    "$(cd "$P" && bash "$SC" work view W-1 --json | jq -r .pr)"
check "the URL block calls no gh at all" 0 "$(grep -hs . "$GH_STUB/calls" | grep -c .)"

for m in 'Closes #12' 'Implements W-1' '## Review Notes'; do
    mkguest "gitlab planted [$m]" init gitlab.com
    run_pm W-1 "$SC" "$m"
    check "gitlab planted [$m]: the saved text's footprint is non-empty" 1 "$(footprint "$(paste_file)" | grep -c . | awk '{print ($1 > 0)}')"
done

# -----------------------------------------------------------------------------
section "Phase 1's lineage block reads the boundary maps from the work items"

# shellcheck disable=SC2016  # the needle is the skill's literal text
lin_block="$(block "$PM" 'lineage aborted: cannot read $W')"
[ -n "$lin_block" ] || bad "pre-merge/SKILL.md Phase 1 carries the sidecar lineage block" "not found"
case "$lin_block" in *'gh '*) bad "the lineage block calls no gh" "found gh" ;; *) ok "the lineage block calls no gh" ;; esac
mkguest "lineage" noinit
(cd "$P" && bash "$SC" init --name "guest$n" --mode guest --write sidecar --in-tree-path none --no-migrate-archive >/dev/null 2>&1) \
    || bad "lineage: init the guest sidecar" "init failed"
printf '## Problem\n\nx\n' > "$tmp/lprd.md"
printf '## Boundary Map\n\n### Produces\n\n- the %s thing\n' one > "$tmp/ls1.md"
printf '## Boundary Map\n\n### Produces\n\n- the %s thing\n' two > "$tmp/ls2.md"
(cd "$P" && bash "$SC" work create --kind prd --body-file "$tmp/lprd.md" >/dev/null)                    # W-1
(cd "$P" && bash "$SC" work create --kind slice --parent W-1 --body-file "$tmp/ls1.md" >/dev/null)     # W-2
(cd "$P" && bash "$SC" work create --kind slice --parent W-1 --body-file "$tmp/ls2.md" >/dev/null)     # W-3
lin_shells="bash"
command -v zsh >/dev/null 2>&1 && lin_shells="bash zsh"
for sh in $lin_shells; do
    for w in W-2 W-1; do
        b="${lin_block//<this skill\'s directory>\/references\/sidecar.sh/$SC}"
        b="${b//W=\"W-<n>\"/W=\"$w\"}"
        out="$(cd "$P" && "$sh" -c "$b" 2>/dev/null)"; rc=$?
        check "lineage from $w ($sh) exits 0" 0 "$rc"
        check "lineage from $w ($sh) prints the PRD and both slices" "W-1 W-2 W-3" \
            "$(printf '%s\n' "$out" | sed -n 's/^# \(W-[0-9]*\) .*/\1/p' | tr '\n' ' ' | sed 's/ $//')"
        check "lineage from $w ($sh) prints both boundary maps" 2 "$(grep -c '^- the .* thing$' <<<"$out")"
    done
done
b="${lin_block//<this skill\'s directory>\/references\/sidecar.sh/$tmp\/refusing-sc.sh}"
b="${b//W=\"W-<n>\"/W=\"W-2\"}"
(cd "$P" && bash -c "$b" >/dev/null 2>&1); rc=$?
check "lineage on a refused backend exits nonzero" 1 "$rc"

# -----------------------------------------------------------------------------
section "/lfg asks the backend before either path writes (#584)"

# /lfg has no sidecar arm for any write, so its gate at the top of § Process
# must stop both paths on a sidecar answer or a refusal, before any gh call.
# shellcheck disable=SC2016  # the needle is the skill's literal text
lfg_block="$(block "$LFG" 'slices="$(bash "$SC" backend slices)"')"
[ -n "$lfg_block" ] || bad "lfg/SKILL.md § Process carries the backend gate" "not found"
lfg_gate_line="$(grep -n '^### Before anything: the backend$' "$LFG" | cut -d: -f1)"
lfg_size_line="$(grep -n '^### 0\. Auto-size$' "$LFG" | cut -d: -f1)"
check "the backend gate comes before Step 0 auto-sizes" 1 \
    "$([ -n "$lfg_gate_line" ] && [ -n "$lfg_size_line" ] && [ "$lfg_gate_line" -lt "$lfg_size_line" ] && echo 1 || echo 0)"
run_lfg() {  # <sidecar.sh path> — the gate in $P; exit in $lfg_rc
    local b="${lfg_block//<this skill\'s directory>\/references\/sidecar.sh/$1}"
    (cd "$P" && PATH="$tmp/bin:$PATH" bash -c "$b" >/dev/null 2>"$tmp/stderr"); lfg_rc=$?
}
mkguest "lfg guest" init
run_lfg "$SC"
check "lfg on a guest sidecar refuses" 1 "$lfg_rc"
check "lfg on a guest sidecar names the reason" 1 "$(grep -c 'backend is the sidecar' "$tmp/stderr")"
check "lfg on a guest sidecar sends the user to /execute" 1 "$(grep -c '/execute' "$tmp/stderr")"
check "lfg on a guest sidecar calls no gh at all" 0 "$(grep -hs . "$GH_STUB/calls" | grep -c .)"
mkguest "lfg owned github" noinit
(cd "$P" && bash "$SC" init --name "guest$n" --mode owned --write sidecar --in-tree-path none --no-migrate-archive >/dev/null 2>&1) \
    || bad "lfg owned github: init the owned sidecar" "init failed"
run_lfg "$SC"
check "lfg on an owned GitHub sidecar proceeds" 0 "$lfg_rc"
mkguest "lfg no sidecar" noinit
run_lfg "$SC"
check "lfg with no sidecar proceeds" 0 "$lfg_rc"
mkguest "lfg refusing" init
run_lfg "$tmp/refusing-sc.sh"
check "lfg on a refused backend stops" 1 "$lfg_rc"
check "lfg on a refused backend says it is not guessing" 1 "$(grep -c 'not guessing' "$tmp/stderr")"
check "lfg on a refused backend calls no gh at all" 0 "$(grep -hs . "$GH_STUB/calls" | grep -c .)"
mkguest "lfg owned gitlab" init gitlab.com owned
run_lfg "$SC"
check "lfg on an owned GitLab sidecar refuses (forge.kind is not github)" 1 "$lfg_rc"
check "lfg on an owned GitLab sidecar names the reason" 1 "$(grep -c 'backend is the sidecar' "$tmp/stderr")"

# -----------------------------------------------------------------------------
section "fixrun: a fix run is recorded in the sidecar, not in the commit (#585)"

mkguest "fixrun" init
s1="$(git -C "$P" rev-parse HEAD)"
(cd "$P" && bash "$SC" fixrun record feat 20261104T120000Z "$s1" >/dev/null 2>"$tmp/stderr"); rc=$?
check "fixrun record exits 0" 0 "$rc"
(cd "$P" && bash "$SC" fixrun record feat 20261104T120000Z "$s1" --thread "https://github.com/acme/guest/pull/7#discussion_r1" >/dev/null 2>&1)
check "fixrun list prints sha, run, and thread (or -) per record" \
    "$s1 20261104T120000Z -
$s1 20261104T120000Z https://github.com/acme/guest/pull/7#discussion_r1" \
    "$(cd "$P" && bash "$SC" fixrun list feat)"
check "fixrun list on a branch with no record prints nothing and exits 0" "|0" \
    "$(cd "$P" && out="$(bash "$SC" fixrun list other)"; printf '%s|%s' "$out" "$?")"
check "fixrun record commits inside the sidecar" "" "$(git -C "$(cd "$P" && bash "$SC" resolve)" status --porcelain)"
check "fixrun record leaves the project tree untouched" "" "$(git -C "$P" status --porcelain)"
for bad_args in "feat 20261104T120000Z abc123" "feat 2026-11-04 $s1" "feat 20261104T120000Z $s1 --thread x\ y"; do
    (cd "$P" && eval "bash \"\$SC\" fixrun record $bad_args" >/dev/null 2>&1); rc=$?
    check "fixrun record refuses [$bad_args]" 1 "$([ "$rc" -ne 0 ] && echo 1 || echo 0)"
done
check "a refused record adds nothing" 2 "$(cd "$P" && bash "$SC" fixrun list feat | grep -c .)"
fr_file="$(cd "$P" && bash "$SC" resolve)/fix-runs/feat.jsonl"
printf 'not json\n{"branch":"other","run":"20261104T120000Z","sha":"%s"}\n' "$s1" >> "$fr_file"
check "fixrun list skips a line that does not parse and one naming another branch" 2 \
    "$(cd "$P" && bash "$SC" fixrun list feat | grep -c .)"
git -C "$P" commit -q --allow-empty -m "Guard the empty list"
s2="$(git -C "$P" rev-parse HEAD)"
(cd "$P" && bash "$SC" fixrun record feat 20261104T130000Z "$s2" >/dev/null 2>&1)
check "fixrun list --range keeps only records whose commit is in the range" "$s2 20261104T130000Z -" \
    "$(cd "$P" && bash "$SC" fixrun list feat --range "$s1..HEAD")"
check "fixrun list --range on a range git cannot read exits nonzero" 1 \
    "$(cd "$P" && if bash "$SC" fixrun list feat --range "nosuchref..HEAD" >/dev/null 2>&1; then echo 0; else echo 1; fi)"
decoy="$tmp/decoy-gitdir"
git init -q "$decoy"
check "fixrun list --range ignores an inherited GIT_DIR pointing at another repo" "$s2 20261104T130000Z -" \
    "$(cd "$P" && GIT_DIR="$decoy/.git" bash "$SC" fixrun list feat --range "$s1..HEAD")"

# -----------------------------------------------------------------------------
section "footprint: a guest branch's commit messages carry no pack text (#585)"

# commit_msg <subject> [body] — one empty commit on $P's feat branch.
commit_msg() { git -C "$P" commit -q --allow-empty -m "$1" ${2:+-m "$2"}; }
mkguest "commit footprint" init
fp_base="$(git -C "$P" rev-parse HEAD)"
commit_msg "Fix the report totals" "The report summed refunds twice, so each refund is now counted once."
commit_msg "Keep src/execute.ts and the Q-1 form apart" "Paths like lib/tdd and words like re-execute are ordinary text."
fp_out="$(cd "$P" && bash "$SC" footprint "$fp_base..HEAD" 2>&1)"; fp_rc=$?
check "footprint is silent on plain commit messages" "" "$fp_out"
check "footprint exits 0 on plain commit messages" 0 "$fp_rc"
for m in 'Fix-Findings-Run: 20261104T120000Z' 'Review-Thread: https://github.com/acme/guest/pull/7#discussion_r1' \
         'Implements W-12' 'Ran /fix-findings on it' 'Follows /execute Step 3'; do
    mkguest "commit footprint [$m]" init
    fp_base="$(git -C "$P" rev-parse HEAD)"
    commit_msg "Fix the report totals" "$m"
    fp_out="$(cd "$P" && bash "$SC" footprint "$fp_base..HEAD" 2>/dev/null)"; fp_rc=$?
    check "footprint names the commit carrying [$m]" 1 "$(grep -c "^$(git -C "$P" rev-parse --short HEAD) " <<<"$fp_out")"
    check "footprint exits 1 on [$m]" 1 "$fp_rc"
done
for s in 'fixup! Fix the report totals' 'squash! Fix the report totals' 'amend! Fix the report totals'; do
    mkguest "commit footprint [$s]" init
    fp_base="$(git -C "$P" rev-parse HEAD)"
    commit_msg "$s"
    (cd "$P" && bash "$SC" footprint "$fp_base..HEAD" >/dev/null 2>&1); fp_rc=$?
    check "footprint exits 1 on a [${s%% *}] subject" 1 "$fp_rc"
done
# A client's own text collides with the matcher; --accept, naming the SHA, is the way past.
for m in 'Add a /help page to the dashboard' 'Route GET /research/:id to the new handler' \
         'Accept W-9 uploads in the vendor form' 'Bump node to v20 (see /qa)'; do
    mkguest "commit footprint accept [$m]" init
    fp_base="$(git -C "$P" rev-parse HEAD)"
    commit_msg "$m"
    other="$(git -C "$P" rev-parse --short HEAD)"
    commit_msg "Fix the report totals" "Implements W-12"
    flagged="$(git -C "$P" rev-parse --short HEAD)"
    fp_out="$(cd "$P" && bash "$SC" footprint "$fp_base..HEAD" 2>/dev/null)"; fp_rc=$?
    check "footprint flags the collision without --accept [$m]" 1 "$(grep -c "^$other " <<<"$fp_out")"
    fp_out="$(cd "$P" && bash "$SC" footprint "$fp_base..HEAD" --accept "$other" 2>/dev/null)"; fp_rc=$?
    check "--accept skips the false match [$m]" 0 "$(grep -c "^$other " <<<"$fp_out")"
    check "--accept still names a different commit's marker [$m]" 1 "$(grep -c "^$flagged " <<<"$fp_out")"
    check "--accept leaves exit 1 while a marker remains [$m]" 1 "$fp_rc"
    (cd "$P" && bash "$SC" footprint "$fp_base..HEAD" --accept "$other $flagged" >/dev/null 2>&1); fp_rc=$?
    check "--accept naming every flagged commit exits 0 [$m]" 0 "$fp_rc"
done
(cd "$P" && bash "$SC" footprint "$fp_base..HEAD" --accept "not-a-sha" >/dev/null 2>&1); fp_rc=$?
check "--accept refuses a value that is not short SHAs" 2 "$fp_rc"
(cd "$P" && bash "$SC" footprint "nosuchref..HEAD" >/dev/null 2>&1); fp_rc=$?
check "footprint on a range git cannot read exits 2, not 0" 2 "$fp_rc"

# /fix-findings' controller record block, on a guest branch whose fix commit
# was written to Step 1's sidecar rule: the run lands in the sidecar, the
# branch's commits stay clean, and the github arm records nothing.
# shellcheck disable=SC2016  # the needle is the skill's literal text
ff_block="$(block "$FF" 'fixrun record "$(git branch --show-current)" "$RUN"')"
[ -n "$ff_block" ] || bad "fix-findings/SKILL.md Step 1 carries the fix-run record block" "not found"
run_ff() {  # <sidecar.sh path> <sha> <thread> [work item] — the record block in $P; exit in $ff_rc
    local b="${ff_block//<this skill\'s directory>\/references\/sidecar.sh/$1}"
    b="${b//RUN=\"<the run id Step 0 fixed>\"/RUN=\"20261104T140000Z\"}"
    b="${b//FIX_SHA=\"<the SHA the fixer reported>\"/FIX_SHA=\"$2\"}"
    b="${b//THREAD=\"<the teammate review thread\'s URL, or empty for a \/pre-merge finding>\"/THREAD=\"$3\"}"
    b="${b//W=\"<the slice\'s W-<n> from § Inputs, or empty when there is none>\"/W=\"${4:-}\"}"
    (cd "$P" && bash -c "$b" >/dev/null 2>"$tmp/stderr"); ff_rc=$?
}
# last_fixrun <jq filter> — the filter's output on the newest record line in $P's sidecar.
last_fixrun() { tail -n 1 "$(cd "$P" && bash "$SC" resolve)/fix-runs/feat.jsonl" | jq -r "$1"; }
mkguest "fix-findings record" init
fp_base="$(git -C "$P" rev-parse HEAD)"
commit_msg "Guard the empty refund list" "An empty list made the total NaN; it now sums to zero."
run_ff "$SC" "$(git -C "$P" rev-parse --short HEAD)" "https://github.com/acme/guest/pull/7#discussion_r1"
check "the record block exits 0 on a guest branch" 0 "$ff_rc"
check "the fix run is in the sidecar, with its thread, under the full SHA" \
    "$(git -C "$P" rev-parse HEAD) 20261104T140000Z https://github.com/acme/guest/pull/7#discussion_r1" \
    "$(cd "$P" && bash "$SC" fixrun list feat)"
check "the guest branch's commit messages carry no pack text" "" "$(cd "$P" && bash "$SC" footprint "$fp_base..HEAD")"
check "the project tree is untouched by the record" "" "$(git -C "$P" status --porcelain)"
check "with no work item the record names none" false "$(last_fixrun 'has("work")')"
run_ff "$SC" "$(git -C "$P" rev-parse HEAD)" "" W-1
check "the record block exits 0 with a work item" 0 "$ff_rc"
check "the record names the work item the fix belongs to" W-1 "$(last_fixrun '.work')"
check "fixrun list prints the same three fields for a record that names a work item" \
    "$(git -C "$P" rev-parse HEAD) 20261104T140000Z -" \
    "$(cd "$P" && bash "$SC" fixrun list feat | tail -n 1)"
run_ff "$SC" "$(git -C "$P" rev-parse HEAD)" "" W-99
check "the record block stops on a work item that does not exist" 1 "$ff_rc"
check "a refused work item adds no record" 2 "$(cd "$P" && bash "$SC" fixrun list feat | grep -c .)"
run_ff "$SC" "notasha" ""
check "the record block refuses a SHA that is not a commit" 1 "$ff_rc"
run_ff "$tmp/refusing-sc.sh" "$(git -C "$P" rev-parse HEAD)" ""
check "the record block stops on a refused backend" 1 "$ff_rc"
mkguest "fix-findings record, github" noinit
run_ff "$SC" "$(git -C "$P" rev-parse HEAD)" ""
check "on github the record block exits 0" 0 "$ff_rc"
check "on github it writes no sidecar" 1 "$(cd "$P" && if bash "$SC" resolve >/dev/null 2>&1; then echo 0; else echo 1; fi)"

# /pre-merge Phase 2's sidecar block runs footprint before it opens a PR or
# prints the text for one, on both arms.
for host in github.com gitlab.com; do
    mkguest "phase 2, planted commit ($host)" init "$host"
    commit_msg "Fix the report totals" "Implements W-1"
    run_pm W-1 "$SC" ""
    check "phase 2 ($host): a commit carrying W-1 stops the block" 1 "$pm_rc"
    check "phase 2 ($host): …before any gh call" 0 "$(grep -hs . "$GH_STUB/calls" | grep -c .)"
    check "phase 2 ($host): …and prints no PR text" "" "$pm_out"
    check "phase 2 ($host): …and names the commit" 1 "$(grep -c "^$(git -C "$P" rev-parse --short HEAD) a W- work item id" "$tmp/stderr")"
done
mkguest "phase 2, plain commit" init
commit_msg "Fix the report totals" "The report summed refunds twice."
run_pm W-1 "$SC" ""
check "phase 2: a branch of plain commits opens its PR" 0 "$pm_rc"

# Commits that land after /pre-merge Phase 2 (#585 C4): /compound's in-PR commit
# takes a plain subject on the sidecar backend, and /closeout scans the whole
# range again before it merges.
CMP="$repo_root/compound/SKILL.md"
# shellcheck disable=SC2016  # the needles are the skills' literal text
{
cmp_block="$(block "$CMP" 'git commit -m "$SUBJECT"')"
cof_block="$(block "$CO" 'footprint "$FP_RANGE"')"
}
[ -n "$cmp_block" ] || bad "compound/SKILL.md in-PR path carries the subject block" "not found"
[ -n "$cof_block" ] || bad "closeout/SKILL.md carries the pre-merge footprint block" "not found"
run_late() {  # <block> — run in $P with the skill's sidecar.sh; exit in $late_rc
    local b="${1//<this skill\'s directory>\/references\/sidecar.sh/$SC}"
    b="${b//git commit -m/git commit -q --allow-empty -m}"
    b="${b//git push/true}"
    b="$(grep -v '^git add ' <<<"$b")"
    (cd "$P" && bash -c "$b" >/dev/null 2>"$tmp/late-err"); late_rc=$?
}
mkguest "compound subject, sidecar" init
run_late "$cmp_block"
check "compound: the sidecar arm commits" 0 "$late_rc"
check "compound: the sidecar arm's subject carries no 'docs: compound' prefix" 0 "$(git -C "$P" log -1 --format=%s | grep -c 'docs: compound')"
mkguest "compound subject, github" noinit
run_late "$cmp_block"
check "compound: the github arm keeps the 'docs: compound' subject" 1 "$(git -C "$P" log -1 --format=%s | grep -c '^docs: compound')"
run_late "${cmp_block//backend stamp/backend nosuchverb}"
check "compound: an unknown backend answer aborts" 1 "$late_rc"
mkguest "closeout rescan, plain" init
commit_msg "Fix the report totals" "The report summed refunds twice."
run_late "$cof_block"
check "closeout rescan: plain commits pass" 0 "$late_rc"
commit_msg "Capture the refund lesson" "Follows /compound Phase 5"
run_late "$cof_block"
check "closeout rescan: a late commit carrying a skill name stops the merge" 1 "$late_rc"
mkguest "closeout rescan, github" noinit
commit_msg "docs: compound — a lesson" "Implements W-1"
run_late "$cof_block"
check "closeout rescan: the github backend is not scanned" 0 "$late_rc"
run_late "${cof_block//backend stamp/backend nosuchverb}"
check "closeout rescan: an unknown backend answer aborts" 1 "$late_rc"

# The skill names footprint looks for are the pack's own: every directory here
# with a SKILL.md. A skill added without its name in the list fails here.
pack_skills="$(for d in "$repo_root"/*/SKILL.md; do basename "$(dirname "$d")"; done | LC_ALL=C sort)"
listed_skills="$(sed -n 's/^PACK_SKILLS="\(.*\)"$/\1/p' "$SC" | tr ' ' '\n' | LC_ALL=C sort)"
check "sidecar.sh's PACK_SKILLS lists every skill in the pack" "$pack_skills" "$listed_skills"

# -----------------------------------------------------------------------------
section "mutation: a marker planted in the description turns the check red"

for m in 'Closes #12' 'Fixes #12' 'see #4' 'Implements W-1' '<!-- reviewed-at: 0123456789abcdef0123456789abcdef01234567 -->' '## Review Notes'; do
    run_chain "planted [$m]" W-1 "$m"
    check "planted [$m]: the PR body's footprint is non-empty" 1 "$(footprint "$GH_STUB/pr-body" | grep -c . | awk '{print ($1 > 0)}')"
    check "planted [$m]: the squash body's footprint is non-empty" 1 "$(footprint "$GH_STUB/merge-body" | grep -c . | awk '{print ($1 > 0)}')"
done

printf '\n---\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
