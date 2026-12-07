---
name: closeout
description: "Primary pipeline tail step after /pre-merge, when a reviewed PR is ready to land and you want the workspace back to a clean base. Use to merge, switch off the worktree before removing it, prune the merged branch, pull base, and verify a clean end state. Triggers on 'close out', 'merge and clean up', 'get back to a clean main/base', 'tear down the worktree'. Not for capturing lessons (that's /compound), or closing the PRD and any other open slices and research-artifact hygiene (that's the cleanup prose in SYSTEM-OVERVIEW Step 9)."
sources:
  primary:
    - "Thinking in Systems — Donella Meadows"
    - "The Design of Everyday Things — Don Norman"
  secondary:
    - "The Checklist Manifesto — Atul Gawande"
    - "Continuous Delivery — Jez Humble & David Farley"
---

# Closeout

Take a reviewed PR and return the workspace to a clean base — merge, switch the shell off the worktree before removing it, prune the merged branch, pull base, and verify the end state. This is the pipeline's tail: the most-repeated motion ("I'm done, merge it and get me back to a clean main") moved out of the user's head and into a skill.

## Why This Exists

`/execute` Step 0 *creates* a worktree for every slice; until this skill existed, nothing *removed* one. Worktrees are a stock with an inflow and no outflow, so the stock rises without bound (Meadows, *Thinking in Systems* — the structural escape for an inflow-without-outflow stock is to *add the missing feedback loop*, not to exhort harder). The merge → teardown → pull sequence lived only in the user's memory, and "prospective memory fails silently" (Norman, *The Design of Everyday Things* — move the knowledge from the head into the world). The ordering is genuinely error-prone: removing a worktree while the shell's cwd is still *inside* it strands the shell on a trashed directory, and a `node_modules`-dependent Stop hook firing from there emits a wall of false `MODULE_NOT_FOUND` "lint/type errors" that read like a real regression. The cd-to-base-before-remove ordering in Step 4 is the load-bearing fix for exactly that slip.

This skill *orchestrates existing tools* (`gh pr merge`, `wt remove` / `git worktree remove`, `commit-commands:clean_gone`). It introduces no filesystem state. It verifies the **outcome** — clean tree, on a fresh base, PR merged — not merely that cleanup *ran* (Meadows' "seeking the wrong goal": a closeout measured by "did it run" optimizes the proxy and produces brittle ceremony).

## Invocation Position

This is a primary pipeline skill that owns the `merge → cleanup` tail of the default delivery path:

```
… → /pre-merge → /compound (in-PR, when a lesson exists) → /pre-merge (re-run over the compound commit; re-stamps) → [merge + worktree teardown — THIS SKILL] → [issue-closing — Step 9 prose]
```

Use `/closeout` when:

- `/pre-merge` has created a PR and the review is done (or the change is trivial enough not to need one)
- the PR is approved and mergeable, and you want it merged and the workspace returned to a clean base
- the user asks to "close out," "merge and clean up," "tear down the worktree," or "get back to a clean main/base"

Do not use `/closeout` when:

- the PR is not yet created or still under review — run `/pre-merge` first
- you want to capture a durable lesson — that is `/compound`, which by default has already ridden the PR before `/closeout` merges (post-merge `/compound` is the fallback); `/closeout` does not capture lessons
- you want to close the PRD and slice issues or reconcile the research artifact's frontmatter — that is the cleanup prose in `SYSTEM-OVERVIEW.md` Step 9; `/closeout` performs the *git-hygiene* half and defers the *issue-closing and research-artifact-supersession* half to Step 9 rather than duplicating it. The one close it makes is the merged slices' work items on the `sidecar` backend (Step 3), because there no `Closes #N` line does it at merge
- the change is not on a feature branch at all (you are on the base branch with nothing to merge) — there is nothing to close out

It is HITL-confirmed and non-blocking: it operationalizes an already-optional tail. It never auto-merges — merge is outward-facing and hard to reverse, so it always confirms first.

## Process

Run this as a do-confirm checklist (Gawande): perform each step, then verify its outcome before the next. The destructive steps (4–6) are self-guarded — confirm the safety preconditions in Step 2 hold before running them.

### 0. Host-provisioned isolation? Cede teardown first

Before the merge/teardown sequence, determine whether this repo's isolation is **host-owned** (Conductor, Codespaces, devcontainers). When it is, `/closeout` still performs the GitHub-native merge but **does not** tear down the worktree or prune the local branch — the host owns that half of the lifecycle, and fighting it is Meadows' policy-resistance (two actors pushing the same stock). Cede the worktree stock to the host.

Outflow detection is **stricter than `/execute`'s inflow check** and must *not* use the generic "toplevel ≠ primary working tree" heuristic alone: a *pipeline-made* worktree also satisfies that test, so the generic signal cannot distinguish "host owns teardown" from "the pipeline made this and must tear it down." Resolve from `.claude/settings.json` `worktree.provisioning` (default `"auto"` when absent), and honor an explicit override at this end exactly as `/execute` does at the inflow:

- **`host`** — cede teardown unconditionally.
- **`pipeline`** — the pipeline owns teardown. Run the full Steps 4–6 below *even if a host env var is present* — an explicit `pipeline` setting means `/execute` provisioned the worktree itself, so `/closeout` must tear it down (the pre-host behavior). A host env var does not override an explicit `pipeline` choice.
- **`auto`** (default) — cede teardown only if a host environment variable describes *this* tree: the block below prints `host_owned=yes`. Never cede on the generic "toplevel ≠ primary" signal alone, and never on the bare presence of `CONDUCTOR_WORKSPACE_PATH` — a shell started under Conductor inherits it and can carry one naming a different repository's workspace, and ceding on that leaves a pipeline-made worktree with no one to tear it down.

```bash
# host-signal: does a host env var describe THIS tree, not just this shell?
host_owned=no
top=$(cd "$(git rev-parse --show-toplevel)" && pwd -P)
if [ -n "${CONDUCTOR_WORKSPACE_PATH:-}" ]; then
  ws=$(cd "$CONDUCTOR_WORKSPACE_PATH" 2>/dev/null && pwd -P) || ws=
  if [ -n "$ws" ]; then
    case "$top/" in "$ws"/*) host_owned=yes ;; esac
  fi
fi
if [ -n "${CODESPACES:-}" ] || [ -n "${REMOTE_CONTAINERS:-}" ]; then host_owned=yes; fi
echo "host_owned=$host_owned"
```

If teardown is not ceded (including `worktree.provisioning: "auto"` with `host_owned=no`), the pipeline owns it — run the full Steps 4–6 below as written.

When isolation is host-owned, `/closeout` runs a reduced sequence:

- **Step 3 (merge) still runs in full** — `gh pr merge --delete-branch`. Conductor and similar hosts create the PR but leave the *merge* to a human action; the pipeline performing the GitHub-native merge is the value it adds, and the host reflects the result. The deferral is scoped to filesystem teardown, **never** the merge.
- **Skip Step 4's re-anchor, Step 5's `wt remove` / `git worktree remove` / `ExitWorktree { remove }`, and Step 6's local-branch prune** — the host owns the worktree and branch lifecycle (Conductor reclaims them when the workspace is archived). Never `--force` against a host-managed tree.
- **Step 8's checklist:** "Worktree gone" and "Branch pruned" become **"N/A — host-managed."** The merge, clean-tree, PR-merged, and **remote-branch** checks still apply. The last one is easy to file under the same N/A and is not: what the host owns is the *filesystem* worktree and the *local* branch, while the remote branch is deleted by the `gh pr merge --delete-branch` this skill still runs in full one bullet above. Ceding the half the host owns does not cede the half it does not.

### 1. Confirm intent and gather state

Never auto-merge. State what you are about to do and get an explicit go-ahead.

Gather the facts first (these are read-only):

```bash
git branch --show-current                                   # the feature branch
git rev-parse --show-toplevel                               # the current working tree (may be a worktree)
git worktree list --porcelain | awk '/^worktree /{print $(2); exit}'   # the BASE checkout (main working tree)
gh pr view --json number,title,url,state,mergeable,mergeStateStatus,reviewDecision 2>/dev/null
```

Determine the base branch the PR targets — the repo's declared default, not an assumption:

```bash
SC="<this skill's directory>/references/sidecar.sh"
bash "$SC" base-ref --name   # the bare branch name: prod, never origin/prod
```

This site wants the base branch **name**, not a ref — it feeds `git switch <base-branch>` at Step 4, and `git switch` rejects a remote-tracking ref outright (`fatal: a branch is expected, got remote branch 'origin/prod'`) — it wants the local base branch you are about to pull. So it asks `base-ref --name`, and deliberately *not* the ref form `/pre-merge`, `/help`, `/walk-commits`, `/visual-recap`, `/compound`, and `/execute` take; they need a ref only because they use the base as a **range endpoint**, which this skill never does. Do not "fix" this to match them. If `base-ref --name` exits nonzero it has found no base: relay its stderr and stop rather than guessing one.

Then read the PR's state. The client may already have merged it, so this decides the route:

```bash
PR_STATE="$(gh pr view <number> --json state -q .state)" || { echo "closeout aborted: cannot read the PR's state" >&2; exit 1; }
case "$PR_STATE" in
  MERGED) echo "route: already merged (Step 2 narrows to its fully-pushed check, skip the merge; run the lock release, the work close, and the teardown)" ;;
  OPEN) echo "route: full" ;;
  *) echo "closeout aborted: the PR is $PR_STATE: closed without merging, nothing to close out" >&2; exit 1 ;;
esac
```

On `route: already merged`, the confirmation below names the teardown, not a merge, and Step 2 narrows to its fully-pushed check while Step 3's merge is skipped, as those steps say. Everything after the merge still runs: the post-review lock release, the work-item close, and Steps 4 through 8.

**Before asking, list what is still open.**

- **Every unticked `- [ ]` line in the PR body**, and **every row of the `## Review Disposition Ledger` whose State is `open`**. The ledger is the durable record with a State column, and its rows carry no severity tier, so list every open row and let the human read its tier from the review output. On the `github` backend both are in the PR body, read once:

```bash
BODY="$(gh pr view <number> --json body -q .body)" || { echo "open items unknown: cannot read the PR body" >&2; exit 1; }
printf '%s\n' "$BODY" | grep -nE '^[[:space:]]*- \[ \]' || echo "unticked checklist lines: none"
OPEN="$(printf '%s\n' "$BODY" | awk -F'|' '$(2) ~ /^ *[0-9]+ *$/ { s = $(5); gsub(/ /, "", s); if (s == "open") print }')"
if [ -n "$OPEN" ]; then
  printf '%s\n' "$OPEN"
elif grep -qE '^[[:space:]]*#+[[:space:]]*Review Disposition Ledger' <<<"$BODY"; then
  echo "open ledger rows: none"
else
  echo "no ledger block in the PR body"
fi
```

  Open rows are listed whatever the heading line looks like. When none is found, a PR body with no `## Review Disposition Ledger` heading prints `no ledger block in the PR body`, which says no ledger was consulted; `open ledger rows: none` means a ledger heading was found and no open row sits under it.

  On the `sidecar` backend the ledger is the newest comment on the work item whose first line is `## Review Disposition Ledger` ([references/state-backend.md](references/state-backend.md) § Where the review's records live), read with `bash "$SC" work view <W-n> --json`; the PR body carries no ledger there, so only its unticked lines come from the block above.
- **Every Concern the review printed that is not recorded as fixed, and every breaker verdict of `survived` or `not-run`.** Neither has a durable home: the Concerns are `/pre-merge` Phase 4's terminal output, and the verdicts are `/fix-findings`' report, except those a `/pre-merge` re-run recorded in the `## Fix Round Outcomes` block ([references/state-backend.md](references/state-backend.md) § Where the review's records live). Read them from this session's own record of those two. When the session holds neither, say "no review output in this session", because that is not an empty list. Show a Review-friendly Size Concern that the size read in [references/state-backend.md](references/state-backend.md) § A size Concern the human accepted prints as `size: accepted` as accepted, with the counts the read printed; it is information, and on its own it asks no question. When that read fails, say the size Concern's state is unknown.

When a read fails, say the open items are unknown rather than empty, and ask before going on. When every read succeeded and the list is empty, say so in the confirmation block. When it is not empty, show it and ask one question: **fix first**, **file as follow-ups, then merge**, or **merge as is**. Record a **merge as is** answer in the terminal with the list beside it. On `route: already merged` there is nothing left to hold back, so the list is information and the question is not asked.

**A menu pick starts this skill; it does not answer this step.** Choosing `/closeout` from another skill's menu is not the go-ahead to merge. Ask once, here, after the list, however the user came into this skill, except where the paragraph above says the question is not asked. Show the block below together with the list and the question, so the answer is given with the PR, the teardown and the base in view. A **merge as is** answer, or a **file as follow-ups, then merge** answer once the follow-ups are filed, is the confirmation the block waits for, so the user is not asked a second time; a **fix first** answer is not a go-ahead.

Tell the user, in one short block: which PR will merge, which worktree (if any) and branch will be torn down, and which base branch you will return to and pull. Wait for confirmation: where no question is asked it is a plain yes. If there is no PR on this branch, stop and route to `/pre-merge`.

### 2. Verify safety preconditions before any destructive step

If `state` is `MERGED`, there is nothing left to merge, so the mergeable, checks, and review preconditions below no longer apply, and the review-currency comparison is moot. The teardown is still destructive, so the fully-pushed checkbox below still holds: a commit made after the client merged exists only on this branch, and Step 6 would discard it. If it fails, stop and report it. If `@{u}` no longer resolves because the remote branch was deleted and pruned, run this check instead: `git log --oneline HEAD "^$(gh pr view <number> --json headRefOid -q .headRefOid)"` must exit 0 and print nothing, since a `^<rev>` argument excludes every commit reachable from `<rev>` ([git-log](https://git-scm.com/docs/git-log)); a commit it prints is one the merged PR never held, and a nonzero exit (for example the head commit was never fetched here) is a stop, because empty output alone does not show it ran. Then go to Step 3's release of the post-review edit lock.

The teardown is destructive; verify it is safe first (self-guard). All of these must hold:

- [ ] The feature branch is fully pushed — `git status` shows no unpushed commits, and `git log @{u}..` is empty.
- [ ] A PR exists for this branch and is mergeable (`mergeable` is `MERGEABLE`; `mergeStateStatus` is not `BLOCKED`/`DIRTY`).
- [ ] Required checks are green and review is approved (`reviewDecision` is `APPROVED`, or the repo does not require review and the user has explicitly accepted).
- [ ] The PR targets the repo's base, or a branch that has not merged as it stands. A stacked PR (one `/execute` branched from a sibling slice's branch) keeps targeting that branch after the sibling's PR merges, and the three checks above still pass, so merging it would land it on a branch that never reaches the base. The block below reads the PR's base, that branch's tip here, and the merged PRs whose head is that branch ([gh pr list](https://cli.github.com/manual/gh_pr_list), whose JSON fields include `headRefOid`). It stops only when the tip is a merged PR's head commit or an ancestor of it ([git merge-base --is-ancestor](https://git-scm.com/docs/git-merge-base)), so a long-lived branch that merged once and has moved on, a reused branch name, or a fork's branch of the same name does not stop it. It writes nothing:

```bash
# stacked-base check: is this PR's base branch, as it stands, a PR head that already merged? Read-only.
SC="<this skill's directory>/references/sidecar.sh"
unread() { echo "stacked-base check unread: ${1}; check the PR's base by hand"; exit 0; }
REPO_BASE="$(bash "$SC" base-ref --name --no-pr)" || unread "cannot read the repo's base"
PR_BASE="$(gh pr view <number> --json baseRefName -q .baseRefName)" && [ -n "$PR_BASE" ] || unread "cannot read the PR's base"
if [ "$PR_BASE" = "$REPO_BASE" ]; then echo "stacked-base check: the PR targets $REPO_BASE"; exit 0; fi
TIP="$(git rev-parse -q --verify "refs/remotes/origin/$PR_BASE^{commit}" || git rev-parse -q --verify "refs/heads/$PR_BASE^{commit}")" \
  || unread "$PR_BASE resolves to no commit here; run git fetch origin"
MERGED="$(gh pr list --head "$PR_BASE" --state merged --json number,headRefOid -q '.[] | "\(.number) \(.headRefOid)"')" \
  || unread "cannot list the merged PRs whose head is $PR_BASE"
while read -r N OID; do
  [ -n "$N" ] || continue
  if [ "$TIP" = "$OID" ] || git merge-base --is-ancestor "$TIP" "$OID" 2>/dev/null; then
    echo "stop: this PR targets $PR_BASE, which merged as PR #$N and has not moved since. Retarget it with: gh pr edit <number> --base $REPO_BASE, then re-run /pre-merge, since the diff against $REPO_BASE differs, then /closeout. On the sidecar backend, also clear the slice's recorded base: bash $SC work set <W-n> base \"\"" >&2
    exit 1
  fi
done <<<"$MERGED"
echo "stacked-base check: the PR targets $PR_BASE, which no merged PR carries as it stands"
```

  A `stop:` line is a failed precondition: relay it, and leave the retarget to the human ([gh pr edit](https://cli.github.com/manual/gh_pr_edit)). An `unread` line does not stop the closeout, and it is not a pass: on a forge `gh` cannot reach it always prints one, so name it in the report and let the human check the PR's base before going on.

If any precondition fails, stop and report which one — do not merge or remove anything. A failed precondition is a signal to return to review, not to force through. When the one that failed is review — `reviewDecision` is `CHANGES_REQUESTED` — the route back is `/respond-to-review`: it checks each comment against the code, the human decides what to fix and what to push back on, and the fixes go through `/fix-findings` and a `/pre-merge` re-run before `/closeout` is run again.

**Review currency — does the approval still cover *this* diff? (non-blocking)**

The three checkboxes above ask whether a review happened. None of them asks whether it covered the diff about to merge. In the intended linear flow those are the same question, which is exactly why the gap is invisible; in a real HITL session scope accretes on a branch *after* its review pass, and nothing connects the diff `/pre-merge` read to the diff `/closeout` merges. That is an inflow with no feedback loop (Meadows — the structural fix is to add the loop, not to exhort), and it quietly degrades "the PR was reviewed" into "an early version of the PR was reviewed" at the one moment the degradation matters most. Continuous Delivery states the rule plainly: the artifact you reviewed must be the artifact you ship.

Read the stamp `/pre-merge` Phase 4 left and compare it to the current head. It lives where `backend stamp` says, per [references/state-backend.md](references/state-backend.md): in the PR body, or in the sidecar.

```bash
git fetch --quiet
SC="<this skill's directory>/references/sidecar.sh"
case "$(bash "$SC" backend stamp)" in
  sidecar)
    REVIEWED_SHA=$(bash "$SC" stamp read "$(git branch --show-current)")
    HEAD_SHA=$(git rev-parse '@{u}' 2>/dev/null || git rev-parse HEAD) ;;
  github)
    REVIEWED_SHA=$(gh pr view <number> --json body -q .body \
      | sed -n 's/.*<!-- reviewed-at: \([0-9a-f]\{40\}\) -->.*/\1/p' | tail -1)
    HEAD_SHA=$(gh pr view <number> --json headRefOid -q .headRefOid) ;;
  *) echo "closeout aborted: sidecar.sh backend stamp failed; not guessing the github path" >&2; exit 1 ;;
esac
```

On the sidecar backend the head is the branch's upstream, which is what the forge will merge: the first precondition above already requires it to match the local head. It falls back to `HEAD` when the branch has no upstream. `stamp read` prints the same full 40-character OID the PR-body marker carries, or nothing, so everything below runs unchanged on either backend.

**Exactly 40 hex characters, compared by string equality.** Both halves of that sentence are load-bearing, because this marker is a contract that spans two skills. `/pre-merge` Phase 4 emits the full 40-character OID, and `headRefOid` is always 40 characters, so `\{40\}` is the only width that can ever compare equal — accepting a shorter one would let a malformed marker (a hand-edited body, a template placeholder substituted into the wrong half) parse successfully and then differ from `$HEAD_SHA` forever. `[[ "$REVIEWED_SHA" == "$HEAD_SHA" ]]` is the comparison: exact string equality on two full OIDs, never a prefix test. A marker the regex rejects yields an empty `$REVIEWED_SHA` and takes the "no stamp found" branch below, which degrades gracefully — far better than the "SHAs differ" branch crying wolf on a PR whose head never moved. In the Skill Kit repo, `scripts/test-review-currency-marker.sh` pins this round trip against both skills so the writer's format and this parser cannot drift apart silently.

Three outcomes, and only one of them interrupts:

- **The SHAs match** — string-equal full OIDs, so the reviewed diff *is* the merge candidate. Pass silently. Do not narrate it: this is the common case, and announcing a non-event every run is what turns a gate into wallpaper.
- **No stamp found** (`$REVIEWED_SHA` empty) — a hand-authored PR, an external contribution, a PR that predates the stamp, or a marker whose shape the regex above rejected. Note it in one line ("no `/pre-merge` stamp on this PR — review currency unknown") and continue. Absence of a stamp is not evidence of an unreviewed diff, and stopping on every un-stamped PR is precisely the alarm fatigue that gets a gate reflexively defeated (Meadows, *policy resistance*).
- **The SHAs differ** — two well-formed 40-character OIDs that are not string-equal, meaning commits landed after the review. Do not stop, and do not merge yet. Show the *magnitude* of what was added, so the decision is proportional to the size of the delta rather than to the bare fact of one:

  ```bash
  git diff --stat "$REVIEWED_SHA".."$HEAD_SHA"
  git log --oneline "$REVIEWED_SHA".."$HEAD_SHA"
  ```

  If `$REVIEWED_SHA` is not present locally — the branch was force-pushed and the reviewed commit was rewritten away — say so. The reviewed diff is unrecoverable, which is a *stronger* divergence signal than a measurable delta, not a weaker one.

  If it is present, whether the delta is a history-only rewrite is `/pre-merge` Phase 1 step 4's call, not this step's: it states the conditions. Do not restate them here. When that step reads the state as history-only, it re-stamps without reviewing again, so the re-review option below costs almost nothing. A re-stamp is still needed, because the git guardrail compares the stamp to the PR head at merge.

  **Name a `docs: compound` commit for what it contains, not for its subject line.** One post-stamp commit has a standing explanation available — the `docs/solutions/` entry `/compound`'s in-PR path commits onto the branch — and that explanation is the one most likely to get the menu below clicked through. It is only ever *half* available: `/compound` Phase 5 stages Phase 4's mechanism in the same commit, so a `docs: compound` subject covers both a docs-only entry and a commit that ships code. In the measurement behind chrislacey89/skills#336, four of ten past-stamp merges on one repo were compound commits and two of the four shipped code — a contract test rewritten to derive its coverage from the schema, and a new test file. Read the paths rather than the subject:

  ```bash
  git log --format='%H %s' "$REVIEWED_SHA".."$HEAD_SHA" \
    | sed -n 's/^\([0-9a-f]*\) \(docs: compound.*\)$/\1/p' \
    | while read -r sha; do
        outside=$(git show --name-only --format= "$sha" | grep -v -E '^(docs/solutions/|UBIQUITOUS_LANGUAGE\.md$)' || true)
        if [ -z "$outside" ]; then
          echo "$sha  docs-only /compound entry"
        else
          echo "$sha  'docs: compound' subject, but also touches:"
          printf '%s\n' "$outside" | sed 's/^/    /'
        fi
      done
  ```

  A commit the loop prints as a **docs-only `/compound` entry** is the expected post-stamp delta on the in-PR path, and saying so is worth one line — a divergence the operator cannot account for and one they can are different situations, and describing them identically is how the gate becomes wallpaper. It is still *unreviewed* unless the `/compound` handoff's `/pre-merge` re-run ran; naming it explains the delta, it does not discharge it. The root `UBIQUITOUS_LANGUAGE.md` counts with `docs/solutions/` here, because `/compound` Phase 1's Vocabulary check stages it in the same commit. A commit that prints **any other path** is a code delta like any other and gets no discount at all: say that the subject line is misleading and show the paths, so the menu below is answered on the diff rather than on the prefix.

  Then ask once, with a single `AskUserQuestion`, recommended option first:

  - **→ Re-review the delta with `/pre-merge` (recommended)** — put the added commits through the review dimensions, then re-stamp and return here. `/pre-merge` reads this same stamp itself and takes the post-stamp delta as its subject (its Phase 1 step 4), so there is no range to pass it; it falls back to the whole branch on the force-push case above and when a merge commit landed after the stamp.
  - **Merge anyway — I've seen these commits** — an explicit acknowledgement. Record it in the terminal when you run the Step 3 merge, so the choice is on the record rather than implicit.
  - **Stop — I want to look at this first** — leaves the PR unmerged and the workspace untouched.

  The platform's free-text "Other" option is the escape hatch — don't add one.

This precondition **never hard-blocks**. `/closeout` is HITL and non-blocking by design, and the fix here is making the divergence *visible* — not seizing the merge decision from the user.

The git guardrail makes the same comparison at the merge itself; its refusal condition, where it reads the stamp, and the limits on that read are stated once, in `/git-guardrails-claude-code` ("What Gets Blocked Conditionally"). So the **Merge anyway** branch above needs the opt-out named in Step 3.

**Commit messages, again, on the `sidecar` backend.** `/pre-merge` Phase 2 scanned the branch's commits before the PR opened. Commits that landed on the open PR after that (`/compound`'s in-PR commit, `/fix-findings` commits from `/respond-to-review`) were not scanned, and they reach the host with the squash or the PR's commit list. Scan the whole range again before the merge. The rule and the `--accept` escape are in [references/state-backend.md](references/state-backend.md) § Commit messages:

```bash
SC="<this skill's directory>/references/sidecar.sh"
case "$(bash "$SC" backend stamp)" in
  github) echo "backend is github: pack text in commit messages is the repo's own convention; skipping the scan" ;;
  sidecar)
    FP_RANGE=$(bash "$SC" range) || { echo "closeout aborted: sidecar.sh range failed" >&2; exit 1; }
    FP_ACCEPT=""   # short SHAs the operator confirmed are the client's own text (a /help route, a W-9 form); else empty
    FP_RC=0
    bash "$SC" footprint "$FP_RANGE" --accept "$FP_ACCEPT" >&2 || FP_RC=$?
    case "$FP_RC" in
      0) ;;
      1) echo "closeout aborted: the commit messages above carry pack text the client would read. Reword them, then run this block again. If the operator confirms a line is the client's own text, put that commit's short SHA in FP_ACCEPT." >&2; exit 1 ;;
      *) echo "closeout aborted: sidecar.sh footprint could not read the branch's commits" >&2; exit 1 ;;
    esac ;;
  *) echo "closeout aborted: sidecar.sh backend stamp failed; not guessing the github path" >&2; exit 1 ;;
esac
```

### 3. Merge the PR

If the PR already reports `MERGED`, skip the merge (the client merged it), and start at "Then release the post-review edit lock" below. On the `sidecar` backend this route matters: nothing else closes the slice's work item.

Merge with the repo's convention (squash is the common default; confirm if unsure). Let the merge delete the remote branch where the platform supports it, and **give the squash commit the PR body as its message**. Without `--body-file`, `gh` builds the squash message from the per-unit commit messages, so a reader who runs `git blame` months later lands on every fix-round message concatenated (bodies of 200–400 lines were measured across four repos on 2026-09-10) and never on the walkthrough `/pre-merge` Phase 2 wrote. That is also why authors put history in code comments: it was the only per-line record that survived the merge. `/execute` and `/compound` route incident history to the PR body on the promise that it lasts; this flag is what keeps the promise.

```bash
BODY_FILE=$(mktemp)
gh pr view <number> --json body -q .body > "$BODY_FILE"
gh pr merge <number> --squash --delete-branch --body-file "$BODY_FILE"   # or --merge / --rebase per repo convention
rm -f "$BODY_FILE"
```

**On the `sidecar` stamp backend the same block runs, and the body it passes is the PR's own description.** `/pre-merge` Phase 2 writes that description as plain text on this backend, so the squash commit carries no pack text. The review notes, the lineage, and the ledger stay on the work item: never paste them into `$BODY_FILE` or pass a body built from them, and record the **Merge anyway** acknowledgement in the terminal, not in the body. `scripts/test-guest-footprint.sh` runs this block after `/pre-merge`'s and fails on any pack marker in the body it passes.

On a diverged stamp the guardrail refuses that merge, for the reason given at the end of Step 2. Carry a **Merge anyway** decision across explicitly:

```bash
ALLOW_STALE_STAMP_MERGE=1 gh pr merge <number> --squash --delete-branch --body-file "$BODY_FILE"
```

Only after the user picked **Merge anyway** in Step 2. Reaching for the variable because a merge was refused, without going back through Step 2, is defeating the gate rather than passing it.

Confirm the PR now reports `MERGED` before touching the worktree:

```bash
gh pr view <number> --json state -q .state       # expect: MERGED
```

**Then release the post-review edit lock.** `/pre-merge` Phase 4 wrote
`.claude/.review-stamped` beside the review-currency stamp; the classification
hook reads it and refuses implementation writes while it exists and
`.claude/.fix-findings-active` does not. Once the PR is merged that review is
spent, and a flag left behind would lock the *next* branch on the strength of
this one's review. Remove it here, while the shell is still in the checkout that
holds it — after Step 5 removes the worktree there may be nothing left to reach,
and on a plain `git checkout -b` branch, or a host-owned worktree Step 5 skips,
the flag would otherwise survive indefinitely:

```bash
PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}"
rm -f "$PROJECT_DIR/.claude/.review-stamped"
SC="<this skill's directory>/references/sidecar.sh"
BRANCH="<the merged PR's local branch, as it was when /closeout started, before any merge in this step; empty only if /closeout started on an already-merged PR whose local branch was already gone>"   # judge existence at the start of /closeout, not now
case "$(bash "$SC" backend stamp)" in
  sidecar)
    [ -n "$BRANCH" ] || BRANCH="$(gh pr view <number> --json headRefName -q .headRefName)" \
      || { echo "stamp NOT cleared: cannot read the merged PR's head branch" >&2; exit 1; }
    bash "$SC" stamp clear "$BRANCH" ;;
  github) ;;
  *) echo "stamp NOT cleared: sidecar.sh backend stamp failed; once it answers, run: bash \"$SC\" stamp clear <branch>, where <branch> is the BRANCH line above, or the merged PR's head branch when that is empty" >&2; exit 1 ;;
esac
```

On the sidecar backend the stamp is spent with the review, so it is cleared here too, under the merged PR's local branch name, the one it was stamped under. That name is filled in, as `<number>` is, because no earlier block's shell variable reaches this one, and it is not read again here: `--delete-branch` removes the local branch ([`gh pr merge`](https://cli.github.com/manual/gh_pr_merge) says what it does and when), so `git branch --show-current` may by now name the base. The PR's head name is not a substitute, since a branch pushed under another name (`git push origin local:other`) was stamped under its local one. It is the fallback only when `/closeout` started on an already-merged PR whose local branch was already gone then, since the merge deletes the branch on the full route: fill `BRANCH` empty in that case, never with whatever branch the shell happens to be on (the base, or another feature branch's worktree), because `stamp clear` of another branch's name exits 0, leaves the merged branch's stamp, and can delete that other branch's live one. A stamp left behind would be read by a later branch reusing the name. On the `github` backend the stamp stays in the merged PR's body as its record.

**Then close the merged slices' work items.** On the `github` backend the `Closes #N` line `/pre-merge` wrote into the PR body closed the issue the PR body names at merge. On the `sidecar` backend nothing does, and an item left `open` is offered again by `work list --unblocked` and keeps gating every slice that lists it in `blocked_by` ([references/state-backend.md](references/state-backend.md)). The items to close are every slice not yet closed, `open` or `built`, whose `pr` field holds the merged PR's URL: several slices built on one branch share one PR, and `/pre-merge` Phase 2 records it on every `built` slice of the branch. Phase 2 also records the URL on whichever item Phase 1 was given, the slice or its PRD, so the block matches slices only and leaves a PRD that holds it untouched:

```bash
SC="<this skill's directory>/references/sidecar.sh"
case "$(bash "$SC" backend slices)" in
  github) echo "work item: none, Closes #N closed the issue the PR body names at merge" ;;
  sidecar)
    PR_URL="$(gh pr view <number> --json url -q .url)" && [ -n "$PR_URL" ] \
      || { echo "work item NOT closed: cannot read the merged PR's URL" >&2; exit 1; }
    IDS="$(bash "$SC" work list --state open)" \
      || { echo "work item NOT closed: work list failed" >&2; exit 1; }
    MATCH="" PRDS=""
    while IFS= read -r id; do
      [ -n "$id" ] || continue
      ROW="$(bash "$SC" work view "$id" --json | jq -er '"\(.kind) \(.pr // "")"')" \
        || { echo "work item NOT closed: cannot read $id" >&2; exit 1; }
      [ "${ROW#* }" = "$PR_URL" ] || continue
      case "${ROW%% *}" in
        slice) MATCH="$MATCH$id"$'\n' ;;
        *) PRDS="$PRDS $id" ;;
      esac
    done <<<"$IDS"
    if [ -z "$MATCH" ] && [ -n "$PRDS" ]; then
      echo "work item NOT closed: $PR_URL is recorded on PRD${PRDS}, not a slice; close the merged slice by hand" >&2
      exit 1
    fi
    if [ -z "$MATCH" ]; then
      echo "work item NOT closed: 0 open slices record $PR_URL as their pr: none" >&2
      exit 1
    fi
    # Several slices built on one branch share its PR: close every one.
    PARENTS=""
    while IFS= read -r W; do
      [ -n "$W" ] || continue
      bash "$SC" work close "$W" || { echo "work item NOT closed: work close $W failed" >&2; exit 1; }
      echo "work item: closed $W"
      PAR="$(bash "$SC" work view "$W" --json | jq -r '.parent // empty')"
      case $'\n'"$PARENTS" in *$'\n'"$PAR"$'\n'*) ;; *) [ -z "$PAR" ] || PARENTS="$PARENTS$PAR"$'\n' ;; esac
    done <<<"$MATCH"
    while IFS= read -r PRD; do
      [ -n "$PRD" ] || continue
      SLICES="$(bash "$SC" work view "$PRD" --json | jq -r '(.decomposed_into // [])[]')" \
        || { echo "parent $PRD: cannot read it; check its slices by hand" >&2; exit 1; }
      [ -n "$SLICES" ] || { echo "parent $PRD: records no decomposition; check its slices by hand"; continue; }
      OPEN=""; NOT_PLANNED=""
      while IFS= read -r s; do
        case "$(bash "$SC" work view "$s" --json | jq -r '"\(.state // "") \(.close_reason // "")"')" in
          "closed not-planned") NOT_PLANNED="$NOT_PLANNED $s" ;;
          "closed "*) ;;
          *) OPEN="$OPEN $s" ;;
        esac
      done <<<"$SLICES"
      if [ -n "$OPEN" ]; then echo "parent $PRD: still open:$OPEN"
      elif [ -n "$NOT_PLANNED" ]; then echo "parent $PRD: every slice is closed (not planned:$NOT_PLANNED)"
      else echo "parent $PRD: every slice is closed"; fi
    done <<<"$PARENTS"
    ;;
  *) echo "work item NOT closed: sidecar.sh backend slices failed" >&2; exit 1 ;;
esac
```

A refusal closes nothing, and none of them blocks the rest of the closeout. Relay the line and let the user close the right item with `work close W-<n>`: zero matches usually means the PR was never recorded on an item, and a match on a PRD means `/pre-merge` was given the PRD rather than the slice. More than one matching slice is not a refusal: they were built on one branch and merged in one PR, and each is closed and named. `parent <PRD>: every slice is closed` is not a close; a slice closed as not planned counts as closed and is named in that line, so the human sees what the PRD ships without. Offer `work close <PRD>` as a confirm, after `SYSTEM-OVERVIEW.md` Step 9's research-artifact check, which stays the human's; never run it from this block.

`.claude/.fix-findings-active` is not removed here — `/fix-findings` removes its
own flag on every exit path, and a copy still present at merge means that run
aborted without cleaning up. Say so rather than deleting it silently; it is the
one signal that the lock has been standing open.

### 4. Re-anchor the shell to the base checkout — BEFORE removing the worktree

**This is the load-bearing step.** If the current working tree is a linked worktree, move the shell to the base checkout *now*, while the worktree still exists, so nothing is removed out from under the running shell. Pick the re-anchor mechanism that matches how the session got into the worktree:

**If this same session entered the worktree via `EnterWorktree`** — `/execute` Step 0's fallback when no new session could be started (`pwd` reports a path under `.claude/worktrees/` and `EnterWorktree` was called earlier in *this* session) — re-anchor with the matching harness tool, not a bare `cd`:

`ExitWorktree { action: "keep" }` restores the shell to the base checkout (the directory the session was in before `EnterWorktree`) and, per the tool's contract, will *not* remove a worktree entered via `path`. Use `keep`, never `remove`: the worktree's branch is what just merged, and Step 5/6 own its teardown and pruning. Removal stays in Step 5.

**Otherwise** — a session that did not itself call `EnterWorktree` (the session `/execute` Step 0 hands off to, started inside the worktree, or a fresh `/closeout` session), or a plain `git checkout -b` checkout with no worktree — re-anchor with a bare `cd` (`ExitWorktree` only operates on worktrees its own session entered, so it is a no-op here):

```bash
cd "$(git worktree list --porcelain | awk '/^worktree /{print $(2); exit}')"
git rev-parse --show-toplevel    # confirm cwd is now the base checkout, not the worktree
```

If Step 1 showed the current tree *is* the base checkout (you were on a plain `git checkout -b` branch, not a worktree), there is no worktree to remove — skip to switching branches:

```bash
git switch <base-branch>
```

Either way, confirm the shell is no longer inside the feature worktree before proceeding. A session that was started inside the worktree may find its shell back there on the next command; if a fresh `pwd` reports the worktree again, prefix each command in Steps 5–8 with `cd <base checkout> &&`, so no command runs inside the worktree it removes.

### 5. Remove the worktree (only if one was created — skip when isolation is host-owned, Step 0)

Before removing it, note whether this session's project directory is that worktree. The path stops existing at the removal, so compare first:

```bash
if [ -z "${CLAUDE_PROJECT_DIR:-}" ]; then
  echo "project-dir-unknown: CLAUDE_PROJECT_DIR is not set in this shell, so the worktree being removed cannot be compared with this session's project directory"
elif [ "$(cd "<worktree-path>" && pwd -P)" = "$(cd "$CLAUDE_PROJECT_DIR" && pwd -P)" ]; then
  echo "project-dir: the worktree being removed is this session's project directory"
fi
```

The variable is only an inherited environment variable, and a shell can lack it. The shell is already back in the base checkout, so the base checkout's top-level directory says nothing about this session and is not a fallback. If the check printed the `project-dir-unknown:` line, tell the user in your report that it could not tell, and that the project hooks may stop running after the removal.

Now that the shell is anchored to the base checkout, removing the worktree is safe:

```bash
wt remove <worktree-or-branch>          # if worktrunk made the worktree
# or
git worktree remove <worktree-path>     # if plain git made it
```

When worktrunk made the worktree, remove it with `wt remove`: worktrunk's [hook docs](https://worktrunk.dev/hook/#hook-types) list `pre-remove` (cleanup before deletion, run in the worktree being removed) among the hooks it runs during `wt remove`, and `git worktree remove` is not a worktrunk command.

If the worktree has uncommitted or untracked changes you have not accounted for, `git worktree remove` will refuse — investigate rather than forcing `--force`. (Everything reviewed in the PR is already merged; anything left behind is unexpected.)

**When the worktree just removed was this session's project directory, say so and stop after cleanup.** That is the case when the check above printed its `project-dir:` line. Every project hook this session registered now points at a path that does not exist, so nothing project-level gates what this session does next. How the harness treats a hook command it cannot find is in the [hooks reference](https://code.claude.com/docs/en/hooks); do not rely on a project hook here. Finish Steps 6 to 8. Then print "This session's project hooks no longer run. Start the next piece of work in a new session." and offer no next step that continues in this session: Step 9's `/compound` and cleanup hand-offs become instructions for the new session, named and not run here.

### 6. Prune the merged branch (skip when isolation is host-owned, Step 0)

The local feature branch (and its now-`[gone]` remote-tracking ref) is dead weight after merge. Prune it:

```bash
git fetch --prune                        # drop the [gone] remote-tracking ref
B="<feature-branch>"; N="<pr-number>"
if ! git branch -d "$B" 2>/dev/null; then
  # A squash or rebase merge leaves the branch "not fully merged" in git's eyes.
  # Delete it only on proof that nothing on it is unmerged: the PR is merged and
  # the local tip is the exact commit the PR carried.
  LOCAL="$(git rev-parse --verify -q "refs/heads/$B")" || { echo "no local branch $B: nothing to prune"; exit 0; }
  if git worktree list --porcelain | grep -qxF "branch refs/heads/$B"; then
    echo "prune skipped: $B is checked out in a worktree; remove that worktree first" >&2
  else
    STATE="$(gh pr view "$N" --json state -q .state)" || { echo "prune skipped: cannot read the PR's state" >&2; exit 1; }
    PR_HEAD="$(gh pr view "$N" --json headRefOid -q .headRefOid)" || { echo "prune skipped: cannot read the PR's head" >&2; exit 1; }
    if [ "$STATE" = MERGED ] && [ "$LOCAL" = "$PR_HEAD" ]; then
      if git update-ref -d "refs/heads/$B" "$LOCAL"; then
        git config --remove-section "branch.$B" 2>/dev/null
        echo "pruned $B (merged as PR $N)"
      else
        echo "prune failed: update-ref could not delete $B" >&2; exit 1
      fi
    else
      echo "prune skipped: $B is at $LOCAL and the PR's head is $PR_HEAD (state $STATE); commits may exist only locally" >&2
    fi
  fi
fi
```

**Why this block and not a forced delete.** `git branch -d` deletes only a branch that is fully merged in its upstream or in `HEAD` ([git-branch](https://git-scm.com/docs/git-branch)), and a squash or rebase merge leaves the branch's own commits out of the base's history, so it refuses after one. The pack's git guard refuses the forced form by design, and it is not changed. `git update-ref -d <ref> <oldvalue>` deletes a ref "after verifying it exists with `<oldvalue>`" ([git-update-ref](https://git-scm.com/docs/git-update-ref)), so the delete fails rather than removing a branch that moved after the tip was read. It is honest only because of the proof in front of it: the PR's state is `MERGED` and the local tip equals the PR's head. A tip that differs is a commit the PR never carried; the block prints both commits and deletes nothing. With no `gh` reach the block cannot prove either, so it deletes nothing and exits nonzero: never delete without the proof. The branch's config section goes with it, as `git branch -d` would have removed it. Step 8's "Branch pruned" item is what catches a skipped prune. The block also runs on its own, with `B` and `N` filled in, for a branch whose PR was merged outside `/closeout`; it needs `gh` to prove the merge there as it does here.

`commit-commands:clean_gone` removes all `[gone]` branches and their worktrees in one pass — prefer it when several stale worktrees have accumulated (the recurring symptom this skill exists to stop). Do not reimplement what it already does.

### 7. Pull the base branch

Bring the local base up to date so it reflects the merge you just made:

```bash
git pull --ff-only       # fast-forward; resolves the merge into local base
```

### 8. Verify the clean end state (outcome, not activity)

Confirm the *outcome*, not that the steps ran. All must be true:

- [ ] On the base branch — `git branch --show-current` reports the base.
- [ ] Working tree clean — `git status --short` is empty.
- [ ] PR merged — `gh pr view <number> --json state -q .state` reports `MERGED`.
- [ ] On the `sidecar` backend, the work-item close ran: Step 3 printed `work item: closed` or its refusal was relayed to the user.
- [ ] Worktree gone — the feature worktree no longer appears in `git worktree list`. (N/A — host-managed — when isolation is host-owned, Step 0.)
- [ ] Branch pruned — the feature branch no longer appears in `git branch`. (N/A — host-managed — when isolation is host-owned, Step 0.)
- [ ] Remote branch gone — the branch Step 3's `--delete-branch` was supposed to delete is not on the remote (the command below exits **2**). This one is not N/A under host-owned isolation: the host owns the filesystem worktree, `gh` owns the remote branch.

```bash
git ls-remote --exit-code --heads origin refs/heads/<feature-branch>   # exit 2 = confirmed gone (pass); exit 0 = still on the remote (fail); anything else = could not check
```

**Why the remote gets its own check.** Every other item above passes while the remote branch survives — Step 3 confirms the PR reports `MERGED`, Step 6 prunes the local branch and its remote-*tracking* ref, and this list's "Branch pruned" reads `git branch`, which is local. None of them asks the remote. In the field `gh pr merge --delete-branch` aborted at its local step in a multi-worktree checkout (`'main' is already used by worktree`) *after* the remote merge had succeeded: the merge reported success, the branch deletion silently did not happen, and a fully green closeout ran over the top of it. `--exit-code` is what makes found and not-found distinguishable at all here; without it the command exits 0 in both states and the check reads as permanently clean.

**Read the number, not just its sign.** `--exit-code`'s documented contract (`git-ls-remote(1)`) only names status `2`, for "no matching refs" — that is the sole status this check should read as pass. Status `0` means the branch is still there. Every other status — an unreachable remote from an expired credential, a renamed `origin`, a transient network blip — is also non-zero and would misread as "gone" under a bare non-zero check, which silently reproduces the exact failure this item exists to close, one level down. If the exit status is neither `0` nor `2`, the check did not run; treat the item as open, fix the access problem, and re-run it rather than passing it.

Report the end state in one short block. If any check fails, say which and stop — a half-clean state is exactly the failure mode this skill exists to prevent.

### 9. Hand off

- If a durable lesson emerged from this work and was **not** already captured on the PR (per the PR-attachable `/compound` model), invoke `/compound` now, except when Step 5's check printed its `project-dir:` line, where Step 5 says how it is named instead. If the lesson already rode the PR, say so and skip it. `/closeout` never captures lessons itself.
- A teammate's review may hold such a lesson that this session never saw: `/respond-to-review` marks threads in its sidecar record as compound candidates (its Step 4 defines the mark). This block, the one `/compound` Phase 1 runs, lists them with the merged PR's number in place of `<pr-number>`. It writes nothing, except that `sidecar.sh path` creates the empty `review-responses/` folder when it is missing:

  ```bash
  SC="<this skill's directory>/references/sidecar.sh"
  PR=<pr-number>
  MARK='- **Compound candidate:** '
  ERR="$(mktemp)"
  if ! DIR="$(bash "$SC" path review-responses 2>"$ERR")"; then
    if grep -q '^SIDECAR MISS' "$ERR"; then
      echo "compound candidates: none marked"
    else
      echo "compound candidates: the sidecar could not be read"; cat "$ERR" >&2
    fi
  elif case "$PR" in ''|*[!0-9]*) true ;; *) false ;; esac; then
    echo "compound candidates: no PR number, no record read"
  elif [ ! -f "$DIR/pr-$PR.md" ]; then
    echo "compound candidates: none marked"
  elif ! LIST="$(awk -v mark="$MARK" '
      /^## Round [0-9]+ — / { id = "" }
      /^### [0-9]+\. .* — [^ ]+$/ { head = substr($(0), 5) }
      /^<!-- thread: id=[^ ]+ / {
        id = $(3); sub(/^id=/, "", id)
        if (!(id in at)) order[++n] = id
        at[id] = head
      }
      id != "" && index($(0), mark) == 1 { cand[id] = substr($(0), length(mark) + 1) }
      END { for (i = 1; i <= n; i++) if (index(cand[order[i]], "yes — ") == 1) print at[order[i]] " — " cand[order[i]] }' "$DIR/pr-$PR.md")"; then
    echo "compound candidates: the record for PR $PR could not be read"
  elif [ -z "$LIST" ]; then
    echo "compound candidates: none marked"
  else
    printf '%s\n' "$LIST"
  fi
  rm -f "$ERR"
  ```

  A listed thread is information for the judgment in the bullet above, never on its own a reason to invoke `/compound`.
- Closing the PRD and any remaining slice issues, and confirming the research artifact's frontmatter still reflects what shipped (superseding with a new dated artifact if a version bumped), is the cleanup prose in `SYSTEM-OVERVIEW.md` Step 9 — name it as the remaining tail work (on the `sidecar` backend Step 3 has already closed the merged slice's work item, and the PRD is closed only on the user's confirm); do not perform research-artifact supersession from here.

## Common Rationalizations

| Rationalization | Reality |
|---|---|
| "The PR looks fine, I'll just merge it without asking." | Merge is outward-facing and hard to reverse. `/closeout` always confirms intent first (Step 1). Auto-merge is an explicit non-goal. |
| "I'll `wt remove` first, then `cd` out of the trashed directory." | That is the exact slip this skill exists to prevent — it strands the shell inside a removed worktree and makes a `node_modules`-dependent Stop hook emit false `MODULE_NOT_FOUND` errors. Re-anchor to base *before* removing (Step 4). |
| "Verifying the steps ran is the same as verifying it worked." | Meadows' "seeking the wrong goal" — measuring activity, not outcome. Step 8 checks the actual end state: on base, clean tree, PR merged, worktree gone, branch pruned. |
| "There's a review on this PR, so the diff has been reviewed." | Only if nothing landed after it. `/pre-merge` stamps the SHA it reviewed; Step 2 compares that to the current head and shows `git diff --stat` of anything added since. A review of an earlier state is not a review of the release candidate (Continuous Delivery). |
| "I'll force the worktree removal — there's just some leftover state." | Everything reviewed is already merged; leftover state is unexpected. Investigate it rather than `--force`-ing it away. |
| "I'll close the PRD issue and refresh the research artifact while I'm here." | That is `SYSTEM-OVERVIEW.md` Step 9's job, not closeout's. On the `sidecar` backend Step 3 reports when every slice is closed, and the PRD close is offered as a confirm, never run. Performing research-artifact supersession from here duplicates and risks contradicting the canonical cleanup prose. Name it as remaining work and hand off. |
| "I'll capture the lesson in `docs/solutions/` as part of closing out." | That is `/compound`. Under the PR-attachable model the lesson may already be on the PR; if it isn't, hand to `/compound` — don't fold knowledge capture into closeout. |

## Red Flags

- About to run `wt remove` / `git worktree remove` while the shell's cwd is still inside that worktree.
- Merging before confirming the PR is pushed, mergeable, and approved (skipping Step 2).
- Merging a PR whose head has moved past its `<!-- reviewed-at: … -->` stamp without ever showing the user the post-review delta.
- A Stop hook or feedback loop suddenly reporting `MODULE_NOT_FOUND` / "cannot find module" for `biome`, `tsc`, or `vitest` right after a teardown — almost always a stranded cwd, not a real failure.
- Reporting "cleanup done" without the Step 8 outcome checks actually passing.
- `git worktree list` showing several stale feature worktrees — evidence the outflow loop is being skipped; this is the symptom closeout removes.
- Closeout closing the PRD, or any item other than the merged slices' work items on the `sidecar` backend, or performing research-artifact supersession, instead of deferring to `SYSTEM-OVERVIEW.md` Step 9.

## Verification

A run of `/closeout` is not complete until:

- the user explicitly confirmed the merge before it ran
- review currency was checked — the stamped SHA matched the merge candidate, the PR carried no stamp (noted and continued), or the post-review delta was shown and the user chose to re-review, acknowledge, or stop
- the PR reports `MERGED`
- the shell was re-anchored to the base checkout *before* the worktree was removed
- the feature worktree (if one existed) is gone from `git worktree list` and the merged branch is pruned — or, when isolation is host-owned (Step 0), teardown and pruning were correctly ceded to the host while the merge still ran
- the base branch was pulled and the working tree is clean on the base branch
- on the `sidecar` backend, every merged slice's work item reads `closed`, or Step 3's refusal was relayed to the user; the parent PRD was not closed without the user's confirm
- the end state was reported, and remaining tail work (`/compound` if a lesson is uncaptured, `SYSTEM-OVERVIEW.md` Step 9 issue-closing) was named in the handoff

## Handoff

- **Expected input:** a reviewed, mergeable PR created by `/pre-merge`, on a feature branch (in a worktree or a plain checkout)
- **Produces:** the PR merged, the worktree torn down, the merged branch pruned, the base branch pulled, and a verified clean end state — no filesystem state introduced; on the `sidecar` backend, also every merged slice's work item closed (Step 3)
- **May invoke:** `/compound` when a durable lesson emerged and was not already captured on the PR
- **Comes next by default:** `/compound` (only when an uncaptured lesson is worth recording) and the `SYSTEM-OVERVIEW.md` Step 9 cleanup prose (close the PRD and any slices still open, confirm research-artifact frontmatter). After that, the loop is closed — `/help` when you return to the repo. When Step 5's check printed its `project-dir:` line, these are named for the new session and not run here (Step 5).

**Next-step menu.** When Step 5's check printed its `project-dir:` line, show no menu: the tail is printed as instructions for the new session, as Step 5 says. Otherwise, with the merge done and a clean base reached, offer the tail as a menu rather than leaving it to recall (see `references/next-step-menu.md`). Present a single `AskUserQuestion` with the recommended step first, each option naming its outcome rather than just its skill: **→ `/compound` (capture a lesson from this change)** when an uncaptured lesson is worth recording, **`SYSTEM-OVERVIEW.md` Step 9 issue-closing still to do** when a PRD or slice issues remain, **Stopping here — clean base, nothing left open**, **`/help` (pick up the next piece of work)**. The last three are distinct destinations, not one state described three ways: `SYSTEM-OVERVIEW.md` Step 9's cleanup prose, ending the session, and asking what to start next. Each label leads with the act that distinguishes it, not with a shared word the reader has to scan past. Name `SYSTEM-OVERVIEW.md` Step 9 as remaining work; do not perform it from here. The platform's free-text "Other" option is the escape hatch — don't add one.
