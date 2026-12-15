# Visual Rendering Core

The shared rendering vocabulary and quality bar for Skill Kit's visual review surfaces — `/visual-recap` and the `/walk-commits` callout enhancement. It is the kit-native analog of Builder.io's shared `wireframe.md` / `canvas.md` cores, with one deliberate difference: **this is a vocabulary the agent authors HTML against, not a renderer we ship and version.** There is no npm package, no build step, no committed app, no MCP connector, and no hosted database. The agent is the renderer; this file is the spec it writes to.

> **Why a shared core at all.** Two skills render line-anchored callouts over a diff. Without one quality bar they drift — two callout shapes, two copy formats, two dark-mode palettes, and "renderer" quietly grows into an app. This file is the single bar both author against. If you are tempted to ship reusable JavaScript instead of describing what the agent should hand-author, stop: that is the lock-in this whole surface exists to avoid (Norman, *featuritis*; the artifact must stay knowledge-in-the-world, not a maintained component library).
>
> **A copyable skeleton is not a runtime library.** The canonical token-and-markup skeleton in `visual-recap-design.md` (§3, §6) is a *reference the agent inlines* into a still-self-contained, still-hand-authored file — the same status as the §4 `recap-feedback v1` serializer. That is allowed and is the cure for run-to-run drift. What stays forbidden is a *runtime dependency for the artifact's core*: a package, a build step, a server, or versioned JavaScript the core blocks import. The single licensed CDN call is Mermaid, for a multi-stage or behavioral **diagram figure**, and it is licensed on exactly one condition — the figure degrades visibly and nothing but the picture is lost (§6). The test, restated for that scope: open the file with the network off; every core block still reads, and the only thing missing is a figure that already said it would be. If a *finding* went missing, you shipped a dependency, not a skeleton.

---

## 1. The Grounding Rule (load-bearing, not decorative)

**Every structured block is mechanically derived from the real diff. The model writes prose only.**

A confidently-wrong recap is *more* dangerous than plain text, because a reviewer who trusts the summary will skip the exact line it got wrong. So the split is strict:

- **Derived by tooling, never by the model:** file paths, line numbers, line ranges, hunk contents, added/removed counts, the before/after text, commit hashes, which files a commit touches. These come from `git show`, `git diff`, `git diff --stat` — copied, never retyped or "cleaned up."
- **Authored by the model:** the *prose* — a callout's note, a diff hunk's one-line intent summary, a file's change flag, the reading-order narrative. Judgment and explanation only.

Concrete consequences:

- A callout's `lines` attribute must name lines that exist in the real hunk. If you cannot point at a real line, you have an observation, not a callout — write it as overview prose instead.
- **Lie Factor ≤ 1** (Tufte, *graphical integrity*): visual emphasis must not exceed the real change. Do not render a one-line tweak with the same weight as a 200-line rewrite; do not flag a file as "high-risk, load-bearing" when the diff is a rename. The visual restatement of this rule *is* the Grounding Rule — emphasis tracks the diff, never the narrative you wish the diff told.
- If a derived value and your prose disagree, the derived value wins and the prose is wrong. Fix the prose.
- **The decision trail is cited, not derived** (`visual-recap-design.md` §15). A finished diff carries out decisions made somewhere else, and the diff cannot show where. So each trail entry quotes where the decision was made (the PRD or issue body, a review thread, a research entry) and shows that source, the *cited* test of the forward-looking blocks below. Unlike them, the trail has no *asserted* entry: a decision you cannot cite is your reading of the code, and it belongs in the overview as prose. Which decisions make the list is the model's judgment; each entry's source is not.
- **A reading path's answers are cited, not derived** (`visual-recap-design.md` §19). Its excerpts are derived like any hunk: real lines, real line numbers, copied from the file at the head under review. Which stops it makes and where it asks the reader to predict are the model's judgment. Each prediction's answer cites the line, the test, or the recorded decision that settles it, and like the decision trail it has no asserted entry: an answer nobody can cite is not asked.
- Model-*authored* structured blocks are the exception, and there are four. The first is the **UI wireframe** (`visual-recap-design.md` §9). Its labels, controls, and states must still come from diff-visible strings and component names — never invented copy — and when the layout is inferred rather than read from the diff, the caption must say "layout inferred." The other three are the **forward-looking blocks** below — the **options-comparison**, the **decision card**, and the **staged scene**.
- **The framework layer states framework facts the diff does not show** (§3, `visual-recap-design.md` §6): a framework callout's note, the lifecycle figure's stages and their order, and the features table's mechanisms. All three take the forward-looking blocks' cited-or-asserted test below. The callout's grading is in §3 (*the docs link is the citation*). A figure stage the diff did not touch cites the `file:line` that registers it (the `app.use` call, the config entry), or carries the `asserted` treatment. A table row cites the line where the diff uses the mechanism and the framework's page for it. A stage order nobody can cite is the confidently wrong recap this section opens on.

A recap that violates grounding is worse than no recap. When in doubt, show less and assert less.

### Forward-looking blocks: cited or visibly asserted

**This is a rule about a class, not about one block.** A forward-looking block renders something that does not exist yet, so it has no diff to derive from — a *categorically wider* carve-out than the wireframe's, which is still bounded to diff-visible strings. Grounding cannot mean "derived by tooling" here, so it shifts to a question the block can actually answer: **does this claim have a source, and does the render say so?**

Three blocks are in the class, and everything below governs each of them:

- the **options-comparison** (`visual-recap-design.md` §11) — N mutually exclusive futures, none of them built
- the **decision card** (`visual-recap-design.md` §13) — a commitment a plan has already made, rendered as its resulting shape rather than as the prose that argued for it
- the **staged scene** (`visual-recap-design.md` §18) — a plan's order, or one item's path through a finished diff, drawn as one picture in co-visible views, each stepped through

Read *cell* below as "cell, field, or step" and *option* as "option, card, or view," according to which member you are rendering. **A block that asks rather than claims is not in the class** — the open question (`visual-recap-design.md` §14) is about the future too, and it grades nothing, because there is no assertion to source. Membership turns on making a claim, not on facing forward. The rule was written for the options-comparison first and generalized in chrislacey89/skills#317; if a future forward-looking block does not fit these words, widen them here rather than restating them beside the new block.

- **Cited** — the cell is quoted from, or directly derived from, something that already exists: the current text at `file:line`, an issue or PR body, a research-archive entry, test output, a published spec. The cell renders normally and **shows its source**.
- **Asserted** — the cell is the model's judgment about a state that does not exist yet: a projected cost, a claimed benefit, drafted replacement text. The cell renders with a visible `asserted` treatment and never carries a cited cell's weight.
- **Support asymmetry must render as visual asymmetry.** N identically-weighted panels claim N equally-evidenced options. If one option is three-quarters cited and another is three-quarters asserted, the panels must not look the same — show the per-option cited/asserted split, and chip any option with **two-thirds or more of its cells asserted**. The bar is a number rather than "mostly" because the example in `visual-recap-design.md` §11 is copied verbatim, so a judgment call at the rule becomes a different judgment call at every render; at two-thirds, a 4-of-5-asserted option chips and a 3-of-5 does not. This is **Lie Factor ≤ 1 applied to argument** rather than to magnitude: the same rule as "do not render a one-line tweak with the weight of a 200-line rewrite," measured in evidence instead of lines.
- **An example value is an asserted cell.** A picture often needs one concrete value the plan never states, such as a file name. Render the value with the asserted treatment, and have the frame that holds it say "example values" on its own face. A value that looks real and is not marked is a defect.
- **A scene's tool-printed structure is derived, not asserted.** For a slice set the boxes, edges, and open or closed states come from the read block's output, so they follow this section's first rule and carry no asserted mark. Only the captions are graded here.
- **A finished-diff scene grades the hop and the value apart** (`visual-recap-design.md` §18, *follow one item*). Where each step happens is derived: its source is the `file:line` of the hunk that handles that hop, read from the diff like any callout's lines. The value the step shows is not: it is cited when it comes from a fixture or test in the diff, shown at that `file:line`, and otherwise it is an example value, marked as the bullet above says. A step that shows an example value is an asserted step even though its hop is derived, so the view's split counts it as asserted.
- **Floor — every option carries at least one cited cell.** An option grounded in nothing is not an alternative rendered at the same size as the alternatives; it is a fiction rendered at that size. If an option has nothing citable, *that is the finding* — say so in prose and drop or rework the option. Do not pad the panel to make the grid look even.

The status quo this replaces is not neutral. N prose bullets are also model-authored, also identically weighted, and carry **no** requirement to name their evidence — so the uncodified version is the same Lie Factor with no bar at all.

---

## 2. Secret redaction (runs before any HTML is written)

The diff may contain secrets — `.env` values, tokens, keys, connection strings, signed URLs. The artifact is portable (it gets copied, pasted, and sometimes attached to a PR), so redaction is not optional and not best-effort.

Before emitting any hunk text:

- Drop or mask values for any line matching a high-signal secret shape: `*_KEY`, `*_SECRET`, `*_TOKEN`, `*_PASSWORD`, `AKIA…`, `sk-…`, `ghp_…`, `xox[baprs]-…`, bearer tokens, `postgres://user:pass@…` and other credentialed URIs, PEM blocks.
- Mask the *value*, keep the *key* — `STRIPE_SECRET_KEY=sk_live_••••••••` tells the reviewer a secret changed without leaking it. The change-shape is the data-ink; the secret is not.
- When in doubt, redact. A redacted line the reviewer can ask about is recoverable; a leaked one in a copied artifact is not.

If redaction removed anything, say so once in the overview ("N value(s) masked") so the reviewer knows the artifact is sanitized, not complete.

---

## 3. Component vocabulary

Eighteen blocks cover the surface — thirteen for reviewing a finished change, three forward-looking blocks for rendering what does not exist yet (options nobody has built, decisions a plan has committed to, and the order a plan's steps happen in), one for the questions a plan has not answered, and one for the seam between repositories in a multi-repo recap. Each is a *semantic role* with a canonical shape: **copy the per-block markup from the canonical skeleton (`visual-recap-design.md`), fill the grounded data and prose, and deviate only where the change genuinely needs it.** Keep it minimal, and only render the blocks the change actually needs. The skeleton is a copyable reference you inline (exactly like the §4 serializer), not a shipped widget — copying it instead of re-deriving the markup each run is what keeps two recaps of similar changes recognizably the same surface, so the reviewer reads the diff instead of re-learning the layout.

| Block | Role | Grounded inputs (tooling) | Authored (prose) |
|---|---|---|---|
| **overview** | Read-intent-first header: scale (files, ±LOC, commits), reading mode, what moved | `git diff --stat`, commit count | the 1–3 sentence "what this change is" |
| **file-tree + change-flags** | The topology — which files moved, each flagged | file list, ±LOC per file | per-file flag: `new` / `moved` / `load-bearing` / `mechanical` / `risky`. A callout's kind label is one of these five, or the opt-in sixth, `framework`, which labels a line and never a file (below) |
| **annotated-diff** | Split before/after for one hunk, callouts anchored to after-side lines, with a one-line intent summary above it | the hunk text, line numbers | the hunk `summary` (intent) and each callout `note` |
| **callout** | A note anchored to a line range, rendered *at* that line | `lines: "42-47"` from the real hunk | the `note` |
| **before/after** | Small-multiple comparison of two states of the same unit — labeled side-by-side columns; stacked frames when the content is too wide to halve, never a toggle that hides one side | both states' text | which difference matters |
| **diagram** | Architecture / data-flow / sequence when topology needs a picture | — | CSS primitive for a trivial spine; Mermaid-via-CDN (with a per-figure degrade note, except on a host that renders Mermaid natively, §6) for anything multi-stage or behavioral |
| **data-model card** | The resulting schema shape of a changed entity, per-field change flags with struck-through `was:` prior types | the migration/schema diff text | the change-flag judgments and one compatibility sentence (breaking / risky / non-breaking, for whom) |
| **api-endpoint card** | The resulting API contract of a changed route — method, path, changed params/responses flagged | the route/handler diff text | same as data-model card |
| **wireframe** | The visible UI delta when the diff changes rendered UI: entry surface → interaction surface → resulting state (+ role variants when permissions changed) | diff-visible labels, strings, component names | the wireframe HTML itself (a model-authored block — see §1 for the carve-out list) — mark inferred layout as inferred |
| **per-unit series** | One root cause at four or more near-identical sites, rendered as one real `<section>` per site — each an identical §7 comparison with a lede and typed notes — opened by a required all-units matrix so the population is visible in one eyespan | every site's before/after text, and which sites the diff touched | each unit's lede, its typed `bad`/`good`/`warn` notes, and its kind chip (`fixed` / `exempt` / `missed` / `mechanical`) |
| **decision trail** | Scroll mode, a finished diff: the commitments the diff carries out, each linked to the callouts that implement it, so a reviewer can tell a deliberate choice from an accident (`visual-recap-design.md` §15). A load-bearing callout names the entry it serves (`data-decision`, §4) | the **cited** source of each entry (§1) | which commitments make the list, and each entry's one-line statement |
| **options-comparison** | N mutually exclusive options as identical panels in one eyespan — same attributes, same order, down every column (forward-looking; no diff exists yet) | the **cited** cells: current text at `file:line`, issue/PR bodies, research entries, test output | the **asserted** cells — projected costs, benefits, drafted resulting text — each marked `asserted` and each option's cited/asserted split shown (§1) |
| **decision card** | A commitment a plan has already made, rendered as its resulting shape — what was decided, what it now rules out, what would reverse it — the way §8's contract cards render a resulting contract instead of the migration that produced it (forward-looking; no diff exists yet) | the **cited** fields: the PRD or issue body, the research artifact, current code at `file:line` | the **asserted** fields — a projected consequence, a reversal condition nobody has written down — each marked `asserted`, with the card's split shown (§1) |
| **staged scene** | A plan's order, or one item's path through a finished multi-hop diff, as one picture in one to three views, each view a visible frame the reader steps through, with the same steps as a numbered list beside it (forward-looking for a plan; for a finished diff, the hops are derived and the values are graded as §1 says) | the **cited** steps: a block on the page, current code at `file:line`, or an issue and its section | the picture, the captions, and the **asserted** steps and example values, each marked, with each view's split shown (§1; `visual-recap-design.md` §18) |
| **open question** | A question the plan has not answered, with the context that makes it answerable and the default if nobody does — §11 compares known options, §13 records a settled choice, and neither holds an unresolved one | — (a question asserts nothing, so no cell is graded) | the question, its stakes, and the if-unanswered default |
| **seam** | Multi-repo mode only, and required there: what each side of a contract that crosses repositories sends and accepts, side by side, then findings chipped `mismatch` / `fragile` / `planned` | each side's line at its scope's head, cited `<repo>:<path>:<line>`, both sides on every row and every finding | each finding's note, its chip, and for `planned` the slice or issue that covers it (`visual-recap-design.md` §16) |
| **sitting plan** | Scroll mode, a diff whose excerpts exceed one reading budget (§5): the hunks grouped into sittings, each inside one budget, in reading order, each with its own reviewed count, mirrored in the rail (`visual-recap-design.md` §17) | each sitting's hunks and their excerpt-line counts, from the excerpts the recap renders | the grouping into sittings and each sitting's name; the reader's reviewed state lives in their browser, never in the feedback |
| **reading path** | After a hop list, the code read in the order it runs: four to seven stops, each an excerpt with its real line numbers and a plain title, with a prediction at two or three of them whose answer opens on request, and a panel of the review questions the reader is left with (`visual-recap-design.md` §19) | each stop's lines and line numbers, from the file at the head under review; each answer's **cited** proof (§1) | the stops and their order, each title and note, where to ask, the choices, and each stop's review question |

**Pick the diagram form by what the picture has to say.** A **trivial spine** — one straight flow, a short sequence, no labeled edges, no branches — takes the pure-CSS primitive (`.fc-*`, `visual-recap-design.md` §1/§5): it renders identically offline, needs no CDN, and has no parse grammar. Anything **multi-stage or behavioral** — labeled edges, fan-outs, guards, failure states, a before/after pair of graphs, a dense DAG, ER, or class diagram — takes **Mermaid via CDN** (authored through `/mermaid`), because those are the pictures that carry comprehension and the CSS spine cannot express them. Every Mermaid figure carries a visible per-figure degrade note except where §6 says otherwise, and chrislacey89/skills#129's render-confirm gate still applies (§7). When the review context is known to be offline, take the CSS primitive regardless and say so in the caption. This reverses chrislacey89/skills#131 on field evidence; the reasoning and the reopened fence are in `visual-recap-design.md` §5. Issue chrislacey89/skills#83 is a different context — **GitHub-bound markdown** renders `mermaid` fences natively with no CDN — and is untouched. The rendering core owns callouts and diffs, not graph layout. The one exception is the staged scene (`visual-recap-design.md` §18), whose few items are placed by hand because what it shows is order. A graph too large to place that way is Mermaid's.

**Contract changes headline as cards, not source.** When the diff changes a schema or an API
surface, the reviewer wants the *resulting contract* — "`sessions` gained `refresh_token_id`,
`expires_at` changed type" — before (often instead of) the literal `ALTER TABLE` or handler
hunk. Render it as a data-model / api-endpoint card (`visual-recap-design.md` §8), grounded
field-by-field in the real diff; keep the literal SQL/handler excerpt for when the exact
statement still matters.

**When the finding is a command's observed output, render the transcript, not prose.** Some changes are about what a command *does* rather than what its source says — the class `CLAUDE.md` § "Commands a skill documents" exists for, where a wrong exit code or flag behavior ships silently and no diff line shows it. Render those in the **annotated-diff** or **before/after** row with executed output as the grounded input: the exact invocation, then the real captured output, using the same `--add` / `--del` washes and margin markers those rows already use. §1 already admits test output as a *cited* grounded input for the forward-looking block; this is the retrospective placement of the same thing, so the output is copied from a real run and never retyped from memory — an invented transcript is the Grounding Rule's worst case, a fabrication wearing the costume of evidence. This is not an eleventh block: it is the existing rows with a different grounded input.

**Options compare as panels, never as sequence.** When a skill has generated N mutually exclusive options, prose describes them one after another — and Tufte names that as the comparison anti-pattern outright: *"The viewer cannot compare what they cannot see at the same time. Memory is not vision."* Constancy of Design is what makes panels comparable, so every option carries the same attributes in the same order, and only the content differs. Two things are visible in panels and invisible in prose by construction: **domination** (one option paying a cost while closing no question — a relation *between* options, which sequence never shows two of at once) and **a missing option**, which the empty space in a matrix makes obvious. The threshold that triggers this block, and its relationship to the `AskUserQuestion` menu that takes the choice afterward, live in `next-step-menu.md`; the markup lives in `visual-recap-design.md` §11.

**Callouts are direct labels, not legends** (Tufte, *direct labeling over legends*; Norman, *natural mapping*). The note lives spatially where the thing it explains is — clicking the inline marker highlights the exact line and rings its card. Never collect notes into a separate keyed legend the reviewer has to cross-reference; that puts the topology back in their head, which is the whole problem this surface exists to remove.

**Framework callouts are opt-in, for a reader still learning the framework.** Some of a change's behavior runs by convention rather than by any call the diff shows: a handler the router calls by name, a validation hook the framework runs before the handler, an argument a dependency-injection container fills in, a field hidden from serialization, a transaction or lock helper. A reader who knows the framework sees these. A reader who is learning it doesn't, and these lines are often where the change's behavior actually lives. A `framework` callout says three things about such a line: **what calls it**, **when**, and **what happens if it fails**. It links the framework's own docs page for that mechanism. The markup, the lifecycle figure for what runs before the handler, and the table of framework features the diff relies on are in `visual-recap-design.md` §6.

- **Off by default, turned on per reader.** Render them only when the reader asked for them, or their standing instructions say they are learning the framework. For a reader who knows it, they are noise in the 3–8 callouts that carry the change.
- **The docs link is the citation.** A framework note is a claim about the framework, not about the diff, so §1's derived-by-tooling split cannot ground it. It takes the forward-looking rule's test instead: a note that links the framework's page for that mechanism renders as cited; one without a page renders with the `asserted` treatment. Prefer the docs for the version the project's lockfile pins. The anchor is still grounded: a framework callout names a real line in the real hunk, like any other callout.
- **One mechanism, one callout.** When the diff relies on the same mechanism at several lines, annotate the first and list the rest in the features table. These callouts are in addition to the 3–8 change callouts, never a replacement for one.
- **No second card on a line.** When a line already carries a change callout, the framework note nests inside that card as a labeled half, the way the typed note-pair does. Its id stays `c-<file-slug>-L<line>`, so the serializer needs no new id shape.
- **Ask first, then reveal.** A framework callout renders as a question, a field for the reader's answer, and the answer collapsed under a native `<details>` that the reader opens after trying. An explanation the reader only reads is recognized the next time, not recalled: *The Programmer's Brain* (Hermans, ch. 3) separates storage strength from retrieval strength, and only an attempt to recall builds the second. A layer that explains every mechanism also becomes a crutch the reader never needs less of. The answer field carries `data-feedback-recall`, and the §4 serializer emits what the reader wrote next to the callout's id, so a missed recall comes back to whoever reads the feedback: compare the attempt with the collapsed answer and say where they part. Nothing in the page grades the attempt. The reveal needs no script, so the answer is still there when JavaScript is off. The features table and the lifecycle figure would answer the questions before the reader tries, so the table carries no "what runs it" column and the figure follows the hunk whose callouts it numbers (`visual-recap-design.md` §6).

**Scope the line highlight to the code cell**, not the whole split-diff row — otherwise the empty before-cell of an added line also lights up (a real spike finding).

---

## 4. The copy-text feedback loop (the backend-free `get-plan-feedback`)

**Scope — required for handoff, optional in the room.** The loop exists because an artifact that leaves the author's session has no other way back: a reviewer opens it alone, writes verdicts, and the clipboard is the only channel. So it is **required whenever the artifact is handed off** — mailed, attached, opened in a different session, or read asynchronously. When the author is present and the reviewer is answering out loud, the round-trip is already happening in the conversation and the button is ceremony; render it as a **single optional final-screen block** (deck mode, `visual-recap-design.md` §D5 *Aftermath*) or omit it. Two synchronous field sessions never exercised the async case, which is an argument about *those sessions*, not about the mechanism — do not read it as evidence the loop is dead. When you are unsure which case you are in, include it: an unused button costs a few lines, and a missing one costs the reviewer's answers.

The artifact has no server, so the reviewer's answers travel by clipboard and the human is the courier. **Stable element ids are the one load-bearing implementation detail** — they are the anchors the agent parses the feedback back against (mirroring Builder.io's `anchorDetails` / `consumedCommentIds`, without their backend).

### Stable ids

Every annotatable unit carries a stable, diff-derived `data-feedback-id` — never a random or positional id, so the same callout keeps the same id if the artifact is regenerated:

- callout → `c-<file-slug>-L<line>` (e.g. `c-auth-ts-L42`)
- open question → `q-<question-slug>` (e.g. `q-blocked-run-ok`), rendered per `visual-recap-design.md` §14
  - `q-<n>` is the legacy positional form and is the one shape here that breaks this section's own rule; prefer the slug so an inserted question does not shift every answer pasted back
- per-commit sign-off → `signoff-<short-hash>`
- per-finding response → `r-<file-slug>-L<line>`
- data-model card → `dm-<entity-slug>` (e.g. `dm-sessions`)
- api-endpoint card → `ep-<method>-<path-slug>` (e.g. `ep-post-api-auth-refresh`)
- wireframe → `wf-<slug>` (e.g. `wf-share-popover`)
- options-comparison option → `opt-<option-slug>` (e.g. `opt-reconcile-182-now`)
- decision card → `dc-<decision-slug>` (e.g. `dc-session-storage`)
  - **When a card records the outcome of an options-comparison, reuse the winning option's slug** — `opt-refuse-to-assemble` → `dc-refuse-to-assemble` (`visual-recap-design.md` §13). The pairing is what makes the id derived rather than invented, and a surface that renders a decision open and then closed keeps one handle across both states.
  - **A decision-trail entry takes the same shape** (`visual-recap-design.md` §15): a finished diff carrying out a decision a plan recorded as `dc-session-storage` lists it as `dc-session-storage`, so the decision keeps one handle from plan to diff. A callout's `data-decision` names this id.
- per-unit series unit → `u-<unit-slug>` (e.g. `u-closeout`)
- staged scene → `scene-<slug>` (e.g. `scene-plan-in-order`)
- staged scene view → `scene-<slug>/<view>` (e.g. `scene-plan-in-order/today`)
  - A step has no id. Inserting one would move every answer already pasted back, so a reader answers the scene or one of its views (`visual-recap-design.md` §18).
- hop list → `hops-<slug>` (e.g. `hops-refund`); a §7 behavior switch names the list and the step it moves to in `data-drives`
- reading-path stop → `read-<slug>/<stop-slug>` (e.g. `read-refund/accepts`), only on a stop that asks for a prediction; its `recall` part is the choice the reader made (`visual-recap-design.md` §19)
- behavior switch → `switch-<slug>` (e.g. `switch-refund-behavior`)
- quote card (a deck's decision, verbatim) → `quote-<decision-slug>` (e.g. `quote-refuse-expired-tokens`)
- glossary card → `gloss` (one per deck, on the premise screen)
- seam comparison → `seam-<contract-slug>` (e.g. `seam-post-refunds`)
- seam finding → `sf-<finding-slug>` (e.g. `sf-status-spelling`)
  - Slug a finding by its subject, never its chip, so a `planned` finding later found fixed keeps its id (`visual-recap-design.md` §16).

### The Copy-feedback button (a forcing function)

A persistent **Copy feedback** button runs a small vanilla-JS serializer that reads all in-page state and writes a compact, agent-readable block to the clipboard. The button is a Norman *forcing function*: it makes the whole round-trip a single deliberate action, so feedback is never half-captured.

**Clipboard transport must be layered** — never depend on `navigator.clipboard` alone (it is blocked outside secure contexts and in some sandboxes). The proven, always-works ladder:

1. `navigator.clipboard.writeText(blob)` (works on `https://`, `http://localhost`, and `file://` — all secure contexts in real browsers),
2. fall back to `document.execCommand('copy')` over a selected textarea,
3. always also render the blob into a **visible, pre-selected `<textarea>`** so the reviewer can copy by hand even if both APIs are blocked.

The visible textarea is the guarantee, not a nicety — keep it.

**In deck mode the serializer sees every screen, including hidden ones.** `querySelectorAll('[data-feedback-id]')` returns elements inside a `hidden` `<section>`, so a note written on screen 2 still serializes from screen 9. This is only true because the deck pages by toggling `hidden` over sections that are all in the DOM (`visual-recap-design.md` §D3); a stage that swaps `innerHTML` from a template store discards the reviewer's answers the moment they page away.

### The serialized format (`recap-feedback v1`)

Stable-id-keyed, emoji-safe, one item per line, agent-parseable:

```
## recap-feedback v1  (recap: <recap-slug>)
- callout#c-auth-ts-L42: needs-change — "this should reuse getSession(), not inline it"
- question#q-1: "yes, ship behind the existing flag"
- signoff#signoff-a1b2c3d: 🟡 — "confirm the migration is reversible before merge"
- callout#c-app-ts-L18: recall "runs after the route handler, once per request"
- callout#c-session-ts-L33: needs-change — "keep the expiry check here" — decision dc-server-side-sessions
```

When the page declares no `RECAP_SLUG`, the header carries the page's path instead, the same key the sitting plan uses (`visual-recap-design.md` §17).

A `decision dc-<slug>` part names the decision a load-bearing callout serves: the callout card's optional `data-decision` attribute, pointing at an entry in the recap's decision trail (`visual-recap-design.md` §15). The author sets it, not the reader, so it never makes a line on its own. It rides on a unit the reader already answered, last, after the verdict, note, and attempt, so whoever reads the feedback knows which commitment the reader's response bears on.

A `recall "…"` part is the reader's own answer to a framework callout's questions (§3), written before they opened the answer. It is the reader's attempt, not a note to the author, so it never shares the note's quotes: a unit with a verdict, a note, and an attempt serializes as `verdict — "note" — recall "attempt"`. The serializer reads the field only when the unit itself owns it, so a callout nested in a per-unit series is not reported twice.

The agent reading this back parses each line by its stable id and either (a) patches the HTML it generated, (b) drives the change into code, or (c) promotes durable items to GitHub PR review comments. **GitHub PR review comments remain the durable, line-anchored channel** for anything that must outlive the session — the clipboard loop is for the working round-trip, not the system of record.

A minimal serializer (hand-roll per artifact; this is the shape, not a shipped library):

```html
<textarea id="feedback-blob" readonly></textarea>
<button onclick="copyFeedback()">Copy feedback</button>
<script>
  function buildBlob() {
    // No declared RECAP_SLUG falls back to the page path, as §17's sitting plan does.
    const lines = ['## recap-feedback v1  (recap: ' + (typeof RECAP_SLUG === 'string' ? RECAP_SLUG : location.pathname) + ')'];
    document.querySelectorAll('[data-feedback-id]').forEach(el => {
      const id = el.dataset.feedbackId;
      const kind = el.dataset.feedbackKind;     // any kind registered in §4 above
      const verdict = el.dataset.verdict || ''; // e.g. needs-change, 🟡
      const note = (el.querySelector('[data-feedback-note]')?.value || '').trim();
      const rf = el.querySelector('[data-feedback-recall]');   // a framework callout's answer
      const recall = rf && rf.closest('[data-feedback-id]') === el ? rf.value.trim() : '';
      if (!verdict && !note && !recall) return; // skip untouched units
      const parts = [];                         // em-dash separates the parts present,
      if (verdict) parts.push(verdict);         // so a verdict-less question serializes as
      if (note) parts.push('"' + note + '"');   // `question#q-1: "…"`, per §4
      if (recall) parts.push('recall "' + recall + '"');
      if (el.dataset.decision) parts.push('decision ' + el.dataset.decision); // visual-recap-design.md §15 trail entry this callout serves
      lines.push(`- ${kind}#${id}: ${parts.join(' — ')}`);
    });
    return lines.join('\n');
  }
  function copyFeedback() {
    const blob = buildBlob();
    const ta = document.getElementById('feedback-blob');
    ta.value = blob; ta.hidden = false; ta.select();
    (navigator.clipboard?.writeText(blob) ?? Promise.reject())
      .catch(() => { try { document.execCommand('copy'); } catch (_) {} });
  }
</script>
```

Keep it roughly this small. If the serializer grows state management, routing, or a framework, it has become the app this surface exists to avoid — pull it back.

---

## 5. Rendering quality bar (Tufte)

The diff and its callouts are the data; everything else recedes.

- **Maximize data-ink / "above all else, show the data."** No chartjunk, no decorative shadows, no gradients, no busy borders. A muted hairline grid at most. Every pixel that is not the change or its label is spending the reviewer's attention for nothing.
- **Small multiples + constancy of design** for before/after and per-file panels: identical scale, identical frame on both sides, so the eye reads the *difference*, not a layout change. Never restyle the after-side relative to the before-side.
- **Subtraction of weight (1 + 1 = 3).** Adjacent heavy borders create phantom third shapes that read as content. Prefer whitespace and a single light rule to separate panels; delete every border that is not doing work.
- **Value-scale semantic color, checked for simultaneous contrast in both themes.** Add/remove and risk colors must hold their meaning and contrast on light *and* GitHub-dark backgrounds — take both palettes from the §1 token block in `visual-recap-design.md`, and verify red/green stay legible against each other and the background (the principled answer to the chrislacey89/skills#94 dark-mode contrast concern: a value scale, not a one-off patch).
- **A diagram fills its frame.** The CSS primitive (`.fc-*`, §1/§5) is full-width by construction. When the picture is multi-stage or behavioral and you take Mermaid, never render its SVG at intrinsic size — size it to the column width (`.mermaid svg{width:100%;height:auto}`, per the `visual-recap-design.md` §1/§5 skeleton). A tiny centered diagram starves the data-ink the section exists to show.
- **Respect the reading budget — it is a ceiling *and* a floor** (Cohen / Rigby: ~100–300 LOC, 30–60 min, <400–500 LOC/hr). The recap is *author preparation*, so it must itself stay inside the budget (a diff that needs more than one budget splits into sittings, `visual-recap-design.md` §17): **3–8 key files/hunks, each with a one-line intent summary and a few high-signal callouts** — focused excerpts (~150 lines max each), not every hunk. A recap that reproduces the whole diff has rebuilt the thing the reviewer was already going to scroll. But the budget is also a floor: a surface that was worth rendering at all owes the reviewer substantially more than a file list — a sparse three-block recap of a 40-file change forces them back into the raw diff, which under-serves them exactly as much as a wall over-serves them. If the change is too big for one budget, say so and recommend chunking — do not render a wall, and do not render a stub.
- **The budget measures depth, not population.** "3–8 key files/hunks" bounds how much you annotate *within* a unit; it is not a cap on how many units exist. For one root cause repeated across N near-identical sites the population *is* the finding — sample it and a documented exception becomes indistinguishable from an oversight — so the per-unit series (`visual-recap-design.md` §12) renders every site and spends the budget on depth inside each. Cohen's rule for an oversized review is the same: split it into complete sessions, never sample one.

---

## 6. Inline CSS is load-bearing; the offline invariant is scoped to core blocks

**Core blocks must read *identically* with no network. A diagram figure may degrade, and must say so on its own face.** Proven by spike: a real recap used **zero** Tailwind utility classes — it was 100% inline CSS and degraded to an identical file offline. That still holds for everything that carries the change itself: prose, panes, split diffs, contract cards, wireframes, the file tree, the staged scene (`visual-recap-design.md` §18, its inline script included), and the feedback loop. None of them may depend on a network.

The one carve-out is the **diagram figure**, and it is a scoping of this invariant rather than a deletion of it. chrislacey89/skills#131 made CSS the global default because a Mermaid figure with no network degrades to unparsed source text; the field evidence that reversed it (§3, `visual-recap-design.md` §5) is that the pictures carrying the most comprehension — labeled edges, fan-outs, guards, failure states, before/after graph pairs — are exactly the ones the CSS spine cannot draw. So the trade is taken explicitly and paid visibly:

- A Mermaid figure carries a **visible degrade note beside the figure**, not once in a footer: *"Best rendered with an active internet connection — this figure loads Mermaid from a CDN and shows its source text offline. The rest of this file reads identically either way."* A reader who jumps straight to that figure has to see it there. **The one exception is a host that renders `<pre class="mermaid">` natively** (its own documentation says so): there the figure needs no loader and makes no CDN request, so the note's claim is false and the note is left out (`visual-recap-design.md` §5). On the local file and every other host, keep the loader and the note.
- **Losing the figure never loses the finding.** Anything a diagram is the sole carrier of has to also exist as prose or as a block that survives offline. The picture may be the fastest route to the point; it may not be the only one.
- **When the review context is known to be offline** — a plane, an air-gapped sandbox, a CI log — take the CSS primitive regardless of the picture's complexity, with the caption saying that is what happened.

Everything else about the load-bearing layer is unchanged:

- **Copy the canonical token core** from `visual-recap-design.md` §1 — a fixed block of named CSS variables (`--bg`, `--fg`, `--add`, `--del`, `--risk`, the `--flag-*` and `--sx-*` ramps, a base-16 spacing scale, …), whose light and dark palettes and how they switch §1 states once. Keep the variable names; do not re-derive a fresh palette per run. This is the load-bearing layer; it must not depend on any CDN.
- **Forcing function — confirm the token core is canonical before presenting.** The artifact's §1 token block (the light block and both dark copies) must be the canonical `visual-recap-design.md` §1 set (canonical variable names and values), **not** a palette, font stack, or chrome re-derived from the app under review. The two cases differ: **the subject's aesthetic is forbidden; a reader's palette is allowed.** A palette the reader supplies (their editor theme) rides after the canonical block as an override, and for it the check reads names and contrast instead of values: canonical names only, the same three-state shape, and the two-theme contrast check, as `visual-recap-design.md` §1 (*A reader palette*) states them. A review instrument stays visually independent of its subject; the temptation to theme the recap in a well-designed app's own aesthetic is the deviation most likely to occur and most harmful when it does. This is a checked step, not stated hope — verify it (Norman: *knowledge in the world, not the head*; Gawande: the killer-item an expert skips under load).
- **Syntax coloring on code rows is required, not an enhancement (chrislacey89/skills#395).** The two bullets below license the routes and refuse one; neither makes plain code an acceptable outcome. This holds when a generator script builds the file: the author marks up the excerpted lines in the script, or emits highlight.js for rows too numerous to mark. A prohibition on tokenizers with no stated obligation read as permission to ship monochrome code, and did.
- **Reach for a CDN library only where it earns its place** — e.g. highlight.js for syntax coloring — and **always with a no-CDN fallback** so the artifact still reads when the CDN is blocked. Name that fallback rather than gesturing at one: it is `visual-recap-design.md` §1's `--sx-*` tokens, applied by hand at authoring time against that section's role table. Tailwind-via-CDN works but is not needed; do not make the artifact depend on it.
- **Do not hand-roll a tokenizer.** A regex lexer written into the artifact looks safe because it is easy to gate on losslessness — rendered `textContent` equal to the source — and losslessness is the wrong measurement: it proves no character was dropped, not that any token was typed correctly. Measured against 13 adversarial one-liners (chrislacey89/skills#305), all 13 passed the losslessness gate and **11 were mis-colored** — `pnpm add zod` colored `add` as a git subcommand, `docs/log/README.md` colored `log`, `a=b#c` became a comment, a heredoc body of markdown tokenized as shell. Under the Grounding Rule a plausible wrong color is worse than no color, because the reviewer trusts it and skips the line it got wrong. You are reading the diff and you know its language: apply the §1 tokens by hand, or take highlight.js with the fallback above — either one carries the language context a bare-word regex list does not.
- The test: open the file with the network off. Every core block still reads, and each degraded diagram figure is the one you already labeled as such. If a *finding* disappeared rather than a picture, you put load on the CDN that does not belong there.

---

## 7. Open / serve guidance the skill should emit

**Confirm a Mermaid diagram renders before presenting (DO-CONFIRM).** This gate is unchanged by
the §3/§6 default flip — it now fires *more* often, not less. The CSS diagram primitive (§5)
needs no such check: it has no parse grammar and no CDN, so it is correct the moment it is
written. **Every Mermaid figure** gets the check: verify it renders without a parse error before
handing the artifact to the reviewer — a quick load, or a re-check against the
`visual-recap-design.md` §5 label-safety rules. The
`<pre class="mermaid">` source fallback is *not* a substitute: it shows the source text, which
is exactly what fails to parse. This is a lightweight verification, not a build dependency — it
must not mandate a headless browser or erode the offline-first ethos (§6). Authoring the
diagram via `/mermaid` (which verifies its own render, chrislacey89/skills#94) discharges this check up front.

`file://` is a secure context in real browsers, so the simplest path is:

```
open <artifact>.html      # macOS; xdg-open on Linux, start on Windows
```

Some sandboxes and automation block `file://`. Always also emit the one-line local-server fallback:

```
python3 -m http.server 8000   # then visit http://localhost:8000/<artifact>.html
```

Both are secure contexts, so clipboard copy works under either.

---

## 8. The transient-artifact rule (hard constraint)

**The HTML is never committed.** `SYSTEM-OVERVIEW.md` §Philosophy: *"Nothing persists in the filesystem that isn't code, skills, or the compounding knowledge base."* The recap is the same discipline `/prototype` uses — the answer is durable, the artifact is throwaway.

- Write it to a gitignored `.context/` path or a `mktemp` file, never into the tracked tree.
- Delete it (and any screenshots) when the review round is done. What persists is the *decision* — sign-offs and any items promoted to GitHub PR review comments — not the file.
- If you find yourself wanting to keep the HTML "for reference," that is the signal to promote its durable content to a PR comment or `docs/solutions/` entry instead.
