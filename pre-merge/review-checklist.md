# Review Checklist

Used by `/pre-merge` during Phase 3 in all three modes — author-mode, reviewer-mode, and loop-mode. Each numbered dimension below is independent; the `## N.` headings **are** the roster, so nothing outside this file needs to restate how many there are. For every finding, classify as Observation, Suggestion, or Concern using the severity rules at the bottom.

**Every dimension declares its own owner**, on a `**Runs in:**` line directly under its heading. There are three buckets and each dimension sits in exactly one:

- `sub-agent A` — delegated, in Phase 3. Theme: structural & scope.
- `sub-agent B` — delegated, in Phase 3. Theme: contracts & quality.
- `the controller, in Phase 4` — **not** delegated; the controller runs it in Phase 4, where the cross-slice context Phase 1 assembles already lives. Each controller-owned dimension's own marker carries the reason it cannot be delegated.

The themes are labels for two parallel review contexts. They are defined here only — the markers do not repeat them — and they are **not** statements about what a sub-agent may read; `/pre-merge` Phase 3's context contract is the only thing that says that, and it says the same thing to both.

**What a sub-agent may read is settled in one place, and that place is not here.** Many dimensions below send the reviewer to state the diff does not contain — the merged tree, a slice or PRD issue body, the package registry, the research archive, an installed `.d.ts`. None of that conflicts with Phase 3's context contract, because the contract is a rule about *provenance*: it fixes what may be **handed** to a sub-agent, and requires everything else to be read at its source rather than accepted as the controller's account of it. Read the contract in `/pre-merge` Phase 3; this file does not restate it.

**Cross-references here name dimensions by title, never by number.** The `## N.` numbering is an artifact of reading order, and inserting a dimension renumbers everything below it, silently retargeting every reference written by number. Titles survive renumbering. `scripts/test-review-dimension-partition.sh` already pins its own dimension by title for the same reason, and `scripts/test-restated-review-operatives.sh` fails on a by-number reference anywhere in the prose it scans. That population is not every tracked file — it excludes `CHANGELOG.md`, `docs/solutions/`, the generated `references/` copies, and the two suites that plant fixtures, all of which are dated or derived records where an old number is correct.

`/pre-merge` Phase 3 **derives** its split from these markers rather than restating the roster. The marker is not decoration: it is the only place ownership is written down, so a dimension added here without one has no consumer and `scripts/test-review-dimension-partition.sh` fails. The script's header carries the incident that made it necessary.

In **loop-mode**, every finding below gets a durable row in the PR's `## Review Disposition Ledger` (`/pre-merge` Phase 5) rather than scrolling past in a terminal. The dimensions and severity rules are unchanged — but each finding is checked against the tree and carries that evidence into the ledger, so the operator reads a claim with proof beside it. Loop-mode records and hands back; it does not act on findings.

In **reviewer-mode** (`/pre-merge --pr <number>`), findings here become PR comment drafts via `references/comment-craft.md` — the severity tier maps onto a Comment Signal prefix (`Concern` → `needs change:` / `needs rework:` / `align:`, `Suggestion` → `levelup:`, `Observation` → drop or `nitpick:`) and each blocking comment is shaped through Triple-R. The dimensions and severity rules below are unchanged across modes; comment-craft only governs how the findings are presented to the author.

---

## 1. Deep Modules (Ousterhout)

**Runs in:** sub-agent A.

**Principle:** Modules should have small interfaces hiding deep implementations. A module's interface complexity should be justified by the implementation complexity it hides.

**Violation patterns:**
- Shallow wrappers — a module that exists only to call one other module's method
- Pass-through methods — functions that accept arguments and forward them with little or no transformation
- Excessive export surface — a module exporting many functions/types relative to its implementation size (e.g., 10 exports for 50 lines of implementation)
- Information leakage — two modules that both know about the same internal data structure, protocol detail, or file format
- **Restated claim in unchecked prose** — the diff changes a claim inside a *prose contract*, and the same claim is stated at other *operative sites* — whether the diff leaves them untouched **or restates them in this same change**. Both halves matter: a diff that writes one claim into two files at once ships the divergence on arrival, and that is how this bullet's own predecessor shipped three. Both terms and the census procedure are defined in [references/restated-claims.md](references/restated-claims.md) § *The census comes before the remedy*; run it and cite each divergent or un-updated site by `file:line`. **Severity split:** **Concern** when a surviving site is one a caller acts on; **Suggestion** when the surviving sites are explanatory only. The fix is structural, not attentional — **do not write the remedy from this bullet**; send the author to the same reference. Do not recommend "check the other mentions too"; that is the attentional version, and it is what already failed. **Review-cadence note.** One downstream incident (chrislacey89/skills#280) plus this repo's own record at `docs/solutions/architecture-decisions/by-construction-claims-need-a-mechanism-2026-08-11.md:184`. Same falsification rule as its siblings: if after a reasonable sample of PRs it fires <10% of the time on diffs that had no other reported issue, remove it rather than leave it as ceremony.

**Out of scope:** Whether specific interfaces are well-designed (that's `/design-an-interface`, invoked during `/write-a-prd`).

---

## 2. Vertical Slice Integrity

**Runs in:** sub-agent A.

**Principle:** Each slice cuts through all layers end-to-end (schema, API, UI, tests). Implementation follows red-green-refactor rhythm, not batch-by-layer.

**Violation patterns:**
- Horizontal layer commits — all schema changes in one commit, all API changes in another, all UI changes in a third
- Batch test-then-implement — a cluster of test-only commits followed by a cluster of implementation-only commits, instead of interleaved red-green pairs
- Slices that touch only one layer (e.g., a "types-only" slice or "tests-only" slice) without a clear infrastructure reason

**Out of scope:** Whether tests are correct or sufficient (that's `/tdd` during implementation).

---

## 3. State Discipline

**Runs in:** sub-agent A.

**Principle:** stated once, in [references/SYSTEM-OVERVIEW.md](references/SYSTEM-OVERVIEW.md) § Where State Lives. A committed `docs/solutions/` is not a violation when the project opted into `solutions.write: in-tree`. No ad-hoc filesystem state.

**Violation patterns:**
- New state files: `.gsd/`, `STATE.md`, `PLAN.md`, `CONTEXT.md`, `ROADMAP.md`, `SUMMARY.md`, `continue.md`, `UAT.md`
  - Not a violation: `PLAN.md` and `DECISIONS.md` in a `/hackathon` event repo (the scoped exception in § What is NOT in the project tree of the principle's source)
- New state directories: `docs/brainstorms/`, `docs/specs/`
- Any new persistent markdown file that tracks state outside of GitHub issues or `docs/solutions/`

Research files are written at the path `/research` Phase 5c writes, and solutions entries `/compound` writes to the sidecar live in the project's sidecar, a private git repository outside the repo resolved by `sidecar.sh`. They are not a state-discipline violation because they never enter the working tree.

**Out of scope:** Git history cleanliness (pre-commit hooks handle formatting and linting).

---

## 4. Boundary Map Contracts

**Runs in:** sub-agent B.

**Principle:** Each slice's Produces and Consumes declarations are contracts. The implementation should match them, and upstream slices this PR consumes from must have actually shipped what their Produces claimed.

**Only runs when a PRD with slice issues was provided.**

**Violation patterns:**
- Declared Produces that don't exist — a function, type, or endpoint listed in a slice's Produces section that wasn't implemented, or was implemented at a different path or name
- Undeclared cross-slice imports — code that imports from another slice's module without a corresponding Consumes declaration in the issue body
- Signature drift — a function exists but its signature (parameters, return type) differs from what was declared
- Missing Produces — a slice exports something that downstream slices depend on, but it wasn't listed in Produces
- Phantom dependencies — a package added to `package.json` (or equivalent manifest) in this diff but never imported in any source file. Front-loaded decisions from `research.md` or the PRD that were recommended but never materialized in the implementation. These should be removed from the manifest before subsequent slices inherit them as implicit constraints.
- Upstream-produced but unverified — this PR consumes a symbol from an already-closed upstream slice, but the symbol doesn't exist at the declared path or has a different shape than declared. This is not the reviewee's defect, but it should still be flagged as a Concern with a recommendation to correct the upstream issue.
- Deletion orphans — this PR's diff (or that of an upstream slice it consumes from) deleted or renamed a module, but consumer surfaces the module owned remain referenced in the merged tree: DOM data-attributes, CSS class names, global event names, storage keys, route names, or feature-flag names. The DOM and CSS silently ignore dead references, so this slips past imports-only verification. The remedy is to sweep the consumers or restore the module — not to leave inert wiring in place.
- Readers that now disagree — this PR's diff writes shared data (a generator, seed or fixture data, a stored or computed field), and the PRD states an invariant across readers of that data: two screens that must show the same value for a record, a report that must match an export. For each such invariant, open the named readers in the merged tree and confirm the values the diff now produces still satisfy it. The readers are usually outside the diff, so a review that reads only the diff cannot see this. The PRD's stated invariants are the stopping rule. A diff that writes shared data the PRD states no invariant about does not trigger this check through the PRD, and nothing here asks for a sweep of every reader. Flag a broken invariant as a Concern citing the PRD sentence, the writer, and the reader that disagrees. The check also fires when the slice's Produces records existing readers of a field this diff writes (`/prd-to-issues` § 4, Existing readers). Re-run the recorded search on the merged tree, because readers can merge after decomposition, and for each reader it finds ask: does the value this reader shows for a record differ from what it showed before the diff in a way neither the PRD nor the slice's acceptance criteria call for (a different record's value, or a change nobody asked for)? The fields the diff writes are the stopping rule for this trigger. Flag an unintended change as a Concern citing the Produces entry, the writer, and the reader. **Review-cadence note.** The PRD-invariant trigger was added from one downstream incident (chrislacey89/skills#617): if it shows no fire in the next ~10 `/pre-merge` runs on PRD-backed slices, remove it. The existing-readers trigger and `/prd-to-issues`' Existing readers check were added together (chrislacey89/skills#714) and are judged as one mechanism: if the check records `none found` on every one of the next ~10 PRD-backed `/prd-to-issues` runs that recorded at least one `Readers` line, or this trigger shows no fire in the next ~10 `/pre-merge` runs on PRD-backed slices, remove both.
- Dead parallel shape after lockstep delete — this PR's diff (or that of an upstream slice it consumes from) deleted or renamed a module and retained or added exports on a shared module (context fields, builder return-type fields, interface or type members, schema fields) alongside the deletion. For each such export, grep the merged tree for non-self-reference reads; zero matches → flag as `Concern`. The retained-but-unread export widens the import contract, so a future cleanup becomes a breaking change rather than a silent removal. Dead-export linters (`knip`, `ts-prune`, TypeScript `noUnusedLocals`) miss this case because the export is read by the type itself and looks live to the tool.
- Spec-rot masquerading as drift — the code correctly reflects external reality (the actual npm registry, the actual third-party API, the actual pinned version), but the declared spec in `research.md`, the PRD, or the slice boundary map does not. The code looks "drifted" only because the spec aged. The corrective action is to update the spec via `/correct-course` or a `research.md` amendment — not to change the code. Flag as `Concern (spec-rot)` rather than `Concern (code drift)` so the reviewer's forward route is legible. The same flag covers spec-rot inside the plan itself: a slice acceptance criterion that the PRD's current text has since tightened, loosened, or replaced. The code may match the slice and still be wrong against the plan. Quote both texts and route to `/correct-course`, as `/execute` Step 0's parent-PRD amendment gate does when it catches the same edit before implementation.
- Unverified SMART quality-attribute criterion — a SMART quality-attribute criterion declared in the PRD's §Implementation Decisions or carried into a slice issue's Acceptance Criteria as `[QA-PERF]`, `[QA-RELI]`, `[QA-SEC]`, `[QA-USAB]`, or `[QA-MAINT]` has no corresponding implementation evidence in the diff — no load test, no fault-injection test, no log-capture assertion, no monitoring hook, no assertion the criterion named as its verification mechanism. Either the criterion is reflected in implementation, or the PR description states a clearly-stated reason it's not (deferred to a named follow-up slice, descoped via a No-go addendum on the PRD body). A SMART criterion filed and forgotten defaults to whatever the agent happened to implement, which is the failure mode Wiegers' SMART discipline exists to prevent.

**Verification procedure (not eyeballing):**

**Spec-reality check (externally-resolvable declarations only).** Before judging code against the spec, confirm the spec still matches external reality. This scopes to declarations that resolve outside the repo — third-party packages, public API symbols, and pinned versions — not intra-repo paths. The goal is to distinguish *code drift* from *spec rot* so the reviewer's corrective attention points at the right artifact.

1. **Package names.** For each third-party package named in the slice Produces/Consumes, the PRD stack list, or `research.md` that the diff touches, confirm it resolves on the registry (`npm view <pkg> version` or the equivalent for the project's package manager). If the declared package does not exist, the spec is the drifted artifact — classify as `Concern (spec-rot)`, not `Concern (code drift)`, and direct the remedy to `/correct-course` or a `research.md` amendment.
2. **Named public API symbols.** For each Consumes entry that references a third-party symbol (not an intra-repo path), confirm the symbol still exists at the declared import path in the version pinned in the lockfile. A scratch `tsc --noEmit` import or a short docs lookup is sufficient. Additionally, if a `Consumes` import resolves through a different subpath of the same package than `installed_versions_snapshot` records (e.g. `from "pkg"` → `from "pkg/http"`, or any `pkg/<sub>` → `pkg/<other-sub>`), classify as `Concern (runtime-affecting subpath swap)` even when types still satisfy. Sibling subpaths of multi-runtime packages (`@libsql/client` vs `/http`; `react-dom` vs `/client` vs `/server`; `drizzle-orm/libsql` vs `/better-sqlite3`; `@effect/platform` vs `-node`) are runtime-distinct; a swap that goes green on type-check has not been verified at runtime and needs explicit justification, not a free pass.
3. **Version skew.** Compare `installed_versions_snapshot` in the research archive frontmatter (see `research/SKILL.md`) to the versions resolved in the current lockfile. If a major version has moved, note it in the review and ask the reviewer to confirm the relevant research claims still hold before judging the code.

If all three pass, the spec is trustworthy and the per-entry checks below proceed normally. If any fail, the reviewer is seeing spec rot and should not recommend code changes.

For each `Produces` entry in the PR's slice issue:
1. Parse the declared path + symbol (e.g. `src/pipeline/services/ScraperService.ts → EgovScraper, EgovScraperLive`).
2. Confirm the path exists in the merged tree and exports the named symbols — grep or `rg` for the export.
3. If the declaration includes a shape hint (e.g. "Layer", "interface", "Zod schema", "React component"), confirm the exported symbol matches the shape, not just the name. Run `tsc --noEmit` against the declared import if unclear.

For each `Consumes` entry referencing an already-closed upstream slice, run the same check against the upstream's declared Produces. If the upstream export is missing or shape-drifted, note it and flag the upstream issue for correction.

**For deletion orphan surfaces (when this PR's diff, or that of any consumed upstream slice, deletes or renames a module):** Read the trigger off the diff, not off a section header. In author-mode and loop-mode, run the same command as `/execute` Step 4's Tier 1 rung, which is the canonical statement of it. The block asks for its own base because it runs in its own shell, where no earlier block's `$BASE_REF` exists; for a stacked PR, fill its `BASE_BRANCH=` placeholder as `SKILL.md` Phase 1 step 3 says:

```bash
SC="<this skill's directory>/references/sidecar.sh"
BASE_BRANCH="<sibling slice branch for a stacked PR, else empty>"   # an earlier block's shell variable does not reach this one
BASE_REF="$(bash "$SC" base-ref)" || { echo "deletion check aborted: sidecar.sh base-ref failed" >&2; exit 1; }
if [ -n "$BASE_BRANCH" ]; then
  if git rev-parse --verify -q "origin/$BASE_BRANCH^{commit}" >/dev/null; then BASE_REF="origin/$BASE_BRANCH"
  elif git rev-parse --verify -q "$BASE_BRANCH^{commit}" >/dev/null; then BASE_REF="$BASE_BRANCH"
  else echo "deletion check aborted: neither origin/$BASE_BRANCH nor $BASE_BRANCH resolves" >&2; exit 1; fi
fi
git diff --diff-filter=DR --name-status "$BASE_REF...HEAD"
```

In reviewer-mode there is no local ref, so read the same fact from the PR's file list, keeping the removed and renamed rows — the `status` vocabulary is documented at [REST: list pull requests files](https://docs.github.com/en/rest/pulls/pulls#list-pull-requests-files):

```bash
gh api --paginate "repos/{owner}/{repo}/pulls/<pr-number>/files" \
  --jq '.[] | select(.status == "removed" or .status == "renamed") | "\(.status)\t\(.previous_filename // "")\t\(.filename)"'
```

A consumed upstream slice is already merged, so it has a PR number and no local branch: read its deletions with that second command in every mode, substituting its number. Git prints deleted paths as `D<TAB><path>` and renames as `R<score><TAB><old><TAB><new>`; the API query prints `removed<TAB><TAB><path>` and `renamed<TAB><old><TAB><new>`. Any row fires the check; no rows skips it. A `### Deletes` section is an optional hint naming which surfaces to sweep, never the trigger. Infer the deleted module's external consumer surfaces from those hint notes when present, otherwise from `git show <base>:<path>` in author-mode or the file's contents at the PR's base commit in reviewer-mode. Grep the merged tree for each surface type across all source-text files — templates, source code, styles, config, docs. Zero matches required to pass. Non-zero matches: flag as Concern with the matched path and line. This mirrors the Tier 1 build-time check in `/execute`; its value here is catching surfaces the author missed at implementation time, now verified against the full merged tree.

**Out of scope:** Whether the interfaces are well-designed or deep (Deep Modules covers shallowness). Verifying that the upstream slice's *close state* was correct at merge time is handled by the Verification procedure above.

---

## 5. Coverage Matrix Reconciliation (multi-slice PRD PRs only)

**Runs in:** the controller, in Phase 4 — not a sub-agent. The procedure below needs the PRD issue body, every slice issue, and the set of *merged* slices held together at once. Phase 1 assembles that cross-slice view in the controller and nowhere else, so a sub-agent reading this PR’s diff cannot reach it — it could only return this skill's strongest verdict on ground it has no way to substantiate, which is worse than not running the dimension at all.

**Principle:** Every PRD Must-commitment should be covered by at least one shipped slice. Wants may be consciously cut. ~Tildes are already cut by definition.

**Procedure.** If this PR closes the last slice in a multi-slice PRD, regenerate the Coverage Matrix: read the PRD issue body, classify each user story (Must / Want / ~Tilde), and check each slice issue's `User Stories Addressed` section to see which slice covers which commitment. Compare against the set of *merged* slices.

This is a **reconciliation test, not a gate** — `/pre-merge` is advisory in every mode and merges nothing itself. Escalate only on unmapped Musts. Warn on unmapped Wants. Accept unmapped ~Tildes silently.

**Violation patterns:**
- **Unmapped Must (Concern — with the withheld action named):** A Must-commitment in the PRD has no merged slice covering it, and no `Scope Notes` entry explains why. Classify as **Concern** and state the action inside the finding: the branch should not merge until the Must is covered by a slice or consciously cut with a `Scope Notes` entry on the PRD body. Naming the withheld action is how the Concern carries that weight without claiming a gate `/pre-merge` does not own; § Severity Classification states why there is no stronger tier to use.
- **Unmapped Want (Suggestion):** A Want-commitment in the PRD has no merged slice covering it. Surface it as a warning — the scope hammer may have cut it consciously; confirm with the user and add a `Scope Notes` entry if so.
- **Renegotiation not recorded:** A commitment was consciously cut or added mid-cycle but the PRD issue body was not edited to reflect the new state. The matrix is a derived view; the PRD is the single source of truth. Flag for update.

**Out of scope:** Single-slice PRDs (no matrix derived). Boundary-map contract checks (Boundary Map Contracts). Whether Musts were correctly classified during `/prd-to-issues` (that conversation happens there, not here).

---

## 6. Test Quality

**Runs in:** sub-agent B.

**Principle:** Tests verify behavior through public interfaces, not implementation details. Tests should survive internal refactors unchanged.

**Violation patterns:**
- Mocking internal collaborators — mocking modules that are part of the same system (not external boundaries) to test a unit in isolation
- Testing private methods — reaching into module internals instead of testing through the public API
- Asserting call counts or call order for managed dependencies (non-boundary collaborators)
- Opaque or tautological test data — evident data fails in two directions and both are violations. An **opaque expectation** (`expect(calculateTotal(order)).toBe(42)`) hides the inputs, so no reader can check the number; the fix is to show the inputs, *not* to derive the expectation from them. A **recomputed expectation** (`expect(calculateTotal({ price, taxRate })).toBe(price + price * taxRate)`) works the expected value out the way the code works it out, so the test passes by construction and can never disagree with the implementation — a consistently wrong formula stays green through every refactor. Flag both, and note the asymmetry: an opaque expectation is unreadable, a recomputed one is unfalsifiable. The fix for the second is an expected value from an independent source — see [references/tests.md](references/tests.md) § The Oracle (`/tdd`'s file, bundled here) for the four strategies and the failure mode of each. Do not reflexively recommend Beck's Triangulation: it is the right fallback only when the output is numeric and the generalization is what's being pinned down, and a consistency check or a multi-input identity is the answer when it isn't. **Review-cadence note.** The recomputed-expectation half was added on principle grounds (Khorikov Ch. 11 "leaking domain knowledge") plus an upstream audit (mattpocock/skills v1.1.0) that surfaced the inverted example this bullet previously mirrored — not from a downstream incident. If after a reasonable sample of PRs it fires <10% of the time on diffs that had no other reported issue, remove it rather than leave it as ceremony.
- Implementation-coupled test names — names that describe HOW ("calls database twice") instead of WHAT ("user can checkout with valid cart")
- Name-assertion divergence — the test name claims a *relationship* (a bound, an ordering, a rejection, a deadline) and the body asserts equality to a literal, so the assertion cannot fail in the direction the name claims. `test("max_tokens defaults below the non-streaming ceiling")` over `expect(client.maxTokens).toBe(16_000)` pins the literal and leaves the relational claim unfalsifiable — no run can violate it, and it stays true-looking the day the ceiling moves. Distinct from the implementation-coupled-names bullet above: that is WHAT-vs-HOW, this is name-vs-assertion, and a name can pass either and fail the other. Cite the name and the assertion. The fix is structural, not attentional — reference the bound or narrow the name — but **do not write the remedy from this bullet**: which of the two applies depends on whether the value under test is derived from the bound, and in that case neither does. Send the author to [references/tests.md](references/tests.md) § *A test name is a claim the assertion must be able to falsify*, which carries the routing and the carve-out. Do not recommend "check the name matches the body"; that is the attentional version, and it is what already failed. **Severity split:** **Suggestion** by default; **Concern** when the named relationship is to a value the same diff introduces or one in a dependency, since the name is then the only record of a constraint nothing enforces. **Review-cadence note.** One downstream incident (2026-08-07, an LLM-client swap; fifth instance of the shape in that repo) plus Ammann & Offutt on requirement-vs-oracle. It caught 5/5 attentionally, so this makes a working detector mechanical rather than fixing a failure. Same falsification rule as its siblings: if after a reasonable sample of PRs it fires <10% of the time on diffs that had no other reported issue, remove it rather than leave it as ceremony.
- Fact-emitting heuristic with an untested failure direction — the diff adds or changes a module that reduces input to a boolean/category and whose output is consumed downstream as *trusted ground truth* (most sharply, a mechanical layer feeding an LLM judge in a hybrid mechanical-then-LLM dimension), and its tests cover only the happy direction. Confirm both directions are tested: an input that must **not** trigger the fact (over-claim guard) and one that **should** in a non-obvious form (under-claim guard). **Scope the over-claim guard per field-provenance, not per module** — a module-scoped reading passes the moment *any* guard exists, which is how a guard pinning the wrong field reads as coverage. Group the fields the heuristic reads by where the value comes from (extracted prose vs. raw markup, user-supplied vs. system-generated) and ask per group whether a guard pins *that* group; one proven against a single provenance is untested against another, not weakly tested. **Prefer the type-level fix to N guards** — make provenance part of the input's type (branded type, discriminated union, validating constructor at the boundary) so a second provenance cannot arrive silently. Wlaschin: validating after construction is strictly weaker than making invalid construction impossible, *because a runtime check only protects the one call site it guards*. Per-provenance guards are the fallback for when the type cannot change here. The tell is a **widened input domain with no new guard** — most visibly a parameter renamed from a provenance-specific name to a neutral one, which deletes the only place the precondition was recorded. **Severity asymmetry** (Nygard fault→error→failure — a wrong fact becomes an error the moment the consumer trusts it): an untested **over-claim** path is a **Concern**; an untested **under-claim** path is a **Suggestion**. Cite the specific untested input class (e.g. "a `User-agent`-scoped block read as block-all"), not "needs more tests." **Review-cadence note.** Added from one triggering incident (a downstream page-analysis repo's mechanical SEO layer — three failure-direction defects shipped green, 2026-06-23) plus principle grounds (Cohen phase-injection economics, Nygard fault→error→failure). The field-provenance scoping was added later from a second downstream incident (chrislacey89/skills#266, 2026-08-22 — a verbatim-quote check widened from extracted page text to raw HTML; a module-level over-claim guard existed and pinned the old provenance, so this bullet as previously written never fired). Cadence applies to each half independently: if after a reasonable sample of PRs either fires <10% of the time on diffs that had no other reported issue, remove that half rather than leave it as ceremony.
- Limit tested from one side — the diff adds or changes a limit, threshold, or comparison (a maximum, a cutoff date, a `<` against a bound), and its tests exercise only one side of the edge. Confirm a test pins the value at the limit itself, so that changing `<` to `<=` (or the reverse) fails a test. A suite that passes under either operator has not tested the limit. Cite the comparison and the missing edge value. Severity is Concern when the limit guards a user-visible rule or a quota, otherwise Suggestion. **Review-cadence note.** Added from one downstream incident (chrislacey89/skills#617: a new limit tested in one direction only, which passed a full `/pre-merge` and several delta re-runs). If after a reasonable sample of PRs it fires <10% of the time on diffs with no other reported issue, remove it.
- Matcher fixtures that never met the real input — the diff turns a rule a reader applied by eye into an executable matcher (a regex, a `jq` `test()`, a `grep` pattern) over artifacts another skill produces, such as issue bodies from `/write-a-prd`, `/prd-to-issues` or `/create-milestone`. Confirm the fixtures include a body extracted from each real producing template, with the expected verdict asserted for each, and the encoding variants those artifacts arrive in (CRLF, trailing whitespace). Hand-typed fixture bodies alone test the matcher against the author's model of the input, not against the input: "sections named `User Stories`" never matched `## User Stories Addressed` by eye, matched it as a `\b` regex, and the hand-typed suite stayed green through both that over-match and the CRLF under-match its first fix introduced. This is the fixture-side twin of drawing a mutation's edit from the corpus rather than from the author's model of the failure. **Severity:** **Concern** when the matcher gates an action (stops a run, skips a step, writes state); **Suggestion** when it only reports. **Review-cadence note.** Added from one incident (chrislacey89/skills#488, fixed in chrislacey89/skills#491), caught by two review passes and no check. Same falsification rule as its siblings: if after a reasonable sample of PRs it fires <10% of the time on diffs that had no other reported issue, remove it rather than leave it as ceremony.

**Out of scope:** Test coverage percentage and whether enough tests exist *in general*, whether tests pass (pre-commit hooks and `/qa` own these) — **except** the fact-emitting-heuristic failure-direction case above, whose missing test points at a latent contract defect rather than a coverage gap.

---

## 7. docs/solutions/ Adherence

**Runs in:** sub-agent B.

**Principle:** Past lessons should inform current work. If the implementation touches areas with documented solutions, it should follow those patterns or consciously update them.

**Where the lessons live.** Read both locations, through the bundled resolver [references/sidecar.sh](references/sidecar.sh) at its absolute installed path, never a computed path. Each command runs in a fresh shell, so begin every one with `SC="<this skill's directory>/references/sidecar.sh"`: read every directory `bash "$SC" solutions-dirs` prints, which owns that policy (its header states it). It does not print a `SIDECAR MISS`; take that line from `bash "$SC" resolve` and note it in the finding report. Entries under an `in_tree_path` other than `docs/solutions` are that repo's own convention, read as plain documents with no staleness check. A cited path that `SC="<this skill's directory>/references/sidecar.sh"; bash "$SC" require "<path>" --from "<citing entry's file path>"` reports `MISSING:` is itself a finding, not a silent skip; on a hit, read the path it prints.

**Violation patterns:**
- Contradicting a documented pattern — implementing something that a solutions entry (in either location) explicitly warns against, without updating the solution document
- Ignoring a relevant prevention strategy — a solution's Prevention section describes a practice that applies to this code, but the code doesn't follow it
- Stale solution consumption — relying on a `volatile` solution that is older than 90 days or whose Shelf Life condition appears met

**Out of scope:** Whether new lessons should be captured (that's `/compound (in-PR)`, which runs before `/closeout` merges).

---

## 8. Runtime Initialization & Production-Runtime Parity (Schema/Config/CLI/Deploy-runtime PRs only)

**Runs in:** sub-agent B.

**Principle:** Code that builds and passes tests is not necessarily code that runs correctly. When a slice changes database schema, migrations, environment configuration, server initialization, ships a CLI/orchestration entrypoint with a dry-run mode, or deploys to a runtime that differs from the one its tests run in, the actual production path must work — not just the build, the test suite, the dry-run shortcut, or the test runtime. Green tests certify behavior in the environment the *tests* model; when that environment is more permissive than production, or a seam is mocked away from the real deployed artifact, green is not evidence of working (Twelve-Factor Factor X dev/prod parity; Continuous Delivery's smoke-against-production-like-environment).

**Only runs when the diff includes changes to schema files, migration files, environment config, server startup code, a CLI/orchestration entrypoint with a dry-run or preview mode, OR ships code whose deploy runtime differs from its test runtime / static assets whose paths resolve at deploy time / behavior bounded by a platform limit the test runtime does not enforce.**

**Violation patterns:**
- Missing migration — schema code was changed but no corresponding migration file was generated or committed
- Untested cold boot — new routes or server functions were added but no evidence the dev server was started and the routes loaded (e.g., the `/execute` verification checklist doesn't mention Tier 2.5 runtime checks)
- In-memory test divergence — tests use in-memory databases with their own migration setup, so they pass even when the real dev database is missing tables or columns
- Missing environment variable — code references a new env var that isn't in `.env.example`, `.env.local`, or documented in the PR
- Silent env-var fallback — code reads an optional env var and falls back to a stub or no-op when unset, without logging a warning or failing loudly. Production operators have no discoverable way to learn the var exists until something visibly breaks (or worse, silently does nothing).
- Placeholder wired as production default — a function named or documented as a placeholder, stub, TODO, or follow-up is used as the default binding in a production code path without a fail-fast guard. If a non-dry run would silently produce garbage, **flag it as a Concern, not a Suggestion**.
- Custom wrapper type on a library callback return — the slice defines its own return type for a library-provided callback (agent hooks, middleware, proxy, tool handlers, render props, lifecycle methods) and returns a value typed against the wrapper instead of the library's declared return. TypeScript's excess-property check does not run on returns of typed variables, so any field the library's signature does not declare is silently dropped at runtime. **Verification procedure — not eyeballing.** Grep the installed type definition (`node_modules/<library>/**/*.d.ts`) for the callback's return type. For each field on the wrapper that the call site actually populates, confirm it appears in the library's declared shape. If a research archive entry exists for this feature, prefer its `callback_contracts_snapshot` (see `research/SKILL.md` Phase 1.25) as the pinned source. Cite the `.d.ts` file and line in the finding. Excess fields are a Concern, not a Suggestion — the bug is runtime-invisible and will not be caught by tests that don't assert against the library's post-callback state.
- Client component reaching for a server-only SDK at AC implementation time — the diff contains a `"use client"` file (or any module that resolves into the client bundle) that imports an SDK whose initialization reads server-held credentials (`process.env.<SECRET>`, server-only API keys) or uses a Node-only runtime. The acceptance criterion ships a user-visible half (fallback rendering, the configured value flips) but the observability or side-effect half it declared is unreachable from the boundary it was anchored to. **Verification procedure — not eyeballing.** Grep the imported module's source or its declared package entry point for server-only signals (`process.env.<SECRET>`, the `"server-only"` marker import, Node-only API usage like `fs`/`crypto.createPrivateKey`/`node:` builtins). If found, flag as Concern with a recommendation to relocate the emission point to a server boundary that already has the SDK initialized, or add an explicit client→server route to scope. Common SDK shapes: server-side observability (Langfuse Node, OpenTelemetry server SDK, Sentry server, Datadog APM server libs), server-held analytics keys, anything that must hold a secret to function. **Review-cadence note.** Added on principle grounds plus one triggering incident (a downstream Next.js app, 2026-05-11). If after a reasonable sample of PRs the bullet fires <10% of the time on diffs that had no other reported issue, remove it rather than leave it as ceremony.
- Test-runtime more permissive than deploy runtime — a pinning test passes under the test runtime (miniflare, jsdom, Node) but the production runtime (workerd, the browser, an edge/Lambda runtime) enforces a limit or lacks an API the test never exercised, so the assertion is structurally blind. E.g. a PBKDF2 iteration count asserted `>= 600_000` passes in miniflare but throws `NotSupportedError` at verify time in workerd, which hard-caps iterations at 100,000 — every login 500s in production while the test stays green. **Verification procedure — not eyeballing.** Identify any seam the test mocks or runs under a more permissive runtime than production; re-assert against the production runtime's actual limit (run the released artifact under `wrangler dev` / the platform emulator, or pin the documented platform cap in the test). Flag as Concern — the failure is 100% reproducible in production and invisible to the suite.
- Deploy-layout / absolute-asset divergence — the slice ships a published or static artifact, and a publish/copy step or asset reference resolves paths at deploy time that the test seam mocked away. Absolute-path `<link>`/`<script>`/`<img>` references (`/_astro/*`, `/assets/*`, fonts, favicon) that 404 from the deployed public root render the page unstyled even though the HTML returns 200 and the file-copy unit test (against a mocked filesystem) passed. **Verification procedure — not eyeballing.** Confirm every absolute sub-resource the deployed page requests exists at the deployed layout's public root, not just in the build output — load the real artifact and check the asset requests return 200, or grep the publish/copy step for each referenced asset root. Flag as Concern.
- Mocked owned-seam blindness (root-fix pointer) — a unit passed only because the seam that would fail in production (a platform crypto API, the filesystem, the real deploy copy) was mocked. Per GOOS "only mock types you own," an external library/platform type should be wrapped in a thin owned adapter and integration-tested, not mocked at the call site. Name the over-mock as the upstream root fix; `/execute` Tier 2.7 (Production-Runtime Parity) is the safety net that catches the gap, the owned adapter is the cure. **Review-cadence note (parity patterns).** The three patterns above (test-runtime permissiveness, deploy-layout / absolute-asset divergence, mocked owned-seam blindness) were added on convergent grounds (Continuous Delivery, Twelve-Factor Factor X, Release It! "Design for Deployment", GOOS) plus one triggering incident (a downstream Cloudflare Workers repo's audit-publish slices, 2026-06-25 — both green, both broke only in the deployed workerd runtime). Same falsification rule: if after a reasonable sample of PRs they fire <10% of the time on diffs that had no other reported issue, remove them rather than leave them as ceremony.

**Out of scope:** Whether the schema design is optimal (that's Deep Modules). Whether tests are sufficient (that's Test Quality).

---

## 9. Fix Completeness (Bug-Fix PRs only)

**Runs in:** sub-agent B.

**Principle:** A correction removes the defect; a workaround suppresses the failure while the defect remains. Corrections are complete; workarounds are technical debt that must be tracked.

**Only runs when the PR is linked to a bug-fix issue (not a feature).**

**Violation patterns:**
- Workaround-as-correction — a fix that adds a null check, try/catch, or conditional bypass around a failure without removing the code defect that produces the corrupted state
- Missing regression test — a bug fix without a test that would have caught the original failure
- Lone instance fix — the defect pattern exists in multiple locations but only one was fixed; search for structurally similar code

**Out of scope:** Whether the fix is architecturally optimal (that's Deep Modules). Whether tests are well-written (that's Test Quality).

---

## 10. Surgical Scope

**Runs in:** sub-agent A.

**Principle:** Every changed hunk should trace to the stated task. A diff is the answer to a question; the question was not "what else could be improved?"

Beck's *Two Hats* (TDD, refactoring-catalog): refactor and feature-add are two hats; never wear both at once, because if something breaks you can no longer attribute the cause. Hunt & Thomas (Pragmatic Programmer): each pass must have a single purpose — interleaving makes failures unattributable. The check belongs at review time because by then the diff exists and the question "does this hunk belong?" is concrete rather than aspirational.

**Applies to every diff regardless of PRD status.** Boundary Map Contracts and Coverage Matrix Reconciliation check plan-vs-actual *between slices*, and only fire when a PRD exists. This dimension checks scope drift *inside a single diff* — drive-by reformatting, speculative additions, adjacent fixes that weren't asked for — and runs whether or not the work went through `/prd-to-issues`.

**Stated task source.** The "stated task" is, in priority order: the slice issue body, the PRD issue body, the bug issue or QA report, or — for one-off branches — the commit messages and branch name. If no stated task can be reconstructed, note that and skip the dimension; do not synthesize one.

**Violation patterns:**
- **Drive-by reformatting** — quote-style swaps, whitespace rewrites, brace-style changes in files the task didn't require touching
- **Speculative additions** — type hints, docstrings, new abstractions, or parameter additions that the task didn't ask for and no test demands
- **Adjacent fix-while-here** — patching a different bug or removing unrelated dead code in the same diff (file separately, even if the adjacent fix is correct)
- **Style drift** — applying a personal style preference (preferred quote, preferred test framework idiom, preferred import order) to existing code the task didn't require touching
- **Refactor-and-feature interleave** — Beck's "shame, shame": a behavior change and a structural cleanup mixed into the same diff, so no part of it can be taken as pure movement and every line has to be checked for behavior; where the repo preserves individual commits on base, the same mix inside one commit also leaves a future bisect unable to attribute regressions

**Verification procedure — cited hunks, not yes/no.** A finding under this dimension must cite the file path and the hunk's starting line. *"Looks scope-creepy"* is not a finding; *"`utils/format.ts:42–58` adds type hints and renames `result` to `formatted` — neither is mentioned in the task statement"* is. If the dimension produces zero findings on a non-trivial diff, that is a real outcome — do not invent findings to fill the section, and do not rubber-stamp it (Meadows policy resistance: required sections that go unused get filled with filler; the cited-hunk requirement is the mitigation).

**Out of scope:** Whether the diff is architecturally good (that's Deep Modules). Whether the scope of the *task itself* was right (that's `/shape` and `/write-a-prd`). Whether unmapped commitments exist between slices (that's Coverage Matrix Reconciliation).

**Review-cadence note.** This dimension was added without a triggering incident, on principle grounds (Beck, Hunt & Thomas). If after a reasonable sample of PRs it produces zero or one finding per PR on average, it is policy-resistant filler and should be removed rather than left as ceremony.

---

## 11. Review-friendly Size

**Runs in:** sub-agent A.

**Principle:** Code review effectiveness is bounded by reviewer engagement, and the variable with the strongest empirical support across independent research streams is diff size. Cohen et al.'s 2,500-review Cisco dataset shows defect detection drops sharply past 100–300 LOC per session and a 60-minute ceiling; Tacke documents engagement degradation past ~500 lines or ~20 files; Rigby's 13-project study (Microsoft, AMD, Android, Chrome OS, Apache, Linux) found medians of 11–78 LOC. Three independent streams converging on one variable.

**Applies to every diff regardless of PRD status.** Tracer-bullet slices (the first slice in a PRD's decomposition that intentionally cuts wide to prove end-to-end architecture) are exempt — the signal does not fire on them. Identify the tracer from the slice issue body or its position in the PRD's `Decomposed into:` comment; if ambiguous, assume non-tracer rather than silently exempting.

**Three-band severity (drawn from convergent literature, not invented):**

- **Observation: >300 LOC.** Cohen's upper bound. Above this, defect-detection rate begins to fall; worth naming so the author knows reviewer attention is being spent.
- **Suggestion: >500 LOC OR >20 files.** Tacke's engagement threshold. Above either, reviewer focus tends to collapse into momentum approval. Recommend splitting into stacked PRs or scheduling reviewer attention across multiple sittings.
- **Concern: >800 LOC AND multi-domain scope.** The catastrophic-engagement zone where all three sources agree review effectiveness degrades severely. "Multi-domain" means three or more conceptually independent areas in the same diff (e.g., schema + API + UI + migration; or backend handler + frontend component + infra config).

**Distinct from Surgical Scope.** Surgical Scope asks whether each hunk traces to the task — its remedy is *trim*. This dimension asks whether the diff is reviewable in one session — its remedy is *split into stacked PRs* or *chunk reviewer attention across multiple sittings*. A diff can be tightly scoped (no Surgical Scope finding) and still oversize (this one fires); a diff can be small but scope-creepy (Surgical Scope fires, this one silent). Both can fire on the same diff for different reasons.

**Verification procedure — cited counts, not impressions:**

1. Read the diff stat from Phase 1 — `git diff "$BASE_REF...HEAD" --stat` in author-mode, or the file count and additions/deletions from `gh pr view --json` / `gh pr diff` in reviewer-mode. Cite the actual numbers in the finding.
2. Compare line count and file count against the bands above. Use additions + deletions, not net change — a 600-add / 400-delete diff is a 1,000-line review burden, not a 200-line one.
3. If the Concern band may fire, enumerate the conceptual areas touched (e.g., "schema, API handler, React component, migration script") and confirm three or more independent areas before classifying as Concern. Two-domain >800 LOC diffs land at Suggestion, not Concern.
4. If the slice is the tracer (per the issue body or PRD decomposition order), suppress the finding regardless of band; note in the findings output that the dimension was suppressed under the tracer exemption so the suppression is visible rather than silent.

**Out of scope:** Whether the *task* was right-sized (that's `/shape` and `/write-a-prd`). Whether each hunk traces to the task (that's Surgical Scope). Whether the slice was decomposed correctly upstream (that's `/prd-to-issues` Step 6, which carries the mirror size question at planning time). Defect-density metrics or per-reviewer pace tracking — Cohen explicitly warns against weaponizing review metrics for performance evaluation.

**Review-cadence note.** Added on convergent empirical grounds (Cohen 2006, Tacke 2024, Rigby 2013), not from a triggering incident. Same falsification rule as Surgical Scope: if after a reasonable sample of PRs the signal fires <10% of the time on diffs that had no other reported review issue, it is policy-resistant filler and should be removed rather than left as ceremony.

---

## 12. Readable structure

**Runs in:** sub-agent A.

**Principle:** A reader who opens a file should meet one job and the point of the file before its details, and a reader at a call site should be able to tell what the call does without opening the function. Martin's Stepdown Rule (*Clean Code* ch. 3 "Functions") and newspaper order (ch. 5 "Formatting") put the highest level first so the reader can stop once they have enough detail; the same ch. 3 treats every extra positional argument as a reason to go and check the signature, and Fowler's Introduce Parameter Object (*Refactoring*, 2nd ed., ch. 6) is the remedy. Ousterhout (*A Philosophy of Software Design* ch. 9) supplies the test for when two pieces of code are separate jobs and when they belong together. Three more of Martin's rules cover what a call site hides from its reader: a flag argument (ch. 17 "Smells and Heuristics", F3 and G15), a name that does not own up to a write (ch. 3, "Side effects are lies"; ch. 17, N7 and G20), and a required call order nothing enforces (ch. 17, G31). Inside a function, a decision over one value reads best as one flat lookup: Fowler's Replace Nested Conditional with Guard Clauses (*Refactoring*, 2nd ed., ch. 10) and Beck's Guard Clause (*Implementation Patterns*) put each guard where it covers every line below it.

**The thresholds, the exceptions, and the scope limits are stated once**, in [references/readable-structure.md](references/readable-structure.md). Read it before raising a finding here. This section names the patterns and does not restate that file.

**Applies to added lines only.** The subject of every finding is code this diff adds. Existing code laid out another way is never a finding, and a diff that only edits existing code produces none.

**The repo's own conventions win, and one file is not a convention.** Before raising a finding, read the `Conventions` lines of the repo profile in the brief, read the host repo's CLAUDE.md or AGENTS.md and its lint and formatter configuration at their source, and read enough of the established code to see how the repo lays its files out: the files beside the one in question, in the same language. Where a written convention or a layout the established code shows across the repo settles the question, raise nothing. The layout of the one file the new code lands in settles nothing by itself. The reference's Scope section is the rule for both.

**Violation patterns:**
- **A second job in one file.** The diff adds code whose job is unrelated to the job of the file it lands in, as the reference defines unrelated. A helper that only the file's job uses is not a second job.
- **Details before the point.** New code puts helpers, or detail constants and types, above the exported function or component they serve, in a language that leaves the order free. It fires on a file the diff creates, and on new code in an existing file whose own order is not the repo's. It does not fire where the new code follows an order the rest of the repo shares. The order is the finding. How a function is declared is never one by itself.
- **A long positional parameter list.** A function the diff adds has a parameter list over the reference's threshold and falls under none of its exceptions.
- **A flag argument.** A function the diff adds takes a boolean, or another selector value, whose job is to pick which behavior runs, and falls under none of the reference's exceptions.
- **A name that hides a write.** A function the diff adds has a name that reads as a question or a lookup, and its body writes somewhere the reference counts as a side effect. A name that says it writes is not a finding.
- **A hidden call order.** The diff adds steps that work in one order only, and nothing in their signatures carries that order. Steps that pass each result to the next are not a finding, and neither is an order the reference leaves to the framework or the language.
- **A nested or flattened decision.** A function the diff adds puts a lookup inside a lookup, or a compound condition in a case, or spreads a decision over one value across a run of early returns, and falls under none of the reference's exceptions.

**Severity: Suggestion, never Concern.** The code works either way, and each default has exceptions a reviewer can misjudge. A pattern that fires stays a Suggestion however many times it fires in one diff.

**Verification procedure — cited lines, not impressions.** A finding cites the file and the line of the added code: the first line of the second job, the first helper above the exported function, the signature. It names the remedy the reference gives (its own file, the order, the object). Zero findings on a diff that adds code is a real outcome; do not invent one to fill the section.

**Out of scope:** Whether a module is deep or shallow (that's Deep Modules). Whether a hunk belongs in the diff at all, including a reorder or conversion of existing code (that's Surgical Scope). Anything a formatter or linter in the repo already decides.

**Review-cadence note.** Added on principle grounds (Martin, Fowler, Beck, Ousterhout, Boswell & Foucher), not from a triggering incident. If after a reasonable sample of PRs its findings are routinely declined rather than taken, it is policy-resistant filler and should be removed rather than left as ceremony.

---

## Severity Classification

- **Observation:** A pattern worth noting but no principle is violated. The reviewer noticed something the developer should be aware of. Example: "The auth module now exports 7 functions — not a violation, but approaching the threshold where consolidation might help."

- **Suggestion:** A principle is partially stressed. Improvement is possible but the current code is defensible. Example: "Two test names describe implementation details ('calls API twice') — renaming to behavior descriptions would improve readability."

- **Concern:** A clear principle violation with specific evidence from the diff. Cite the principle, show the code, explain why it matters. Example: "The `formatResponse` function in `utils/format.ts` is a pass-through that forwards its arguments to `buildResponse` with no transformation — this is a shallow wrapper (Deep Modules)."

**There is no tier above Concern.** A finding that should stop a merge stays a Concern and names that action inside its text.

**A cap by kind of text, under every dimension.** A finding whose subject is a kind of text listed in [references/restated-claims.md](references/restated-claims.md) § *What is not a prose contract* is at most a Suggestion, whichever dimension raised it.

**A comment is never the remedy.** A finding must not propose adding or expanding a code comment as its fix, under any dimension. Nothing acts on a comment (the same section), so a finding whose only remedy is one has named no fix: either the code can change so the reader no longer needs telling, or what they needed telling belongs in the PR body, or the finding is an Observation. The rule exists because a review offered "document the boundary in a comment" as a remedy equal to fixing a production defect, and authors learned to pre-empt review by arguing their case in comments (chrislacey89/skills#357). The reviewer names the code-shaped fix or the PR-body destination; the author decides between them.
