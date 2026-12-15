---
name: visual-recap
description: "Side-route skill that renders a change as a single self-contained interactive HTML artifact — a finished diff, PR, or branch, or a plan's decisions and architecture before any of it is built. Three block sets: a scrolling recap for auditing a change (file-tree + change flags, annotated split diffs with line-anchored callouts, schema/API contract cards, UI wireframes, before/after columns, a per-unit series when one root cause repeats across four or more near-identical sites), a paged walkthrough deck for arguing a reader through one (premise → changes → mechanism → aftermath), and forward-looking blocks for a plan (decision cards, options comparisons, architecture diagrams — every field cited or visibly asserted). Diagrams take a CSS spine when trivial and Mermaid-via-CDN when multi-stage or behavioral. Use when a reader who didn't author the change or the plan needs to grasp its shape before reading prose. Optional and never auto-invoked; skip small or obvious diffs, and plans whose decisions foreclose nothing. Not a defect finder (that's /pre-merge), not free-form diagramming (that's /excalidraw-diagram), not a committed artifact (the HTML is transient)."
sources:
  primary:
    - "Best Kept Secrets of Peer Code Review — Jason Cohen"
    - "The Design of Everyday Things — Don Norman"
  secondary:
    - "Thinking in Systems — Donella Meadows"
    - "The Visual Display of Quantitative Information — Edward Tufte"
    - "Envisioning Information — Edward Tufte"
---

# Visual Recap

Render a finished change as a single self-contained interactive HTML file that shows a reviewer the *shape* of the diff before they read the lines: which surfaces moved, which hunks are load-bearing, what's risky — with callouts anchored to the exact lines, then a drop into the literal code. The output is **reviewer comprehension as a portable artifact**, not a defect list.

It renders in one of **two modes**, chosen in Step 1 and never defaulted into: a **scrolling recap** when the reviewer is auditing a change, and a **walkthrough deck** — one idea per screen, premise → changes → mechanism → aftermath — when the reviewer has to be argued through one.

This skill exists because Cohen's strongest empirical finding is *author preparation*: an annotated walkthrough prepared by someone who understands the change correlates with near-zero defect variance. The pipeline produces that annotation as terminal prose (`/pre-merge`, `/walk-commits`) but never as a highlightable, shape-first surface — so the reviewer rebuilds the change's topology in their own head before judging any line. `/visual-recap` produces the missing surface (Meadows: a missing high-bandwidth feedback flow in the review loop) **without any lock-in** — the agent authors the HTML directly; there is no renderer package, no build system, no server, no MCP connector, and no hosted database. GitHub PR review comments stay the durable channel.

It also renders the *forward* direction — a plan's decisions and architecture, before any of it is built. There is no separate `/visual-plan` skill and none is coming (chrislacey89/skills#317): a second command name buys nothing the mode selection in Step 1 does not already buy, and costs an inventory surface in every discovery doc. The two directions share one data model — a recap renders *from* a finished diff, a plan renders *toward* a change that does not exist — which is why they share a token core, a serializer, and a grounding rule rather than a codebase.

## Invocation Position

This is a **side-route skill**. It does not block merge and is **never auto-invoked**.

It reconnects to the main pipeline at the `/pre-merge` → merge boundary, exactly like `/walk-commits`: run it when you want shape-first comprehension before approving, then continue down the default path from `/pre-merge` (`/compound` in-PR if a durable lesson emerged, a `/pre-merge` re-run, then `/closeout`). `/pre-merge` Phase 4 may *recommend* it — without invoking it — when the person merging didn't author the diff, the same way it recommends `/walk-commits`.

Use `/visual-recap` when:

- A reviewer who did **not** author the change needs to grasp its shape across multiple files before reading lines.
- The change's topology (what moved where, which hunks are load-bearing) is hard to hold in your head from flat terminal output.
- You want a portable, line-anchored artifact you can open in a browser and feed answers back from.
- A **plan** commits to decisions that a reader skims past in prose. `/write-a-prd`'s `## Implementation Decisions` is a flat bullet list; nothing in it marks which bullets foreclose something. Reconnects at the `/write-a-prd` → `/prd-to-issues` boundary rather than the merge boundary, and produces the same transient artifact.
- A **`/shape` closing summary** has to be grasped by someone who was not in the session. Reconnects at the `/shape` → `/research` boundary.
- A **PRD's slice set** has to be seen as a build order, with what is still open. Reconnects at the `/prd-to-issues` → `/execute` boundary.

Choosing between the two comprehension side-routes: `/walk-commits` steps the branch commit-by-commit with per-commit sign-off — reach for it when the history is the story and each commit deserves its own verdict. `/visual-recap` renders the whole change as one connected surface — reach for it when the final shape matters more than the path that produced it.

**Do not** use `/visual-recap`:

- **For small or obvious diffs.** This is the load-bearing gate. A one-file, few-line change reads faster as plain text; generating ceremony HTML for it is filler bait (Norman, *featuritis*; Meadows, *policy resistance*). If `/pre-merge` or `/walk-commits` terminal output already makes the change legible, do not render a recap. When unsure, skip.
- **To find defects** across the diff — that is `/pre-merge`'s adversarial, dimension-based review. The recap renders *comprehension*, not findings.
- **To draw free-form architecture arguments** — that is `/excalidraw-diagram`. The recap stays clean and structured.
- **To produce a committed artifact** — the HTML is transient (see the transient-artifact rule). Never commit it.

The line that keeps this distinct from `/pre-merge`: **comprehension surface, not defect-finding.** If you catch yourself enumerating bugs, you are running the wrong skill.

## The floor: lean is not thin

The skip gate cuts filler — but a change that *passes* the gate owes the reviewer a substantial surface. The failure mode on the other side of filler is the **thin recap**: a sparse three-block render of a 40-file change — one diagram, one sentence, one file list — that forces the reviewer back into the raw diff anyway, under-serving them exactly as much as boilerplate over-serves them. Restraint applies to *decoration and repetition*, never to *coverage*: every meaningful changed surface either gets a block or is intentionally omitted (see the coverage inventory in Step 3).

- **GOOD** — a 25-file auth change: a two-paragraph overview (objective, the session-storage decision, the token-expiry risk), a data-model card for the `sessions` table, an api-endpoint card for the new refresh route, the file-tree with flags, a CSS flow diagram of the new token path, and five key files each with an intent summary and 2–3 line-anchored callouts.
- **BAD** — the same change as one diagram, one sentence, and a file list; or the opposite wall: every hunk reproduced with a callout on each.

## The shared rendering core

All of the HTML vocabulary, the copy-text serializer, the Grounding Rule, secret-redaction, and the Tufte quality bar live in **`references/visual-rendering-core.md`** — the single bar this skill and `/walk-commits` both author against. The concrete shapes it points at — the fixed CSS token core and copy-paste-ready markup for each block — live in **`references/visual-recap-design.md`**, the canonical skeleton you copy from so artifacts come out consistent run-to-run. That doc has two parts, and they are two **modes**, not two layouts: **Part I (§1–§19)** is the scrolling recap; **Part II (§D1–§D9)** is the walkthrough deck. Both share the §1 token core, the Grounding Rule, secret-redaction, the reading budget, and the transient-artifact rule. Read the core and the part your mode selects, before rendering. The points below are the skill-level discipline; the core is the rendering contract and the design doc is the skeleton.

When a *choice* is what needs rendering rather than a change — three or more mutually exclusive options, each carrying three or more attributes, not orderable on one axis — the block is the **options-comparison** (`references/visual-recap-design.md` §11), and its threshold and its relationship to the `AskUserQuestion` menu live in `references/next-step-menu.md`. That block is forward-looking, so its grounding rule differs: each cell is cited with its source or visibly marked asserted (`references/visual-rendering-core.md` §1, *Forward-looking blocks*).

Two rules from the core are load-bearing and worth restating here:

- **The Grounding Rule.** Every structured value — paths, line numbers, hunk text, ±counts, commit hashes — is mechanically derived from the real diff (`git show`, `git diff`, `git diff --stat`), copied not retyped. The model writes **prose only** (callout notes, hunk intent summaries, change flags); the blocks that are cited or model-authored instead are listed in core §1. A confidently-wrong recap is more dangerous than plain text because a reviewer who trusts the summary skips the line it got wrong. Visual emphasis must not exceed the real change (Tufte, Lie Factor ≤ 1).
- **Secret-redaction runs before any HTML is written.** Mask values for `*_KEY` / `*_SECRET` / `*_TOKEN` / credentialed URIs / PEM blocks — keep the key, mask the value — and note once in the overview if anything was masked. The artifact is portable; a leaked secret in a copied file is unrecoverable.

## Process

### 1. Resolve the change and apply the skip gate

Resolve what to recap — a branch range, a PR, or a working diff:

```bash
SC="<this skill's directory>/references/sidecar.sh"
BASE_REF="$(bash "$SC" base-ref)" || { echo "base-ref failed: not guessing a base" >&2; exit 1; }
git diff --stat "$BASE_REF...HEAD"
git log --oneline --no-merges "$BASE_REF..HEAD"
```

Do not hardcode `main` — detect the base (this repo itself uses `prod`). For a PR, resolve its head/base with `gh pr view <n>`. The `git diff` is three-dot (diff from the merge base) while the `git log` stays two-dot — swapping the diff to two-dot reports deletions for base-side work this branch never touched, and the Grounding Rule above stakes this skill on those ±counts being real.

**Multi-repo mode: one feature across two or more repositories.** When a feature spans a caller and the service it calls, the findings worth the most sit between them: a status value spelled differently on each side, a cap both sides enforce, an id-keyed map on one side against an ordered list on the other. Two single-repo recaps each read fine and never show any of it. So take every repository in one recap, one scope each, written `<repo-path>@<base>..<head>`, where `<repo-path>` is a local checkout and the two refs exist in it. Write the scopes into the block's `set --` line, replacing both placeholders and adding one string per further repository. For a PR in each repository, read its base and head with `gh pr view <n>` in that checkout first. The block checks every scope before it diffs any, so a bad one stops the run with nothing half-printed:

```bash
# visual-recap: multi-scope resolve
# Fill in one scope per repository: <repo-path>@<base>..<head>, split at the first `@`.
set -- "<repo-path>@<base>..<head>" "<repo-path>@<base>..<head>"
[ "$#" -ge 2 ] || { echo "multi-repo mode needs two or more scopes; use the single-repo block above" >&2; exit 1; }
usage='write each scope as <repo-path>@<base>..<head>, with two dots'
for scope in "$@"; do
  repo="${scope%%@*}"; range="${scope#*@}"
  [ -n "$repo" ] || { echo "scope [$scope]: the repo path is empty; not guessing" >&2; exit 1; }
  case "$range" in
    *...*|"$scope") echo "scope [$scope]: $usage; not guessing" >&2; exit 1 ;;
    ?*..?*) ;;
    *) echo "scope [$scope]: $usage; not guessing" >&2; exit 1 ;;
  esac
  { git -C "$repo" rev-parse --verify --quiet "${range%%..*}^{commit}" &&
    git -C "$repo" rev-parse --verify --quiet "${range#*..}^{commit}"; } >/dev/null ||
    { echo "scope [$scope]: a ref does not resolve in $repo; not guessing" >&2; exit 1; }
  git -C "$repo" merge-base "${range%%..*}" "${range#*..}" >/dev/null ||
    { echo "scope [$scope]: the two refs share no merge base in $repo; not guessing" >&2; exit 1; }
done
for scope in "$@"; do
  repo="${scope%%@*}"; range="${scope#*@}"
  base="${range%%..*}"; head="${range#*..}"
  echo "== scope: $repo @ $base...$head"
  git -C "$repo" diff --stat "$base...$head"
  git -C "$repo" log --oneline --no-merges "$base..$head"
done
```

The diff is three-dot and the log two-dot inside each scope, for the reason the single-repo block gives. Every path, line, and count the recap prints is derived from its own scope and labeled with its repository (`<repo>:<path>:<line>`), because two repositories routinely share file names. The skip gate reads the scopes together, and a multi-repo recap **must carry the seam section**; its placement, its parts, and its citation rule are in `references/visual-recap-design.md` §16. A recap of several repositories without it is two single-repo recaps stapled together, the thing this mode exists to replace. Multi-repo mode renders as either mode, picked by the question below: the scroll carries the seam as a section, and the deck carries it as screens in its mechanism group (§16 has the markup for both).

**Scope the whole work unit.** When invoked mid-session after work has already happened, the default scope is everything the session produced — the original implementation plus follow-up fixes, tests, and doc updates — not just the most recent edit. Exclude unrelated dirty work that predates the session. When regenerating a recap after feedback, keep the broad scope; never narrow it to just the latest fix unless asked.

**Apply the skip gate now.** Look at the `--stat`. If the change is small or obvious — a single file, a handful of lines, a mechanical rename — say so and **recommend skipping the recap**; the terminal output from `/pre-merge` or `/walk-commits` is faster. Only proceed when the topology genuinely warrants a shape-first surface. This gate is the skill's main defense against becoming filler.

**Then choose the mode, and say which you chose and why.** There are two canonical modes and they answer different questions. Do not default into one — a mode that is never selected is a mode that happens when nothing selects anything.

> **Is there one story the screens advance, or is the reader still learning the domain? → the deck. Is the reviewer auditing parallel hunks? → the scroll.**

- **Scroll recap** (`references/visual-recap-design.md` Part I, §1–§19) — a single scrolling column. Take it when the reviewer's job is to check a topology: which files moved, which contracts changed, which hunks are load-bearing. They already hold the *why* and need the *where*.
- **Walkthrough deck** (`references/visual-recap-design.md` Part II, §D1–§D9) — one idea per screen, paged, with a grouped rail and the arc **premise → the changes → the mechanism → aftermath**. Take it when the change has a causal arc and the *why* has to land before any hunk means anything: a sweep with one thesis, a chain of moves that depend on each other, a review's own story.

**A reader still learning the domain the change touches takes the deck, even when the diff looks like an audit.** The scroll's prose is written for someone who already knows the project's language and shape (Step 3), so it hands this reader a correct map of things they cannot connect to anything. The deck's premise screen (§D6) is where they get that ground, with a glossary card they can return to, and quote cards (§15) put the decider's own words on the screen where each change appears. A newcomer to the team, or a reviewer from outside it, is this reader. When the change moves one item across several hops (a request crossing a seam, a record passing through layers), the deck can also follow that item through them (§18, *follow one item*): as a hop list when the path is a straight line, with the item's real data shown on every card, or as a staged scene when it branches. A reader who will review that code can then read it in order (§19, *reading path*), predicting what it does at the two or three stops where a first guess is likely to be wrong.

The tie-break when both modes fit, learner exception included, is stated in `references/visual-recap-design.md` §D1. Two rules bound the deck and are not negotiable (§D2): **no comparison may span screens**, and **never page a population** — N near-identical instances of one cause are the finding, so they go co-visible in one screen, never one per screen.

**When the subject is a plan rather than a diff, the mode question is answered before you get here.** A shaped PRD, a research artifact, or a proposal has no diff, so the resolve step above does not apply: skip it and render the **forward-looking blocks** instead — **decision cards** (`references/visual-recap-design.md` §13) for the commitments the plan makes, an **options-comparison** (§11) for a fork it has not settled, an **open question** (§14) for what it cannot settle yet, and a **§5 diagram** for the architecture it implies. A named plan subject (below) also gets a **staged scene** (§18) when it has an order to show. The scroll shell holds them; the deck holds them when the plan has a causal arc.

Those first three are one decision at three stages, and a live plan surface usually shows more than one stage at once: a question that has no options yet, a fork rendered as a matrix, a choice already made and rendered as a card. **When a card records the outcome of a matrix on the same surface, carry the winning option's slug into the card's id** — the derivation and its worked example are in `references/visual-rendering-core.md` §4's id registry. Numbering the decisions instead is the failure: insert one, regenerate, and every answer already pasted back attaches to a different decision with nothing reporting it.

Two things change, and both are load-bearing. **The Grounding Rule inverts** — there is nothing to derive from, so every field is *cited* (quoted from the PRD or issue body, the research artifact, or current code at `file:line`, and showing that source) or visibly *asserted*, per `references/visual-rendering-core.md` §1. The one part of a plan that stays derived by tooling is a slice set's structure (*Subject: the slice set of a PRD*, below). **The skip gate gets stricter, not looser**: render a decision card only for a decision that forecloses something. A plan whose decisions are all preferences reads faster as the prose it already is, and drawing it gives commitments weight they have not earned — the same Lie Factor the recap side guards against, measured in evidence instead of lines.

**When the change feels abstract to the audience, recommend `/re-pitch` — never invoke it.** The deck's premise screen is a re-pitch-shaped retelling (one anchor sentence, every domain term glossed on first use, no forward references), and in the field a `/re-pitch` run mid-session became a deck's opening screen directly. If the reader signals the change is not landing, name `/re-pitch` as the option and let them take it; same rule as every other cross-skill seam here.

#### Named plan subjects

Asking for a subject by name ("the shape", "PRD #n", "the slices of #n") is the selection. There is no flag. For each one, the rows of its mapping are Step 3's coverage inventory: render each row, or say the source had nothing for it. Run secret-redaction over the subject's text before any of it reaches the HTML (`references/visual-rendering-core.md` §2). Write the page's blocks first, each with a stable id, so the scene's steps can cite them.

#### Subject: a `/shape` closing summary

`/shape` writes no file, so the summary is the one in this conversation or the one the user pastes. **When neither is present, stop and ask for it.** Do not rebuild a summary from an issue, a research note, or the transcript's shaping questions.

The scene (`references/visual-recap-design.md` §18) has three views, all on the page: **the problem today**; **the choices added up**; **where each assumption sits**, which sets each assumption's state on the part of the picture it sits under (`maybe` for `Uncertain`, `risk` for `Speculative`). Each step cites the ids of the cards or rows it rests on, or is marked asserted. When the summary has no order to show, there is no scene: use a §5 diagram or prose, and say which on the page.

| Category | Renders as |
|---|---|
| **Choices** | a decision card (§13) for each choice that forecloses something, a table row with an id for every other choice, and the scene's second view. What a choice leaves out is that card's "rules out", or its own row under "left out" |
| **Terms** | a table: the term, its one-sentence definition, the alias to avoid. Use the same word in the scene |
| **Assumptions** | `Uncertain` and `Speculative`: an open question (§14) each, carrying the tag and its research question. `Likely` and `Established`: a table with the tag. All of them: the scene's third view |
| **Impositions** | a table: the constraint and where it comes from |
| **Structural signals** | a short table, in plain prose per row, with no decision card |

#### Subject: a PRD

Read the PRD by its id with the block below, never from memory. It takes `#<n>` or `W-<n>`, asks `sidecar.sh backend prds` where PRDs live, and prints the body. A nonzero exit prints no body and says why on stderr: relay that and stop. On GitHub the read is [gh issue view](https://cli.github.com/manual/gh_issue_view), and "is a PRD" is `/execute` Step 0's shaped-pitch headings, minus a slice and a feature issue that is still a bet.

```bash
# visual-recap: read prd
# Fill in the PRD's id: #<n>, or W-<n> on the sidecar backend.
PRD="<prd id>"
SC="<this skill's directory>/references/sidecar.sh"
BACKEND="$(bash "$SC" backend prds)" || { echo "backend refused: not guessing where the PRD is" >&2; exit 1; }
case "$BACKEND" in
  github)
    N="${PRD#\#}"
    case "$N" in ''|*[!0-9]*) echo "[$PRD] is not an issue number, and PRDs here are GitHub issues" >&2; exit 1 ;; esac
    ITEM="$(gh issue view "$N" --json number,url,body)" || { echo "could not read #$N" >&2; exit 1; }
    ;;
  sidecar)
    case "$PRD" in W-*) ;; *) echo "[$PRD] is not a W-<n> id, and PRDs here are work items" >&2; exit 1 ;; esac
    ITEM="$(bash "$SC" work view "$PRD" --json)" || { echo "could not read $PRD" >&2; exit 1; }
    ;;
  *) echo "backend answered [$BACKEND]: not guessing" >&2; exit 1 ;;
esac
UNFENCED='
def unfenced: split("\n") | map(sub("\r$"; ""))
  | reduce .[] as $l ({code: false, out: []};
      if ($l | test("^ *(```|~~~)")) then .code |= not elif .code then . else .out += [$l] end)
  | .out;'
IS_PRD='
if has("kind") then .kind == "prd" and (.maturity // "prd") == "prd"
else ((.body // "") | unfenced) as $lines
  | ((.url // "") | test("/pull/") | not)
    and any($lines[]; test("^#+ *(Appetite|Rabbit Holes|No-gos|User Stories|Implementation Decisions)\\s*$"; "i"))
    and (any($lines[]; test("^## Parent PRD\\s*$")) | not)
    and ($lines | join("\n") | test("(^|\n)[#*` -]*Current maturity[:*`\\s]*(roadmap bet|research-ready)"; "i") | not)
end'
printf '%s' "$ITEM" | jq -e "$UNFENCED $IS_PRD" >/dev/null || { echo "$PRD is not a shaped PRD" >&2; exit 1; }
BODY="$(printf '%s' "$ITEM" | jq -r '.body // ""')" || { echo "could not read the body of $PRD" >&2; exit 1; }
[ -n "$BODY" ] || { echo "$PRD has an empty body" >&2; exit 1; }
printf '%s\n' "$BODY"
```

The scene has two views, both on the page: **how it works today** and **how it works as specified**. Both are drawn from the mechanism in the Solution, on the same items in the same places, so the difference is what the reader sees. Each step cites the PRD section it comes from or current code at `file:line`, or is marked asserted. **A PRD whose Solution has no ordered steps gets no scene.** Use a §5 diagram, or prose when there is nothing to connect, and say on the page which it is and why.

| Section | Renders as |
|---|---|
| **Problem** | plain prose at the top, and the source of the scene's first view |
| **Appetite** | plain prose: the budget, and that it is a target |
| **Target / Estimate / Commitment** | plain prose, the three kept apart |
| **Uncertainty / Confidence** | plain prose for the confidence, an open question (§14) for each driver still unanswered |
| **Solution** | the staged scene (§18), or the §5 diagram or prose that stands in for it. A solution that changes what happens to one item along a straight path takes §18's hop list instead, `Today` beside `As specified` at the hop where they split |
| **Rabbit Holes** | a table: the risk and its resolution. A decision card (§13) only for a resolution that forecloses something |
| **No-gos** | a table, in the PRD's words |
| **User Stories** | plain prose: the numbered list, must-haves before nice-to-haves, numbers unchanged |
| **API Contract Sketch** | plain prose and a table of operations, each cited to the sketch |
| **Implementation Decisions** | a decision card for each that forecloses something, a table row with an id for every other, and each locked contract shape verbatim as a code block |
| **Research Reference** | plain prose: the reference, as written |
| **Lessons from Past Solutions** | plain prose: each lesson's path and what it changes here |

#### Subject: the slice set of a PRD

Read the set by the PRD's id with the block below, never from memory. It resolves the id as *read prd* does, then prints one JSON object on either backend:

```json
{"prd": "<id>", "slices": [{"id": "<id>", "title": "<str>", "state": "open", "type": "AFK", "blocked_by": ["<id>"]}]}
```

`state` is `open` or `closed`, or on the sidecar backend `not-planned` for a slice closed without being built. `type` is `AFK`, `HITL`, or empty when the body states none. The array is already a dependency order. On GitHub the read is [gh issue list](https://cli.github.com/manual/gh_issue_list): a slice is an issue whose own `## Parent PRD` section names this PRD, and its blockers are its dependency edges, or its `## Blocked by` section when no edge was ever wired. On the sidecar backend a slice is a work item with this parent, its blockers are the `blocked_by` field, and its title, which the store has no field for, is the first sentence of its `## What to Build`. A slice whose prose and recorded blockers differ is named on stderr, one line each: show those lines on the page. A nonzero exit prints no JSON and says why, a cycle included: relay that and draw no scene.

```bash
# visual-recap: read slices
# Fill in the PRD's id: #<n>, or W-<n> on the sidecar backend.
PRD="<prd id>"
SC="<this skill's directory>/references/sidecar.sh"
BACKEND="$(bash "$SC" backend prds)" || { echo "backend refused: not guessing where the PRD is" >&2; exit 1; }
case "$BACKEND" in
  github)
    N="${PRD#\#}"
    case "$N" in ''|*[!0-9]*) echo "[$PRD] is not an issue number, and PRDs here are GitHub issues" >&2; exit 1 ;; esac
    ITEM="$(gh issue view "$N" --json number,url,body)" || { echo "could not read #$N" >&2; exit 1; }
    ;;
  sidecar)
    case "$PRD" in W-*) ;; *) echo "[$PRD] is not a W-<n> id, and PRDs here are work items" >&2; exit 1 ;; esac
    ITEM="$(bash "$SC" work view "$PRD" --json)" || { echo "could not read $PRD" >&2; exit 1; }
    ;;
  *) echo "backend answered [$BACKEND]: not guessing" >&2; exit 1 ;;
esac
UNFENCED='
def unfenced: split("\n") | map(sub("\r$"; ""))
  | reduce .[] as $l ({code: false, out: []};
      if ($l | test("^ *(```|~~~)")) then .code |= not elif .code then . else .out += [$l] end)
  | .out;'
IS_PRD='
if has("kind") then .kind == "prd" and (.maturity // "prd") == "prd"
else ((.body // "") | unfenced) as $lines
  | ((.url // "") | test("/pull/") | not)
    and any($lines[]; test("^#+ *(Appetite|Rabbit Holes|No-gos|User Stories|Implementation Decisions)\\s*$"; "i"))
    and (any($lines[]; test("^## Parent PRD\\s*$")) | not)
    and ($lines | join("\n") | test("(^|\n)[#*` -]*Current maturity[:*`\\s]*(roadmap bet|research-ready)"; "i") | not)
end'
printf '%s' "$ITEM" | jq -e "$UNFENCED $IS_PRD" >/dev/null || { echo "$PRD is not a shaped PRD" >&2; exit 1; }
PRD="$(printf '%s' "$ITEM" | jq -r 'if has("kind") then .id else "#\(.number)" end')" || exit 1
REPO=""
if [ "$BACKEND" = github ]; then
  REPO="$(printf '%s' "$ITEM" | jq -r '.url | capture("^[a-z]+://[^/]+/(?<repo>[^/]+/[^/]+)/").repo')" || exit 1
  ROWS="$(gh issue list --state all --limit 10000 --json number,title,state,url,body,blockedBy)" || { echo "could not list issues" >&2; exit 1; }
  printf '%s' "$ROWS" | jq -e 'length < 10000' >/dev/null || { echo "the issue list is unreadable or cut short: not guessing" >&2; exit 1; }
else
  IDS="$(bash "$SC" work list --kind slice --parent "$PRD" --state all)" || { echo "could not list the slices of $PRD" >&2; exit 1; }
  VIEWS=""
  while IFS= read -r ID; do
    [ -n "$ID" ] || continue
    VIEW="$(bash "$SC" work view "$ID" --json </dev/null)" || { echo "could not read $ID" >&2; exit 1; }
    VIEWS="$VIEWS $VIEW"
  done <<<"$IDS"
  ROWS="$(printf '%s' "$VIEWS" | jq -cs .)" || { echo "could not read the slices of $PRD" >&2; exit 1; }
fi
SLICES_JQ='
def section($name): unfenced
  | reduce .[] as $l ({on: false, out: []};
      if ($l | test("^## ")) then .on = ($l | test("^## " + $name + "\\s*$"))
      elif .on then .out += [$l] else . end)
  | .out;
def local_id: if startswith($repo + "#") then "#" + (split("#") | last) else . end;
def named: if $backend == "sidecar" then scan("\\bW-[0-9]+\\b")
  else scan("(?:[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+)?#[0-9]+") | local_id end;
def edge: capture("^[a-z]+://[^/]+/(?<r>[^/]+/[^/]+)/[a-z]+/(?<n>[0-9]+)$") // error("unreadable blocker url")
  | (.r + "#" + .n) | local_id;
def slice_type: first(unfenced[] | capture("^\\*\\*Type:\\*\\* *(?<t>AFK|HITL)\\b").t) // "";
def first_sentence: (first(section("What to Build")[] | select(test("\\S"))) // "")
  | sub("[.!?](\\s.*)?$"; "");

def github_slice:
  (.body // "") as $body
  | select($body | contains("Parent PRD"))
  | select((first($body | section("Parent PRD")[] | named) // "") == $prd)
  | .blockedBy as $b
  | if ($b.totalCount // 0) != (($b.nodes // []) | length) then error("the blockers of #\(.number) were cut short") else . end
  | {id: "#\(.number)", title, state: (.state | ascii_downcase), body: $body,
     field: [($b.nodes // [])[].url | edge], has_field: (($b.totalCount // 0) > 0)};
def sidecar_slice:
  {id, title: (.body | first_sentence), state: (if .close_reason == "not-planned" then "not-planned" else .state end), body, field: (.blocked_by // []), has_field: true};
def in_order:
  sort_by(.id | sub("^.*[#-]"; "") | tonumber) as $all
  | [$all[].id] as $ids
  | reduce range(0; $all | length) as $i ([];
      . as $done
      | [$done[].id] as $placed
      | $done + [first($all[]
          | select(.id | IN($placed[]) | not)
          | select(.blocked_by | all(.[]; IN($placed[]) or (IN($ids[]) | not))))]);
def reach($edges):
  def grow: . as $s | ([$s[], ($s[] | ($edges[.] // [])[])] | unique) as $more
    | if $more == $s then $s else $more | grow end;
  unique | grow;

[.[] | if $backend == "sidecar" then sidecar_slice else github_slice end
  | . as $s
  | ([$s.body | section("Blocked by")[]
      | select(test("^[-* ]*(none|n/a|nothing)\\b"; "i") | not)
      | named | select(. != $prd)] | unique) as $prose
  | {slice: {id, title, state, type: ($s.body | slice_type),
             blocked_by: (if .has_field then .field else $prose end)},
     differs: (if .has_field and ($prose != (.field | unique))
       then "\(.id): blocked by [\(.field | unique | join(", "))], but its Blocked by section says [\($prose | join(", "))]"
       else null end)}
] as $read
| [$read[].slice] as $slices
| ($slices | map({key: .id, value: .blocked_by}) | from_entries) as $edges
| [$slices[] | .id as $id | select(.blocked_by | reach($edges) | any(.[]; . == $id)) | .id] as $cycle
| {cycle: $cycle,
   differs: [$read[].differs | select(. != null)],
   out: {prd: $prd, slices: (if ($cycle | length) > 0 then [] else ($slices | in_order) end)}}'
RESULT="$(printf '%s' "$ROWS" | jq -c --arg prd "$PRD" --arg repo "$REPO" --arg backend "$BACKEND" "$UNFENCED $SLICES_JQ")" ||
  { echo "could not read the slices of $PRD" >&2; exit 1; }
printf '%s' "$RESULT" | jq -r '.differs[]' >&2
CYCLE="$(printf '%s' "$RESULT" | jq -r '.cycle | join(", ")')" || exit 1
[ -z "$CYCLE" ] || { echo "the blockers form a cycle: $CYCLE; no order to draw" >&2; exit 1; }
printf '%s' "$RESULT" | jq -c '.out'
```

**The scene's items, edges, and states are written from that JSON, never typed from the issues or from memory.** One view, the build order: one box per slice, one edge per `blocked_by` entry pointing at the slice it blocks, one step per slice in the array's order. **A blocker that is not in the array is an outside box** (a `box` item, dashed, holding its id and no state), never dropped. Which parts of the scene are graded is stated in `references/visual-rendering-core.md` §1, *Forward-looking blocks*. The captions are the only authored part, and each cites its slice's id or is marked asserted. **An empty `slices` array draws no scene**: say the PRD has no slices yet. A set too large to place at reading size takes a §5 Mermaid graph written from the same JSON.

Beside the scene, read each slice's body (`gh issue view`, or `work view W-<n> --json` on the sidecar backend) for its Boundary Map.

| Field | Renders as |
|---|---|
| **id** | the box's item id, the step's source, and the row's id in the table |
| **title** | the box's title, unshortened in the table |
| **state** | the box's subtitle says `open`, `closed`, or `not-planned`; a closed slice is `ok` from the view's `init`, an open one is `focus` only on its own step, and a `not-planned` one is `dim`, never `ok`, and counts as open in the `blocked_by` column |
| **type** | the box's subtitle, beside the state, and a table column |
| **blocked_by** | the edges, the outside boxes, and a table column that says which blockers are still open when the array holds them |
| **Produces** | plain prose beside the scene, one table row per slice, verbatim |
| **Consumes** | the next column of that row, verbatim, so what each slice hands the next reads across |
| **Context** | plain prose only where it changes what is open: a gotcha naming an unfinished slice. Otherwise left to the issue |

### 2. Derive the grounded skeleton (tooling, not prose)

Build the structural inputs mechanically, before writing a single sentence:

- **Topology:** the file list and per-file ±LOC from `git diff --stat`.
- **Hunks:** the actual before/after text and line numbers from `git diff`/`git show` — copied verbatim into the annotated-diff blocks. Excerpt the method under discussion rather than the whole file, and mark every jump in line numbers with a gap row (`references/visual-recap-design.md` §6).
- **Commits:** hashes and touched files from `git log`/`git show`.

Run secret-redaction over every hunk at this step (per the core), before any of it reaches the HTML.

### 3. Inventory coverage, then author the prose layer

**Inventory first.** Before writing a sentence, list from the diff every meaningful changed surface: routes/components, schema entities, API endpoints/actions, dialogs/popovers, role/permission states, empty/error states, and shared abstractions. The finished recap must represent each item with a block **or intentionally omit it** (tiny, redundant, not reviewer-visible). This list is the mechanical counter-pressure against the thin recap — and it stays grounded, because it comes from the diff, not from memory.

**Then choose the axis.** The inventory says *what* changed; it does not say how to decompose the recap — and the default (one section per *kind* of block, files as rows inside them) is a choice that gets made by not making it. Ask outright: **is this one root cause repeated across four or more near-identical sites?** One defect copy-pasted into six skills, one rename swept through nine call sites, one policy applied to every route.

- **No** → the default block-type-major layout (`references/visual-recap-design.md` §3–§9). Files are rows in the file tree; you pick the 3–8 that carry the change.
- **Yes** → the **per-unit series** (`references/visual-recap-design.md` §12): one real `<section>` per site, each with its own before/after pair, lede, and typed notes, plus the required all-units matrix. Render it *instead of* sampling the sites into a file tree.

**The 3–8 budget governs depth, never population.** It caps how much you annotate *within* a unit; it does not cap how many units you render. For a sweep the population *is* the finding — five sites fixed, one deliberately exempt, two nearly missed — and sampling destroys the only distinction that matters, because a documented exception then reads exactly like an oversight. Cohen's rule for an oversized review has the same shape: split it into **complete** sessions, never sample one. When the excerpts need more than one reading budget, render that split as a **sitting plan** (`references/visual-recap-design.md` §17).

**The prose bar.** Under the Grounding Rule the model authors *only* prose — which makes prose the entire authored layer of a recap, and until now the only authored layer in the pack with no stated bar. Hold it to **`references/writing-for-humans.md`**: its revision bar (strip clutter, cut the warm-up, Bar/Beach Test, active verbs, concrete nouns, short-not-shallow) and its *what counts vs. what doesn't* test — the words must carry the **mental model** the grounded blocks cannot show, not a narrativized restatement of the hunk beside them. That doc's *shape* is written for issue and PR bodies; what carries over here is the bar and the mental-model test, not a `## Summary` section.

Write for someone who has worked in this project for a couple of weeks: they know the language and the repo's shape, and they do not know this change. Gloss a domain term the diff introduces on first use.

This bar governs **per-unit prose** — every lede, intent summary, and callout note — where a length cap does not reach. A cap on one global slot says nothing about the twenty short ledes in a per-unit series (`references/visual-recap-design.md` §12), and length was never the failure anyway: an agent narrating a diff it just wrote is the maximally cursed narrator. Hinds found experts underestimate a novice's task time by roughly 2.5×, and that prompting them to recall their own novice struggles did *not* improve the estimate — which is why the instrument here has to be a checkable bar rather than an exhortation to empathize.

**A reader still learning the framework gets the framework layer, opt-in.** It adds `framework` callouts on the lines that run by convention, a lifecycle figure for what runs before the handler, and a table of the framework features the diff relies on. When to turn it on and the rules it follows are in `references/visual-rendering-core.md` §3; the markup is in `references/visual-recap-design.md` §6.

Then write the parts the model owns — and only these:

- The **overview**: 1–3 sentences of "what this change is," the scale, and the reading mode (evolution vs. maintenance) for a small change; up to 3 short paragraphs for a large one — the objective, the key decisions visible in the diff, and the risks a reviewer should weigh. Intent first, either way.
- In scroll mode, a **decision trail**: the commitments the diff carries out, each cited and linked to the callouts that implement it. You choose which decisions make the list; how many, where it sits, and the linking markup are in `references/visual-recap-design.md` §15, and what counts as a source is in `references/visual-rendering-core.md` §1.
- A **change flag** per file (`new` / `moved` / `load-bearing` / `mechanical` / `risky`).
- A one-line **intent summary** above each annotated hunk.
- Callouts on **3–8 key files/hunks** — each key file gets its intent summary and a few high-signal callouts anchored to real line ranges, with excerpts focused (~150 lines max each) and the whole recap inside the reading budget (Cohen/Rigby: ~100–300 LOC of excerpts, 30–60 min). **This is a depth budget, never a population cap:** it bounds how much you annotate *within* a unit, and it does not bound how many units a per-unit series (`references/visual-recap-design.md` §12) renders. A recap that callouts every hunk has rebuilt the diff the reviewer was going to scroll anyway; a recap with one callout for a 40-file change is the thin recap the floor forbids.
- When the framework layer is on, its **`framework` callouts**, its **lifecycle figure**, and its **features table** (`references/visual-recap-design.md` §6), each stage and row cited per `references/visual-rendering-core.md` §1. When the reader's feedback comes back with `recall "…"` lines, compare each attempt with the answer and tell them where it differed (core §3).
- When the page follows one item, its **hop list** (`references/visual-recap-design.md` §18, *The hop-list form*). Pick one real item and write down its data at each hop before writing any sentence: the request and its answer, the row, the rule it meets, the message a person reads. Those payloads are the trace, and the prose explains them. A card whose only content is a sentence about a method call is the failure this form exists to prevent: give it its payload, or fold it into the hop it belongs to.
- After a hop list, when the reader will review or maintain the code, its **reading path** (`references/visual-recap-design.md` §19): the code in the order it runs, four to seven stops, with a prediction at two or three. Read the work item's notes, the PR description, and the tests before choosing where to ask, because the best questions come from a deliberate difference from the old behavior, a recorded decision, a what-if a test pins, or something left for later work. Cite every answer, and drop a prediction you cannot cite. When the feedback comes back with `read#… unsure` lines, answer each stop's review question or say who can.
- A one-sentence **compatibility note** beside each contract card that needs one (breaking / risky / non-breaking, and for whom).

When the diff changes a **schema or API surface**, the resulting contract is the headline, not the source: render a **data-model card** per changed entity and an **api-endpoint card** per changed route (`references/visual-recap-design.md` §8) — per-field change flags, struck-through `was:` prior types, grounded in the real migration/route diff. Keep the literal SQL/handler hunk for when the exact statement still matters.

When the diff changes **rendered UI** — layout, controls, navigation, dialogs, visible states, design tokens — include **wireframe block(s)** (`references/visual-recap-design.md` §9); code diffs are not a substitute for showing what the user will see. Cover the **entry surface**, the **interaction surface** that opens or changes, and the **resulting state**, plus role variants when permissions changed. After-only is fine for purely additive UI; skip wireframes when the UI delta is trivial. Wireframes are a model-authored block (`references/visual-rendering-core.md` §1 enumerates the carve-outs): labels and controls come from diff-visible strings and component names, and inferred layout says "layout inferred" in the caption.

When the change needs an architecture, data-flow, or sequence picture, **pick the form by what the picture has to say** (`references/visual-recap-design.md` §5). A **trivial spine** — one straight flow, a short sequence, no labeled edges, no branches — takes the **CSS diagram primitive** (`§1/§5 .fc-*`), which renders identically offline with no CDN and no parse grammar. Anything **multi-stage or behavioral** — labeled edges, fan-outs, guards, failure states, a before/after pair of graphs, a dense DAG or ER diagram — takes **Mermaid via CDN**, authored through `/mermaid`, with the visible per-figure degrade note beside it except where `references/visual-rendering-core.md` §6 says otherwise. When the review context is known to be offline, take the CSS primitive regardless and say so in the caption. Whatever the figure carries, the *finding* must also survive offline as prose or a core block (`references/visual-rendering-core.md` §6). (Issue chrislacey89/skills#83 chose Mermaid for GitHub-bound markdown, rendered natively with no CDN — a different context, and untouched.)

### 4. Render the self-contained HTML

Author one `.html` file by copying the canonical skeleton in `references/visual-recap-design.md` — the fixed token core (§1) and the per-block markup (§3–§9) — then filling only the grounded data and the prose. Deviate from the skeleton only where the change genuinely needs it; do not re-derive a fresh design system per run.

- Inline, themeable CSS is load-bearing — copy the skeleton's token block verbatim (the light and dark palettes and how they switch are stated once, in `references/visual-recap-design.md` §1) and keep the variable names. **Every core block must read identically with the network off**; the one licensed exception is a Mermaid **diagram figure**, which may degrade to source text and must carry its degrade note on its own face, except on a host that renders Mermaid natively (`references/visual-rendering-core.md` §6). Any other CDN library is enhancement-only and always has a no-CDN fallback.
- **Code rows are syntax-colored (chrislacey89/skills#395).** Every code cell in an annotated-diff or before/after block carries the §1 `--sx-*` roles. Two routes are licensed and one is refused (`references/visual-rendering-core.md` §6): apply the tokens by hand against §1's role table, or take highlight.js with its output mapped onto the `--sx-*` variables and plain `--fg` as the no-CDN fallback. Never a hand-rolled tokenizer. **Building the file with a generator script does not exempt you.** Rows read from git and escaped arrive plain, and "the rows are generated and a tokenizer is forbidden" is the reasoning that shipped a run of uncolored recaps: the ban removes one route, not the requirement. In a generator, mark up the lines you excerpt inside the script (you chose them and you know their language), or emit the highlight.js wiring when there are too many rows to mark.
- Line-anchored callouts are **direct labels** rendered at the line, not a separate legend (Tufte; Norman, *natural mapping*). Clicking a marker highlights the exact line — scope the highlight to the code cell, not the whole row.
- Maximize data-ink: no chartjunk, no decorative shadows; small multiples + constancy of design for before/after comparisons — labeled side-by-side columns by default, identical scale and frame on both sides, the state named in the column header (never inside the frame); when the content is too wide to halve, stack the two frames rather than hiding one behind a toggle.
- Include the **Copy feedback** button and its layered-clipboard serializer with stable `data-feedback-id`s, exactly per the core's `recap-feedback v1` format — **required whenever the artifact is handed off** (mailed, attached, opened in another session, read asynchronously). When the author is in the room and the reviewer answers out loud, it is an optional final-screen block instead (`references/visual-rendering-core.md` §4). When unsure which case you are in, include it.
- **In deck mode**, page by toggling `hidden` over real `<section>`s that are all in the DOM (§D3) — never by swapping `innerHTML` from a template store. Show-all, browser find, print, and the feedback serializer each depend on it, and a store plus routing is the app this surface exists to avoid.

Write the file to a **transient** path — gitignored `.context/` or `mktemp` — never the tracked tree.

### 5. Open, review, and round-trip the feedback

**Confirm the token core is canonical, not the reviewed app's aesthetic (forcing function).** Before presenting, verify the artifact's §1 token block (the light block and both dark copies) is the canonical `references/visual-recap-design.md` §1 set — canonical variable names and values — and **not** a palette, font stack, or chrome re-derived from the app under review. A palette the *reader* supplied is allowed, and is checked for names and contrast instead of values (`references/visual-rendering-core.md` §6). This is the deviation most likely to occur on a well-designed downstream app and the most harmful when it does: the neutral instrument adopts its subject's brand and loses run-to-run constancy. It is a checked step, not stated hope (core §6).

**Confirm the code rows are colored (forcing function, chrislacey89/skills#395).** Before presenting, count the applied `var(--sx-…)` spans (or confirm the highlight.js wiring is present) against the code cells in the diff and before/after blocks. Code cells with neither is the defect, not a style choice. The `--sx-*` definitions being in `:root` proves nothing: that block is copied verbatim whether or not anything uses it. A row left plain on purpose (a construct with no role in §1's table) is fine; a whole artifact left plain is not, and "the rows were generated" is not a reason.

**Confirm no template placeholder is left (forcing function).** When a generator script or a template built the file, search the artifact for leftover placeholders with a pattern, never a bare `{{`: JSX (`style={{…}}`) and many template languages put `{{` in correct output, so a bare-brace search either fires on every such line or gets waved off.

```bash
# visual-recap: placeholder check
ARTIFACT="<artifact>.html"
if grep -nE '\{\{[A-Z_]+\}\}' "$ARTIFACT"; then echo "template placeholders left in $ARTIFACT; fill them before presenting" >&2; exit 1; fi
```

Name your own placeholders in that shape, capitals and underscores only (`{{TITLE}}`, `{{SESSION_HUNK}}`), so this one pattern finds them.

The CSS diagram primitive needs no render check — it has no parse grammar and no CDN.
**For every Mermaid figure**, **confirm it renders without a
parse error before presenting it** (a quick load, or a re-check against the
`references/visual-recap-design.md` §5 label-safety rules). The `<pre class="mermaid">` source
fallback shows source text — the exact thing that fails to parse — so it does not stand in for
a rendering check. Authoring such diagrams via `/mermaid` (which verifies its own render)
discharges this up front. Keep it lightweight — no headless-browser harness is required (core §7).

Emit both open paths so the reviewer can choose:

```
open <artifact>.html                # file:// is a secure context
python3 -m http.server 8000         # fallback for sandboxes that block file://
```

The reviewer reads the recap, writes notes/verdicts in-page, clicks **Copy feedback**, and pastes the `recap-feedback v1` block back. Parse it by stable id and either (a) patch the HTML, (b) drive changes into code, or (c) **promote durable items to GitHub PR review comments** — the line-anchored channel that outlives the session. The clipboard is the working transport; GitHub is the system of record.

### 6. Tear down

Delete the HTML (and any screenshots) when the review round is done. What persists is the *decision* — sign-offs and any items promoted to PR comments — not the file. If you want to keep the HTML "for reference," that is the signal to promote its content to a PR comment or `docs/solutions/` entry instead.

## What This Skill is NOT

- **Not a defect review.** It does not sweep the diff for bugs — `/pre-merge` does that and emits advisory findings. Recap renders comprehension.
- **Not free-form diagramming.** It stays clean and structured; exploratory "diagrams that argue" are `/excalidraw-diagram`.
- **Not a graph-layout engine.** Trivial spines use the CSS diagram primitive; multi-stage and behavioral graphs come from `/mermaid`. The core owns callouts and diffs, not hand-positioned graph layout. The one exception is a staged scene's few items (`references/visual-recap-design.md` §18), placed by hand because the block shows order.
- **Not a renderer we ship.** The core is a vocabulary the agent hand-authors against — no package, no build, no server, no committed app. The canonical skeleton (`references/visual-recap-design.md`) is a *copyable reference the agent inlines*, the same status as the §4 serializer — **not** the runtime component library this bullet forbids: no package, no build step, no CDN runtime, nothing the artifact imports. If "self-contained HTML with CDN imports" starts growing state, routing, or an imported component library, pull it back.
- **Not a mandatory stage, and not auto-invoked.** It is optional, gated by the skip-for-small-diffs rule. If a later PR sample shows it is rarely invoked or only fires on diffs `/pre-merge` already covers, fold it into `/pre-merge` as an optional phase (mirrors `/walk-commits`'s own self-deprecation clause).
- **Not a committed artifact.** The HTML is transient — gitignored or `mktemp`, deleted after the round. Per SYSTEM-OVERVIEW §Philosophy.

## Handoff

- **Expected input:** either a finished change to comprehend — a branch range, a PR number, or a working diff, plus the base branch to diff against — or a plan to render forward: a `/shape` closing summary (in the conversation or pasted), a shaped PRD by its id (`#<n>`, or `W-<n>` on the sidecar backend), the slice set of a PRD by that PRD's id, a research artifact, or a proposal whose decisions and architecture a reader has to grasp before slices get cut. No upstream artifact is required for the diff case, though a linked PRD or slice issue helps frame intent.
- **Produces:** a transient, self-contained interactive HTML artifact in the selected mode — a **scrolling recap** (file-tree + change flags, annotated split diffs with line-anchored callouts, schema/API contract cards, UI wireframes for rendered-UI changes, labeled before/after columns, a per-unit series when one root cause repeats across four or more near-identical sites, a decision trail of the commitments a finished diff carries out, a sitting plan when the excerpts exceed one reading budget) or a **walkthrough deck** (premise → changes → mechanism → aftermath, one idea per screen, before/after panes inside the screen, each cross-repository contract on its own screen in multi-repo mode, and a hop list or staged scene that follows one item through a multi-hop change, with a reading path through its code) — or, for a plan, the **forward-looking blocks**: decision cards for the commitments it makes, an options-comparison for a fork it has not settled, a staged scene for the order it states (`references/visual-recap-design.md` §18), and the architecture it implies, every field cited or visibly asserted. Diagrams render as a CSS spine when trivial and Mermaid-via-CDN when multi-stage or behavioral. Plus the reader's feedback, copied back where the artifact is handed off, with durable items promoted to GitHub PR review comments (diff case) or to the PRD issue body (plan case). A comprehension surface and a decision, not a committed file.
- **Reconnects at:** the `/pre-merge` → merge boundary for a diff — run it before approving, then continue with `/compound` in-PR if a durable lesson emerged, a `/pre-merge` re-run that re-stamps, then `/closeout`. For a shape's closing summary, the `/shape` → `/research` boundary. For a PRD, the `/write-a-prd` → `/prd-to-issues` boundary: run it when the PRD is shaped and someone who was not in the shaping session has to react before slices get cut. For a slice set, the `/prd-to-issues` → `/execute` boundary.
- **What comes next:** the user merges, or decomposes the plan (or pauses on unresolved items). `/visual-recap` does not invoke anything.
