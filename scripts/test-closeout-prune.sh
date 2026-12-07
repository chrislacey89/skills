#!/usr/bin/env bash
# test-closeout-prune.sh — /closeout finishes honestly: the prune block, the
# open-items read, and the project-directory check (#809).
#
# THE DRIFT CLASS. /closeout Step 6 used to end on `git branch -d <branch>`.
# After a squash or rebase merge git does not count the branch as merged, so
# that command refuses every time, and the pack's own guard refuses the forced
# form (git-guardrails-claude-code/scripts/block-dangerous-git.sh, the `-D`
# arm). The step's only completing command was one the guard would not let
# through, so the step could not finish. Nothing executed it, so nothing said
# so.
#
# The replacement deletes the ref with `git update-ref -d`, and is honest only
# because of the proof in front of it: the PR's state is MERGED and the local
# tip is the commit the PR carried. This suite extracts Step 6's block from the
# real closeout/SKILL.md and RUNS it, under bash and under zsh (the shell an
# agent runs it in on macOS), in a scratch repo, after the real guard has
# allowed it. Both arms are run: the proof holds and the ref goes; the proof
# fails and every ref stays. `gh` is a stub that answers the two reads the block
# makes and fails on anything else.
#
# The suite also runs Step 1's open-items read against a stubbed `gh` and a
# planted PR body, Step 2's stacked-base check against a stubbed PR base and
# base-branch PR list (#381 declined retargeting; the check only stops), the
# size read Step 1 shares with /pre-merge Phase 4 (docs/state-backend.md: an
# accepted size Concern stays accepted while the branch's changed-line count is
# at or below the accepted count, and a larger count asks again) on both
# backends, the record that read parses (its counts are padded, so a re-accept
# at a smaller count does not shorten the PR body /pre-merge's never-shorter
# guard compares), and Step 5's project-directory check against planted paths.
# And it pins the prose that has no command to run: the single question, the
# sentence that a menu pick is not the go-ahead, the git documentation the
# prune block rests on, and the stop message.
#
# Fixtures are built after unsetting the inherited git environment, with a
# private global config (scratch-git-repos-inherit-the-hook-git-dir-2026-09-17.md,
# and scripts/test-fixture-git-isolation.sh, which checks it). Every git command
# runs inside the scratch directory made with mktemp, never in this repository.

set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
repo_root="$(cd "$(dirname "$0")/.." && pwd -P)"
CO="$repo_root/closeout/SKILL.md"
GUARD="$repo_root/git-guardrails-claude-code/scripts/block-dangerous-git.sh"
for f in "$CO" "$GUARD"; do [ -f "$f" ] || { printf 'FATAL %s is missing\n' "$f"; exit 1; }; done
command -v jq >/dev/null 2>&1 || { printf 'FATAL jq is required (the guard reads its payload with it)\n'; exit 1; }

tmp="$(mktemp -d)"
tmp="$(cd "$tmp" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT

export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL="$tmp/gitconfig"
git config --file "$GIT_CONFIG_GLOBAL" user.name "Closeout Tester"
git config --file "$GIT_CONFIG_GLOBAL" user.email "tester@example.com"
git config --file "$GIT_CONFIG_GLOBAL" init.defaultBranch main

pass=0
fail=0
ok()  { printf '  ok   %s\n' "$1"; pass=$((pass + 1)); }
bad() { printf '  FAIL %s\n' "$1"; printf '       %s\n' "$2"; fail=$((fail + 1)); }
section() { printf '\n=== %s ===\n' "$1"; }
check() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1" "expected [$2], got [$3]"; fi; }
has() { if grep -qF -- "$3" <<<"$2"; then ok "$1"; else bad "$1" "[$3] not found in: $2"; fi; }
has_re() { if grep -Eqi -- "$3" <<<"$2"; then ok "$1"; else bad "$1" "[$3] not matched in: $2"; fi; }
hasnt() { if grep -qF -- "$3" <<<"$2"; then bad "$1" "[$3] found in: $2"; else ok "$1"; fi; }

# block <file> <literal> — the first fenced bash block containing <literal>.
block() {
    awk -v want="$2" '
        /^ *```bash$/ { buf = ""; on = 1; ind = index($0, "`") - 1; next }
        on && /^ *```$/ { on = 0; if (index(buf, want)) { printf "%s", buf; exit } next }
        on { buf = buf substr($0, ind + 1) "\n" }
    ' "$1"
}

finish() { printf '\n---\n%d passed, %d failed\n' "$pass" "$fail"; [ "$fail" -eq 0 ]; exit $?; }

# -----------------------------------------------------------------------------
section "the blocks are in closeout/SKILL.md"

# shellcheck disable=SC2016  # the needles are the skill's literal text
prune_block="$(block "$CO" 'git update-ref -d')"
# shellcheck disable=SC2016
open_block="$(block "$CO" 'unticked checklist lines')"
# shellcheck disable=SC2016
projdir_block="$(block "$CO" '<worktree-path>" && pwd -P')"
for pair in "Step 6 prune:$prune_block" "Step 1 open-items:$open_block" "Step 5 project-directory:$projdir_block"; do
    if [ -n "${pair#*:}" ]; then ok "${pair%%:*} block found"; else bad "${pair%%:*} block found" "not found in closeout/SKILL.md"; fi
done
if [ -z "$prune_block" ] || [ -z "$open_block" ] || [ -z "$projdir_block" ]; then finish; fi

# -----------------------------------------------------------------------------
section "no fenced block in closeout/SKILL.md uses the forced branch delete"

# The guard refuses `git branch -D`; a block that carried it could never run.
forced="$(awk '/^ *```bash$/ { on = 1; next } on && /^ *```$/ { on = 0; next } on' "$CO" | grep -E 'git branch (-D|.*--force)' || true)"
check "no bash block carries the forced delete" "" "$forced"

# -----------------------------------------------------------------------------
section "the stub gh and the guard"

# The stub answers the two reads the prune block makes, the body read Step 1
# makes, and fails on anything else: none of these blocks edits, comments on,
# or merges anything on the forge.
mkdir -p "$tmp/bin"
cat > "$tmp/bin/gh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$GH_CALLS"
case "$*" in
    "pr view 7 --json state -q .state")
        [ "${GH_FAIL:-}" = state ] && { echo "stub gh: cannot reach the forge" >&2; exit 1; }
        printf '%s\n' "${GH_STATE:-MERGED}" ;;
    "pr view 7 --json headRefOid -q .headRefOid")
        [ "${GH_FAIL:-}" = head ] && { echo "stub gh: cannot reach the forge" >&2; exit 1; }
        printf '%s\n' "$GH_HEAD" ;;
    "pr view 7 --json body -q .body")
        [ "${GH_FAIL:-}" = body ] && { echo "stub gh: cannot reach the forge" >&2; exit 1; }
        printf '%s\n' "$GH_BODY" ;;
    "pr view 7 --json baseRefName -q .baseRefName")
        [ "${GH_FAIL:-}" = base ] && { echo "stub gh: cannot reach the forge" >&2; exit 1; }
        printf '%s\n' "$GH_BASE" ;;
    "pr list --head "*" --state merged --json number,headRefOid -q "*)
        [ "${GH_FAIL:-}" = list ] && { echo "stub gh: cannot reach the forge" >&2; exit 1; }
        [ -z "${GH_MERGED:-}" ] || printf '%s\n' "$GH_MERGED" ;;
    *) echo "stub gh: unexpected call: $*" >&2; exit 1 ;;
esac
STUB
chmod +x "$tmp/bin/gh"

# guard_rc <dir> <command> — the guard's exit status for a command, fed the way
# Claude Code feeds it: the whole text as one Bash tool call.
guard_rc() {
    local payload
    payload="$(jq -nc --arg c "$2" '{tool_input: {command: $c}}')"
    (cd "$1" && printf '%s' "$payload" | bash "$GUARD" >/dev/null 2>&1)
    printf '%s' "$?"
}

# -----------------------------------------------------------------------------
section "the prune block, run under the guard, bash and zsh"

n=0
# mkfix <squash|merge> [keep] — $R: a repo on main with an origin; branch feat
# holds two commits and has been merged into main. With keep, the remote branch
# survives the merge, as when a PR is merged on the forge without deleting it.
# Prints nothing; sets R, FEAT_TIP.
mkfix() {
    n=$((n + 1))
    R="$tmp/fix$n"
    git init -q "$R"
    git init -q --bare "$tmp/origin$n.git"
    git -C "$R" remote add origin "$tmp/origin$n.git"
    printf 'base\n' > "$R/base.txt"
    git -C "$R" add base.txt && git -C "$R" commit -q -m "base"
    git -C "$R" push -q origin main
    git -C "$R" switch -q -c feat
    printf 'one\n' > "$R/f.txt" && git -C "$R" add f.txt && git -C "$R" commit -q -m "feat one"
    printf 'two\n' >> "$R/f.txt" && git -C "$R" commit -q -am "feat two"
    git -C "$R" push -q -u origin feat
    FEAT_TIP="$(git -C "$R" rev-parse feat)"
    git -C "$R" switch -q main
    if [ "$1" = squash ]; then
        git -C "$R" merge -q --squash feat >/dev/null && git -C "$R" commit -q -m "feat (#7)"
    else
        git -C "$R" merge -q --no-ff feat -m "merge feat"
    fi
    git -C "$R" push -q origin main
    [ "${2:-}" = keep ] || git -C "$R" push -q origin --delete feat   # what --delete-branch did at merge
}

# run_prune <shell> — the extracted block, placeholders filled, run in $R after
# the guard has allowed it. Sets out and rc; GH_* come from the caller.
run_prune() {
    local b="${prune_block//<feature-branch>/feat}"
    b="${b//<pr-number>/7}"
    : > "$tmp/calls"
    guard="$(guard_rc "$R" "$b")"
    if [ "$guard" != 0 ]; then out="(guard refused the block, exit $guard)"; rc=99; return; fi
    out="$(cd "$R" && GH_CALLS="$tmp/calls" PATH="$tmp/bin:$PATH" "$1" -c "$b" 2>&1)"; rc=$?
}
branch_exists() { git -C "$R" rev-parse --verify -q refs/heads/feat >/dev/null && echo yes || echo no; }

for sh in bash zsh; do
    if [ "$sh" = zsh ] && ! command -v zsh >/dev/null 2>&1; then printf '  SKIP zsh not installed\n'; continue; fi
    section "[$sh] squash merge, the proof holds: the ref goes"
    mkfix squash
    safe="$(git -C "$R" branch -d feat 2>&1 >/dev/null || true)"
    has "[$sh] fixture: the safe delete refuses after a squash merge" "$safe" "not fully merged"
    check "[$sh] fixture: the branch is still there" yes "$(branch_exists)"
    GH_STATE=MERGED GH_HEAD="$FEAT_TIP" run_prune "$sh"
    check "[$sh] the guard allowed the block" "" "$(grep -F 'guard refused' <<<"$out")"
    check "[$sh] the block exits 0" 0 "$rc"
    check "[$sh] the branch ref is gone" no "$(branch_exists)"
    has "[$sh] it prints that it pruned the branch" "$out" "pruned feat"
    check "[$sh] its tracking config is gone too" "" "$(git -C "$R" config --get-regexp '^branch\.feat\.' || true)"
    check "[$sh] main is untouched" "feat (#7)" "$(git -C "$R" log -1 --format=%s main)"

    section "[$sh] the local tip is not the commit the PR carried: nothing is deleted"
    mkfix squash
    printf 'late\n' > "$R/late.txt"
    git -C "$R" switch -q feat && git -C "$R" add late.txt && git -C "$R" commit -q -m "after the merge" && git -C "$R" switch -q main
    LOCAL_TIP="$(git -C "$R" rev-parse feat)"
    GH_STATE=MERGED GH_HEAD="$FEAT_TIP" run_prune "$sh"
    check "[$sh] the branch ref stays" yes "$(branch_exists)"
    check "[$sh] the ref still holds the late commit" "$LOCAL_TIP" "$(git -C "$R" rev-parse feat)"
    has "[$sh] it prints the local commit" "$out" "$LOCAL_TIP"
    has "[$sh] it prints the PR's commit" "$out" "$FEAT_TIP"
    has "[$sh] it says the prune was skipped" "$out" "prune skipped"

    section "[$sh] the PR is not merged: nothing is deleted even when the tips match"
    mkfix squash
    GH_STATE=OPEN GH_HEAD="$FEAT_TIP" run_prune "$sh"
    check "[$sh] the branch ref stays" yes "$(branch_exists)"
    has "[$sh] it says the prune was skipped" "$out" "prune skipped"
    has "[$sh] it names the PR's state" "$out" "OPEN"

    section "[$sh] the PR's state cannot be read: nothing is deleted, exit nonzero"
    mkfix squash
    GH_FAIL=state GH_HEAD="$FEAT_TIP" run_prune "$sh"
    check "[$sh] the block exits 1" 1 "$rc"
    check "[$sh] the branch ref stays" yes "$(branch_exists)"
    has "[$sh] it says why" "$out" "cannot read the PR's state"

    section "[$sh] the PR's head cannot be read: nothing is deleted, exit nonzero"
    mkfix squash
    GH_FAIL=head GH_STATE=MERGED run_prune "$sh"
    check "[$sh] the block exits 1" 1 "$rc"
    check "[$sh] the branch ref stays" yes "$(branch_exists)"
    has "[$sh] it says why" "$out" "cannot read the PR's head"

    section "[$sh] the branch is checked out in another worktree: nothing is deleted"
    mkfix squash
    git -C "$R" worktree add -q "$tmp/wt$n" feat
    GH_STATE=MERGED GH_HEAD="$FEAT_TIP" run_prune "$sh"
    check "[$sh] the branch ref stays" yes "$(branch_exists)"
    has "[$sh] it says a worktree holds the branch" "$out" "checked out in a worktree"

    section "[$sh] an ordinary merge: the safe delete works and gh is never called"
    mkfix merge
    GH_STATE=MERGED GH_HEAD="$FEAT_TIP" run_prune "$sh"
    check "[$sh] the block exits 0" 0 "$rc"
    check "[$sh] the branch ref is gone" no "$(branch_exists)"
    check "[$sh] gh was not called" "" "$(cat "$tmp/calls")"

    section "[$sh] merged on the forge, outside /closeout: the block runs on its own"
    # No other /closeout step runs first: the PR was merged on the forge with
    # its remote branch kept, and the block is run with only B and N filled in.
    mkfix squash keep
    GH_STATE=MERGED GH_HEAD="$FEAT_TIP" run_prune "$sh"
    check "[$sh] the guard allowed the block" "" "$(grep -F 'guard refused' <<<"$out")"
    check "[$sh] the block exits 0" 0 "$rc"
    check "[$sh] the branch ref is gone" no "$(branch_exists)"

    section "[$sh] the branch is already gone: nothing to prune, no forge call"
    mkfix squash
    git -C "$R" update-ref -d refs/heads/feat
    GH_STATE=MERGED GH_HEAD="$FEAT_TIP" run_prune "$sh"
    check "[$sh] the block exits 0" 0 "$rc"
    has "[$sh] it says there is nothing to prune" "$out" "nothing to prune"
    check "[$sh] gh was not called" "" "$(cat "$tmp/calls")"
done

# -----------------------------------------------------------------------------
section "the guard still refuses the forced delete, and allows the one the block uses"

mkfix squash
check "guard: the forced branch delete is refused (exit 2)" 2 "$(guard_rc "$R" 'git branch -D feat')"
check "guard: the long forced form is refused (exit 2)" 2 "$(guard_rc "$R" 'git branch --delete --force feat')"
check "guard: update-ref -d with its old value is allowed (exit 0)" 0 "$(guard_rc "$R" "git update-ref -d refs/heads/feat $FEAT_TIP")"

# -----------------------------------------------------------------------------
section "Step 1's open-items read, bash and zsh"

BODY="$(printf '%s\n' \
    '## Summary' '' 'Does a thing.' '' \
    '- [x] ticked item' \
    '- [ ] unticked item one' \
    '  - [ ] unticked nested item' '' \
    '## Review Disposition Ledger' '' \
    '| Pass | Finding | Dimension | State | Evidence / outcome |' \
    '|---|---|---|---|---|' \
    '| 1 | Duplicate date formatter | Deep Modules | fixed | abc1234 — operator |' \
    '| 1 | Same pattern in lib/export | Deep Modules | filed | #199 — operator |' \
    '| 2 | Presence helper claimed as a Layer | Boundary Map Contracts | open | confirmed — lib/presence.ts:12 |' \
    '| 2 | Stamp block "no-ops" | Adherence | accepted | open question, accepted |')"
CLEAN_BODY="$(printf '%s\n' '## Summary' '' '- [x] ticked item' '' '## Review Disposition Ledger' '' '| Pass | Finding | Dimension | State | Evidence / outcome |' '|---|---|---|---|---|' '| 1 | A finding | Deep Modules | fixed | abc1234 |')"
# An author-mode body: no ledger, which only loop-mode writes.
NO_LEDGER_BODY="$(printf '%s\n' '## Summary' '' 'Does a thing.' '' '## Review Notes' '' '- [x] ticked item' '- [ ] unticked item one')"
# A body that names the ledger in prose but has no heading for it: still no ledger block.
PROSE_LEDGER_BODY="$(printf '%s\n' '## Summary' '' 'The Review Disposition Ledger is only written in loop mode.' '' '- [ ] unticked item one')"
# The ledger as pre-merge/SKILL.md prints it: the first markdown fence that holds it.
TEMPLATE="$(awk '
    /^```markdown$/ { buf = ""; on = 1; next }
    on && /^```$/ { on = 0; if (index(buf, "## Review Disposition Ledger") && index(buf, "loop-pass")) { printf "%s", buf; exit } next }
    on { buf = buf $0 "\n" }
' "$repo_root/pre-merge/SKILL.md")"
TEMPLATE_BODY="$(printf '%s\n\n%s' '## Summary' "$TEMPLATE")"
TEMPLATE_CRLF_BODY="$(printf '%s\n' "$TEMPLATE_BODY" | sed 's/$/\r/')"

run_open() {
    local b="${open_block//<number>/7}"
    : > "$tmp/calls"
    out="$(cd "$tmp" && GH_BODY="$1" GH_CALLS="$tmp/calls" PATH="$tmp/bin:$PATH" "$2" -c "${3:-}$b" 2>&1)"; rc=$?
}
# The ledger heading as a hand edit can leave it: a suffix, an indent, closing hashes. The row read does not depend on the heading.
ROW='| 2 | Presence helper claimed as a Layer | Boundary Map Contracts | open | confirmed |'
HEAD_ROWS=$'| Pass | Finding | Dimension | State | Evidence / outcome |\n|---|---|---|---|---|\n'"$ROW"
SUFFIX_BODY="$(printf '%s\n\n%s\n\n%s\n' '## Summary' '## Review Disposition Ledger (loop-mode only)' "$HEAD_ROWS")"
INDENT_BODY="$(printf '%s\n\n%s\n\n%s\n' '## Summary' '  ## Review Disposition Ledger' "$HEAD_ROWS")"
CLOSING_BODY="$(printf '%s\n\n%s\n\n%s\n' '## Summary' '## Review Disposition Ledger ##' "$HEAD_ROWS")"
# The same three headings over a ledger whose only row is fixed: the heading check, not the row read, decides between "none" and "no ledger block".
FIXED_ROW='| 2 | Presence helper claimed as a Layer | Boundary Map Contracts | fixed | abc1234 |'
HEAD_FIXED=$'| Pass | Finding | Dimension | State | Evidence / outcome |\n|---|---|---|---|---|\n'"$FIXED_ROW"
SUFFIX_FIXED_BODY="$(printf '%s\n\n%s\n\n%s\n' '## Summary' '## Review Disposition Ledger (loop-mode only)' "$HEAD_FIXED")"
INDENT_FIXED_BODY="$(printf '%s\n\n%s\n\n%s\n' '## Summary' '  ## Review Disposition Ledger' "$HEAD_FIXED")"
CLOSING_FIXED_BODY="$(printf '%s\n\n%s\n\n%s\n' '## Summary' '## Review Disposition Ledger ##' "$HEAD_FIXED")"
# Over the 64 KB pipe buffer, heading first, so an early-exiting reader would take SIGPIPE under pipefail. The padding sits after the open row.
BIG_BODY="$(printf '%s\n\n%s\n\n%s\n\n' '## Summary' '## Review Disposition Ledger' "$HEAD_ROWS"; i=0; while [ "$i" -lt 1200 ]; do printf '%s\n' 'Padding line to push the body past the 64 KB pipe buffer, with enough text to count.'; i=$((i + 1)); done)"
BIG_CLEAN_BODY="$(printf '%s\n\n%s\n\n' '## Summary' '## Review Disposition Ledger'; i=0; while [ "$i" -lt 1200 ]; do printf '%s\n' 'Padding line to push the body past the 64 KB pipe buffer, with enough text to count.'; i=$((i + 1)); done)"
for sh in bash zsh; do
    if [ "$sh" = zsh ] && ! command -v zsh >/dev/null 2>&1; then printf '  SKIP zsh not installed\n'; continue; fi
    for variant in "$SUFFIX_BODY" "$INDENT_BODY" "$CLOSING_BODY"; do
        run_open "$variant" "$sh"
        has "[$sh] an unusual ledger heading: it still lists the open row" "$out" "Presence helper claimed as a Layer"
        hasnt "[$sh] an unusual ledger heading: it does not say there is no ledger block" "$out" "no ledger block"
    done
    for variant in "$SUFFIX_FIXED_BODY" "$INDENT_FIXED_BODY" "$CLOSING_FIXED_BODY"; do
        run_open "$variant" "$sh"
        has "[$sh] an unusual ledger heading with no open row: it says there are no open ledger rows" "$out" "open ledger rows: none"
        hasnt "[$sh] an unusual ledger heading with no open row: it does not say there is no ledger block" "$out" "no ledger block"
        hasnt "[$sh] an unusual ledger heading with no open row: it does not list the fixed row" "$out" "Presence helper claimed as a Layer"
    done
    for pf in "" "set -o pipefail; "; do
        run_open "$BIG_BODY" "$sh" "$pf"
        check "[$sh] a body over 64 KB (${pf:-no pipefail}): the block exits 0" 0 "$rc"
        has "[$sh] a body over 64 KB (${pf:-no pipefail}): it lists the open row" "$out" "Presence helper claimed as a Layer"
        hasnt "[$sh] a body over 64 KB (${pf:-no pipefail}): it does not say there is no ledger block" "$out" "no ledger block"
        run_open "$BIG_CLEAN_BODY" "$sh" "$pf"
        has "[$sh] a body over 64 KB with no rows (${pf:-no pipefail}): it says there are no open ledger rows" "$out" "open ledger rows: none"
        hasnt "[$sh] a body over 64 KB with no rows (${pf:-no pipefail}): it does not say there is no ledger block" "$out" "no ledger block"
    done
    run_open "$BODY" "$sh"
    check "[$sh] the block exits 0" 0 "$rc"
    has "[$sh] it lists an unticked line" "$out" "unticked item one"
    has "[$sh] it lists a nested unticked line" "$out" "unticked nested item"
    hasnt "[$sh] it does not list a ticked line" "$out" "- [x]"
    has "[$sh] it lists the ledger row still open" "$out" "Presence helper claimed as a Layer"
    hasnt "[$sh] it does not list a fixed row" "$out" "Duplicate date formatter"
    hasnt "[$sh] it does not list a filed row" "$out" "Same pattern in lib/export"
    hasnt "[$sh] an accepted row whose evidence says 'open' is not listed" "$out" "no-ops"
    check "[$sh] the only gh call reads the PR body" "pr view 7 --json body -q .body" "$(cat "$tmp/calls")"
    run_open "$CLEAN_BODY" "$sh"
    check "[$sh] a clean body: the block exits 0" 0 "$rc"
    has "[$sh] a clean body: it says there are no unticked lines" "$out" "unticked checklist lines: none"
    has "[$sh] a clean body: it says there are no open ledger rows" "$out" "open ledger rows: none"
    hasnt "[$sh] a clean body: it does not say there is no ledger block" "$out" "no ledger block"
    run_open "$NO_LEDGER_BODY" "$sh"
    check "[$sh] no ledger: the block exits 0" 0 "$rc"
    has "[$sh] no ledger: it still lists an unticked line" "$out" "unticked item one"
    has "[$sh] no ledger: it says there is no ledger block" "$out" "no ledger block in the PR body"
    hasnt "[$sh] no ledger: it does not say a ledger had no open rows" "$out" "open ledger rows: none"
    run_open "$PROSE_LEDGER_BODY" "$sh"
    has "[$sh] the ledger named in prose, no heading: it says there is no ledger block" "$out" "no ledger block in the PR body"
    hasnt "[$sh] the ledger named in prose, no heading: it does not say a ledger had no open rows" "$out" "open ledger rows: none"
    for form in "$TEMPLATE_BODY" "$TEMPLATE_CRLF_BODY"; do
        run_open "$form" "$sh"
        has "[$sh] the real template: it lists the open Stamp row" "$out" 'Stamp block "no-ops"'
        has "[$sh] the real template: it lists the open Presence row" "$out" "Presence helper claimed as Effect Layer"
        hasnt "[$sh] the real template: it does not list a fixed row" "$out" "Duplicate date formatter"
        hasnt "[$sh] the real template: it does not list a filed row" "$out" "Same pattern in"
        hasnt "[$sh] the real template: it does not say there is no ledger block" "$out" "no ledger block"
    done
    GH_FAIL=body run_open "$BODY" "$sh"
    check "[$sh] an unreadable body: the block exits 1" 1 "$rc"
    has "[$sh] an unreadable body: it says the open items are unknown, not empty" "$out" "open items unknown"
done

# -----------------------------------------------------------------------------
section "Step 5's project-directory check, bash and zsh"

mkdir -p "$tmp/proj/wt" "$tmp/proj/other"
ln -s "$tmp/proj/wt" "$tmp/link-to-wt"
run_projdir() {
    local b="${projdir_block//<worktree-path>/$1}"
    out="$(cd "$tmp" && env -u CLAUDE_PROJECT_DIR ${2:+CLAUDE_PROJECT_DIR="$2"} "$3" -c "$b" 2>&1)"; rc=$?
}
for sh in bash zsh; do
    if [ "$sh" = zsh ] && ! command -v zsh >/dev/null 2>&1; then printf '  SKIP zsh not installed\n'; continue; fi
    run_projdir "$tmp/proj/wt" "$tmp/proj/wt" "$sh"
    check "[$sh] same path: the block exits 0" 0 "$rc"
    has "[$sh] same path: it reports the project directory is being removed" "$out" "project-dir: the worktree being removed is this session's project directory"
    run_projdir "$tmp/proj/wt" "$tmp/link-to-wt" "$sh"
    has "[$sh] a symlink to the same directory counts as the same path" "$out" "project-dir: the worktree being removed is this session's project directory"
    run_projdir "$tmp/proj/wt" "$tmp/proj/other" "$sh"
    check "[$sh] another directory: the block exits 0" 0 "$rc"
    check "[$sh] another directory: it prints nothing" "" "$out"
    run_projdir "$tmp/proj/wt" "" "$sh"
    check "[$sh] CLAUDE_PROJECT_DIR unset: the block exits 0" 0 "$rc"
    has "[$sh] CLAUDE_PROJECT_DIR unset: it says it could not tell" "$out" "project-dir-unknown: CLAUDE_PROJECT_DIR is not set in this shell"
    hasnt "[$sh] CLAUDE_PROJECT_DIR unset: it does not claim the worktree is the project directory (an unset value must not compare as the current directory)" "$out" "project-dir: the worktree"
    out="$(cd "$tmp" && CLAUDE_PROJECT_DIR="" "$sh" -c "${projdir_block//<worktree-path>/$tmp/proj/wt}" 2>&1)"; rc=$?
    check "[$sh] CLAUDE_PROJECT_DIR empty: the block exits 0" 0 "$rc"
    has "[$sh] CLAUDE_PROJECT_DIR empty: it says it could not tell" "$out" "project-dir-unknown: CLAUDE_PROJECT_DIR is not set in this shell"
    hasnt "[$sh] CLAUDE_PROJECT_DIR empty: it does not claim the worktree is the project directory" "$out" "project-dir: the worktree"
done

# -----------------------------------------------------------------------------
section "the size read, bash and zsh"

# The read /closeout Step 1 and /pre-merge Phase 4 both point at, from the shared doc.
SB="$repo_root/docs/state-backend.md"
SCS="$repo_root/init-pipeline/scripts/sidecar.sh"
# shellcheck disable=SC2016  # the needle is the doc's literal text
size_block="$(block "$SB" 'echo "size lines: $NOW"')"
if [ -n "$size_block" ]; then ok "the size read is a fenced block in docs/state-backend.md"; else bad "the size read is a fenced block in docs/state-backend.md" "not found"; fi
export SKILL_KIT_SIDECAR_ROOT="$tmp/sidecars" SKILL_KIT_RESEARCH_ARCHIVE="$tmp/archive"
SZ="$tmp/size"
git init -q "$SZ"
git -C "$SZ" commit -q --allow-empty -m "root $SZ"
git -C "$SZ" checkout -q -b feat
printf 'a\nb\nc\n' > "$SZ/f.txt" && git -C "$SZ" add f.txt && git -C "$SZ" commit -q -m "three lines"
# run_size <shell> <W> <PR> — the size read with its placeholders filled, in $SZ.
run_size() {
    local b="${size_block//<this skill\'s directory>\/references\/sidecar.sh/$SCS}"
    b="${b//W=\"<the slice\'s W-<n>, or empty>\"/W=\"$2\"}"
    b="${b//PR=\"<the PR number, or empty>\"/PR=\"$3\"}"
    b="${b//BASE_BRANCH=\"<sibling slice branch for a stacked PR, else empty>\"/BASE_BRANCH=\"\"}"
    : > "$tmp/calls"
    out="$(cd "$SZ" && GH_CALLS="$tmp/calls" PATH="$tmp/bin:$PATH" "$1" -c "$b" 2>&1)"; rc=$?
}
# The record block, run as written: the PR body a size read finds after an accept.
# shellcheck disable=SC2016  # the needle is the doc's literal text
rec_block="$(block "$SB" '<!-- size-accepted: %07d -->')"
if [ -n "$rec_block" ]; then ok "the size record is a fenced block in docs/state-backend.md"; else bad "the size record is a fenced block in docs/state-backend.md" "not found"; fi
# record <N> — the record block's output with N filled in.
record() { bash -c "${rec_block//N=\"<the count the size read printed>\"/N=\"$1\"}"; }
ACC3="$(printf '%s\n\n' '## Summary'; record 3)"
ACC9="$(printf '%s\n\n' '## Summary'; record 9)"
# A re-accept at a smaller count replaces the record without shortening the body.
check "a re-accept at a smaller count leaves the record the same length (912, then 95)" "$(record 912 | wc -c | tr -d ' ')" "$(record 95 | wc -c | tr -d ' ')"
for sh in bash zsh; do
    if [ "$sh" = zsh ] && ! command -v zsh >/dev/null 2>&1; then printf '  SKIP zsh not installed\n'; continue; fi
    GH_BODY="$ACC3" run_size "$sh" "" 7
    has "[$sh] github: it prints the slice's count" "$out" "size lines: 3"
    has "[$sh] github: a record at the current count is accepted" "$out" "size: accepted at 3 lines (the branch has 3 now)"
    check "[$sh] github: the only gh call reads the PR body" "pr view 7 --json body -q .body" "$(cat "$tmp/calls")"
    GH_BODY="$(printf '%s\n' '## Summary')" run_size "$sh" "" 7
    has "[$sh] github: no record is not accepted" "$out" "size: not accepted"
    hasnt "[$sh] github: no record is not read as accepted" "$out" "size: accepted at"
    GH_BODY="$ACC3" GH_FAIL=body run_size "$sh" "" 7
    check "[$sh] github: a failed body read exits 1" 1 "$rc"
    has "[$sh] github: a failed body read says the size is unread" "$out" "size unread: gh pr view failed"
done
printf 'd\ne\n' >> "$SZ/f.txt" && git -C "$SZ" commit -q -am "two more lines"
for sh in bash zsh; do
    if [ "$sh" = zsh ] && ! command -v zsh >/dev/null 2>&1; then continue; fi
    GH_BODY="$ACC3" run_size "$sh" "" 7
    has "[$sh] github: a larger count is not accepted, and says both counts" "$out" "size: not accepted (accepted at 3 lines; the branch has 5 now)"
    GH_BODY="$ACC9" run_size "$sh" "" 7
    has "[$sh] github: a smaller count stays accepted, and says both counts" "$out" "size: accepted at 9 lines (the branch has 5 now)"
done
# The sidecar backend: the newest ## Size Accepted comment on the work item counts.
git -C "$SZ" remote add origin "https://github.com/acme/size.git"
git -C "$SZ" update-ref refs/remotes/origin/main main
(cd "$SZ" && bash "$SCS" init --name size --mode guest --write sidecar --in-tree-path none --no-migrate-archive >/dev/null 2>&1) \
    || bad "init the size fixture's sidecar" "sidecar.sh init failed"
printf 'body\n' > "$tmp/w.md"
SW="$(cd "$SZ" && bash "$SCS" work create --kind slice --body-file "$tmp/w.md" 2>/dev/null)"
printf '%s\n' '## Size Accepted' '' '<!-- size-accepted: 3 -->' > "$tmp/c1.md"
printf '%s\n' '## Size Accepted' '' '<!-- size-accepted: 5 -->' > "$tmp/c2.md"
for sh in bash zsh; do
    if [ "$sh" = zsh ] && ! command -v zsh >/dev/null 2>&1; then continue; fi
    run_size "$sh" "$SW" ""
    has "[$sh] sidecar: no comment is not accepted" "$out" "size: not accepted"
    hasnt "[$sh] sidecar: no comment is not read as accepted" "$out" "size: accepted at"
done
(cd "$SZ" && bash "$SCS" work comment "$SW" --body-file "$tmp/c1.md" >/dev/null 2>&1) || bad "comment the first acceptance" "work comment failed"
(cd "$SZ" && bash "$SCS" work comment "$SW" --body-file "$tmp/c2.md" >/dev/null 2>&1) || bad "comment the second acceptance" "work comment failed"
for sh in bash zsh; do
    if [ "$sh" = zsh ] && ! command -v zsh >/dev/null 2>&1; then continue; fi
    run_size "$sh" "$SW" ""
    has "[$sh] sidecar: the newest acceptance, at the current count, is accepted" "$out" "size: accepted at 5 lines (the branch has 5 now)"
    check "[$sh] sidecar: gh is never called" "" "$(cat "$tmp/calls")"
done
unset SKILL_KIT_SIDECAR_ROOT SKILL_KIT_RESEARCH_ARCHIVE

# -----------------------------------------------------------------------------
section "Step 2's stacked-base check, bash and zsh"

# A stacked PR targets its parent's branch. Once the parent's PR has merged,
# the child still targets that branch, every other precondition passes, and a
# merge lands the child on a branch that never reaches the repo's base. The
# check reads the PR's base and the parent's PR, writes nothing, and stops.
# shellcheck disable=SC2016  # the needle is the skill's literal text
stack_block="$(block "$CO" 'stacked-base check')"
if [ -n "$stack_block" ]; then ok "Step 2 stacked-base block found"; else bad "Step 2 stacked-base block found" "not found in closeout/SKILL.md"; fi
SB_REPO="$tmp/stackbase"
git init -q "$SB_REPO"
git -C "$SB_REPO" commit -q --allow-empty -m root
git -C "$SB_REPO" checkout -q -b feat-a
git -C "$SB_REPO" commit -q --allow-empty -m a1
SB_A1="$(git -C "$SB_REPO" rev-parse HEAD)"
git -C "$SB_REPO" commit -q --allow-empty -m a2
SB_A2="$(git -C "$SB_REPO" rev-parse HEAD)"
git -C "$SB_REPO" branch -q feat-a-stale "$SB_A1"
git -C "$SB_REPO" checkout -q -
mkdir -p "$tmp/no-sidecars"
run_stack() {
    local b="${stack_block//<number>/7}" ph="<this skill's directory>/references/sidecar.sh"
    b="${b//"$ph"/$repo_root/init-pipeline/scripts/sidecar.sh}"
    : > "$tmp/calls"
    out="$(cd "$SB_REPO" && SKILL_KIT_SIDECAR_ROOT="$tmp/no-sidecars" GH_BASE="$1" GH_MERGED="${2:-}" GH_FAIL="${3:-}" GH_CALLS="$tmp/calls" PATH="$tmp/bin:$PATH" "$4" -c "$b" 2>&1)"; rc=$?
}
for sh in bash zsh; do
    if [ "$sh" = zsh ] && ! command -v zsh >/dev/null 2>&1; then printf '  SKIP zsh not installed\n'; continue; fi
    run_stack main "" "" "$sh"
    check "[$sh] a PR on the repo's base passes" 0 "$rc"
    hasnt "[$sh] …without asking for another PR" "$(cat "$tmp/calls")" "pr list"
    run_stack feat-a "" "" "$sh"
    check "[$sh] a stacked PR whose base PR is open passes" 0 "$rc"
    has "[$sh] …having asked for the merged PR whose head is the base" "$(cat "$tmp/calls")" "pr list --head feat-a --state merged"
    run_stack feat-a "5 $SB_A2" "" "$sh"
    check "[$sh] a stacked PR whose base merged at its current tip stops" 1 "$rc"
    has "[$sh] …naming the merged base PR" "$out" "#5"
    has "[$sh] …and the retarget command" "$out" "gh pr edit 7 --base main"
    has "[$sh] …and the re-review" "$out" "/pre-merge"
    has "[$sh] …and how to clear the recorded base" "$out" 'work set <W-n> base ""'
    hasnt "[$sh] …and writes nothing to the forge" "$(cat "$tmp/calls")" "pr edit"
    run_stack feat-a-stale "5 $SB_A2" "" "$sh"
    check "[$sh] a base whose tip is an ancestor of the merged head stops" 1 "$rc"
    run_stack feat-a "3 $SB_A1" "" "$sh"
    check "[$sh] an integration branch that moved on since its old merged PR passes" 0 "$rc"
    has "[$sh] …with a pass line" "$out" "stacked-base check: the PR targets feat-a"
    run_stack no-such-branch "5 $SB_A2" "" "$sh"
    check "[$sh] a base whose tip does not resolve here does not stop" 0 "$rc"
    has "[$sh] …and says the check is unread" "$out" "stacked-base check unread"
    hasnt "[$sh] …and no pass line" "$out" "stacked-base check: the PR targets"
    run_stack feat-a "" base "$sh"
    check "[$sh] the PR's base cannot be read: no stop" 0 "$rc"
    has "[$sh] …saying the check is unread" "$out" "stacked-base check unread"
    hasnt "[$sh] …and no pass line" "$out" "stacked-base check: the PR targets"
    run_stack feat-a "" list "$sh"
    check "[$sh] the base branch's PRs cannot be listed: no stop" 0 "$rc"
    has "[$sh] …saying the check is unread" "$out" "stacked-base check unread"
    hasnt "[$sh] …and no pass line" "$out" "stacked-base check: the PR targets"
done

# -----------------------------------------------------------------------------
section "the prose that has no command to run"

co="$(cat "$CO")"
has "Step 1 asks once, with the three options" "$co" "**fix first**, **file as follow-ups, then merge**, or **merge as is**"
has "Step 1 says a menu pick is not the go-ahead" "$co" "A menu pick starts this skill; it does not answer this step."
has "Step 1 asks however the user came in, so it cannot collide with the route: value" "$co" "however the user came into this skill, except where the paragraph above says the question is not asked."
has "Step 1 shows the confirmation block with the list and the question" "$co" "Show the block below together with the list and the question, so the answer is given with the PR, the teardown and the base in view."
has "Step 1 names the answers that are the confirmation, and that fix first is not" "$co" "A **merge as is** answer, or a **file as follow-ups, then merge** answer once the follow-ups are filed, is the confirmation the block waits for, so the user is not asked a second time; a **fix first** answer is not a go-ahead."
hasnt "the text 'Step 3 merge confirmation' is gone from the skill" "$co" "Step 3 merge confirmation"
has "Step 1 reads the unticked checklist lines" "$co" "Every unticked \`- [ ]\` line in the PR body"
has "Step 1 shows a size Concern the size read prints as accepted, with its counts" "$co" "Show a Review-friendly Size Concern that the size read in [references/state-backend.md](references/state-backend.md) § A size Concern the human accepted prints as \`size: accepted\` as accepted, with the counts the read printed"
pm="$(cat "$repo_root/pre-merge/SKILL.md")"
has "pre-merge Phase 4 asks split or accept once, and never answers it" "$pm" "ask one question before the menu, **Split the branch** or **Accept the size**, and never answer it for the human"
has "pre-merge's menu rule does not count an accepted size Concern as open" "$pm" "(a size Concern the size read above prints as \`size: accepted\` is not open here, and an open one leads with **Stop here**, as that paragraph says)"
has "pre-merge: a size Concern left open leads the menu with Stop here, in place of /closeout or Open the PR" "$pm" "While the size Concern stays open after this (a **Split the branch** answer, a failed read, or a record that could not be written), this run's menu leads with **→ Stop here (recommended — no fix round can split the branch; re-planning the slices is yours, with \`/correct-course\` when the decomposition changes)**, which takes the place of \`/closeout\` or **Open the PR**, left off."
has "pre-merge: a size Concern is never offered to a fix round" "$pm" "A size Concern is never an option in the which-findings question, nor among the Concerns handed to a later unattended round."
has "pre-merge: a failed size read is unknown, as in /closeout, and asks nothing" "$pm" "When the read fails, relay its line, say beside the Concern that its state is unknown, as \`/closeout\` Step 1 does, and ask nothing."
check "the shared doc has the size section's heading once" 1 "$(grep -c '^### A size Concern the human accepted$' "$SB")"
for d in "$CO" "$repo_root/pre-merge/SKILL.md"; do
    has "$(basename "$(dirname "$d")") cites that section" "$(cat "$d")" "(references/state-backend.md) § A size Concern the human accepted"
done
has "Step 1 reads the breaker verdicts" "$co" "\`survived\` or \`not-run\`"
has "Step 6 cites git's own documentation for update-ref" "$co" "https://git-scm.com/docs/git-update-ref"
has "Step 6 cites git's own documentation for branch -d" "$co" "https://git-scm.com/docs/git-branch"
has "Step 6 names the proof it rests on" "$co" "the PR's state is \`MERGED\` and the local tip equals the PR's head"
has "Step 6 says the block runs on its own for a PR merged outside /closeout" "$co" "for a branch whose PR was merged outside \`/closeout\`"
has "Step 5 prints the stop message" "$co" "This session's project hooks no longer run. Start the next piece of work in a new session."
has "Step 5 cites the hooks reference rather than restating it" "$co" "https://code.claude.com/docs/en/hooks"
has "Step 5 tells the user when the check could not tell" "$co" "If the check printed the \`project-dir-unknown:\` line, tell the user in your report that it could not tell"
has "Step 5 offers no next step that continues in this session" "$co" "offer no next step that continues in this session"
has "Step 9 carves the /compound invocation out for the project-dir case" "$co" "invoke \`/compound\` now, except when Step 5's check printed its \`project-dir:\` line, where Step 5 says how it is named instead."
has "Handoff's Comes next by default names the tail for the new session in the project-dir case" "$co" "When Step 5's check printed its \`project-dir:\` line, these are named for the new session and not run here (Step 5)."
has "Handoff's Next-step menu is skipped in the project-dir case" "$co" "**Next-step menu.** When Step 5's check printed its \`project-dir:\` line, show no menu: the tail is printed as instructions for the new session, as Step 5 says."

# The claims quoted from git's own manual are checked against the installed git,
# so a changed manual fails here instead of silently drifting.
um="$(git help -m update-ref 2>/dev/null | col -b | tr -s ' \t\n' ' ')"
if [ -n "$um" ]; then
    # Pins the -d option's own sentence, not the --stdin "delete" command's line.
    # Matches both wordings: "With -d flag, it deletes the named <ref> after verifying
    # it still contains <oldvalue>" (git 2.43) and "With -d, it deletes the named <ref>
    # after verifying that it still contains <old-oid>" (git 2.56).
    has_re "git's manual still says update-ref -d verifies the old value (the -d option's sentence, either wording)" "$um" "With -d( flag)?, it deletes the named <ref> after verifying( that)? it still contains <old(value|-oid)>"
else
    printf '  SKIP git manual pages are not installed\n'
fi
bm="$(git help -m branch 2>/dev/null | col -b | tr -s ' \t\n' ' ')"
if [ -n "$bm" ]; then
    has "git's manual still says -d needs a fully merged branch" "$bm" "Delete a branch. The branch must be fully merged in its upstream branch, or in HEAD if no upstream was set"
fi

finish
