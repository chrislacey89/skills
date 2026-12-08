---
name: execute
description: "Primary pipeline execution step after /prd-to-issues or for clearly scoped implementation work. Use to build, verify, and commit a concrete slice, delegating to /tdd for backend work and behavior-heavy frontend logic when red-green-refactor will reduce risk. Not for shaping or pre-merge review."
sources:
  secondary:
    - "The Checklist Manifesto — Atul Gawande"
    - "Extreme Programming Explained — Kent Beck"
    - "Continuous Delivery — Jez Humble & David Farley"
    - "The Twelve-Factor App — Adam Wiggins"
    - "Release It! — Michael Nygard"
    - "Growing Object-Oriented Software, Guided by Tests — Freeman & Pryce"
    - "Clean Code — Robert C. Martin"
    - "Explore It! — Elisabeth Hendrickson"
    - "Introduction to Software Testing — Ammann & Offutt"
---

# Execute

Execute a complete unit of work: plan it, build it, verify the actual outcomes, commit it.

## Invocation Position

This is a primary pipeline skill used after `/prd-to-issues` has produced a concrete slice, or when the user already has a clearly scoped implementation task.

Use `/execute` when the work is ready to build, verify, and commit.

Use HITL `/execute` when the slice still needs active user judgment, supervision, or acceptance decisions during implementation. Use AFK `/execute` only when the next slice is already durable in GitHub, unblocked, and legible from its issue, boundary map, and any linked research artifact (archive file or spike issue) or `docs/solutions/` context.

Legible to a reader holding none of it — which is what an AFK iteration is. `/prd-to-issues` §4's context completeness check is the gate behind that condition: it requires every AFK slice to carry a `### Context` block, or explicit empty declarations, before the issue is filed. A slice marked AFK with no such block was never checked against this condition, only assumed to meet it. Treat that as a reason to run the slice HITL, or to send it back through `/prd-to-issues`, rather than as a formality to wave through.

See **Step 0: Prerequisites** below for the mandatory Ralph auto-detection and TDD marker gates.

Do not use it to replace `/shape`, `/research`, or `/write-a-prd` when the problem or shape is still unresolved. Do not use it as a substitute for `/pre-merge` once implementation is complete and ready for review.

## Workflow

### 0. Prerequisites

**Issue-shape and blocker gate.** If the task is a GitHub issue, confirm it is a takeable slice before implementing it: still open, not an undecomposed PRD, not blocked, and not already being closed by someone else's open PR. One GraphQL read answers all four, and the block decides — do not judge any of it by eye. It runs first in Step 0, before the branch isolation gate, because it only reads and every stop verdict means no branch is needed: run after isolation, a stop leaves behind an empty worktree and a task-named branch that no PR will ever bring to `/closeout`.

```bash
N=<n>
VERDICT_JQ='
def lines: split("\n")[];
[inputs][0] | if (.errors // [] | length) > 0 then "unknown" else
.data.repository.issue as $i
| if $i == null or $i.number != $n or (($i.title // "") == "")
     or ($i.state | type) != "string"
     or ($i.body | type) != "string"
     or ($i.comments.nodes | type) != "array"
     or ($i.blockedBy.nodes | type) != "array"
     or ($i.closedByPullRequestsReferences.nodes | type) != "array"
     or ($i.comments.nodes | length) != ([$i.comments.totalCount, 100] | min)
     or ($i.blockedBy.nodes | length) != ([$i.blockedBy.totalCount, 50] | min)
     or ($i.closedByPullRequestsReferences.nodes | length) != ([$i.closedByPullRequestsReferences.totalCount, 20] | min)
  then "unknown"
  else
    ([$i.comments.nodes[].body | lines | select(test("^Decomposed into: #[0-9]+"))] | length > 0) as $decomposed
    | ([$i.body | lines | select(test("^#+ *(Appetite|Rabbit Holes|No-gos|User Stories|Implementation Decisions)\\s*$"; "i"))] | length > 0) as $prd
    | [$i.blockedBy.nodes[] | select(.state == "OPEN") | {number, title}] as $open_blockers
    | [$i.closedByPullRequestsReferences.nodes[] | select(.state == "OPEN" and .headRefName != $branch) | {number, headRefName}] as $in_flight
    | [$i.closedByPullRequestsReferences.nodes[] | select(.state == "MERGED") | {number, headRefName}] as $merged
    | if $i.state != "OPEN" then "closed \($merged | tojson)"
      elif $prd and ($decomposed | not) then "undecomposed-prd"
      elif ($open_blockers | length) > 0 then "blocked \($open_blockers | tojson)"
      elif ($in_flight | length) > 0 then "in-flight \($in_flight | tojson)"
      else "takeable ever_wired=\($i.blockedBy.totalCount) comments=\($i.comments.totalCount)"
      end
  end
end'
RESP=$(gh api graphql -F owner='{owner}' -F repo='{repo}' -F n="$N" -f query='
  query($owner: String!, $repo: String!, $n: Int!) {
    repository(owner: $owner, name: $repo) {
      issue(number: $n) {
        number title state body
        comments(last: 100) { totalCount nodes { body } }
        blockedBy(first: 50) { totalCount nodes { number title state } }
        closedByPullRequestsReferences(first: 20) { totalCount nodes { number state headRefName } }
      }
    }
  }') || RESP=null
jq -rn --argjson n "$N" --arg branch "$(git branch --show-current)" "$VERDICT_JQ" <<<"${RESP:-null}" || echo unknown
```

It prints exactly one verdict, and each one names its action:

- **`unknown`** — `gh` failed, the response carried GraphQL errors, the issue's own `number`, `title`, or `state` did not come back, a field came back missing, or a returned list is shorter than its own `totalCount` says it should be. **Stop.** Re-run once; if it is still `unknown`, tell the user the read failed. Never proceed on it: an empty answer looks exactly like an issue with no comments, no blockers, and no PRs, and every check below fails open on it. A session once built a duplicate implementation of an issue an open PR already closed, because its read came back without the comment that said so.
- **`closed [...]`** — the issue is no longer open. The list names the merged PRs that closed it, and is empty when it was closed by hand or by a PR that does not link it. **Stop and name them.** The work may already be on the base branch; the user decides whether to reopen the issue or file a new one. This check comes before the others, because none of them looks at the issue's own state: a closed issue whose closing PR merged has no open PR, so without it the gate reads `takeable`.
- **`undecomposed-prd`** — the body carries a shaped-pitch section heading (`Appetite`, `Rabbit Holes`, `No-gos`, `User Stories`, or `Implementation Decisions`) and no comment matches `^Decomposed into: #\d+`. **Stop.** Invoke `/prd-to-issues <this-issue-number>` to produce implementation-ready slices, then restart `/execute` against one of the child slice issues. A decomposed PRD falls through to the checks below; the operator should still have supplied the child slice's number rather than the PRD's. A heading added to the shaped-pitch template is added to the block's list in the same change.
- **`blocked [...]`** — the listed issues are open blockers. **Stop:** name them to the user and let them decide whether to work the blocker first, or to override because the dependency is stale or irrelevant to this slice. Do not start implementing and discover the gap halfway in.
- **`in-flight [...]`** — an open PR closes this issue and its head is not the current branch. **Stop and name it.** The user decides whether to continue that PR, take it over, or override because it is abandoned or only a partial fix.
- **`takeable ever_wired=<k> comments=<m>`** — proceed. Keep `comments=<m>` for Step 1's thread read.

**Read `ever_wired` before trusting an empty blocker list.** Empty has two causes: the slice genuinely has no open blockers, or the repo predates the edge wiring in `/prd-to-issues` §7 and has no edges at all. `totalCount` counts blockers in every state, so it separates them — `ever_wired > 0` means this slice *was* wired and its blockers have since closed, so the empty list is real. `ever_wired == 0` means no edge was ever written and the empty list proves nothing; if the issue body carries a prose `Blocked by #N` line, trust the prose and check those blockers' state by hand.

**The in-flight check sees only linked PRs.** `closedByPullRequestsReferences` lists PRs that close the issue through a `Closes`/`Fixes`/`Resolves` keyword or a manual link in the sidebar. A PR that only says `Refs #N`, or names the issue nowhere, is invisible to it, so `takeable` means no *linked* PR is open, not that nobody is working on the issue.

Note `state` here is the GraphQL enum — uppercase `OPEN`, not the REST endpoint's lowercase `open`.

**On a sidecar work item.** A task named `W-<n>` is a work item in the project's sidecar, not a GitHub issue ([references/state-backend.md](references/state-backend.md)). No `gh` command runs for it, here or in any later step: on a guest repo the tracker is the client's. This block reads it with `work view --json`, reads each `blocked_by` id the same way, and prints the same verdicts as the GraphQL gate:

```bash
SC="<this skill's directory>/references/sidecar.sh"
W="W-<n>"
SIDECAR_VERDICT_JQ='
[inputs][0] as $i
| if ($i | type) != "object" or $i.id != $w
     or ($i.body | type) != "string"
     or ($i.comments | type) != "array"
     or ($i.blocked_by | type) != "array"
     or ($i.state | type) != "string"
  then "unknown"
  else
    ((($i.decomposed_into // []) | length) > 0) as $decomposed
    | ($i.kind == "prd") as $prd
    | [$i.blocked_by[] | select($st[.] != "closed" and $st[.] != "built-in-head") | {id: ., state: $st[.]}] as $open_blockers
    | if $i.state == "closed" then "closed \([$i.pr // empty | select(. != "") | {pr: .}] | tojson)"
      elif $prd and ($decomposed | not) then "undecomposed-prd"
      elif ($open_blockers | length) > 0 then "blocked \($open_blockers | tojson)"
      elif ($i.pr // "") != "" then "in-flight \([{pr: $i.pr}] | tojson)"
      else "takeable ever_wired=\($i.blocked_by | length) comments=\($i.comments | length)"
      end
  end'
J="$(bash "$SC" work view "$W" --json)" || J=null
ST='{}'
while IFS= read -r b; do
  [ -n "$b" ] || continue
  BJ="$(bash "$SC" work view "$b" --json)" || BJ=null
  s="$(jq -r 'if .state == "closed" and .close_reason == "not-planned" then "not-planned" else .state // empty end' <<<"$BJ")"
  if [ "$s" = built ]; then
    # Met where its commits are: its branch is checked out, or that branch's tip
    # (refs/heads/<branch>, then refs/remotes/origin/<branch>) is an ancestor of HEAD.
    bb="$(jq -r '.branch // empty' <<<"$BJ")"
    tip="$(git rev-parse -q --verify "refs/heads/$bb^{commit}" || git rev-parse -q --verify "refs/remotes/origin/$bb^{commit}")"
    if [ -n "$bb" ] && { [ "$bb" = "$(git branch --show-current)" ] || { [ -n "$tip" ] && git merge-base --is-ancestor "$tip" HEAD; }; }; then
      s=built-in-head
    fi
  fi
  ST="$(jq -c --arg b "$b" --arg s "${s:-unreadable}" '. + {($b): $s}' <<<"$ST")"
done <<<"$(jq -r '(.blocked_by // [])[]?' <<<"$J")"
jq -rn --arg w "$W" --argjson st "$ST" "$SIDECAR_VERDICT_JQ" <<<"$J" || echo unknown
```

Each verdict takes the action listed above, with these differences:

- **`unknown`** — `work view` failed, or the item's `id`, `state`, `body`, `comments`, or `blocked_by` did not come back. Same rule: re-run once, never proceed on it.
- **`closed [...]`** — the item's `state` is `closed`. The list names its `pr` field when one is recorded. Same rule: stop and name it.
- **`undecomposed-prd`** — the item's `kind` is `prd` and `decomposed_into` is empty. The kind field decides, not the body's headings: a PRD whose body lacks the shaped-pitch headings is still undecomposed, and a slice never is (`work set` refuses `decomposed_into` on one). `/prd-to-issues` §8 writes that field, and `work set` replaces it on every write, so there is no "most recent comment" to pick.
- **`blocked [...]`** — names each blocker id with its state. A blocker that cannot be read prints as `unreadable` and gates like an open one, the same rule `work list --unblocked` applies to an id that does not exist. A blocker closed `--not-planned` prints as `not-planned` and gates, as it does in `work list --unblocked`: it was never built. A blocker that is `built` on this branch, or on a branch this one contains, is met, as `work list --unblocked` meets it: its commits are already under this slice. A `built` blocker anywhere else is named as `built` and gates, because its commits are not here to build on.
- **`in-flight [...]`** — the item's `pr` field is set. A sidecar has no `closedByPullRequestsReferences`, so the field is the only signal, and it carries no branch to compare with the current one. When the PR it names is the one this branch opened, continue; otherwise the GraphQL rule applies.
- **`takeable ever_wired=<k> comments=<m>`** — `ever_wired` counts every `blocked_by` id. Unlike on GitHub, `0` is a real empty list: `/prd-to-issues` writes `blocked_by` with the slice, so there is no pre-wiring repo for it to be confused with.

Skip this gate for one-off tasks not tied to a GitHub issue or a work item.

**Branch isolation gate.** Before any implementation work, ensure you are working on a clean branch created for this specific task — not a leftover feature branch from previous work.

**Isolation already provided — stand down (check this first, before the numbered rules).** Some environments hand the session a dedicated, isolated worktree+branch *before* `/execute` runs — Conductor workspaces, GitHub Codespaces, devcontainers, and similar hosts each provision "one workspace = one branch, auto-forked from the base," with setup scripts already run. When that is the case the pipeline does not own provisioning: creating a worktree here would nest one *inside* the host's, and the host's branch (named for the *workspace*, not the task) is not "stale." Read the environment's signal and cede the worktree to whoever already owns it (Norman — read the world's signifier instead of carrying an in-head assumption that the pipeline always provisions; Meadows — one actor per stock, so the pipeline *defers* rather than adding a competing manager).

Resolve the provisioning mode from `.claude/settings.json` `worktree.provisioning` — `"host" | "pipeline" | "auto"`, default `"auto"` when the key is absent (mirroring the existing `research.storage` precedent):

- **`host`** — isolation is host-owned. Stand down unconditionally.
- **`pipeline`** — the pipeline provisions. Skip this stand-down and run the numbered gate below.
- **`auto`** (default) — stand down if *either* signal fires:
  - a host environment variable describes *this* tree — the block below prints `host_owned=yes`. This is the cheapest, primary discriminator: the pipeline's only detection mechanism is Bash, and these vars are visible in the agent's shell. Presence alone is not enough: `CONDUCTOR_WORKSPACE_PATH` is inherited by any shell started under Conductor and can name a workspace of a different repository, so it counts only when it contains the current toplevel. (Do **not** detect via a `.conductor` directory in the cwd — Conductor keeps it under `$CONDUCTOR_ROOT_PATH`, not the workspace.)
  - the generic signal, in a **fresh** tree only — the second block below prints `tree=fresh`: the current working tree is not the repo's primary working tree, it has no commits past the base, and nothing is uncommitted. A worktree this pipeline made is also not the primary working tree, so the generic signal alone cannot tell a host's new workspace from another session's tree. A tree with commits or uncommitted changes already belongs to some task. `tree=used`, `tree=primary`, and `tree=unknown` do not stand down: run the numbered rules, where a branch named for this task continues and rule 3 stops on any other.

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

`CODESPACES` and `REMOTE_CONTAINERS` carry no path to compare and are read for presence; they are container-scoped, so a shell that sees them is inside the container whose repos they describe. The same block appears in `/closeout`, `/lfg`, and `/init-pipeline`, byte-identical, pinned by `scripts/test-host-signal-containment.sh` in the pack's own repo.

```bash
# fresh-tree: may the generic signal stand down here? Only in a fresh tree.
SC="<this skill's directory>/references/sidecar.sh"
BASE_REF=$(bash "$SC" base-ref) || BASE_REF=
top=$(cd "$(git rev-parse --show-toplevel)" && pwd -P)
primary=$(git worktree list --porcelain | sed -n '1s/^worktree //p')
primary=$(cd "$primary" 2>/dev/null && pwd -P) || primary=
if [ -z "$primary" ]; then
  echo "tree=unknown"
elif [ "$top" = "$primary" ]; then
  echo "tree=primary"
elif [ -n "$BASE_REF" ] && ahead=$(git rev-list --count HEAD --not "$BASE_REF") && dirty=$(git status --porcelain); then
  if [ "$ahead" = 0 ] && [ -z "$dirty" ]; then echo "tree=fresh"; else echo "tree=used ahead=$ahead"; fi
else
  echo "tree=unknown"
fi
```

`tree=unknown` means a read failed (the worktree list, the base ref, or the status); it does not stand down, because the numbered rules are the safe side of the answer. Untracked files count as uncommitted. `scripts/test-host-signal-containment.sh` runs this block against the primary checkout, a fresh worktree, one with a commit past the base, one with an uncommitted file, and one whose base cannot be read.

When standing down: **skip worktree creation and the hand-off below, and work in place on the current branch.** The numbered rules below are already satisfied — in particular **rule 3 does not apply** to a stand-down from `host`, a host env var, or `tree=fresh` (a host-provisioned branch is neither base nor task-named, but it is not stale; do not nest a worktree and do not stop). A tree with history gets no such waiver, because it did not stand down. The host has already seeded git-ignored config and dependencies, so most of the "Worktree setup checklist" is informational only — spot-check `.env.local`/deps if a command fails, but do not re-provision. **Its git-hooks item is the exception and still applies.** Hosts provision *tracked* files plus dependencies; git hooks live in `.git/hooks`, which is per-worktree and untracked, so a host-provisioned workspace characteristically has none. Check that item even when standing down. Continue to recording where the slice starts, below. The exception is a session the hand-off below started in a worktree this pipeline created: it stands down from creating anything, but runs the whole checklist (see **Re-entry** under the hand-off).

This stand-down is deliberately *asymmetric* with `/closeout`'s teardown check. Inflow asks *"am I already isolated?"*, and the env-var hint settles that on its own. The generic signal settles it only in a fresh tree: with two sessions running, "am I isolated?" in a tree that already has history is the question "whose tree is this?", which the numbered rules answer and the generic signal cannot. That much of outflow's caution applies here too. The outflow question — *"who owns teardown?"* — is stricter still and cannot rely on the generic heuristic at all, because a pipeline-made worktree also satisfies toplevel ≠ primary; `/closeout` keys off the explicit setting or host env var only.

1. Check the current branch: `git branch --show-current`
2. If the current branch is the base branch (e.g., `main`, `prod`, `master`), create a new feature branch for this task.
3. If the current branch is a **different feature branch** (not the base branch and not a branch named for this task), you are on a stale branch from previous work, or on another task's. Do not commit new work here. **Exception:** if the current branch is a sibling slice branch named in this task's `Consumes from #N` declaration, you are intentionally about to fork from it for a stacked-PR slice — proceed. **Exception (host-provisioned):** if the stand-down check above fired, this branch is the host's isolated workspace branch — it is not stale; work in place. Otherwise stop, and give the user the way out: a branch named for this task resumes, so re-run on this task's branch, or from the base checkout so rule 2 starts one, rather than switching branches in a tree another task is using; and when a host made this tree (it arrived with commits and no host env var), set `worktree.provisioning` to `host` in `.claude/settings.json` and re-run.

**To create an isolated branch**, use one of these approaches (in order of preference):

- **Worktrunk** (if `wt` is available): `wt switch --create <branch-name>` — creates a new worktree + branch from the appropriate base and switches to it. A worktree isolates files only: it has no running stack or data of its own unless the project's hooks give it one, which `verify.runtime_check` (Step 4) checks. Use the `/worktrunk` skill for guidance.
- **Plain git**: `git checkout <base> && git checkout -b <branch-name>` — creates a new branch from the appropriate base in the current working directory.

The **appropriate base** is the repo's own base branch by default — whatever `bash "$SC" base-ref --name --no-pr` prints, with `SC` set to this skill's `references/sidecar.sh`. Do not assume `main`. For a slice with an unmerged `Consumes from #N` dependency that produces symbols this slice imports, branch from that sibling slice's branch instead so the stacked PR can target the sibling's PR (Hammant *Trunk-Based Development* Ch. 13: multiple PRs per story; the sibling's PR must still merge to the repo's base branch within 2 days).

Derive the branch name from the task: e.g., `issue-5-landing-page`, `w-12-landing-page`, `landing-page`, or the issue slug. Do not reuse branch names from previous work. Prefer a name that carries the issue number or work item id, since that is how a resumed session recognizes the branch as this task's under rule 3; on the `sidecar` backend the item's recorded `branch` field (below) names it too.

**Hand off to a fresh session in the worktree (when you created a worktree).** This paragraph and the list under it are the one statement of how a session gets into the worktree Step 0 creates; other files point here. Creating the worktree does not put this session inside it: `wt switch --create` resets the shell cwd back to the project root after each command. Do not move this session in with Claude Code's `EnterWorktree` tool by default. A session moved that way runs under the harness's worktree-isolation guard, which refuses many of the pack's own documented commands (a nested `$(git rev-parse --git-dir)`, marker `touch` blocks, multi-line blocks that mix `git` or `gh` with loops or command substitution) as too complex to verify (chrislacey89/skills#782, chrislacey89/skills#693). A session *started* inside the worktree is not isolated that way, and its working directory is the worktree from its first command.

- Create the worktree exactly as above. `wt switch --create` / `git worktree add` runs the worktrunk `pre-start` hooks that seed `.env.local` and dependencies; the hand-off does not replace them.
- Print the hand-off and stop. Give the human the folder to start a new session in, and what to type there to resume, with the real path, branch, and issue or work item filled in:

  ```
  cd <absolute-worktree-path>
  ```

  ```
  /execute <issue number or W-n>
  ```

  Tell them to start Claude Code in that folder with whatever command they usually launch it with (for example `claude`). Do not print a launcher yourself: this session cannot see how the human starts Claude Code, and a different launcher can start a different account or permission mode than the one they work in.

  Name the branch in the same message. Then end this run of `/execute`: no edits, commits, marker files, or sidecar writes from this session. The new session does all of them, starting with the setup checklist and the slice's `start_sha` below.
- **Re-entry.** The new session reaches this Step 0 again, already inside the worktree, and must continue rather than hand off a second time. It does, because nothing is created. Under `auto`, a worktree branched from the base arrives fresh (the hand-off ends this session before any edit or commit), so the stand-down fires on `tree=fresh`; one branched from a sibling slice, or one a hook has already written into, reads `tree=used` and continues through the numbered rules like a resumed session. A session that resumes later, once the slice has commits or uncommitted work, reads `tree=used` and does not stand down; it runs the numbered rules on the branch named for this task, which is neither the base (rule 2) nor a different branch (rule 3), so it continues in place. Under `pipeline`, rule 1 finds the branch named for this task the same way. Either way nothing is created and there is no new worktree to hand off. A worktree this pipeline created was not seeded by a host, so in that session run the whole Worktree setup checklist below, not the stand-down's reduced reading of it.
- **Fallback: `EnterWorktree`, only when the human says no new session can be started.** Call `EnterWorktree { path: <absolute-worktree-path> }` (the path is in `git worktree list`, since you just created it) and continue in this session. Expect the guard to refuse some documented blocks; run a refused block as separate simple commands rather than rewriting it.
- The **Plain git** option (`git checkout -b`, no worktree) creates the branch in the current checkout. There is no worktree, so there is no hand-off: work in place.

**AFK / headless.** Headless runs (AFK Ralph, cron) have no human to start a new session, so they neither hand off nor call `EnterWorktree`. They keep cwd-prefix discipline: the shell cwd resets to the project root after every Bash command, so prefix every Bash call in this session with `cd <absolute-worktree-path> &&`.

This worktree's teardown is owned by `/closeout` at the pipeline tail — after the PR merges, `/closeout` re-anchors the shell to the base checkout, removes the worktree, and prunes the merged branch. `/execute` is the inflow side of the worktree lifecycle; `/closeout` is the outflow. Step 6 cleanup below removes only the `.tdd-*` markers — it deliberately does not remove the worktree.

**After creating the worktree, set it up.** A new worktree inherits tracked files but not git-ignored ones (`.env.local`, per-worktree deps, build caches). Two paths:

**Preferred — configure once via worktrunk hooks** (`.config/wt.toml` in the project):

```toml
[pre-start]
copy = "wt step copy-ignored"
install = "pnpm install"
```

`pre-start` hooks are blocking — the worktree is not reported ready until they finish. Use `pre-start` (not `post-start`) for both, because `post-start` runs in the background and subsequent commands that need `.env.local` or `node_modules` will race the hook. See `/worktrunk` for the full recipe. One-time per project.

**Fallback — manual setup for plain `git worktree add`** (no worktrunk):

- `cp <source-repo>/.env.local <worktree>/.env.local` (and any other git-ignored config the project uses).
- Run the project's install command (`pnpm install`, `npm ci`, `pip install -r requirements.txt`, etc.) from the worktree.

**Worktree setup checklist (DO-CONFIRM — perform each step, then verify before proceeding).** Applies regardless of how the worktree was created:

- [ ] Git-ignored config copied — `.env.local` (and any other `.env.*`, `*.local`, or project-specific ignored config) exists in the worktree
- [ ] Dependencies installed — install command (`pnpm install`, `npm ci`, etc.) ran without error in the worktree
- [ ] Session is inside the worktree — `pwd` reports the worktree path (not the project root) because this session was started there by the hand-off, or, in the fallback only, entered it with `EnterWorktree { path }`. In an AFK/headless run, this item instead means the `cd <absolute-worktree-path> &&` prefix is being applied to every Bash call
- [ ] `$CLAUDE_PROJECT_DIR` scoping correct — if the project references this env var in scripts, verify it resolves to the worktree path, not the primary repo
- [ ] **Local git hooks are installed and their manager is on `PATH`** — `ls "$(git rev-parse --git-dir)/hooks/" | grep -v '\.sample$'` lists something, and the manager the repo declares (`lefthook`, `husky`, `pre-commit`, …) resolves. Hooks live in `.git/hooks`, which is **per-worktree and untracked**, so a fresh worktree inherits none of them — and the failure is silent in the worst direction: every commit succeeds, and every guarantee the repo documents at commit time simply did not run. If the manager is absent, either install it (`lefthook install`) or record in the Step 6 review notes that local gates were inactive for this branch, so nobody reads a green local run as the merge gate
- [ ] Classification marker absent — `.claude/.tdd-active`, `.claude/.tdd-skipped`, `.claude/.lfg-active`, and `.claude/.post-review-edit` do not exist in the worktree (fresh slate; Step 3 creates one), except a `.claude/.post-review-edit` naming the checked-out branch, a `stamp release` in progress ([Releasing the lock](references/state-backend.md#releasing-the-lock)): the block below leaves that one and removes one naming another branch

```bash
# Is a stamp release's record this branch's? Leaves it, or removes one another branch left.
REL="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}/.claude/.post-review-edit"
B="$(git branch --show-current)"
if [ -f "$REL" ]; then
  if [ -n "$B" ] && grep -qxF -- "branch=$B" "$REL"; then
    echo "release in progress: $REL names $B, so it is left for /pre-merge"
  else
    RB=$(sed -n 's/^branch=//p' "$REL"); [ -n "$RB" ] || RB="no branch"
    HERE="${B:-a detached HEAD}"
    rm -f "$REL" && echo "release record removed: it names $RB, not $HERE"
  fi
fi
```

- [ ] **Post-review lock flags absent, or the lock is this branch's own** — `.claude/.fix-findings-active` does not exist, and `.claude/.review-stamped` does not exist unless the block below kept it. Both normally belong to the *previous* branch's review: `/pre-merge` Phase 4 writes the first, `/fix-findings` writes the second, and `/closeout` and `/fix-findings` respectively remove them at the end of that branch. A leaked `.review-stamped` refuses every implementation write on this slice before it starts; a leaked `.fix-findings-active` holds the lock open for the whole slice, which is the silent direction. Delete a `.fix-findings-active` you find, and run the block below for `.review-stamped`. One case is not a leak: a branch reviewed with **Stamp only** (`/pre-merge`'s handoff menu) is stamped in the sidecar and gets no PR, so the next slice built on it starts under that branch's own lock. The block keeps the lock when the flag's `branch=` names the checked-out branch, or, for a flag whose `branch=` is missing (written before the flag carried it) or empty (stamped on a detached HEAD), when its `head=` is this checkout's `HEAD`, and removes it otherwise. A test on ancestry would keep such a flag on the base after a merge of the reviewed branch, and on every branch cut from there. It reads the flag and not the stamp, because both stamp backends write the flag the same way, and it prints who made the lock and when either way. A kept lock refuses this slice's edits until the human releases it with the `stamp release` command the block prints, which puts the reason on record and tells the next `/pre-merge` where its review starts. The block reads the lock from `$CLAUDE_PROJECT_DIR` as given, with no containment check, because the hook, `/pre-merge`'s writer and `stamp release` all name that folder, and a lock judged anywhere else is not the one the hook enforces. When `CLAUDE_PROJECT_DIR` does not contain this checkout, the lock this block keeps or removes is that other folder's, and the session-marker block below does not read the variable at all, since only `/execute` reads its marker

```bash
# Is the review lock the hook reads this branch's own? Prints nothing when there is none.
# The folder the classification hook reads, /pre-merge writes, and stamp release clears.
FLAG="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}/.claude/.review-stamped"
B="$(git branch --show-current)"
if [ -f "$FLAG" ]; then
  LB=$(sed -n 's/^branch=//p' "$FLAG"); LH=$(sed -n 's/^head=//p' "$FLAG")
  BY=$(sed -n 's/^by=//p' "$FLAG"); AT=$(sed -n 's/^at=//p' "$FLAG")
  WHO="made by session ${BY:-unknown} at ${AT:-unknown}"
  OWN=""; HERE="${B:-a detached HEAD}"
  RELEASE="To edit past it, the human runs: bash \"<this skill's directory>/references/sidecar.sh\" stamp release ${B:-<branch>} --reason \"<why>\""
  if [ -n "$LB" ]; then
    [ "$LB" = "$B" ] && OWN=yes
  elif [ -n "$LH" ] && [ "$LH" = "$(git rev-parse HEAD 2>/dev/null)" ]; then
    # No branch= line, or an empty one: only the reviewed head itself keeps it.
    OWN=head
  fi
  if [ "$OWN" = yes ]; then
    echo "review lock kept: it names $B ($WHO). $RELEASE"
  elif [ "$OWN" = head ]; then
    echo "review lock kept: it carries no branch, and its head is this checkout's HEAD ($WHO). $RELEASE"
  elif [ -n "$LB" ]; then
    rm -f "$FLAG" && echo "review lock removed: it names $LB ($WHO), not $HERE, so it was left over from another branch"
  else
    rm -f "$FLAG" && echo "review lock removed: it carries no branch, and its head is not this checkout's HEAD ($WHO), so it was left over from an earlier review"
  fi
fi
```

**One session per checkout.** A second `/execute` in the same worktree is not otherwise detected: both sessions write to one tree, and one's commits land on the other's slice. So once the session is in the checkout this slice is built in, write `.claude/.session` at that checkout's top level, never under `$CLAUDE_PROJECT_DIR`: only `/execute` reads the marker, so no other reader has to name the same folder, and an inherited `CLAUDE_PROJECT_DIR` can name another checkout. The marker holds this session's id (`by=`, the id Claude Code sets as `CLAUDE_CODE_SESSION_ID` for Bash commands, per its [environment variables](https://code.claude.com/docs/en/env-vars)), the time in UTC (`at=`) and the slice (`slice=`). When the file is another session's and under 12 hours old, the block stops and prints who holds it, since when, and for which slice. Ask the human one question: take over, or pick another slice. **Take over** runs the block again with `TAKE_OVER="yes"`, which rewrites the marker to this session and continues; the other session is not told. A marker 12 hours old or older, or this session's own, is rewritten and the run continues. An empty or missing `by=` means the maker is unknown, so it is never this session's and the age rule decides; an `at=` that is missing, not in the `YYYY-MM-DDTHH:MM:SSZ` form the block writes, or does not parse counts as under 12 hours. An AFK run has nobody to ask, so on a stop it stops and reports the line. The marker is not a classification marker: the hook never reads it. Step 6 removes it, and so does the exit a run takes when it cannot finish the slice. A project set up before `/init-pipeline` § 6 listed the marker does not ignore it, and the hook check below never re-runs § 6 for it, since the hook reads no such path; a marker a crashed run leaves is then an untracked file, and `git worktree remove` refuses a worktree with untracked files ([git-worktree](https://git-scm.com/docs/git-worktree)). So when [`git check-ignore`](https://git-scm.com/docs/git-check-ignore) says the marker is not ignored, the block adds the line to the repository's own `info/exclude`, which is never committed, rather than to `.gitignore`, whose edit would be one more uncommitted change.

```bash
# Is another session running /execute in this checkout? Writes this session's marker, or stops.
MARK="$(git rev-parse --show-toplevel)/.claude/.session"
SLICE="<the W-<n> or issue number this run builds, or a short name for a one-off task>"
TAKE_OVER=""   # "yes" only after the human chose take over
if [ -f "$MARK" ] && [ "$TAKE_OVER" != yes ]; then
  BY=$(sed -n 's/^by=//p' "$MARK"); AT=$(sed -n 's/^at=//p' "$MARK"); FOR=$(sed -n 's/^slice=//p' "$MARK")
  if [ -z "$BY" ] || [ "$BY" != "$CLAUDE_CODE_SESSION_ID" ]; then
    THEN=""   # GNU date -d reads free text ("yesterday", "" as midnight), so only the written shape is parsed
    if printf '%s\n' "$AT" | grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$'; then
      THEN=$(date -u -j -f '%Y-%m-%dT%H:%M:%SZ' "$AT" +%s 2>/dev/null || date -u -d "$AT" +%s 2>/dev/null)
    fi
    if [ -z "$THEN" ] || [ $(( $(date +%s) - THEN )) -lt 43200 ]; then
      echo "session marker: held by session ${BY:-unknown} since ${AT:-unknown} for ${FOR:-unnamed}. Ask: take over, or pick another slice." >&2
      exit 1
    fi
  fi
fi
mkdir -p "$(dirname "$MARK")" && printf 'by=%s\nat=%s\nslice=%s\n' "$CLAUDE_CODE_SESSION_ID" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$SLICE" > "$MARK"
git check-ignore -q -- "$MARK"; IGN=$?   # 0 ignored, 1 not ignored, 128 not in this repository
if [ "$IGN" -eq 1 ]; then
  EXCL="$(git rev-parse --path-format=absolute --git-common-dir)/info/exclude"
  mkdir -p "$(dirname "$EXCL")" && printf '%s\n' '.claude/.session' >> "$EXCL" && echo "session marker: ignored in $EXCL"
fi
```

**Record where the slice starts.** On `takeable`, once the branch this slice will be committed on is checked out and before its first commit, record `HEAD` as the work item's `start_sha`. `sidecar.sh range` reads it, so `/pre-merge`'s first review and `/fix-findings`' round count cover this slice's commits rather than every slice on a long-lived branch. A start already recorded is kept: a later iteration on the same slice must not move it forward past commits the slice already made, and a start a fold or rebase rewrote is not re-anchored either (`range` falls back to the base and says so):

```bash
SC="<this skill's directory>/references/sidecar.sh"
W="W-<n>"
J="$(bash "$SC" work view "$W" --json)" || { echo "start not recorded: cannot read $W" >&2; exit 1; }
if [ -z "$(jq -r '.start_sha // empty' <<<"$J")" ]; then
  bash "$SC" work set "$W" start_sha "$(git rev-parse HEAD)" || { echo "start not recorded on $W" >&2; exit 1; }
else
  echo "start_sha already recorded on $W: $(jq -r .start_sha <<<"$J")"
fi
B="$(git branch --show-current)"
[ -z "$B" ] || bash "$SC" work set "$W" branch "$B"
STACKED_ON="<the sibling slice branch this slice was branched from, else empty>"
[ -z "$STACKED_ON" ] || bash "$SC" work set "$W" base "$STACKED_ON" || { echo "base not recorded on $W" >&2; exit 1; }
```

The `branch` lines record the checked-out branch as the item's `branch` on every run of this block, not only the first, so an item whose start is already recorded still gets it and an item that moved to another branch is corrected. `sidecar.sh trace` and `work list --branch` read it. The field says where the item is being built, and it does not identify the item: several slices can share a branch, and a branch name is reused after a merge.

The `STACKED_ON` lines record the sibling branch as the item's `base` when this slice was branched from one (above). `sidecar.sh base-ref` then answers that branch on this one, so `/pre-merge`'s ranges and its PR target the sibling without anyone typing it in ([references/state-backend.md](references/state-backend.md) § Work items). Leave it empty for a slice branched from the repo's base, and on a later run, which keeps the base already recorded.

On the `github` backend there is no work item to hold these fields, and `range` reviews from the base.

**Ralph auto-detection gate.** Evaluate all three conditions:

- [ ] The task comes from a GitHub issue (not a one-off verbal request)
- [ ] The issue has multi-slice scope (PRD, big-batch appetite, or multiple user stories)
- [ ] No `ralph-once.sh` or `ralph.sh` exists in the repo root

If all three are true, invoke `/setup-ralph-loop` now. Do not proceed to Step 1 until Ralph setup is complete or the conditions are not met.

**Pipeline hooks gate.** The hook file existing is not the same as the hook carrying the post-review edit lock, and this gate tests both. A project that ran `/init-pipeline` before the post-review edit lock shipped carries a hook that never reads `.claude/.review-stamped`: the lock is inert there, and a `/fix-findings` fixer holding `.claude/.fix-findings-active` is refused anyway — by the classification clause, under a message that names `/tdd` and never names the route the fixer is standing on. Both halves fail silently, which is why an existence-only check is not enough: an inert lock looks from the outside exactly like a branch nobody edited after review.

```bash
HOOK="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}/.claude/hooks/enforce-classification.sh"
# Every path the hook's own clause 1 tests, one per line. A path missing from
# this list is a boundary this gate cannot see, so an install predating it
# reports current forever. scripts/test-lfg-marker.sh section 7 pins this list
# against that clause; add a path here in the commit that adds it there, or the
# suite fails.
GATE_TERMS=".claude/.review-stamped
.claude/.tdd-active
.claude/.tdd-skipped
.claude/.lfg-active
.claude/.post-review-edit"
# Every `# gate: <name>` sentinel in the hook body, one name per line: a clause
# that adds no path above, so GATE_TERMS cannot see it. scripts/test-lfg-marker.sh
# section 10 pins this list against those sentinel lines.
GATE_SENTINELS="project-scope
ignored-paths
skip-record"
if [ ! -f "$HOOK" ]; then
  echo "hooks-absent"
else
  missing=""
  while IFS= read -r term; do
    [ -n "$term" ] || continue
    grep -qF -- "$term" "$HOOK" || missing="$missing $term"
  done <<EOF
$GATE_TERMS
EOF
  while IFS= read -r s; do
    [ -n "$s" ] || continue
    grep -qxF -- "# gate: $s" "$HOOK" || missing="$missing gate:$s"
  done <<EOF
$GATE_SENTINELS
EOF
  if [ -n "$missing" ]; then
    echo "hooks-stale"
    echo "missing:$missing" >&2
  else
    echo "hooks-lock-present"
  fi
fi
```

`hooks-absent` and `hooks-stale` both mean **invoke `/init-pipeline` now**, and do not proceed to Step 1 until it reports. The first scaffolds enforcement hooks into a project that has none. The second re-scaffolds § 2's hook body over an existing install and re-runs § 6's `.gitignore` append, which that install never ran for the lock's two flags — without it both land as untracked files that can be committed, holding the lock shut or open across every future branch in that repo. `/init-pipeline` § 2 carries an existing `IMPL_PATTERNS` line through a re-scaffold rather than re-asking, so an upgrade does not reset a trigger surface the project customized. The sidecar is `/init-pipeline` § 8's concern, and its gate there decides whether it is created. `hooks-lock-present` proceeds.

**What this gate cannot see, since its third verdict would otherwise read as a claim it does not make.** It greps for every path the hook's own clause 1 tests, so it recognizes one version boundary per path and reports which side of each an install is on. That is sound in one direction only. A hook missing any of those terms predates it; but once a project has been upgraded the terms are there forever, so a *later* change to `/init-pipeline` § 2's hook body that adds no new path — a reordering, a rewritten refusal message, a fix to a clause's logic — still reports `hooks-lock-present` and is never distributed by this gate. The third verdict is therefore named for the terms it found rather than for currency, which the check cannot establish. A change that adds a capability rather than a path, like the clause that keeps the hook from gating writes outside `$CLAUDE_PROJECT_DIR`, gets its own boundary by carrying a `# gate: <name>` sentinel line in the hook body and its name in `GATE_SENTINELS`; an install without the line reports `hooks-stale` and names `gate:<name>` on the `missing:` line.

`GATE_TERMS` and `GATE_SENTINELS` are the whole of that claim. `scripts/test-lfg-marker.sh` section 7 pins `GATE_TERMS` against the hook's clause 1 and section 10 pins `GATE_SENTINELS` against the hook's sentinel lines, so a marker or a sentinel added to the hook and not to its list (or the reverse, for a sentinel) fails the suite in the commit that adds it. That replaces the rule this paragraph used to state in prose — *give the boundary its own term, in the commit that introduces it* — which chrislacey89/skills#370 read and did not follow, shipping `.claude/.lfg-active` with no distribution term and leaving it inert in every project installed before it (chrislacey89/skills#385). A distribution boundary that is neither a new path nor a new sentinel still has no mechanism: a change that should reach existing installs and adds neither is invisible to this gate, as the paragraph above says.

**Guard resolver check.** `/git-guardrails-claude-code` installs `block-dangerous-git.sh` with a copy of `sidecar.sh` beside it, and the guard reads a sidecar review stamp through that copy. The copy updates only when someone re-runs that skill, so a guard installed before the resolver existed has none, and one whose copy has fallen behind the stamp format finds no stamp. Both fail open: the merge goes through unchecked, on exactly the guest repos whose PR body never carries a stamp. The guard script changes on its own too, and an install older than the pack's lacks the refusals added since. This check compares both of the project's files with this skill's bundled copies and names any that differ on stderr.

```bash
GUARD_DIR="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}/.claude/hooks"
BUNDLED="<this skill's directory>/references/sidecar.sh"
BUNDLED_GUARD="<this skill's directory>/references/block-dangerous-git.sh"
if [ ! -f "$GUARD_DIR/block-dangerous-git.sh" ]; then
  echo "guard-absent"
else
  stale=""
  cmp -s "$BUNDLED" "$GUARD_DIR/sidecar.sh" || stale="$stale sidecar.sh"
  cmp -s "$BUNDLED_GUARD" "$GUARD_DIR/block-dangerous-git.sh" || stale="$stale block-dangerous-git.sh"
  if [ -z "$stale" ]; then
    echo "guard-current"
  else
    echo "guard-stale"
    echo "stale:$stale" >&2
  fi
fi
```

`guard-stale` means tell the user which file differs and offer to re-run `/git-guardrails-claude-code` at project scope, which copies the pair afresh; in an AFK iteration, record it in the Step 6 review notes instead. A guard the user edited locally reports stale too, and the re-run replaces the installed script, local edits included, so it is theirs to decline. It does not hold Step 1. `guard-absent` and `guard-current` proceed. A guard installed at global scope is not inspected here. `scripts/test-git-guardrails.sh` runs this block against each case.

**TDD classification gate.** Step 3 requires classifying the work before writing any code. `/tdd` creates `.claude/.tdd-active` with a `!` command the harness runs when the skill loads, without the model, except in auto mode for a command that would need approval, where the skill loads with an instruction for the model to run it instead ([Claude Code skills docs](https://code.claude.com/docs/en/skills)), so count the marker as created once its `TDD marker created` line has printed; visual frontend creates `.claude/.tdd-skipped`; `/lfg` creates `.claude/.lfg-active`; `sidecar.sh stamp release` creates `.claude/.post-review-edit`. A PreToolUse hook blocks all `.ts` file writes unless one of these markers exists, the skip marker only while its record holds, as `/init-pipeline` § 2 states. Step 6 removes every one of them after commit.

**Trivial-task exception.** A single-commit cleanup unrelated to active feature work may skip classification by writing `.claude/.tdd-skipped` with the block in the rule below. The four conditions that all have to hold, and what to do when one does not, are stated once in [references/trivial-task-rule.md](references/trivial-task-rule.md).

**Assumptions validation gate.** If the task is a GitHub issue with an "Assumptions from Parent PRD" section, spend 60 seconds checking each listed assumption against current reality before proceeding. For each:

- Is the external service still available at the expected API and pricing tier?
- Does the parent PRD's approach still hold given what you now know?
- Are the packages this slice depends on still at compatible versions *and entrypoints*? A subpath swap (e.g. `pkg` → `pkg/http`, or any `pkg/<sub>` → `pkg/<other-sub>`) for a multi-runtime package is a runtime-affecting change disguised as a type-only diff — treat it as an assumption shift, not a free-pass type-equivalent edit.

If all assumptions still hold, proceed to Step 1. If any assumption has changed, stop and flag it to the user — this slice needs a targeted `/research` + mini-PRD cycle before execution, not a patch during implementation. Do not proceed with stale assumptions and attempt to work around them mid-execution.

Skip this gate entirely for one-off tasks without an "Assumptions from Parent PRD" section.

**Parent-PRD amendment gate.** A PRD can be edited after `/prd-to-issues` cut its slices, and nothing carries the edit into the slice bodies. A slice whose acceptance criterion predates a tightened rule is implemented, tested, verified and reviewed against the older wording, because every one of those steps reads the slice. This gate runs on every slice with a `## Parent PRD` section, whether or not it has an assumptions section. On a run that finds nothing it costs one read: it compares the time the PRD body was last edited with the time of the latest `Decomposed into:` comment on it (`/prd-to-issues` §8). `lastEditedAt` moves on body edits and not on comments ([GraphQL: Issue](https://docs.github.com/en/graphql/reference/objects#issue)):

```bash
N=<n>
AMEND_JQ='
[inputs][0] | if (.errors // [] | length) > 0 then "unknown" else
.data.repository.issue as $p
| if $p == null or $p.number != $prd
     or ($p | has("lastEditedAt") | not)
     or ($p.comments.nodes | type) != "array"
     or ($p.comments.nodes | length) != ([$p.comments.totalCount, 100] | min)
  then "unknown"
  else
    ([$p.comments.nodes[] | select([.body | split("\n")[] | select(test("^Decomposed into: #[0-9]+"))] | length > 0) | .createdAt] | max) as $decomposed
    | if $decomposed == null then "no-decomposition-record"
      elif $p.lastEditedAt != null and ($p.lastEditedAt | fromdateiso8601) > ($decomposed | fromdateiso8601)
        then "prd-edited-after-decomposition edited=\($p.lastEditedAt) decomposed=\($decomposed)"
      else "prd-unchanged"
      end
  end
end'
if ! SLICE_BODY=$(gh issue view "$N" --json body -q .body); then
  echo unknown
else
  PRD=$(printf '%s\n' "$SLICE_BODY" | awk '/^## Parent PRD[[:space:]]*$/ { on = 1; next } on && /^## / { exit } on && match($(0), /#[0-9]+/) { print substr($(0), RSTART + 1, RLENGTH - 1); exit }')
  if [ -z "$PRD" ]; then
    echo no-parent-prd
  else
    RESP=$(gh api graphql -F owner='{owner}' -F repo='{repo}' -F n="$PRD" -f query='
      query($owner: String!, $repo: String!, $n: Int!) {
        repository(owner: $owner, name: $repo) {
          issue(number: $n) {
            number lastEditedAt
            comments(last: 100) { totalCount nodes { body createdAt } }
          }
        }
      }') || RESP=null
    jq -rn --argjson prd "$PRD" "$AMEND_JQ" <<<"${RESP:-null}" || echo unknown
  fi
fi
```

- **`prd-unchanged`** or **`no-parent-prd`**: proceed.
- **`prd-edited-after-decomposition`** or **`no-decomposition-record`**: read the PRD's current body and compare it with this slice's acceptance criteria and boundary map. With no decomposition record there is no boundary to compare against, so the gate does the read. A conflict is any criterion or declaration the PRD now tightens, loosens, or replaces. On a conflict, **stop**. Quote both texts to the user and route to `/correct-course`, which updates the slice bodies and re-posts the `Decomposed into:` comment that clears this gate. Do not implement to either text in the meantime. In an AFK iteration, post the two quotes as a comment on the slice issue and exit. With no conflict, proceed, and record the edit and the comparison under **Assumptions that shifted** in the Step 6 review notes.
- **`unknown`**: re-run once. If it is still `unknown`, tell the user the read failed, and do the PRD comparison by hand rather than proceed on it.

`scripts/test-prd-amendment-gate.sh` runs this block against a stubbed `gh` for each verdict, and pins its `Decomposed into:` matcher to the issue-shape gate's.

On a sidecar work item this gate has no timestamp to read: work items record `created` and nothing later. Step 1's sidecar block already prints the parent PRD's body, so on that backend do the comparison above there, every time.

**Un-discharged feasibility check (advisory).** If the task's research artifact (archive file or spike issue) still carries `Uncertain` or `Speculative` assumptions whose verdicts are cheaply settled by 10 lines of throwaway code — does the library actually expose this, does the streaming path emit partial tags, does this format render where we need it — surface them now and suggest `/prototype` FEASIBILITY before main implementation. This is advisory, not blocking (per XP's *slack* principle); the user may have a reason to proceed and discover the answer mid-implementation. But the cost asymmetry is real (XP's *Defect Cost Increase*): a spike at this moment costs minutes, while the same assumption discovered mid-implementation costs hours of pivot. State the un-discharged assumptions explicitly and let the user decide. Skip this check for one-off tasks without a research artifact or when every assumption is already tagged `Verified` / `Refuted`.

**Consumes verification gate.** Only for issue-based slice work. If the task comes from a GitHub issue created by `/prd-to-issues`, and its `## Boundary Map` / `### Consumes` section references an already-closed upstream slice, spend 60 seconds verifying each listed symbol exists at the declared path in the current tree. This catches upstream boundary-map drift before implementation starts.

For each Consumes entry:

1. If it names a file path — check the file exists.
2. If it names a function, type, or exported symbol — grep for the export.
3. If it names a shape (e.g. "Effect Layer", "Zod schema", "React component", "Context provider") — confirm the *shape* matches, not just the name. A pure helper function does not satisfy a claim of "Effect Layer." A plain object does not satisfy a claim of "Zod schema."
4. If the Consumes entry names a typed symbol from a sibling slice (per `/prd-to-issues` Boundary Map guidance), confirm the consumer code derives its input type from the producer via `import type` (or the language's equivalent) rather than re-declaring the shape. A local re-declaration that happens to match the producer is a DRY violation that will silently drift when the producer evolves; the typed import is the structural fix that makes that drift class impossible.

If any Consumes symbol is missing or wrong-shaped, **stop**. The upstream boundary map is stale. Choose one of:

1. **Expand scope in this slice** to fill the gap. Note the expansion in the first commit's message, in the PR description, and file a post-hoc correction comment on the upstream closed issue so future slices don't trust the stale claim.
2. **Backtrack via `/correct-course`** to update the upstream boundary map and reshape the affected slices.
3. **File a new slice** for the missing work and block this one on it.

Do not silently absorb the gap — leave a breadcrumb for the next slice.

Skip this gate for one-off tasks, sibling slices still being planned, or issues without upstream `Consumes` entries.

This gate is scoped to intra-repo symbols (paths, exports, shapes). The mirror check for *externally-resolvable* declarations — package names, public API symbols, and pinned versions against the research snapshot — runs at `/pre-merge`'s Boundary Map Contracts dimension under "Spec-reality check." Step 0 sees the registry at slice-start; `/pre-merge` sees it at merge time. Both windows are intentional; do not widen this gate to duplicate the review-time check.

### 1. Understand the Task

Read any referenced plan, PRD, or GitHub issue. Explore the codebase to understand the relevant files, patterns, and conventions. If the task is ambiguous, ask the user to clarify scope before proceeding. When the answer changes what an existing acceptance-criterion line requires, record it on the issue before you proceed, with the Comment verb in [references/state-backend.md](references/state-backend.md) (an issue comment, or `work comment` on a work item): the first line says it is a human scope clarification, then the user's words verbatim with the date, then the acceptance-criterion line it affects, quoted. That is the class (b) comment the precedence rule below reads. An answer that only resolves ambiguity within the body's reading is not recorded, and a widening that adds a capability takes the disposal rule's "Promote it into the body" path instead. HITL only: an AFK run has no user to ask, so it writes none.

When the slice is meant to keep behavior the same (a refactor, a performance change, a dependency swap), say so in one line here; that line is what fires Step 4's differential check.

**Read the issue comment thread (issue-based work only).** When the task is a GitHub issue, read its comment thread before implementing — do not stop at the body. Step 0's issue-shape and blocker gate read the thread to decide its verdict but printed only the verdict, so fetch it now with `gh issue view <n> --json comments --jq '.comments[].body'`. The gate's `takeable` line carries `comments=<m>`; if this read returns fewer than `<m>` comments, it came back thin — re-run it, and never read a short or empty result as an empty thread. The comments are where the pipeline's continuation state lives: prior-iteration handoff notes (what was done, what remains, the exact error output a previous context window hit), plateau-stop notes naming what did *not* advance, post-hoc correction comments filed against this issue when an upstream boundary map drifted, and explicit human scope changes added after the issue was authored. In AFK Ralph loops this is load-bearing — iteration N+1 is designed to continue from what iteration N wrote into the thread, so skipping it re-derives or repeats work the previous iteration already explained.

**On a sidecar work item**, the body, the comment thread, and the parent PRD come from `work view --json` ([references/state-backend.md](references/state-backend.md)). The `### Context` block below is in the body, and the parent PRD is the `parent` field, not a `#N`:

```bash
SC="<this skill's directory>/references/sidecar.sh"
W="W-<n>"
J="$(bash "$SC" work view "$W" --json)" || exit 1
jq -r '.body' <<<"$J"
jq -r '.comments[] | "## Comment \(.at)\n\(.body)"' <<<"$J"
P="$(jq -r '.parent // empty' <<<"$J")"
[ -z "$P" ] || bash "$SC" work view "$P" --json | jq -r '.body'
```

The `comments=<m>` check above applies unchanged, and so do the precedence and disposal rules below. A comment that qualifies for its own item is filed with `work create --kind slice --parent <prd>`. This step gives the item it blocks no edge: name the new id in a `work comment` on the blocked item instead.

**Precedence rule.** The issue body remains the durable contract. Comments augment it; they do not silently override it. A comment is an authoritative addition only when it is (a) a pipeline-authored continuation or correction comment, or (b) an explicit human scope change. Freeform discussion is context, never an override. If a comment appears to contradict the body on scope, and it is not a clear pipeline-authored correction or human scope change, flag the conflict to the user rather than acting on the comment.

**Disposal rule.** Classifying a comment is not the whole job — decide what happens to the part of the thread the body does *not* cover. This applies when this slice's PR will close the issue (`Closes #N`). The body is this pipeline's baseline: acceptance criteria live there, `/prd-to-issues` decomposes bodies, `Closes #N` closes on a body's terms. A capability that stays in a comment is outside every one of those mechanisms, so the close silently discards it — and the loss emits no signal, because the issue closes green and the PR merges clean.

The discriminator is a single test, and it is **not** "is the idea good": **can you name the consumer?** If you can point at the issue, slice, PRD, or shipped code that would use the capability, it qualifies. If you cannot — a design musing, a "we might want," an approach the author was thinking aloud about with no identified caller — it does **not** qualify and must not be promoted; promoting it manufactures scope and invents dependencies. When in doubt, it does not qualify.

For a comment that does qualify, surface it to the user before finishing the slice and offer the two disposals:

1. **Promote it into the body** — add it to this issue's acceptance criteria and build it in this slice, when it is genuinely the same seam and the appetite absorbs it.
2. **File its own issue** with a `Blocks #N` link naming the consumer you identified — when it is real work that belongs elsewhere.

Either one gives the capability an owner that survives the close. Do not silently absorb it, do not widen scope unilaterally, and do not implement it just because you noticed it — the choice is the user's. On AFK runs there is no user to ask, so default to filing the follow-up issue with the `Blocks #N` link; promotion into the body widens the slice without approval.

Skip this read — and the disposal rule with it — for one-off tasks not tied to a GitHub issue (the same scope guard Step 0 uses).

**Resolve the sidecar first.** The research archive and the project's lessons are found through this skill's bundled resolver, [references/sidecar.sh](references/sidecar.sh), at its absolute installed path; never compute a sidecar path yourself.

```bash
SC="<this skill's directory>/references/sidecar.sh"
bash "$SC" resolve
```

Exit 0 proceeds. On exit 1 in an **AFK iteration, stop**: print the resolver's stderr as printed — on `SIDECAR MISS` that is the `init` command — and leave it for a human, because creating a sidecar is a human act and an iteration that reads half its context reads as complete when it is not. In a HITL run, show the same line to the user and continue read-only: the solutions grep below falls back to `docs/solutions/`, and a research path the PRD cites is still checked as written.

**Read the repo's conventions.** House style the operator could not write into the host repo sits in the sidecar and reaches this session through the block Step 4 also runs:

```bash
SC="<this skill's directory>/references/sidecar.sh"
bash "$SC" profile
```

Follow the lines under `Conventions` the way you follow the host repo's own CLAUDE.md or AGENTS.md, which they add to. `Conventions: none`, or `conventions` named on the `Not declared` line, leaves nothing to follow here and nothing to ask about. If `profile` exits nonzero, relay what it printed on stderr: an AFK iteration stops, as Step 4 describes, and a HITL run continues. In an AFK iteration, also apply Step 4's rule for a typecheck or test named on the `Not declared` line here, from this same output, so its stop lands before any code is written rather than at Step 3's first commit.

**Read the research artifact for this feature.** The PRD's "Research Reference" section names where it lives — one of two locations depending on the project's `research.storage` mode:

1. **Spike-issue mode** — the PRD references a closed `research`-labeled GitHub issue (`Refs #<spike-issue-number>`). Read it with:
   ```bash
   gh issue view <spike-issue-number>
   ```
   This works on any machine — fresh clones, CI sandboxes, recovered laptops, or contributor environments.

2. **Archive mode** (default) — the PRD references the research entry's absolute path. Check it before reading it:
   ```bash
   SC="<this skill's directory>/references/sidecar.sh"
   bash "$SC" require "<path the PRD cites>" --from "PRD #<n>"
   ```
   On a miss the resolver prints `MISSING: <path> (referenced by PRD #<n>)` and exits 1 — typically a different machine from the one that produced the research. In an AFK iteration, stop. In a HITL run, show the line to the user and either re-run `/research` or proceed with their explicit acknowledgment of the missing context.

Some legacy PRDs may still reference `research.md` in the repo root or `plans/` — read it if present. Whatever the location, the research artifact contains cached technical research that should inform your approach. Do not re-research what has already been decided.

**Read the slice's `### Context` block before the grep below (issue-based work only).** When the slice issue's `## Boundary Map` carries a `### Context` subsection, read its anchors, gotchas, and research pointer *first*. `/prd-to-issues` wrote that block so this session would not have to re-derive it: the anchors name the existing files to read or imitate, and the research pointer goes straight to the artifact instead of walking the parent PRD to find it. Reading it is not optional — a block that is written and never preferentially read is not neutral overhead, it is a section readers learn to skip, which taxes the Boundary Map around it.

Treat it as pointers, not truth. The anchors were written at decomposition time and siblings may have merged since; the code and the research artifact still win on any conflict, per the precedence rule below. A stale anchor is a correction to file on the issue, not a reason to skip the block.

**On a sidecar work item, trace the slice and its PRD before the grep below.** `sidecar.sh trace` prints a work item's neighbors from every store the sidecar keeps, and a PRD's trace lists each of its slices with the lessons that slice taught. Those lessons are what this feature has already learned, and they are found by their link, not by guessing a keyword:

<!-- sidecar-read: execute-trace -->
```bash
SC="<this skill's directory>/references/sidecar.sh"
W="W-<n>"
bash "$SC" trace "$W" || exit 1
J="$(bash "$SC" work view "$W" --json)" || exit 1
P="$(jq -r '.parent // empty' <<<"$J")"
[ -z "$P" ] || bash "$SC" trace "$P" || exit 1
```

- **`lesson` lines** — under a sibling's `child` line in the PRD's trace, or on the slice's own trace when an earlier iteration already compounded. Read each one before the grep. A `lesson  MISSING:` line names a lesson that was renamed, deleted, or still sits on an unmerged branch: say so, and carry on.
- **`newer research`** — a later dated file with the same slug sits beside the research entry the PRD cites, so `/research` may have superseded it. Read both. In a HITL run, tell the user before implementing. In an AFK iteration, record the difference under **Assumptions that shifted** in Step 6's review notes.
- **`review notes`, `fix run`** — this slice has been reviewed before, and the review is where an earlier iteration got to. Read the slice's comments for it, as the thread read above says.

`trace` exits 1 only when the work item itself or its store cannot be read. In an AFK iteration, stop and relay its stderr. In a HITL run, show the line to the user and continue without it. On the `github` backend there is no work item to trace, and this block does not run.

**Look up the lessons that point at this slice's files, before the keyword search below.** A lesson's `paths` line names the files and folders it applies to, so it is found by the files the slice touches, whatever words the task uses. Set `FILES` to one path per line: every path named in the slice's **Produces** entries and **Context › Anchors** lines. For work with no issue, use the paths the plan names. With none, leave it empty. This runs on either backend:

<!-- sidecar-read: execute-lessons-start -->
```bash
SC="<this skill's directory>/references/sidecar.sh"
FILES="<one path per line>"
set --
while IFS= read -r f; do
  [ -n "$f" ] && set -- "$@" "$f"
done <<EOF
$FILES
EOF
bash "$SC" lessons match "$@" --record start
```

- **`exact` and `folder` lines** name a lesson and its title, the files it names exactly first, then the folders it names, deepest first. Read each one before the keyword search. A folder line on a busy folder can be a lesson about something else in that folder: read its title first and skip what does not apply.
- **`replaced-by:` and `flags:` fields** may follow the title. `replaced-by:` names a lesson that replaces this one: read that one too, and prefer it where they disagree. `flags:<n>` counts open flags, records that an earlier reader found the lesson did not apply; read the lesson anyway, because a flag can be wrong.
- **A lesson that has nothing to say about this slice** gets flagged, after you have read it: `SC="<this skill's directory>/references/sidecar.sh"; bash "$SC" lessons flag "<the lesson's path>" --for "<the file it was returned for>" --reason "<one line: why it does not apply here>"`, then move on. Never edit the lesson, its `paths`, or its links: only a person changes those, and a flag changes nothing in the lesson and does not stop it from being returned. In a HITL run, the user may flag one as well. The flag and its reason stay in the sidecar and, like the rest of the lookup, never go into the Review Notes or the PR.
- **`no lesson points at these files`** and **`no file list given; nothing to match`** mean the lookup ran and found nothing. The keyword search below still runs.
- **The `lessons:` receipt** counts the lessons scanned and how many carry `paths`. A count of `0 with paths` means no lesson can be found this way yet, not that none applies. Its last field says whether the command wrote this run to the sidecar's run log: `recorded: yes`, or `recorded: no:` and the reason. The command writes that record itself; nothing in this skill writes or edits it.

A nonzero exit means the lookup failed, for one of the causes [references/state-backend.md](references/state-backend.md) § Lesson recall lists; nothing was matched, and the empty result is not a no-match. The command records the run as failed when it can. In either mode, relay its stderr, continue to the keyword search, and say in the slice's closing summary that the lesson lookup failed.

Consult `docs/solutions/` and the sidecar for relevant past solutions before starting implementation. `sidecar.sh solutions-dirs` prints the directories to search and owns that policy (its header states it). Set `KW` to the keyword to look for:

```bash
SC="<this skill's directory>/references/sidecar.sh"
KW="relevant-keyword"
bash "$SC" solutions-dirs | while IFS= read -r DIR; do
  [ -d "$DIR" ] && grep -rl -- "$KW" "$DIR"
done
bash "$SC" related-solutions-dirs | while IFS= read -r DIR; do
  grep -rl -- "$KW" "$DIR" | sed 's/^/related project, unverified here: /'
done
true
```

List matches from both locations; one does not shadow the other. A line marked `related project, unverified here:` comes from another project's sidecar, one in this repo's `solutions.system` group or linked with `sidecar.sh relate` (its header states the policy): read it as evidence about a sibling system, confirm it against this repo before relying on it, and never edit it. A match under an `in_tree_path` other than `docs/solutions` is that repo's own convention: read it as a plain document. When an entry you read cites another path (a `Related:` pointer, a research entry, a dossier), check it with `SC="<this skill's directory>/references/sidecar.sh"; bash "$SC" require "<cited path>" --from "<the citing entry's file path>"` (a fresh shell has no `SC`) before relying on it, and open the path it prints, not one you derive from the citing entry; on `MISSING:`, stop in an AFK iteration and flag it to the user in a HITL run. To find an entry's neighbors without guessing another keyword, `SC="<this skill's directory>/references/sidecar.sh"; bash "$SC" trace "<the entry's file path>"` prints the entries it cites and the entries that cite it, on either backend.

If past solutions exist for this problem domain, incorporate their lessons and avoid their documented pitfalls.

**Artifact precedence:** When the research artifact and a solutions entry give conflicting guidance, follow the research artifact — it was verified against the current installed versions. Storage location does not affect trust: a spike issue and an archive entry carry equivalent authority. If the conflict is significant enough that you are uncertain, flag it to the user before proceeding. Load solutions entries selectively: grep for relevant keywords first, then read only matching files.

### 2. Plan the Implementation (optional)

If the task has not already been planned, create a plan for it. If the GitHub issue includes boundary maps (Produces/Consumes sections), use them to understand the interfaces you need to implement or code against.

### Stack-Specific References

Before implementing, check the project's stack and load relevant best practices.

- **Next.js / React projects**: If `package.json` includes `next` or `react`, load these skills before writing code:
  - `/vercel-react-best-practices` — performance optimization and React Server Component guidance
  - `/vercel-composition-patterns` — component composition patterns that scale without prop sprawl
  - `/next-cache-components-adoption` — turning on Cache Components and resolving the blocking routes it surfaces
  - `/next-cache-components-optimizer` — improving the UI a route shows immediately on load or navigation

### 3. Implement

**STOP — classify before writing any code:**

- [ ] **Backend code** → invoke `/tdd` now (creates `.claude/.tdd-active`)
- [ ] **Behavior-heavy frontend** (reducers, state machines, validation, accessibility, interaction regressions) → invoke `/tdd` now (creates `.claude/.tdd-active`)
- [ ] **Visual/layout/styling/copy frontend** → write the skip marker with the block below, with `REASON` filled in

```bash
ROOT="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}"
REASON="<one line: why this work is visual, layout, styling, or copy only>"
mkdir -p "$ROOT/.claude" && printf 'reason=%s\nat=%s\nbranch=%s\nhead=%s\n' "$REASON" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$(git -C "$ROOT" branch --show-current)" "$(git -C "$ROOT" rev-parse -q --verify HEAD)" > "$ROOT/.claude/.tdd-skipped"
```

A PreToolUse hook blocks all `.ts` file writes unless one of these markers exists, the skip marker only while its record holds, as `/init-pipeline` § 2 states. Do not write implementation code until you have classified the work.

If `/tdd` is not available, follow this minimum discipline:

1. Write a single failing test for the smallest vertical slice of behavior
2. Run the test — confirm it fails (red)
3. Write the minimum code to make it pass (green)
4. Repeat from step 1 for the next slice of behavior
5. Refactor if needed while keeping tests green

Do not write all tests upfront — write one, make it pass, then move to the next.

**[TypeScript projects] Library callback returns.** When a logical unit implements a callback the library asks the application to provide (agent hooks, middleware, proxy, tool handlers, render props, lifecycle methods), anchor the returned value to the library's declared return type with `satisfies LibraryReturnType`, a fresh object literal, or a derived type (`ReturnType<typeof …>`). Never return a typed local variable — TypeScript's excess-property check does not run on returns of typed values, so fields the library's signature does not declare are silently dropped at runtime. See `/tdd` Refactor step for the full rationale; if the research artifact (archive file or spike issue) carries a Library Callback Contracts snapshot (`/research` Phase 1.25), use its accepted-fields list as the pinned source.

**Lay out new code for its reader.** These defaults apply to the code this slice adds (*Clean Code* ch. 3, 5, 10 and 17). [references/readable-structure.md](references/readable-structure.md) is their one statement: read it for the scope, the thresholds, the exceptions, and an Avoid and a Prefer example of each before you apply them.

- **One job per file.** An unrelated second job goes in its own file.
- **Highest level on top.** The exported function or component comes first, and the helpers it calls go below it.
- **Parameter objects.** A long parameter list, or one a caller could swap unnoticed, becomes one named object.
- **No flag arguments.** An argument that only picks which behavior runs becomes one named function per behavior.
- **A name owns up to its side effects.** The reference's default 5 states the rule and its exceptions.
- **A visible call order.** Steps that must run in a fixed order pass each result to the next.
- **One flat lookup for a decision.** A function that picks one result from a value branches once; a case with its own decision calls a named function of guard clauses.

The reference's Scope section limits all of them: the repo's own conventions win, and the defaults cover new code only.

**Comment the code, not the incident.** A comment you write here carries the *current* why — what this code does, and why it is shaped this way. The incident that led you here goes to the commit message and the PR body instead: what the prior behavior was, which earlier attempt this supersedes, what you rejected on the way. Before committing a unit, reread the comments you added to it and move any sentence that explains history rather than code. **Write the comment to the next person who edits this file, never to the reviewer of this diff.** A sentence that answers an objection the review might raise — why this and not the adapter, that the component is the real shipped one, that the parallel path is deliberate — is addressed to the reviewer, and it goes in the PR body with the rest of the review-facing account. The tell is emphasis: a capitalized REAL, SAME, or DELIBERATE is a comment arguing with someone who is not the file's next editor. Say each thing once: a comment that repeats a sentence already in the file, or already on the declaration beside it, is the copy to delete.

#### Commit after each logical unit

Do not accumulate all changes into one commit. Commit after each self-contained unit of progress. A logical unit is the smallest change that leaves the codebase in a working state — typecheck passes, tests pass, nothing is half-wired. Examples:

- One red-green-refactor TDD cycle (test + implementation for one behavior)
- A new module, type, or schema with its tests
- A wiring change (route registration, dependency injection, config)
- A refactor that improves structure without changing behavior
- A migration or seed file
- A cross-file type or interface refactor whose intermediate per-file steps would leave typecheck broken — the whole ripple is one logical unit

After completing each logical unit:

1. Run the repo's declared typecheck and test commands, read from `profile` as Step 4 describes. Fix any failures before committing.
2. Stage only the files for that unit — do not stage unrelated changes.
3. Commit with a message that says what this unit accomplished, not "WIP" or "progress". When the unit corrects earlier behavior, write the incident history the paragraph above routes here — and put it in the PR body as well, not the commit message alone. A squash merge collapses these per-unit messages into one, and `/closeout` treats squash as the common convention, so the commit message alone is not a durable destination. The PR body is the copy that survives intact for a reader running `git blame` months later. On the `sidecar` backend (`bash "$SC" backend stamp` answers `sidecar`), the message follows [references/state-backend.md](references/state-backend.md) § Commit messages. Those commits land in the client's history under the operator's name.

If a unit touches both a test and its implementation, they belong in the same commit. If a refactor was triggered by the unit but is conceptually separate, commit the refactor separately.

### 4. Verify

**"All steps done" is NOT verification. Check the actual outcomes.**

By this point, each logical unit has already been committed with passing typecheck and tests. Step 4 is the full-slice verification pass — confirming the whole feature works end-to-end, not just that individual units pass.

Run the full feedback loops one final time. The commands are the ones this repo declared, which the bundled resolver prints:

```bash
SC="<this skill's directory>/references/sidecar.sh"
bash "$SC" profile
```

**Runtime check, when declared.** If `Verify` lists a `runtime_check` command, run it exactly as printed, from this worktree, right before the test command below. It reports whether this worktree's own stack answers; it never starts or stops anything, and neither do you on its behalf. Exit 0: go on. Nonzero: in a HITL run, tell the user what it printed and wait for them to bring the stack up; in an AFK iteration, **stop** the way an undeclared test command stops below. Printed as `none`, or not declared at all: there is nothing to check, and the run goes on as it always has. Never run it at Step 0, where the stack may still be starting (Step 0's setup notes that `post-start` hooks run in the background).

Run the typecheck and test commands listed under `Verify`, exactly as printed. A field printed as `none` is one the repo declared it does not have: skip it, and record the skip in the Step 6 review notes. The rule for the `Not declared` line is about typecheck and test only; an undeclared `runtime_check` means there is nothing to check (above), and the other keys on that line are not this step's to act on. A typecheck or test named there was never asked. Do not guess a command for it, and never fall back to `pnpm`. In a HITL run, tell the user which of the two are undeclared and ask what to run (`/init-pipeline` records the answer for next time). In an AFK iteration, **stop**: commit nothing, leave the comment Step 6 describes for a task this context window cannot complete, naming the undeclared keys and that `/init-pipeline` declares them, and exit. An iteration that runs no typecheck or test still commits every unit, and the slice reads as verified when nothing checked it. Do not run anything listed under `Hazards` without asking first. If `profile` exits nonzero, it printed why on stderr and printed no block. Relay that, and do not substitute a default; in an AFK iteration, stop the same way.

Fix any issues. If fixes are needed, commit them as a separate commit (e.g., "fix integration between X and Y").

Then apply the verification ladder — use the strongest tier you can reach:

#### Tier 1: Static Verification
- Files that should exist actually exist
- Exports are present (not just declared but actually exported)
- Imports between modules are wired correctly (not importing from a path that doesn't resolve)
- Implementation is substantive (not stubs, not console.log placeholders, not TODO comments where real code should be)

**Deletion Completeness (when this slice's diff deletes or renames a module).** Read the trigger off the diff, which you already have, rather than off a section header nothing in the pipeline writes:

```bash
SC="<this skill's directory>/references/sidecar.sh"
BASE_REF="$(bash "$SC" base-ref)" || { echo "base-ref failed: not guessing a base" >&2; exit 1; }
git diff --diff-filter=DR --name-status "$BASE_REF...HEAD"
```

Deleted paths print as `D<TAB><path>`, renames as `R<score><TAB><old><TAB><new>`. Any output at all fires the rung; empty output skips it. Gate on the output, not the exit status — the command exits 0 either way. A `### Deletes` section in the slice body is an optional hint that names which surfaces to sweep; it is not the trigger.

For each deleted or renamed module, enumerate its external consumer surfaces — the symbolic names callers were taught to emit for it to consume, beyond its exports. Typical surfaces:

- DOM data-attributes the module read (`data-*`)
- CSS class names and selectors the module applied or queried
- Global or custom event names (`addEventListener('foo-bar')`, `dispatchEvent(new CustomEvent('foo-bar'))`)
- `window`, `localStorage`, or `sessionStorage` keys
- Route names, config keys, or feature-flag names the module owned

Infer surfaces from the module body as it existed before deletion (`git show <base>:<path>`, or the `Deletes` hint notes when the slice body happens to carry them). Grep the merged tree for each surface across every source-text file type the project uses — templates, source code, styles, config, docs. Do not restrict to a fixed extension list; the relevant surfaces depend on the stack (`.py`/`.rb`/`.go`/`.rs` for imports, `.vue`/`.svelte`/`.astro`/`.tsx` for templates, `.css`/`.scss`/`.sass`/`.less`/`.styl` for styles, `.yml`/`.toml`/`.json` for config, `.md`/`.mdx` for docs that ship). Zero matches required to pass. Non-zero matches: restore the module, migrate the consumers, or declare them as intentionally inert and track the cleanup as a follow-up slice. Imports alone are the narrowest possible definition of "consumer"; the surface may be wider.

**Upstream shape sweep.** After the consumer-surface sweep above, list each export touched on a shared module in this slice (context fields, builder return-type fields, interface or type members, schema fields, exported map or record entries). For each such export, grep the post-delete tree for non-self-reference reads. Zero matches required to pass. Non-zero matches: confirm the readers are live and intentional. Zero matches: drop the export in the same PR — the migration window closes the moment the legacy consumer is deleted, and a retained-but-unread export widens the import contract so a future cleanup becomes a breaking change rather than a silent removal. Dead-export linters (`knip`, `ts-prune`, TypeScript `noUnusedLocals`) cover many shapes of this but not exported context, interface, or schema fields — those are read by the type itself and look live to the tool, so the targeted post-delete grep is doing work the linter cannot.

**Removed-guard sweep (whenever the diff removes lines, including inside files that survive).** The module rung above fires on deleted files. It does not see a guard removed from a block that was edited in place: an `exit`, `return`, `throw`, a refusal, an `|| …` fallback, or a `case` or `if` arm that sends some inputs elsewhere. That happens most often in a dedup. A restated parse is replaced by a call to its one owner, and the parse turns out to have been the only check that a nonzero exit was the expected one. The *value* moved to the owner, but the guard did not move with it. List the candidates off the diff:

```bash
SC="<this skill's directory>/references/sidecar.sh"
BASE_REF="$(bash "$SC" base-ref)" || { echo "base-ref failed: not guessing a base" >&2; exit 1; }
git diff -U0 "$BASE_REF...HEAD" | grep -E '^-[^-]' | grep -E '(^|[^[:alnum:]_])(exit|return|throw|raise|die|case|if|elif|else)([^[:alnum:]_]|$)|\|\||&&'
```

It is a candidate list, not a gate: a match is a line to read, and an empty list skips the sweep. For each removed guard, write down the condition it enforced, then either name where that condition is enforced now or say it is retired on purpose. Back each "enforced now" with a test that sends the guarded input, such as the nonzero exit that is not a miss. "The new owner is the single source" does not answer it.

**Look up the lessons that point at the files this slice changed.** Step 1 looked up the files the slice planned to touch; this looks up the ones it did, once per slice, over the same range the sweeps above diff. The names come from [`git diff --name-only`](https://git-scm.com/docs/git-diff#Documentation/git-diff.txt---name-only):

<!-- sidecar-read: execute-lessons-changed -->
```bash
SC="<this skill's directory>/references/sidecar.sh"
BASE_REF="$(bash "$SC" base-ref)" || { echo "base-ref failed: not guessing a base" >&2; exit 1; }
CHANGED="$(git diff --name-only "$BASE_REF...HEAD")" || { echo "git diff failed: lesson lookup not run" >&2; exit 1; }
set --
while IFS= read -r f; do
  [ -n "$f" ] && set -- "$@" "$f"
done <<EOF
$CHANGED
EOF
bash "$SC" lessons match "$@" --record changed
```

Read each lesson it prints that Step 1 did not, and check the slice against it before Step 5. Its output reads as Step 1's does, and so does a nonzero exit: relay it, carry on, and say in the closing summary that the lookup failed. A lesson that has nothing to say about this slice is flagged with `lessons flag` as Step 1 says, and never edited.

#### Tier 2: Command Verification
- Tests pass (not just "no test failures" — confirm tests actually exist and ran)
- Test wall-clock duration didn't unexpectedly jump. A sudden multi-second increase in a previously fast test, especially after adding retry, sleep, backoff, or interval code, signals a real-time primitive was introduced without being injected. See `/tdd` § Timing-coupled primitives. Fix via injection, not `testTimeout` bumps.
- Build succeeds
- Lint is clean
- Any command the diff documents — a CLI the feature exposes, or a command block a reader is expected to copy and run — was actually invoked, not written from memory

#### Tier 2.5: Runtime Startup Verification
**Mandatory when the slice touches schema, migrations, environment config, server initialization, or new routes. Skip only for pure-logic changes to existing modules where nothing about app startup changed.**

- Declared `runtime_check` passes: run it again first, as the runtime check above says. A nonzero exit stops here the same way (HITL: tell the user and wait; AFK: stop); it is not a skipped check to note below
- Database is ready: run pending migrations or `db:push` — do not assume the dev database has the latest schema just because tests passed (tests often use in-memory databases that run their own migrations)
- Dev server starts from cold without errors: `pnpm run dev` (or equivalent) boots and responds, not just builds
- The new or changed routes load without 500 errors: `curl -s -o /dev/null -w '%{http_code}' http://localhost:<port>/` returns 200
- Required environment variables are present and valid (check `.env.local` or equivalent)
- No unhandled errors in the server console output during startup

If you cannot start the dev server (e.g., missing external services), note which checks you skipped and why in **both** the Step 5 checklist and the Step 6 review notes. The checklist reaches the user; the review notes reach the reviewer. Sending the note only to the checklist means it dies there on any run that never presents one — which is every AFK run — and skipped verification invisible to review is the exact gap this tier exists to close.

#### Tier 2.6: Non-Dry Path Sanity Check (CLI + orchestration slices only)

**Mandatory when the slice ships a CLI, scheduled job, cron worker, or orchestration entrypoint that has a dry-run or preview mode.**

Dry-run success does not imply real-run success. A dry-run can short-circuit before storage or side-effects and hide placeholder functions wired into the production path.

For each function wired as a default in the production code path (layer construction, DI container, config object, CLI flag handler), check:

1. Is the function named, documented, or commented as a placeholder, stub, TODO, or follow-up?
2. If yes, is it either (a) guarded by a fail-fast check that throws in non-dry mode, or (b) bound only to the dry-run code path?

If any placeholder is wired as the default for a non-dry path without a fail-fast guard, **flag it now**. Options:

- Add a runtime guard: `if (!process.env.ALLOW_PLACEHOLDER) throw new Error(...)` or equivalent
- Bind the stub only when `dryRun === true` and require a real implementation for the non-dry path
- Gate the slice on the real implementation (larger scope but eliminates the silent-degradation window entirely)

This is a silent-degradation check: if an operator ran this without `--dry-run`, would the output be real, or would placeholder data flow through the production path?

#### Tier 2.7: Production-Runtime Parity (deploy-runtime ≠ test-runtime slices only)

**Conditional — never universal. This rung fires only when at least one of the following holds, and is skipped entirely otherwise. A slice whose tests run in the same runtime it deploys to (most Node-to-Node and Node-to-Vercel work) never sees it.**

- The slice's deploy runtime differs from its test runtime — e.g. workerd vs miniflare/Node, a real browser vs jsdom, an edge/Lambda runtime vs the local dev server.
- The slice ships published or static assets whose paths resolve at **deploy** time — absolute-path `<link>`/`<script>`/`<img>` references, a publish/copy step, a CDN or worker public root.
- The platform imposes a limit the test runtime does not enforce — crypto iteration caps, request/response size, CPU/time budgets, bundle size, or APIs present in the test runtime but absent in production.

**Why this rung exists — and why it is a feedback loop, not an inspection layer.** Green tests certify behavior in the environment the *tests* model, not the one the code *deploys* to. When the test runtime is more permissive than the deploy runtime, or a seam is mocked away from the real artifact, "tests pass" is not evidence of "works in production." This is the dev/prod parity gap (Twelve-Factor Factor X: keep the dev↔prod gap small along the *tools* dimension) and the missing automated feedback loop that Continuous Delivery closes with a smoke test against a production-like environment. The job here is not to add ceremony — it is to make the manual "someone ran the deployed thing and it worked" step *structural*, so the safety net is the pipeline rather than a person's diligence.

**Run it against the real artifact, not the test build:**

- Build and run the **released** artifact in (or against) the runtime it deploys to — `wrangler dev` / the platform's emulator that uses the production runtime, a preview deploy, or the production build served the way it will actually be served — not just `pnpm run dev`.
- Exercise end-to-end the path the failing seam lives on: submit the login, load the published page in a browser and confirm its linked sub-resources (`/_astro/*`, `/assets/*`, fonts, favicon) each return 200, invoke the platform API the test mocked. A 200 on the HTML is not enough if its sub-resources 404.
- If a test passed only because the test runtime is more permissive than production (a limit not enforced, an API present that production lacks), treat that as a **blind** test, not a green one — pin the production limit in the assertion and re-verify against the real runtime.

The deeper fix usually lives upstream in `/tdd`: a seam that had to be mocked to stay green (a platform crypto API, the filesystem, the deploy copy) is exactly the seam GOOS says you should *not* mock — wrap external types you don't own in a thin adapter and integration-test the adapter. This rung catches the parity gap; owned adapters plus a faithful test runtime keep it from recurring.

**Review-cadence note.** Added on convergent grounds (Continuous Delivery's smoke-against-production-like-environment, Twelve-Factor Factor X, Release It! "Design for Deployment", the GOOS walking skeleton) plus one triggering incident (a downstream Cloudflare Workers repo's audit-publish slices, 2026-06-25 — both green under the test suite, both broke only in the workerd/deployed runtime). If after a reasonable sample of slices this rung fires <10% of the time on diffs that had no other issue, demote it to advisory or remove it rather than leave it as ceremony.

#### Tier 3: Behavioral Verification
- API endpoints return the expected responses (use curl or httpie to verify)
- Browser flows work end-to-end (if applicable and you can verify)
- Data flows correctly from input to storage to output

#### Tier 4: Human Verification
- Ask the user only when you genuinely cannot verify yourself
- Be specific about what you need them to check: "Can you verify that the presence indicator shows your name when you open lesson 3 in a second browser tab?"
- Never use human verification as a substitute for Tiers 1-3

**If verification reveals gaps**, fix them and commit the fix as its own commit. Do not amend a prior commit — the history should show what was built and what was corrected.

**Scope check on set-claims.** Before writing any sentence that quantifies over a set, name the set, the enumeration that produced it, and the members not covered. If every member found shares one wording or one kind of file, the enumeration stopped early — see [references/restated-claims.md](references/restated-claims.md).

**Then mutate at the point of consumption (only when this slice ships a test that claims to hold a property).** Skip it when the slice ships no such test — prose, config, and styling work have nothing for it to act on. The rung itself, both readings of a green result, and the rule that the mutating edit must be drawn from the corpus rather than composed are stated once in [references/mutation-at-consumption.md](references/mutation-at-consumption.md).

**Then the differential check (only when Step 1 read this slice as behavior-preserving and said so).** Run the base version and the branch version on the same inputs and compare them; when it fires, which inputs it needs, and how the base copy is made are stated once in [references/differential-check.md](references/differential-check.md).

#### Bug-Fix Verification (when the task is a fix, not a feature)

If this unit of work is fixing a bug, apply these additional checks before committing:

1. **Classify the fix**: Is this a correction (removes the defect — the code error that caused the problem) or a workaround (suppresses the failure while the defect remains)? If a workaround is the pragmatic choice, note it in the commit message and leave the issue open or create a follow-up for the correction.
2. **Structural sibling search**: Search the codebase for the same pattern that caused the defect. If found in other locations, fix all instances or file issues for them. A defect fixed in one location but present in three others is 75% unfixed.
3. **Two-condition confirmation**: Confirm both that (a) the corrupted state is no longer produced, AND (b) the original failure no longer occurs. If only the failure is suppressed but the underlying state is still wrong, the fix is a workaround, not a correction.

### 5. Manual Verification Checklist

Before handing off to `/pre-merge`, present the user with a verification checklist so they can confirm the work is ready.

**Preparation:** Summarize what was built — list the commits made and key files changed. If the task originated from a GitHub issue with acceptance criteria, pull those criteria into the checklist so the user doesn't have to cross-reference.

**Design reference.** The repo may declare one pointer to compare the result against. This block prints its ref, then its note if it has one:

```bash
SC="<this skill's directory>/references/sidecar.sh"
ERR="$(mktemp)" || exit 1
if bash "$SC" resolve >/dev/null 2>"$ERR"; then
  rm -f "$ERR"
  bash "$SC" config get design.ref || exit 1
  bash "$SC" config get design.note || exit 1
elif grep -q 'SIDECAR MISS:' "$ERR"; then
  rm -f "$ERR"
else
  cat "$ERR" >&2; rm -f "$ERR"; exit 1
fi
```

When it prints a ref, add this item to Behavior Review, with the printed values filled in, and leave the comparison to the user. Never fetch or open the pointer:

`- [ ] Result compared against the design reference: <ref> (<note>)`

With no note, the block prints one line: drop ` (<note>)` and end the item at the ref.

When it prints nothing, none is declared: add no item and say nothing about it. If it fails on stderr, tell the user the reference could not be read, relay the error, and continue without the item.

Present the checklist:

#### Behavior Review
- [ ] Feature works as expected when manually exercised (browser, terminal, API)
- [ ] Edge cases and error states behave correctly
- [ ] *(Only when this slice shows records to a user.)* Check it with one example of each state the feature treats differently: none, one and many records; a record whose optional fields are blank, or were filled and then cleared; each variant. Seed any the fixtures don't produce. One example per state, not every combination. For a web page, also reach it the ways users do: from a scrolled or filtered list, with back and forward, by refreshing, from a bookmarked or pasted link. If the target branch has moved since the work started, run these checks again after merging it.
- [ ] No regressions in adjacent functionality

Leave the states-and-arrivals item out of the checklist for a slice that shows no records to a user, the way the design-reference item is left out when none is declared.

On the final QA slice of a feature that shows records, `/exploratory-qa` may already have run in its own session. Its debrief stays sealed until this checklist is done: write what you covered to that run's `human-coverage.md` first, then open the debrief and compare the two passes as that skill's *After the run* section says.

**Review-cadence note.** The states-and-arrivals item was added on principle grounds (Hendrickson, *Explore It!* ch. 6–7 and App. 2; Ammann & Offutt, *Introduction to Software Testing* ch. 4 and 7; Zeller, *Why Programs Fail* ch. 4), not from a pack-internal incident. If after ~10 HITL slices that show records it never surfaces a state or arrival path the acceptance-criteria walk missed, remove it.

#### Code Quality
- [ ] Diff reviewed — no debug code, console.logs, or commented-out blocks left behind
- [ ] No TODOs that should be resolved before merge
- [ ] No hardcoded values that should be config or env vars

#### Acceptance Criteria

If the task originated from a GitHub issue or PRD with acceptance criteria, read them and generate a concrete verification step for each one. Each step should tell the user exactly what to do and what to expect — not just restate the criterion.

If the slice issue has a `User Stories Addressed` section referencing the parent PRD, read the parent PRD user stories the slice claims to cover. Derived matrix entries (from `/prd-to-issues` Step 5) surface here as verification targets — each mapped commitment needs a concrete step the user can check. Unmapped commitments from the slice are not in scope for this checklist; they belong to other slices or to the post-merge `/pre-merge` reconciliation.

Example — if the AC says "user can reset their password via email":
- [ ] Go to /login → click "Forgot password" → enter test email → confirm reset email arrives → follow link → set new password → log in with new password

After the generated steps, always include:
- [ ] Scope matches what was asked — no unasked-for additions, no missing pieces (this is the in-flight self-check; `/pre-merge`'s Surgical Scope dimension is the diff-time check that runs against the merged hunks)

**Write verified status back to the issue (forcing function).** The slice issue's `## Acceptance Criteria` checklist — authored by `/prd-to-issues` — is the durable contract for "what must be true before this slice merges." Each time a criterion is confirmed verified (by your Step 4 verification or the user's confirmation here), persist that tick to the issue so the tracker reflects reality without anyone reading the chat log. This is not a separate "remember to do it" step: it rides on the verification you already performed, so there is no new judgment to make.

Edit safely — toggle only the checkbox lines you actually verified, and never regenerate the body. `gh issue edit --body*` replaces the *entire* body, so read the current body, flip just the confirmed `- [ ]` lines to `- [x]`, and write it back via `--body-file`:

```bash
BODY_FILE=$(mktemp)  # unique per run — two parallel worktrees / Ralph iterations must not share a temp path

# Guard the read half. A 5xx makes `gh` fail, and the edit below would then
# replace the whole issue body with whatever this file happens to hold.
if ! gh issue view <slice-issue-number> --json body -q .body > "$BODY_FILE"; then
  echo "writeback aborted: issue body fetch failed" >&2; rm -f "$BODY_FILE"; exit 1
fi
[ -s "$BODY_FILE" ] || { echo "writeback aborted: issue body came back empty" >&2; rm -f "$BODY_FILE"; exit 1; }
ORIG_BYTES=$(wc -c < "$BODY_FILE")

# In "$BODY_FILE", change ONLY the verified criterion lines under
# "## Acceptance Criteria" from "- [ ]" to "- [x]". Leave every other line untouched.

# Guard the write half. Flipping "- [ ]" to "- [x]" preserves length exactly,
# so the edited body is never shorter. Shorter means the edit dropped content.
[ "$(wc -c < "$BODY_FILE")" -ge "$ORIG_BYTES" ] || { echo "writeback aborted: edited body is shorter than the body read" >&2; rm -f "$BODY_FILE"; exit 1; }

gh issue edit <slice-issue-number> --body-file "$BODY_FILE"
rm -f "$BODY_FILE"
```

Do not flip a box you did not actually verify, and do not touch lines outside the criteria you confirmed — a careless edit can corrupt issue content. `/execute` is the single writer for these boxes; `/pre-merge` reads them but never writes, so there is no second editor to contradict this one.

**On a sidecar work item**, the read is `work view --json` and the write is `work edit` ([references/state-backend.md](references/state-backend.md)). `work edit` runs the shorter-body guard itself, refusing the write and leaving the file unchanged, and commits the new body in the sidecar. The fetch guard is still this block's:

```bash
SC="<this skill's directory>/references/sidecar.sh"
W="W-<n>"
BODY_FILE=$(mktemp)
if ! bash "$SC" work view "$W" --json | jq -er '.body' > "$BODY_FILE"; then
  echo "writeback aborted: work item read failed" >&2; rm -f "$BODY_FILE"; exit 1
fi
[ -s "$BODY_FILE" ] || { echo "writeback aborted: work item body came back empty" >&2; rm -f "$BODY_FILE"; exit 1; }

# In "$BODY_FILE", change ONLY the verified criterion lines under
# "## Acceptance Criteria" from "- [ ]" to "- [x]". Leave every other line untouched.

bash "$SC" work edit "$W" --body-file "$BODY_FILE" || echo "writeback refused: boxes left unflipped" >&2
rm -f "$BODY_FILE"
```

**The guards are not optional, and the AFK writeback in Step 6 reuses them.** This is a read-modify-write against an API that returns 5xx under load, and `gh issue edit --body*` replaces the entire body — so a failed fetch here does not lose a stamp, it loses the acceptance criteria `/prd-to-issues` authored and `/pre-merge` Phase 4 reconciles against. `/pre-merge`'s stamp carries the same two guards for the same reason. Retry the fetch **once**; if the second attempt also aborts, leave the boxes unflipped and say so rather than writing.

#### Requested cleanups

When the user asks for a cleanup partway through the checklist (a rename, a reorder, a comment, a split), add it as a line here and keep reviewing; do not stop to make it. Each edit made mid-review can reopen items the user already checked, and re-runs verification once per edit. When the review is done, apply the queued cleanups in one pass: one commit per cleanup, per **Commit after each logical unit** above, then Tier 1 and Tier 2 once, then present the checklist again with the cleanups ticked. Add one line per requested cleanup, and when none was requested leave this section out of the checklist you show; never show the placeholder.

- [ ] <cleanup the user asked for>

**Exception: "do it now".** When the user asks to see a change right away ("do it now", "show me"), make that one immediately, commit it, and name the checklist items it may have reopened, so the user re-checks those before going on.

#### Ready for PR Review

- [ ] Ready to create the PR and run architectural review now (flows directly into `/pre-merge`)?

Wait for the user to review and confirm. Items they flag as needing a fix go under **Requested cleanups** and are applied as it says. Only proceed to Step 6 after user confirmation.

**Optional comprehension pass before review.** If the person who will merge this branch did not author it, or wants to internalize it commit-by-commit before approving, `/walk-commits` is an option *before* `/pre-merge` — an interactive per-commit walkthrough (intent, riskiest line, deliberate oddities, what's absent by design, per-commit sign-off). It is optional and never auto-invoked; name it as a choice, do not run it automatically.

**How the "Ready for PR Review" item drives the handoff:** If the user confirms this final item, Step 6 runs cleanup and then automatically invokes `/pre-merge` with the PRD issue number (if the task originated from one). If the user confirms the behavior, code quality, and acceptance criteria items but answers "no" to the PR review item — because they want to batch with more work, are waiting on external input, or plan to sit on the branch — Step 6 runs cleanup and `/execute` exits cleanly. The user invokes `/pre-merge` manually when ready.

### 6. Cleanup and Handoff

All commits should already be done by this point. This step handles post-implementation cleanup and the transition to `/pre-merge`. It removes only the classification markers — it deliberately does **not** tear down the worktree or branch. That is `/closeout`'s job at the pipeline tail, after the PR merges; removing the worktree here would destroy the branch before it is reviewed and merged.

Remove the classification markers. The block prints the skip marker's record first: put its `reason=` and every `wrote=` path in the Review Notes below, under **Verification skipped, and why**. A `stamp release` record is moved aside, not deleted ([Releasing the lock](references/state-backend.md#releasing-the-lock)).

```bash
ROOT="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel)}"
[ ! -f "$ROOT/.claude/.tdd-skipped" ] || cat "$ROOT/.claude/.tdd-skipped"
if [ -f "$ROOT/.claude/.post-review-edit" ]; then
  mv -f "$ROOT/.claude/.post-review-edit" "$ROOT/.claude/.release-pending"
  git -C "$ROOT" check-ignore -q -- .claude/.release-pending; IGN=$?   # 0 ignored, 1 not ignored, 128 not in this repository
  if [ "$IGN" -eq 1 ]; then
    EXCL="$(git -C "$ROOT" rev-parse --path-format=absolute --git-common-dir)/info/exclude"
    mkdir -p "$(dirname "$EXCL")" && printf '%s\n' '.claude/.release-pending' >> "$EXCL" && echo "release record: ignored in $EXCL"
  fi
fi
rm -f "$ROOT/.claude/.tdd-active" "$ROOT/.claude/.tdd-skipped" "$ROOT/.claude/.lfg-active" "$ROOT/.claude/.post-review-edit"
```

Remove Step 0's session marker when it is this session's. One another session wrote is left: that session took the slice over.

```bash
MARK="$(git rev-parse --show-toplevel)/.claude/.session"
if [ -f "$MARK" ]; then
  if [ "$(sed -n 's/^by=//p' "$MARK")" = "$CLAUDE_CODE_SESSION_ID" ]; then rm -f "$MARK" && echo "session marker removed"
  else echo "session marker left: another session holds it"; fi
fi
```

**Mark the slice built.** On the `sidecar` backend, once the slice's commit is made, its work item moves from `open` to `built`: its commits are on this branch, and its PR has not merged. `work list --unblocked`, and Step 0's gate on the next slice, read a `built` blocker as met where its commits are, on this branch or on a branch built on top of it. `/pre-merge` records the branch's PR on every `built` slice of the branch, and `/closeout` closes each of them at merge ([references/state-backend.md](references/state-backend.md)). On the `github` backend the issue stays open until its PR merges, and nothing is written:

```bash
SC="<this skill's directory>/references/sidecar.sh"
W="W-<n>"
case "$(bash "$SC" backend slices)" in
  github) echo "work item: none on the github backend; the issue closes when its PR merges" ;;
  sidecar)
    ST="$(bash "$SC" work view "$W" --json | jq -r '.state // empty')"
    case "$ST" in
      open)
        bash "$SC" work set "$W" state built || { echo "not marked built: work set failed on $W" >&2; exit 1; }
        echo "work item: $W built on $(git branch --show-current)" ;;
      built) echo "work item: $W is already built" ;;
      *) echo "work item: $W is ${ST:-unreadable}, left as it is" ;;
    esac ;;
  *) echo "not marked built: sidecar.sh backend slices failed" >&2; exit 1 ;;
esac
```

**AFK runs persist verified AC too.** AFK Ralph iterations skip the Step 5 user checklist, so the writeback that rides on it never fires. Before an AFK iteration exits, persist any acceptance criterion verified during Step 4 back to the slice issue using the same `gh issue edit --body-file` toggle described in Step 5 (on a work item, Step 5's `work edit` block) — including both of its guards: check the fetch's exit status and refuse the write if the edited body came out shorter than what was read. AFK is the mode with nobody watching the write, so it is the one that most needs them. AFK is the mode that most needs at-a-glance legibility — leaving its issues fully unchecked despite verified work is exactly the gap this closes.

**Hand review notes to the reviewer.** `/execute` finishes holding things no artifact records: which verification tiers ran versus were skipped and why, which scope was absorbed under Step 0's Consumes gate, which assumptions shifted, where the implementation is thinnest. Author preparation is the strongest empirical correlate with low defect density (Cohen) and a structured reading plan measurably raises detection (Dunsmore) — but only if the reviewer receives it. Left in the Step 5 checklist alone, that knowledge reaches a user and stops there — and on an AFK run no checklist is ever presented, so it reaches nobody.

Hand it to the reviewer instead, as a `## Review Notes` block. Where the block is durably kept is stated in [references/state-backend.md](references/state-backend.md) § Where the review's records live, and nowhere else. **`/execute` composes the notes; `/pre-merge` writes them** — on both the author-mode and loop-mode handoffs, pass the block to `/pre-merge`, which writes it to that home. `/pre-merge` owns PR creation, and `/execute` should not start writing PR bodies to deliver a block the very next step is already opening the body to write.

**The notes must be checkable, not trusted.** The reviewer's entire picture of this change comes from the diff plus these notes — and the notes are authored by the agent whose work is under review. A fresh context buys independence from *rationalization* and buys nothing against *misreporting* (Leveson: no control system performs better than its measuring channel). So record **which verification commands ran and their exit status**, in a form the reviewer can re-run. Never assert a conclusion the reviewer has to take on faith: "Tier 2.5 verified" is exactly the claim that cannot be checked.

**Lesson lookups stay out of the notes.** Never copy `lessons match` output, a lesson's name, or a line of the sidecar's run log into the Review Notes or anywhere else in the PR. Lessons are private sidecar content, and on a guest repo the PR is read by other people.

```markdown
## Review Notes

<!-- review-notes: execute -->

**Verification commands run**

| Command | Exit | Tier |
|---|---|---|
| `<typecheck command, as profile printed it>` | 0 | 2 |
| `<test command, as profile printed it>` | 0 | 2 |
| `curl -s -o /dev/null -w '%{http_code}' localhost:3000/reports` → `200` | 0 | 2.5 |
| `shellcheck --version` → `0.9.0` (matches `.shellcheck-version`); `shellcheck scripts/*.sh` | 0 | 2 |

**Name the version whenever the repo pins the tool, and say whether local gates ran.** A bare "lint clean" is a claim about *whichever* binary happened to be on `PATH`, and linters disagree across releases in both directions — so the reviewer cannot tell whether it describes the merge gate or a different instrument. Two lines close it: give the version beside any pinned tool's row, and state once whether the repo's own pre-commit/pre-push hooks were active for this branch. A branch whose hooks never ran is not disqualified; it is *differently evidenced*, and the reviewer needs to know which they are reading.

**Verification skipped, and why**
- `/tdd` — skipped under the skip marker: `reason=header spacing only`; it let through `src/components/Header.tsx`.
- Tier 2.7 — not applicable: test runtime and deploy runtime are both Node 22.
- Tier 2.5 dev-server boot — skipped, no Postgres available in this environment.
- RED not observed for `rejects an expired token` — the test runner could not start while it was written, and was not back by handoff.

**Scope absorbed under the Consumes gate**
- #41 declared `ReportSchema` as a Zod schema; the tree had a plain object. Added the schema here; correction comment filed on #41.

**Assumptions that shifted**
- None.

**Known-weak spots**
- The retry path in `lib/fetch.ts` is covered only for the 2-attempt case.
```

**Auto-invoke `/pre-merge`.** Which mode depends on how Step 5 resolved:

- **Step 5 ran and the user confirmed "Ready for PR Review"** → invoke `/pre-merge` in author-mode now, passing the review notes and — if the task originated from a PRD issue — the issue number, so it can gather slice lineage and verify boundary map contracts without asking the user again.
- **AFK Ralph iteration** (Step 5 structurally cannot run — there is no user to ask) → enter **`/pre-merge` loop-mode** rather than exiting to a manual invocation. This moves the AFK boundary from "code exists" to "code has been reviewed and every finding has an owner." Loop-mode records findings in a durable ledger on the PR and makes no commits and no decisions, so what the operator inherits in the morning is a reviewed branch plus a triaged list — not a branch that was quietly edited overnight.
- **The user answered "no" to the PR review item**, or Step 5 was skipped by the trivial-task exception → `/execute` exits here and the user invokes `/pre-merge` manually when ready.

**Next-step menu at the manual exits.** When `/execute` stops *without* auto-invoking `/pre-merge` — the user answered "no" to the PR-review item, or is batching more work — do not drop to a bare text box. Offer the next step as a single `AskUserQuestion` (see `references/next-step-menu.md`) with the recommended step first, each option naming its outcome rather than just its skill: **→ `/pre-merge` now (recommended — open the PR and review it)**, **Batch more work — exit without opening a PR**, **`/walk-commits` first (read the branch commit by commit)**. Beyond the pipeline successor, include 1–3 follow-ups drawn from *this* run — e.g. "verify acceptance criterion N in the running app," "show the diff for the riskiest change" — mirroring `/walk-commits`'s commit-specific deep-dives. The platform's free-text "Other" option is the escape hatch — don't add one. This menu **does not** apply when Step 5 already confirmed PR review (auto-invoke handles that) or on AFK Ralph iterations (no user to ask).

**Print the runtime handoff line.** Whether `/pre-merge` is auto-invoked or the user is exiting to invoke it manually later, print the line so a fresh session can open by copy-paste:

```
**Next session:** /pre-merge
**Input:** the verified commits on branch <branch-name>
```

Substitute `<branch-name>` with the actual branch the commits live on (`git branch --show-current`).

If you cannot complete the task in this context window, leave a comment on the GitHub issue with:

- What was done
- What remains
- Any gotchas or tricky parts for the next iteration
- If the failure was caused by an error (build failure, test failure, unexpected API behavior), include the exact error output — the next iteration benefits from the real error, not a summary

If the error suggests the approach from the research artifact or the PRD is wrong, say so in the comment — this is a signal to backtrack, not to keep retrying the same approach.

On a sidecar work item, this comment and the plateau comment below are written with `work comment W-<n> --body-file <file>` ([references/state-backend.md](references/state-backend.md)), never `gh issue comment`. `work comment` adds the `## Comment <ISO-8601>` heading itself and refuses a body that already carries one, so the file holds the note alone. Step 1's `work view --json` read is how the next iteration sees it.

After the comment, and before this run exits, remove Step 0's session marker when it is this session's. This exit skips the removal above, and each Ralph iteration is a new session with its own `CLAUDE_CODE_SESSION_ID`, so a marker left here would stop the next iteration on the slice until it is 12 hours old. The plateau stop below runs it too. An iteration that dies before it reaches either exit leaves its marker, and the next AFK iteration stops on it and reports it.

```bash
MARK="$(git rev-parse --show-toplevel)/.claude/.session"
if [ -f "$MARK" ]; then
  if [ "$(sed -n 's/^by=//p' "$MARK")" = "$CLAUDE_CODE_SESSION_ID" ]; then rm -f "$MARK" && echo "session marker removed"
  else echo "session marker left: another session holds it"; fi
fi
```

**AFK progress and plateau detection.** When running under Ralph, progress is *epistemic state advancement*, not activity. An iteration counts as progress only if at least one of these transitions from unresolved to resolved:

- an unmet acceptance criterion on the active slice
- a failing check (typecheck, test, or verification gate) becoming a passing check
- a named unknown or rabbit hole from the research artifact or the PRD being closed

Code churn without such a transition is a stationary dot. Red flags: the same slice staying active across multiple iterations, tests still failing but "in different ways," recurring error classes with superficial code rewrites, no acceptance checkbox or gate advancing.

**Plateau stop rule.** If two consecutive iterations on the same slice produce stationary dots, stop and leave an issue comment (same shape as the repeated-failure comment above) naming what did *not* advance, then remove the session marker with the block above. Do not start a third iteration. Hysteresis: a single recovering iteration — at least one of the transitions above — resets the stationary counter. This rule complements the existing repeated-failure rule; it is *not* a replacement.

This applies to AFK Ralph iterations only. HITL `/execute` runs are paced by user judgment and do not need the heuristic.

## Handoff

- **Expected input:** a concrete task, issue, or slice with enough scope clarity to implement safely, plus durable upstream artifacts if this is being run AFK
- **Produces:** verified code changes as compartmentalized commits (one per logical unit), and implementation context for the next reviewer or iteration
- **May invoke:** `/tdd` for backend work and behavior-heavy frontend logic, plus stack-specific reference skills when the project stack warrants them
- **Auto-invokes:** `/init-pipeline` when enforcement hooks are missing, and equally when the installed hook exists but predates any term in Step 0's `GATE_TERMS` — the lock's stamp flag or a classification marker — Step 0's `hooks-absent` and `hooks-stale` verdicts both route here; `/setup-ralph-loop` when the task comes from a multi-slice GitHub issue and no Ralph scripts exist in the repo, and `/pre-merge` at the end of Step 6 — in author-mode when Step 5 ran and the user confirmed the "Ready for PR Review" checklist item, in loop-mode on AFK Ralph iterations
- **Comes next by default:** `/pre-merge` — author-mode, auto-invoked after Step 5 user confirmation in HITL mode; loop-mode, auto-entered on AFK Ralph iterations; invoked manually by the user when they answered "no" to the PR review item or the trivial-task exception skipped Step 5
