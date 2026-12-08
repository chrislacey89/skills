# State backend

Where the pack writes its own state for a project: to GitHub, or to the project's sidecar. One question decides it, and one command answers it:

```bash
bash "$SC" backend <prds|slices|stamp>   # prints github or sidecar
```

`$SC` is the skill's bundled `references/sidecar.sh`. A skill asks before it writes and follows the answer. It never reads `sidecar.json` to work the answer out itself.

## The routing rule

| Artifact | Goes to GitHub when `forge.write` contains | Otherwise |
|---|---|---|
| `prds`, `slices` | `issues` | sidecar |
| `stamp` | `prs` | sidecar |

`github` also needs `forge.kind` to be `github`. Every consumer of the `github` answer runs `gh`, and `forge.write` is derived from `mode` alone, so an owned GitLab or Bitbucket repo carries the full write list and would otherwise be routed to a CLI that cannot reach it.

**No sidecar means `github`.** That was the behavior before the sidecar existed, so a project that never ran `sidecar.sh init` sees no change. `backend` prints `github` and exits 0 on a `SIDECAR MISS`. Any other failure, such as running outside a repository or a `forge.write` that is not an array, exits nonzero rather than guessing. A corrupt or unreadable `sidecar.json`, a `sidecar.json` symlink whose target is gone, a sidecar directory the scan cannot enter, and a sidecar directory that is a symlink to nothing are such failures for any of the repo's keys that no readable sidecar claims, since each might own that key. The keys are looked up one at a time, in the order `sidecar.sh`'s header lists under *Identity*, and the first one a readable sidecar claims resolves the repo, with the unreadable path named on stderr; a key reached before it that no readable sidecar claims is refused, even when a later key would have resolved. A sidecar root that exists but cannot be listed, or a root path that is a symlink to nothing, is always such a failure, because it hides every sidecar; only a root path that holds nothing at all is a miss.

**A caller branches on all three outcomes.** A nonzero exit prints nothing, so `if [ "$(backend)" = sidecar ]; then … else <gh> fi` reads a refusal as `github`, and the promise above never reaches the caller. Each fenced block that asks `backend` is a `case` on the answer or an assignment in one of the shapes that `scripts/test-state-backend.sh` accepts, defined in its section "backend: every fenced call site handles the refusal"; the test fails on any other shape. `scripts/test-delta-review-scope.sh` runs `/pre-merge`'s scope block and `/fix-findings`' round-count block, and `scripts/test-review-currency-marker.sh` runs `/closeout`'s stamp read and clear blocks, with a `backend` that refuses. `/pre-merge` Phase 4's choice of stamp writer is prose, not a block: it names the refusal in words, and no suite runs it with a failing `backend`.

## What the write lists mean

`forge.write` and `tracker.write` list the kinds of **pack-authored content** the pack may put on that host: pack headings, `#N` references (a `Closes #N` or `Fixes #N` among them, which close the client's issue at merge), `W-` IDs, a review-stamp block. They do not say whether an ordinary PR may exist. A guest repo on GitHub with `forge.write = []` still gets a PR from `/pre-merge`. It gets a plain human description, and the pack's own record of the review lives in the sidecar, as the table below says. Because the stamp needs no PR, `/pre-merge` opens the PR for an unpushed branch after the review instead of before it (its Phase 2). Review fixes can then be folded into the commits they correct before anyone else reads the history. `scripts/test-guest-footprint.sh` runs `/pre-merge`'s PR creation and `/closeout`'s merge on a guest repo and fails on any pack marker they hand the forge.

## Commit messages

On the `sidecar` backend, a commit message names the change and its reason and nothing else. The branch's commits reach the host however it merges: as the PR's commit list, as merge-commit history, or before a fold if the branch was pushed first. So the rule that keeps pack text out of the PR body covers the commits too. A commit on such a branch carries none of these:

- a `fixup!`, `squash!`, or `amend!` subject, which must be folded before the PR opens
- a `Fix-Findings-Run:` or `Review-Thread:` line
- a `W-<n>` work item id
- a skill name written as `/<name>`

`bash "$SC" footprint <rev-range>` prints each one it finds with the commit's short SHA, and exits 1 if there are any, 0 if there are none, and 2 if it could not read the range. `/pre-merge` Phase 2 runs it over the branch's whole range, as `sidecar.sh range` prints it with no work item, before it opens the PR or prints the text for one, and stops on anything but 0. The matcher cannot tell a pack skill from a client's own text (a `/help` route, a `W-9` form), so `--accept "<short sha> ..."` skips the commits the operator names; `/pre-merge` offers it only after the operator confirms the line is the client's own. `scripts/test-guest-footprint.sh` runs that block against planted commits, and pins the skill-name list to the pack's skill directories.

On the `github` backend these lines are the pack's own repo convention and stay.

## Where the review's records live

`backend stamp` decides all six rows. A skill that reads or writes one of them looks it up here rather than assuming the PR.

| Record | `github` backend | `sidecar` backend |
|---|---|---|
| Review stamp | the PR body's `## Review Currency` block | `<sidecar>/reviews/<branch-slug>.json`, through `stamp` |
| PR lineage | the PR body's `## PRD` and `## Slices` sections | the work item's `parent`, `blocked_by`, and `pr` fields |
| `/execute`'s `## Review Notes` | a block in the PR body | the newest comment on the work item whose first line is `## Review Notes` |
| Loop-mode `## Review Disposition Ledger` | a block in the PR body | the newest comment on the work item whose first line is `## Review Disposition Ledger` |
| A fix round's `## Fix Round Outcomes` | a block in the PR body | the newest comment on the work item whose first line is `## Fix Round Outcomes` |
| An accepted size Concern's `## Size Accepted` | a block in the PR body | the newest comment on the work item whose first line is `## Size Accepted` |

On the `sidecar` backend with no work item (the operator answered "none"), the last five rows have no home. Notes and a ledger are printed to the terminal and named as not persisted, and are never written into the PR instead, and so are a fix round's outcomes. A size acceptance is not written either, so the next run asks again.

### A size Concern the human accepted

The Review-friendly Size dimension's remedy is a split, which no fix round makes. So `/pre-merge` Phase 4 asks the human whether to split or accept, and records an accept as this block, with the branch's changed-line count when it was accepted. An accept holds while the count stays at or below the accepted one, so a fix round or a `/compound` commit that does not grow the branch past it asks nothing; a larger count asks again. The PR body holds exactly one; a later accept replaces it. On the `sidecar` backend each accept is a new comment, and the newest one counts.

The block below prints the record, with `N` set to the count the read printed. Both counts in it are padded to seven characters, so a replacement never changes the body's length and `/pre-merge`'s never-shorter guard cannot refuse it, which is why that skill pins `SHORT_SHA` too:

```bash
N="<the count the size read printed>"
printf '## Size Accepted\n\n<!-- size-accepted: %07d -->\nAccepted at %7d changed lines (additions plus deletions). A larger count asks again.\n' "$N" "$N"
```

The read below is the one `/pre-merge` and `/closeout` both run. It counts the way the Review-friendly Size dimension of `/pre-merge`'s review checklist does: additions plus deletions from the base `/pre-merge` Phase 1 step 3 resolves to `HEAD`, with a binary file counting as nothing.

```bash
# Is a Review-friendly Size Concern accepted at the branch's current size?
# Prints "size lines: <N>", then "size: accepted at <A> lines (the branch has
# <N> now)" or a "size: not accepted" line; exits 1 with "size unread" on
# stderr when a read fails.
SC="<this skill's directory>/references/sidecar.sh"
W="<the slice's W-<n>, or empty>"
PR="<the PR number, or empty>"
BASE_BRANCH="<sibling slice branch for a stacked PR, else empty>"   # the one /pre-merge Phase 1 step 3 was given
if [ -n "$BASE_BRANCH" ]; then
  if git rev-parse --verify -q "origin/$BASE_BRANCH^{commit}" >/dev/null; then BASE_REF="origin/$BASE_BRANCH"
  elif git rev-parse --verify -q "$BASE_BRANCH^{commit}" >/dev/null; then BASE_REF="$BASE_BRANCH"
  else echo "size unread: neither origin/$BASE_BRANCH nor $BASE_BRANCH resolves" >&2; exit 1; fi
else
  BASE_REF=$(bash "$SC" base-ref) || { echo "size unread: sidecar.sh base-ref failed" >&2; exit 1; }
fi
STAT=$(git diff --numstat "$BASE_REF...HEAD") || { echo "size unread: git diff failed" >&2; exit 1; }
# A binary file's counts are "-", and count as nothing.
NOW=$(printf '%s\n' "$STAT" | awk '$1 ~ /^[0-9]+$/ { n += $1 } $2 ~ /^[0-9]+$/ { n += $2 } END { print n + 0 }')
echo "size lines: $NOW"
case "$(bash "$SC" backend stamp)" in
  github)
    [ -n "$PR" ] || { echo "size: not accepted (no PR holds a record)"; exit 0; }
    REC=$(gh pr view "$PR" --json body -q .body) || { echo "size unread: gh pr view failed" >&2; exit 1; } ;;
  sidecar)
    [ -n "$W" ] || { echo "size: not accepted (no work item holds a record)"; exit 0; }
    ITEM=$(bash "$SC" work view "$W" --json) || { echo "size unread: sidecar.sh work view failed" >&2; exit 1; }
    REC=$(jq -r '[(.comments // [])[] | select((.body | split("\n") | .[0]) == "## Size Accepted")] | last | .body // ""' <<<"$ITEM") \
      || { echo "size unread: the work item did not parse" >&2; exit 1; } ;;
  *) echo "size unread: sidecar.sh backend stamp failed" >&2; exit 1 ;;
esac
# The padding's leading zeros are dropped; at least one digit is kept.
ACCEPTED=$(printf '%s\n' "$REC" | sed -n 's/.*<!-- size-accepted: 0*\([0-9][0-9]*\) -->.*/\1/p' | tail -1)
if [ -n "$ACCEPTED" ] && [ "$NOW" -le "$ACCEPTED" ]; then echo "size: accepted at $ACCEPTED lines (the branch has $NOW now)"
elif [ -n "$ACCEPTED" ]; then echo "size: not accepted (accepted at $ACCEPTED lines; the branch has $NOW now)"
else echo "size: not accepted"; fi
```

`/fix-findings` records each fix run the same way `backend stamp` routes the stamp. On `github`, each fix commit ends with a `Fix-Findings-Run: <run id>` line, plus a `Review-Thread: <url>` line for a teammate thread. On `sidecar`, the commit carries neither, and `sidecar.sh fixrun record <branch> <run id> <sha> [--thread <url>] [--work <W-n>]` writes one line to `<sidecar>/fix-runs/<branch-slug>.jsonl`. `fixrun list <branch> --range <rev-range>` reads back only records whose commit is in the range, so a fold that rewrites a SHA drops its record the way it drops a trailer. `/fix-findings` § Handoff counts rounds from it, and `/respond-to-review` finds earlier fixes with it. `--work` names the slice the fix belongs to, and `/fix-findings` passes it when it was handed one. The file is keyed by branch and several slices can share a branch, so a record without `--work` belongs to the branch and to no slice. `fixrun list` prints the same line with or without it. The record is per commit, so a finding with no surviving commit (`refuted`, `blocked`, a reverted fix) is not in it: each finding's outcome is the line `/fix-findings` Step 3 prints, and the `/pre-merge` re-run it hands them to writes them to the `## Fix Round Outcomes` row above.

`/respond-to-review`'s record is not in the table, because `backend stamp` does not decide it. It goes to `<sidecar>/review-responses/pr-<n>.md` on either backend, found through `sidecar.sh path review-responses` and committed with `sidecar.sh commit`. It is the author's private account of a teammate's review, never written to the PR, and its directory is separate from `reviews/` so it cannot collide with a stamp. With no sidecar it is printed to the terminal and named as not persisted.

`/exploratory-qa` keeps its files in `<sidecar>/exploratory-qa/`, found through `sidecar.sh path exploratory-qa`, on either backend: a person writes `profile.json` (what is disposable) and `brief.md` (the feature), and each guarded run writes `runs/<session id>/`, holding `preflight.ok` and the sealed `debrief/`. The human adds `human-coverage.md` and `comparison.md` there and commits them with `sidecar.sh commit`. Nothing from a run goes to the project tree or the tracker; findings reach the tracker only through `/qa`.

`/handoff`'s doc is not in the table either. It goes to `<sidecar>/handoffs/` on either backend, found through `sidecar.sh path handoffs`, so it survives a restart and stays outside the project tree; it is not committed. With no sidecar it goes to the temp folder.

`sidecar.sh init` derives `forge.write` from `mode` and the forge: owned on a known forge gets `["issues","labels","milestones","prs"]`, and everything else gets `[]`. `sidecar.sh config set mode` re-derives it. `tracker.write` is not read by `backend`.

## The review stamp

On the `sidecar` backend, `/pre-merge` Phase 4 records the reviewed head in `<sidecar>/reviews/<branch-slug>.json` instead of the PR body. `/pre-merge` Phase 1 step 4 and `/closeout` Step 2 read it back.

```bash
bash "$SC" stamp write <branch> <sha> [--base-ref <ref>]   # /pre-merge Phase 4 only
bash "$SC" stamp read <branch>                             # the 40-hex SHA, or nothing with exit 0
bash "$SC" stamp clear <branch>                            # /closeout, once the merge is verified
```

The file's shape is locked in the parent PRD, chrislacey89/skills#407, § Implementation Decisions, "Stamp". It is not restated here. Readers compare `stamp read`'s output with the branch head by string equality, the same rule as the PR-body marker. `read` prints nothing for a stamp it cannot trust: a file that does not parse, a `branch` field naming another branch, or a `reviewed_sha` that is not 40 lowercase hex. Each of those takes the reader's "no stamp" path rather than reporting a divergence that never happened.

`stamp clear` leaves no record of what was reviewed, so after a successful `stamp write` `/pre-merge` also copies the SHA to the work item's `reviewed_sha`, when there is a work item. The copy is the item's history. Review currency is still read from the stamp alone, and `scripts/test-review-currency-marker.sh` fails when a skill names the field for anything but that write.

Every write commits inside the sidecar and never pushes. No verb writes to the project's tree or its `.git`, except `stamp release`'s two flag files, described next. A read can commit in the sidecar too: a verb that finds the sidecar, `backend` and `stamp read` among them, adds a key of this checkout that the sidecar does not list yet, such as a new remote, as an alias, and commits that.

## The base branch

`bash "$SC" base-ref [--name] [--no-pr]` answers the base a review measures against. An open PR for the current branch comes first: its base is read with `gh pr view` ([gh pr view](https://cli.github.com/manual/gh_pr_view)) on a GitHub remote whose `backend stamp` answers `github`, and nowhere else, so a guest repo and a repo on another forge never reach `gh` through it. With no `gh`, a failed read, or no open PR, it reads the `base` recorded on the work items below, then the declared `base_ref`, then the `origin/HEAD` default. `--no-pr` skips the PR and the work item, for a caller that wants the repo's base rather than this branch's. `profile` prints where the answer came from on its `Base ref:` line: this branch's open PR, a work item, the declared `base_ref`, or the default.

## Releasing the lock

`bash "$SC" stamp release <branch> --reason "<why>"` is the route past the post-review edit lock for an edit that is not a review finding. It works on both backends and never writes a stamp: the branch's stamp keeps naming the commit the last review read, and `/pre-merge` is still the only skill that moves it. It removes `.claude/.review-stamped` and writes `.claude/.post-review-edit`, which the classification hook reads as a marker.

**The record lasts until the re-stamp.** Every block that clears the classification markers before the re-stamp moves `.claude/.post-review-edit` to `.claude/.release-pending` instead of deleting it, because on the `github` backend that file is the release's only record. The hook does not read the new name, so the gate behaves as with no marker. A project set up before `/init-pipeline` § 6 reserved the name does not ignore it, and nothing re-runs § 6 for a path the hook does not read, so each move adds it to the repository's `info/exclude` when [`git check-ignore`](https://git-scm.com/docs/git-check-ignore) says it is not ignored. `/execute` Step 0 leaves a `.claude/.post-review-edit` that names the checked-out branch, since that is a release in progress, and removes one that names another branch. `stamp released` reads both files for the branch it is asked about, and `/pre-merge`'s stamp blocks remove both.

| | `github` backend | `sidecar` backend |
|---|---|---|
| The stamp it requires | the marker in the open PR's body, read with `gh`; with no `gh`, a failed read, or no marker it refuses | the branch's `reviews/<branch-slug>.json`; with none it refuses |
| Where `released_at`, `head` and `reason` are kept | in that local file alone, kept as above until the re-stamp; nothing is written to the PR | in that file, and committed as `<sidecar>/reviews/released/<branch-slug>.json` until the next `stamp write` or `stamp clear` |

It also refuses a missing or blank reason, and a branch other than the one checked out. A refusal changes nothing. `stamp released <branch>` prints the recorded head, or nothing, and `stamp released <branch> --reason` the recorded reason, or nothing, read from the same place the head is. `/pre-merge` Phase 1 step 4 starts its review there only when that head carries the stamped tree, so a commit made between the stamp and the release is never skipped.

## Work items

On the `sidecar` backend for `prds` or `slices`, a PRD or slice is a work item: a markdown file at `<sidecar>/work/W-<n>.md`, reached only through `sidecar.sh work`. Its frontmatter fields and body are locked in chrislacey89/skills#407, § Implementation Decisions, "Work item", and the fields added since are recorded in chrislacey89/skills#727, § Implementation Decisions. They are not restated here. A work item's id matches this regex, and no skill writes its own:

```
W-[0-9]+
```

An id is never a bare `#N`. A `#N` names a GitHub issue or PR, and on a guest repo that is the client's. Print and cite work items as `W-<n>`, for example `/prd-to-issues W-12`.

| Operation | `github` backend | `sidecar` backend |
|---|---|---|
| Create a PRD or slice | `gh issue create --body-file f` | `work create --kind prd\|slice --body-file f` (prints the id) |
| Attach a milestone | `--milestone "<name>"` on a milestone object | `--milestone "<name>"` on `work create`; a plain string, and no milestone object is created |
| Parent and blockers | sub-issue and `blockedBy` edges | `--parent W-n` and `--blocked-by W-n,...` on `work create`; `work set W-n blocked_by W-a,W-b` rewrites the blockers in place (`""` for none) |
| Read | `gh issue view <n> --json …` | `work view W-n --json`: the frontmatter fields, plus `body` and `comments: [{at, body}]` |
| Replace the body | `gh issue edit <n> --body-file f` | `work edit W-n --body-file f` |
| Comment | `gh issue comment <n> --body-file f` | `work comment W-n --body-file f` |
| Record a decomposition | a `Decomposed into: #…` comment | `work set W-n decomposed_into W-2,W-3` |
| Maturity, state, PR, PR mode, branch, base, reviewed SHA | labels, `gh issue close`, the PR body, its head branch and its base branch | `work set W-n <maturity\|state\|pr\|pr_mode\|branch\|base\|reviewed_sha> <value>` |
| Record a lesson | nothing; `/compound` skips it | `work lesson W-n <lesson-path>` (adds the path once; works on a closed item) |
| Close | `gh issue close <n>`, with `--reason "not planned"` for a slice not built ([gh issue close](https://cli.github.com/manual/gh_issue_close)), which records the reason and, unlike `--not-planned`, still releases its dependents | `work close W-n [--superseded-by W-m \| --not-planned]` |
| List | `gh issue list …` | `work list [--kind] [--parent W-n] [--branch <name>] [--unblocked] [--state open\|built\|closed\|all]` (ids, one per line; open by default, and `open` lists every item not closed, `built` among them) |
| Read a branch's PR mode | nothing; Stamp only exists only on the `sidecar` stamp backend | `work pr-mode [W-n] [--branch <name>]` (prints `none W-n` or `pr`; an empty `<name>` reads no branch; read-only) |

Three rules differ from the GitHub side:

- `work edit` refuses a body shorter than the one it read and leaves the file unchanged. Ticking a checkbox keeps the length the same, so a shorter body means something was dropped. That is the same guard the pipeline's PR-body and issue-body edits run by hand.
- `decomposed_into` and `blocked_by` are replaced on every `set`, never appended to, so a reader always sees the latest list. A `blocked_by` set takes only ids that exist, as `create --blocked-by` does, and is refused when it would make an item wait on itself. That check reads every work item, so a set that names at least one blocker is refused when any work item cannot be read. A set with an empty list (`""`) can make no cycle and is not checked.
- `work comment` is the only writer of a `## Comment <ISO-8601>` section. A body that contains such a line is refused.

A work item's `state` is `open`, `built`, or `closed`, and `work set` refuses anything else. `built` means the slice's commits are on its recorded `branch` and its PR has not merged: `/execute` Step 6 writes it after the slice's commit, and `/closeout` Step 3 moves it to `closed` at merge. Several slices can be built in order on one branch with one PR at the end, so `/pre-merge` Phase 2 records the branch's PR on every `built` slice of the branch, and `/closeout` closes every slice whose `pr` holds the merged PR.

`work list --unblocked` prints items that are open and whose `blocked_by` ids are each closed, but not closed as not planned, or built where their commits are. A `built` blocker is met when its recorded branch is the one checked out, or when that branch's tip is an ancestor of `HEAD` ([git merge-base --is-ancestor](https://git-scm.com/docs/git-merge-base)), as on a branch stacked on it. The tip is read from `refs/heads/<branch>`, then from `refs/remotes/origin/<branch>`, which stands in once the local branch is gone; no other remote is read. A `built` blocker with no recorded branch, or whose branch resolves to neither ref, still blocks. An id that does not exist counts as open.

A work item's `close_reason` is `not-planned` when the item was closed without being built: `work close W-n --not-planned` writes it, for a slice dropped in `/prd-to-issues`' rescope or deferred by the team. It closes the item, so it stops holding its PRD open, but a dependent that lists it in `blocked_by` stays blocked in `work list --unblocked` and `/execute` Step 0's gate, because the work it waits on does not exist. A later `work close` replaces it with its own reason, as it replaces a `superseded_by`, and any `work set W-n state` removes it. `work view` shows the field, `trace` prints `(not planned)` beside the item's state and `closed, not planned` for a neighbor, and `/closeout` Step 3 counts such a slice as closed when it reports the parent PRD and names it: `parent W-1: every slice is closed (not planned: W-3)`.

A work item's `pr_mode` says whether its branch gets a PR of its own: `pr`, the default when the field is absent, or `none` for a branch that is stacked under another or stays local. `/pre-merge`'s **Stamp only** choice writes `none`, and Phase 2 then opens no PR for a branch with such an item. `work pr-mode [W-n] --branch <name>` is the one read of it, which Phase 2 and the menu after it both make: it prints `none W-n` when that item, or an item not closed on the branch, records `none`, and `pr` otherwise. It is a separate field because `pr` holds a PR or nothing. Stamp only exists only on the `sidecar` stamp backend: on `github` the stamp is in the PR body, so a branch with no PR has nowhere to keep one.

A work item's `branch` is the branch it is being built on. `/execute` writes it when the slice starts and `/pre-merge` Phase 2 writes it again before the PR. `work list --branch <name>` prints the items on a branch, and it can print more than one: slices can share a long-lived branch, and a branch name is reused after a merge. A caller that needs one item checks that it got exactly one.

A work item's `base` is the branch a stacked slice was branched from: a sibling slice's branch, not the repo's base. `/execute` Step 0 writes it when it branches the slice from that sibling, and `work set` refuses a name that does not resolve as `origin/<name>` or `<name>`. `base-ref` reads it, as [The base branch](#the-base-branch) says, from the items not closed whose `branch` is the one checked out: items that record different bases make it refuse and name each one, and an item it cannot parse is skipped. A recorded base stops applying once the parent slice is done: when every work item whose `branch` is that base is closed, `base-ref` skips it silently, even while the branch still resolves, and a base that no longer resolves, because its PR merged and the branch was pruned, is named on stderr and skipped. `work set W-n base ""` deletes the field; `work set` refuses a base on a PRD, or one that is the item's own `branch`. An item with no `base` was branched from the repo's base. `work view` shows the field and `trace` prints a `base` line; `work list`, `--unblocked`, a dependent's blockers, and the parent PRD's close offer do not read it.

A work item's `lessons` lists the lessons it taught. `/compound` Phase 5's work-item block adds them with `work lesson`, and states when it records. A path inside the project's tree is stored relative to its top level, and any other path is stored absolute. The list format splits on commas, so a path with a comma, a space, or a bracket is refused.

`sidecar.sh trace W-n [--json]` reads one work item's neighbors in both directions and writes nothing. It prints the items the item's fields name and the items that name it, the research file its body cites (a slice with none gets its parent PRD's), its `review-responses` record, and the dates of its newest `## Review Notes` and `## Review Disposition Ledger` comments. It also prints the item's branch, the head `/pre-merge` last stamped for it, and its fix runs: the records that name it with `--work`, and, listed apart as branch-level, the records on its branch that name no work item. It prints the item's lessons, and for a PRD each slice's lessons under that slice. A neighbor that is missing is printed as missing and does not fail the call. `sidecar.sh trace <lesson file>` does the same for a lesson's citations and needs no sidecar, so it works on either backend; when there is a sidecar it also prints the work items that list the lesson. After those lines it prints a `replaces` and a `related` line per file each of the lesson's names resolves to (`MISSING:` and the name when none does), then a `replaced by` line per lesson whose `replaces` names this one; a file in a group member's store is prefixed `related project: `. `--json` carries the same as `replaces`, `related` (each `{name, resolved: [{path, related_project}]}`), and `replaced_by` (`[{path, related_project}]`). `scripts/test-sidecar-trace.sh` pins the output, and reads the text it depends on from `/write-a-prd`'s and `/prd-to-issues`' templates.

Two skills read `trace`. `/execute` Step 1 traces a slice and its parent PRD before the solutions grep, so the lessons sibling slices taught are read first. `/help` Phase 1b reads the work store in place of `gh issue list`: the open PRDs, the open slices, `work list --unblocked` as the frontier, a trace of each open PRD, and a trace of the current branch's work item. Both blocks are run as written by `scripts/test-sidecar-trace.sh`.

## Lesson recall

A lesson's frontmatter carries three one-line lists that the `lessons` verbs read: `paths` (the files and folders the lesson concerns, relative to the project's top level), and `replaces` and `related` (other lessons, by file name). Each is written as one bracketed line, `key: [a, b]`, and an empty one as `[]`. A `replaces` or `related` name resolves to every lesson file with that base name in the directories `solutions-dirs` prints and, read-only, in those `related-solutions-dirs` prints, so a lesson can replace or relate to one in another project of its group; nothing writes through such a link. "Replaced by" is derived on every read from the lessons whose `replaces` names a lesson, and is never stored.

`sidecar.sh lessons match <path>... [--record <start|changed>]` lists the lessons whose `paths` line names a given file, or a folder above it. Without `--record` it writes nothing. A path may carry a line suffix, as a Context anchor does, and is matched without it; which suffixes are stripped, and when, is `require`'s rule, stated in `sidecar.sh`'s header under *require resolution order*. A `paths` entry is relative to the project's top level and matches on path-segment boundaries only, so `scripts` matches `scripts/x.sh` and not `scripts-old/x.sh`. It reads every lesson under the directories `solutions-dirs` prints, so it needs no sidecar and works on either backend; lessons in a related project's sidecar are not matched, because their paths name files in another checkout. Each matched lesson is one line, `<exact|folder><TAB><lesson path><TAB><title>`, with a fourth field `replaced-by:<lesson file name>[,<name>...]` when another lesson here or in the group replaces it, then `flags:<n>` when the lesson has open flags (below); a replaced or flagged lesson is still listed. Later fields are appended, never reordered. Lines are ordered: every `exact` line first, then `folder` lines from the deepest folder up. With no match the first line is `no lesson points at these files`, and with no paths given it is `no file list given; nothing to match`. A receipt line always follows: `lessons: <m> matched, <s> scanned, <p> with paths, projects: <name>, recorded: <yes|no>`. `<name>` is the sidecar's name, or with no sidecar the main checkout's folder, the same from every worktree. It exits nonzero with nothing on stdout when it is run outside a git repository, when the lesson directories cannot be listed, when a lesson's header cannot be read, when a temp directory cannot be made, or when the match or its sort fails, so a failed lookup never reads as an empty one; stderr names which.

With `--record`, the command appends the run to `<sidecar>/lookups/<branch-slug>.jsonl` and commits it in the sidecar, one JSON object per line: `at`, `branch`, `phase` (`start` or `changed`), `files`, `scanned`, `with_paths`, `projects`, `matched` (lesson file names), and `outcome` (`matched`, `none`, `no-files`, or `failed`). A failed lookup is recorded before its nonzero exit. The receipt then says `recorded: yes`, or `recorded: no:` and the reason: no sidecar resolves, `HEAD` is detached, or the write failed. Each write goes through a temp file renamed over the log, and a trailing line with no newline is dropped, so the log holds complete lines only. The slug is the one [Branch slugs](#branch-slugs) describes. Lesson names in this file are private sidecar content, and nothing copies them into a PR. `/execute` runs the lookup twice per slice: in Step 1 on the files the slice plans to touch (`--record start`), and in Step 4 Tier 1 on the files it changed (`--record changed`). `scripts/test-lesson-recall.sh` pins the output and the record, and runs both blocks as written.

`sidecar.sh lessons check [<lesson-file>]` reports loose ends and changes nothing. With a file it checks that lesson; without one, every lesson under the directories `solutions-dirs` prints. Each loose end is one line, `<kind><TAB><lesson path><TAB><detail>`, grouped by lesson in path order, and a `loose ends: <n>` total ends the output. The kinds: `no-paths` (no `paths` key, or an empty list), `dead-path` (a `paths` entry that names no file or folder in the project tree; a renamed file is not followed), `bad-list` (a `paths`, `replaces`, or `related` value not written as one bracketed line, or an entry holding a comma, space, or bracket), `dead-link` (a `replaces` or `related` name that resolves to no lesson), `ambiguous-link` (a name that resolves to more than one file), and `unlisted` (no work item's `lessons` lists the lesson). `unlisted` needs work items, so when `backend slices` answers `github` the check prints `unlisted: n/a` in its place. It exits 0 whenever the check ran, whatever it found, and nonzero only when it could not read the lessons. `/compound` Phase 5 runs it on the lesson it just saved.

`sidecar.sh lessons audit [--branch <name>]` reports whether recall is working and writes nothing. Each line starts with its section's label, in this order: `self-check:` runs the real matcher on the first entry of the first lesson that carries `paths` and prints `pass` only when that lesson comes back, `FAIL:` and why otherwise, and `could-not-run:` and the reason when no lesson carries `paths`, so it never passes having compared nothing. `coverage: <p> of <s> lessons carry paths`. One `group: <name> readable|unreadable` line per member of the project's `solutions.system` group and per `solutions.related` key; a sidecar whose `sidecar.json` cannot be read may be a member, so it is listed as `unreadable`, and so is a related key that matches no sidecar. `loose ends: <n>` is the total `lessons check` prints. Then one `runs: <branch> <class>` line per branch with a log file, where the class is `both`, `start-only`, `changed-only`, or `failed`: a phase counts when its record's outcome is not `failed`, and a branch whose every record failed is `failed`. With no log files the line is `runs: none recorded`, and with no sidecar `runs: lookups are not recorded: no sidecar`. After the runs, one `flags: <lesson file name> returned <r> flagged <f> latest: <reason>` line per lesson with an open flag: `<r>` counts the run-log records whose `matched` names it, `<f>` its open flags. `--branch <name>` prints only that branch's `runs:` line, or `no lesson lookup recorded for this branch`, or `lookups are not recorded: no sidecar`. That is the line `/pre-merge` Phase 1 reads and Phase 4 prints after the findings, as information that is never a finding, never blocks, and never reaches the PR. The audit is the run log's reader, kept apart from the command that writes it, because a check that a step ran cannot live inside the step that may not run.

`sidecar.sh lessons flag <lesson-file> --for <path> --reason <text>` records that a returned lesson does not apply, and `lessons flag <lesson-file> --keep <entry>` records that a person kept the entry a flag objected to. Both append one line to `<sidecar>/lesson-flags.jsonl` and commit it in the sidecar: a flag `{at, branch, lesson, entry, for, reason}`, where `entry` is the `paths` entry through which the lesson matches `<path>` (a line suffix on `<path>` is stripped as `lessons match` strips it), and a keep `{at, lesson, entry, settled: "kept"}`. A flag is open while its `entry` is still in the lesson's `paths`, `replaces`, or `related` and no later keep line names the same lesson and entry, so narrowing the lesson by hand settles it. A flag changes no lesson file and never stops a lesson from being returned; only a person edits a `paths`, `replaces`, or `related` line. A flag on a group member's lesson is recorded in this project's sidecar, and the member's lesson is never touched. With no sidecar there is nowhere to record one, so the command refuses and names the lesson file to edit by hand. Flags and their reasons are private sidecar content, like the run log.

`sidecar.sh lessons propose <lesson-file>` prints the two lines `/compound`'s guided pass offers for a lesson saved before `paths` existed, and writes nothing: `paths: [...]`, each of the lesson's `components` entries that names an existing file or folder in the project tree, in order and once, and `related: [...]`, each lesson its `## Related` section and `Sibling docs:` line cite that resolves to a lesson here or in the group, by file name. An entry with a wildcard, comma, space, bracket, or quote is left out. It never proposes `replaces`. A person confirms each lesson's lines before the pass writes them.

## Branch slugs

A branch name is not a safe file name: `feat/x` has a separator, and a branch can carry any UTF-8. The slug keeps `a`–`z`, `0`–`9`, `.`, `_`, and `-`, and writes every other byte as `%XX` in uppercase hex. `feat/x` becomes `feat%2Fx`, and `Feat` becomes `%46eat`.

The slug is reversible, so two branches never share a file. Uppercase is encoded too, so `Feat/X` and `feat/x` stay apart on a case-insensitive filesystem. Readers still match on the JSON `branch` field, never on the filename.

`scripts/test-state-backend.sh` runs the routing truth table, the slug round trips, the `work` verbs, and `/execute`'s work-item gate and writeback against the real script, and reads the id regex out of this file.
