# Visual Recap — Canonical Design Skeleton

The fixed token system and per-block markup that Skill Kit's visual review surfaces copy
from. It is the **canonical skeleton** referenced by `visual-rendering-core.md` §3 and §6,
shared by `/visual-recap` and the `/walk-commits` per-commit callouts. §3–§9 are the blocks
that render a change which already exists (§1, §2, and §10 are the token core, the shell, and
the interactions they all share); §11, §13, and §18 are the forward-looking blocks, which render
what does not exist yet. §11 is used by any skill that emits an N-way fork of options.

**There is no `/visual-plan` skill, and none is coming.** An earlier draft of this header named
one as future work; chrislacey89/skills#317 ruled against it and withdrew the promise rather than leave it
resolving to nothing. Forward-looking blocks live in this file and `/visual-recap` renders
them.

**The document has two parts, and they are two rendering modes, not two layouts of one thing.**
Everything numbered §1–§19 is **Part I — the scroll recap**: a single scrolling column for a
reviewer *auditing* a change. **Part II — the walkthrough deck** (§D1–§D9, at the end of this
file) is a paged, one-idea-per-screen shell for a reviewer being *argued through* a change with a
causal arc. Both share the §1 token core, the Grounding Rule, secret-redaction, the reading
budget, and the transient-artifact rule; they differ in shell and reading order only. The
selection rule is one line and lives in §D1: **is there one story the screens advance, or is
the reader still learning the domain? deck. Is the reviewer auditing parallel hunks? scroll.**

> **This is a reference you inline, not a library you ship.** Exactly like the
> `recap-feedback v1` serializer in `visual-rendering-core.md` §4: copy the token core and
> the block markup below into your single self-contained `.html` file, then fill only the
> grounded data (paths, line numbers, hunk text — per the Grounding Rule) and the prose
> (notes, intent summaries, flags). There is no npm package, no build step, no import, and
> no runtime call. The output stays one hand-authored file that reads identically offline.
> **Deviate where the change genuinely needs it** — a diagram-heavy recap may drop the
> before/after block, a one-hunk change may skip the file-tree — but start from this shape
> so two recaps of similar changes come out recognizably the same, and a reviewer reads the
> diff instead of re-learning the layout each run (Refactoring UI: *systematize choices*;
> Norman: *knowledge in the world, not in the head*).

The values below are the proven reference (the "Visual Recap v2" surface): a deep
blue-ink canvas in dark, a single electric-violet accent, monospace-forward dense layout, a fixed
272px rail beside a full-width scrolling column running overview → files → contracts
(when schema/API surfaces changed) → diagram → wireframes (when rendered UI changed) →
annotated changes → before/after → review. Every semantic color is tuned for WCAG AA
contrast against its surface in **both** themes — how the two themes switch is stated once, in the §1 token block — with **one documented exception.** Three syntax tokens sit below
the 4.5:1 body-text bar: `--sx-s`, `--sx-n`, and `--sx-c` in light, and `--sx-c` again in
dark. They stay legible against every surface, but do not claim AA for them and do not put
anything a reviewer must not miss in one. That exception list is exact and pinned by a
contract test, so recoloring a token means editing this sentence — not quietly widening the
claim back to "every."

---

## 1. The token core (copy verbatim)

Paste this `<style>` block into `<head>`. It is the load-bearing layer — named CSS variables,
no CDN, no web fonts (two native system stacks so the surface works fully offline). It themes
in three states: light on `:root`; dark under `@media (prefers-color-scheme: dark)`, guarded by
`:root:not([data-theme="light"])`; and dark again under `:root[data-theme="dark"]`. With no
attribute the page follows the viewer's system theme, which is what a host that sets no
attribute needs, and the theme toggle (§10) pins either one by writing `data-theme` on
`<html>`. Put the attribute nowhere else: `:root` never matches a `<div>`. The local file and
a hosted page come from this one block, unedited. These variable names are the canonical set; do not rename them per run —
and specifically **do not adopt the visual language of the app under review** (its palette,
fonts, or chrome). A review instrument stays visually independent of its subject: the pull to
theme the recap in a well-designed app's own aesthetic is strongest exactly where it does most
harm, because it both destroys run-to-run constancy and sprays the subject's accent onto recap
chrome that carries no diff meaning (Tufte: decoration exceeding the data). A palette the
*reader* brings is a different thing, allowed under checks (*A reader palette*, at the end of
this section).

```html
<style>
  :root{
    --sans:-apple-system,BlinkMacSystemFont,"Segoe UI",system-ui,sans-serif;
    --mono:ui-monospace,SFMono-Regular,"SF Mono",Menlo,Consolas,"Liberation Mono",monospace;
    /* spacing — base-16, non-linear (Refactoring UI scale) */
    --s1:4px;--s2:8px;--s3:12px;--s4:16px;--s5:24px;--s6:32px;--s7:48px;--s8:72px;
    /* radii */
    --r1:5px;--r2:8px;--r3:14px;
    /* reading measure for prose: callouts, note-pairs, ledes, notes */
    --measure:74ch;
    /* light — used unless the system is dark or the page pins dark */
    --bg:hsl(225 30% 99%);
    --bg-subtle:hsl(225 28% 97%);
    --bg-inset:hsl(225 24% 95%);
    --bg-elev:hsl(0 0% 100%);
    --fg:hsl(225 32% 12%);
    --fg-muted:hsl(222 13% 42%);
    --fg-faint:hsl(222 12% 62%);
    --border:hsl(225 20% 90%);
    --border-strong:hsl(225 16% 82%);
    --accent:hsl(255 78% 58%);
    --accent-dim:hsla(255 78% 58% / 0.12);
    --accent-glow:hsla(255 78% 58% / 0.45);
    --add:hsl(150 68% 32%);
    --add-bg:hsl(150 58% 95.5%);
    --del:hsl(356 66% 47%);
    --del-bg:hsl(356 84% 97%);
    --risk:hsl(32 90% 42%);
    --mark-bg:hsla(255 78% 58% / 0.10);
    /* file change-type flags — five calm, distinct hues (--flag-fw below is not one of them) */
    --flag-new:hsl(212 78% 50%);
    --flag-moved:hsl(265 60% 58%);
    --flag-load:hsl(28 84% 46%);
    --flag-mech:hsl(220 9% 50%);
    --flag-risky:hsl(356 66% 52%);
    /* the opt-in sixth callout kind (§6) — labels a line, never a file */
    --flag-fw:hsl(188 74% 34%);
    /* where the item is in a trace (the hop list, §18) — identity only, carries no status */
    --party-a:hsl(335 66% 50%);
    --party-b:hsl(85 60% 36%);
    --party-c:hsl(178 80% 30%);
    --party-d:hsl(292 50% 46%);
    --party-e:hsl(222 12% 46%);
    /* syntax tokens — language-agnostic roles (mapping table below the block),
       tuned to never clash with add/del */
    --sx-k:hsl(265 60% 52%);  /* keyword / command */
    --sx-f:hsl(212 74% 44%);  /* callable / subcommand */
    --sx-v:hsl(310 58% 42%);  /* variable / interpolation */
    --sx-s:hsl(160 60% 34%);  /* string */
    --sx-n:hsl(28 80% 44%);   /* literal / flag */
    --sx-c:hsl(222 12% 56%);  /* comment */
    --shadow:0 1px 2px hsla(225 40% 20% / 0.04),0 8px 24px -12px hsla(225 40% 20% / 0.12);
  }
  /* dark — the same values twice: once for a viewer whose system is dark (unless the page
     pins light), once for a page that pins dark. Change both copies together. */
  @media (prefers-color-scheme: dark){
    :root:not([data-theme="light"]){
      --bg:hsl(228 24% 6%);
      --bg-subtle:hsl(228 20% 8.5%);
      --bg-inset:hsl(228 18% 12%);
      --bg-elev:hsl(228 19% 10%);
      --fg:hsl(222 24% 92%);
      --fg-muted:hsl(222 12% 58%);
      --fg-faint:hsl(222 10% 40%);
      --border:hsl(228 16% 16%);
      --border-strong:hsl(228 14% 24%);
      --accent:hsl(256 92% 74%);
      --accent-dim:hsla(256 92% 74% / 0.14);
      --accent-glow:hsla(256 92% 74% / 0.5);
      --add:hsl(150 58% 56%);
      --add-bg:hsla(150 66% 46% / 0.12);
      --del:hsl(2 82% 70%);
      --del-bg:hsla(356 76% 60% / 0.12);
      --risk:hsl(38 96% 64%);
      --mark-bg:hsla(256 92% 74% / 0.13);
      --flag-new:hsl(212 90% 68%);
      --flag-moved:hsl(265 80% 76%);
      --flag-load:hsl(32 94% 64%);
      --flag-mech:hsl(220 12% 62%);
      --flag-risky:hsl(2 82% 70%);
      --flag-fw:hsl(186 70% 60%);
      --party-a:hsl(335 82% 72%);
      --party-b:hsl(85 62% 58%);
      --party-c:hsl(176 60% 56%);
      --party-d:hsl(290 70% 76%);
      --party-e:hsl(222 14% 68%);
      --sx-k:hsl(266 86% 80%);
      --sx-f:hsl(212 94% 78%);
      --sx-v:hsl(312 84% 78%);
      --sx-s:hsl(155 64% 64%);
      --sx-n:hsl(35 92% 70%);
      --sx-c:hsl(222 12% 48%);
      --shadow:0 1px 2px hsla(0 0% 0% / 0.3),0 16px 40px -16px hsla(0 0% 0% / 0.6);
    }
  }
  :root[data-theme="dark"]{
    --bg:hsl(228 24% 6%);
    --bg-subtle:hsl(228 20% 8.5%);
    --bg-inset:hsl(228 18% 12%);
    --bg-elev:hsl(228 19% 10%);
    --fg:hsl(222 24% 92%);
    --fg-muted:hsl(222 12% 58%);
    --fg-faint:hsl(222 10% 40%);
    --border:hsl(228 16% 16%);
    --border-strong:hsl(228 14% 24%);
    --accent:hsl(256 92% 74%);
    --accent-dim:hsla(256 92% 74% / 0.14);
    --accent-glow:hsla(256 92% 74% / 0.5);
    --add:hsl(150 58% 56%);
    --add-bg:hsla(150 66% 46% / 0.12);
    --del:hsl(2 82% 70%);
    --del-bg:hsla(356 76% 60% / 0.12);
    --risk:hsl(38 96% 64%);
    --mark-bg:hsla(256 92% 74% / 0.13);
    --flag-new:hsl(212 90% 68%);
    --flag-moved:hsl(265 80% 76%);
    --flag-load:hsl(32 94% 64%);
    --flag-mech:hsl(220 12% 62%);
    --flag-risky:hsl(2 82% 70%);
    --flag-fw:hsl(186 70% 60%);
    --party-a:hsl(335 82% 72%);
    --party-b:hsl(85 62% 58%);
    --party-c:hsl(176 60% 56%);
    --party-d:hsl(290 70% 76%);
    --party-e:hsl(222 14% 68%);
    --sx-k:hsl(266 86% 80%);
    --sx-f:hsl(212 94% 78%);
    --sx-v:hsl(312 84% 78%);
    --sx-s:hsl(155 64% 64%);
    --sx-n:hsl(35 92% 70%);
    --sx-c:hsl(222 12% 48%);
    --shadow:0 1px 2px hsla(0 0% 0% / 0.3),0 16px 40px -16px hsla(0 0% 0% / 0.6);
  }
  *{box-sizing:border-box}
  body{margin:0;background:var(--bg)}
  a{color:inherit}
  ::selection{background:var(--accent-dim)}

  /* A few stateful classes — the one place classes beat inline styles, because the
     active state is toggled by the small script in §10. Everything else stays inline. */
  .vr-callout{border:1px solid var(--border);border-radius:var(--r2);background:var(--bg-elev);max-width:var(--measure)}
  /* Prose keeps a reading measure on a wide viewport: callouts, note-pairs and §12 unit ledes.
     Code, tables and diagrams stay full width. */
  .vr-measure{max-width:var(--measure)}
  .vr-callout.is-active{box-shadow:0 0 0 1px var(--accent),0 18px 40px -16px var(--accent-glow)}
  .vr-line.is-active{background:var(--mark-bg)}
  .vr-marker{display:inline-flex;align-items:center;justify-content:center;border-radius:999px;
    border:none;background:var(--accent);color:#fff;font-weight:700;font-family:var(--sans);cursor:pointer}
  .vr-marker.is-active{box-shadow:0 0 0 3px var(--accent-dim)}

  /* CSS diagram primitive — the DEFAULT diagram (see §5). Pure CSS, no CDN, no parse
     grammar: renders identically offline and fills its frame by construction. A vertical
     spine of node cards joined by connectors; .fc-fan lays out a parallel row of children.
     Reach for embedded Mermaid (below) only for complex graphs this can't express. */
  .fc{display:flex;flex-direction:column;align-items:center;gap:0;width:100%}
  .fc-node{width:100%;max-width:600px;border:1px solid var(--border-strong);border-radius:var(--r2);
    background:var(--bg-subtle);padding:var(--s3) var(--s4);text-align:center}
  .fc-node.is-accent{border-color:var(--accent);background:var(--accent-dim)}
  .fc-node.is-artifact{border-style:dashed;border-color:var(--accent);background:var(--bg-elev)}
  .fc-node.is-muted{background:var(--bg-elev)}
  .fc-step{display:inline-block;font-size:10px;font-weight:700;letter-spacing:.14em;
    text-transform:uppercase;color:var(--accent);margin-bottom:3px}
  .fc-title{font-family:var(--mono);font-size:13px;font-weight:600;color:var(--fg)}
  .fc-sub{font-size:12px;color:var(--fg-muted);margin-top:3px;text-wrap:pretty}
  .fc-conn{display:flex;flex-direction:column;align-items:center;padding:2px 0}
  .fc-conn .fc-line{width:2px;height:16px;background:var(--border-strong)}
  .fc-conn .fc-lbl{font-size:11px;color:var(--fg-muted);margin:4px 0 2px;font-style:italic}
  .fc-conn .fc-tip{font-size:13px;line-height:1;color:var(--accent)}
  .fc-conn.is-dashed .fc-line{background:repeating-linear-gradient(var(--accent) 0 3px,transparent 3px 7px)}
  .fc-fan{display:flex;gap:var(--s3);margin-top:var(--s3);flex-wrap:wrap}
  .fc-fan .fc-node{flex:1 1 150px;max-width:none;padding:var(--s2) var(--s3);text-align:left}
  .fc-fan .fc-title{font-size:12px}

  /* Embedded Mermaid (the §5 OPT-IN, complex graphs only) sizes to its frame, never its
     intrinsic size. The init script in §5 is enhancement-only; this rule keeps an
     already-rendered SVG full-width. */
  .mermaid svg{width:100%;max-width:min(100%,56rem);height:auto;display:block}

  /* A §12 per-unit series decides its before/after layout ONCE, so every pair in it renders
     alike. The series wrapper carries data-layout="split" or "stacked"; §12 says how
     the author picks. The pair row is the block's one horizontal scroller: lines never scroll
     on their own. Both columns are sized as one grid, so stacked frames have equal width.
     Pairs outside a series (§6, §7) keep their own inline automatic wrap. */
  .vr-pair{display:grid;gap:var(--s4);align-items:start;overflow-x:auto}
  .vr-series[data-layout="split"] .vr-pair{grid-template-columns:repeat(2,minmax(max-content,1fr))}
  .vr-series[data-layout="stacked"] .vr-pair{grid-template-columns:minmax(max-content,1fr)}
  @media (max-width:1279px){.vr-series[data-layout="split"] .vr-pair{grid-template-columns:minmax(max-content,1fr)}}
</style>
```

**Syntax tokens name roles, not a language.** These six are the whole vocabulary. Do not
invent a seventh and do not repurpose one whose name does not fit what you are coloring —
that is the run-to-run drift §6's "keep the variable names" rule exists to prevent, and both
failure modes have happened here (chrislacey89/skills#305). The names abbreviate *roles*; the table maps each
role onto the concrete thing it colors, in a C-family language and in shell.

| Token | Role | C-family | Shell |
|---|---|---|---|
| `--sx-k` | keyword | `const`, `await`, `if` | command — `git`, `pnpm` |
| `--sx-f` | callable | function or method name | subcommand — `rev-parse`, `add` |
| `--sx-v` | variable / interpolation | a named binding at its use site | `$BASE_REF`, `${BASE_REF}` |
| `--sx-s` | string | `"…"`, `'…'`, template text | `"…"`, `'…'`, heredoc body |
| `--sx-n` | literal / modifier | number, `true`, `null` | flag — `--porcelain`, `-n` |
| `--sx-c` | comment | `//`, `/* … */` | `# …` |

A language outside the table maps onto the same six roles — a Python `def` is a keyword, a
YAML key is a variable at its binding site. If a construct genuinely has no role here, color
it `--fg` and move on: an unmodeled construct rendered plain is honest, one rendered in a
borrowed color is a wrong answer the reviewer trusts (the Grounding Rule,
`visual-rendering-core.md` §1).

Applied — one shell hunk exercising all six, as it appears inside a diff row:

```html
<code style="font-family:var(--mono);font-size:12.5px;line-height:1.75;white-space:pre;color:var(--fg)"><span style="color:var(--sx-k)">git</span> <span style="color:var(--sx-f)">rev-parse</span> <span style="color:var(--sx-n)">--abbrev-ref</span> <span style="color:var(--sx-v)">$BASE_REF</span>   <span style="color:var(--sx-c)"># the ref, not the branch name (#298)</span>
<span style="color:var(--sx-k)">echo</span> <span style="color:var(--sx-s)">"base is <span style="color:var(--sx-v)">$BASE_REF</span>"</span></code>
```

**Type scale** (set inline where used; built with weight + tracking, not size inflation):
display 30px/600/−0.02em · stat 22px/680 tabular · title 15px/650 · body 14–16px/1.5–1.6 ·
overline 11px/600 uppercase 0.16em · meta (mono) 11px · code (split) 12.5px/1.75 · code
(before/after) 13px/1.9.

**A reader palette: the reader's colors, never the subject's.** The ban above is on the
*subject's* look, because the subject's palette says something about the change it is
reviewing and it is the wrong thing. A reader's own palette, such as their editor theme, says
nothing about the subject, and on a long review it is easier to read. Render one only when the
reader supplies it: they asked, or their standing instructions name it. Keep the canonical
block above verbatim and paste the reader palette **after** it, as an override block, under
three checks:

1. **Canonical names only.** It sets values for names the canonical block defines and adds
   none. Syntax colors map onto the six `--sx-*` roles by the table above, never a seventh.
2. **The same three-state shape.** A dark palette goes in both dark copies, identical; a light
   one goes on `:root`. A palette for one theme leaves the other theme canonical.
3. **The two-theme contrast check.** In each theme the palette touches, every text color left
   on screen (`--fg`, `--fg-muted`, `--add`, `--del`, `--risk`, every `--flag-*` and `--sx-*`)
   reaches 4.5:1 against every surface (`--bg`, `--bg-subtle`, `--bg-inset`, `--bg-elev`, and
   the `--add-bg` / `--del-bg` washes over `--bg`), except the tokens the exception list at the
   top of this file names. Measure the canonical tokens the palette leaves alone too: a new
   `--bg` moves their contrast.

The token-core check (`visual-rendering-core.md` §6) then reads a reader palette for its names
and its contrast instead of its values. The example is an editor theme's dark-blue variant; its
lowest ratio is `--flag-mech` at 4.76:1 on `--bg-inset`, and `--sx-c` sits under the dark
exception.

```html
<style>
  /* reader palette (§1, A reader palette): canonical names only, after the canonical block */
  @media (prefers-color-scheme: dark){
    :root:not([data-theme="light"]){
      --bg:hsl(210 47% 12%);
      --bg-subtle:hsl(210 44% 14%);
      --bg-inset:hsl(210 40% 19%);
      --bg-elev:hsl(210 42% 16%);
      --fg:hsl(210 49% 82%);
      --fg-muted:hsl(210 24% 66%);
      --sx-k:hsl(198 100% 50%);
      --sx-f:hsl(180 100% 43%);
      --sx-v:hsl(40 100% 79%);
      --sx-s:hsl(96 66% 70%);
      --sx-n:hsl(24 100% 75%);
      --sx-c:hsl(200 13% 45%);
    }
  }
  :root[data-theme="dark"]{
    --bg:hsl(210 47% 12%);
    --bg-subtle:hsl(210 44% 14%);
    --bg-inset:hsl(210 40% 19%);
    --bg-elev:hsl(210 42% 16%);
    --fg:hsl(210 49% 82%);
    --fg-muted:hsl(210 24% 66%);
    --sx-k:hsl(198 100% 50%);
    --sx-f:hsl(180 100% 43%);
    --sx-v:hsl(40 100% 79%);
    --sx-s:hsl(96 66% 70%);
    --sx-n:hsl(24 100% 75%);
    --sx-c:hsl(200 13% 45%);
  }
</style>
```

---

## 2. The shell (rail + scrolling column)

```html
<div id="vr-root" style="min-height:100vh;background:var(--bg);color:var(--fg);font-family:var(--sans);font-size:14px;line-height:1.5;-webkit-font-smoothing:antialiased">
  <div style="display:grid;grid-template-columns:272px minmax(0,1fr);align-items:start">

    <!-- RAIL: brand · change scale · scroll-spy TOC · theme toggle -->
    <aside style="position:sticky;top:0;height:100vh;border-right:1px solid var(--border);padding:var(--s6) var(--s5);display:flex;flex-direction:column;gap:var(--s6);background:var(--bg-subtle);overflow:hidden">
      <div style="display:flex;align-items:center;gap:var(--s2)">
        <span style="display:inline-flex;align-items:center;justify-content:center;width:26px;height:26px;border-radius:7px;background:var(--accent);color:#fff;font-weight:700;font-size:13px">R</span>
        <span style="font-size:15px;font-weight:650;letter-spacing:-0.01em">Visual Recap</span>
      </div>
      <div style="font-family:var(--mono);font-size:11px;color:var(--fg-muted);display:flex;align-items:center;gap:6px">
        <span style="width:6px;height:6px;border-radius:99px;background:var(--add)"></span>BRANCH_NAME
      </div>
      <!-- change scale (grounded: git diff --stat) -->
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:var(--s3) var(--s4)">
        <div><div style="font-size:22px;font-weight:680;letter-spacing:-0.02em;font-variant-numeric:tabular-nums">N</div><div style="font-size:11px;color:var(--fg-muted)">files changed</div></div>
        <div><div style="font-size:22px;font-weight:680;letter-spacing:-0.02em;font-variant-numeric:tabular-nums">N</div><div style="font-size:11px;color:var(--fg-muted)">commits</div></div>
        <div><div style="font-family:var(--mono);font-size:15px;font-weight:600;font-variant-numeric:tabular-nums"><span style="color:var(--add)">+N</span> <span style="color:var(--del)">−N</span></div><div style="font-size:11px;color:var(--fg-muted)">net diff</div></div>
        <div><div style="font-size:15px;font-weight:600;display:flex;align-items:center;gap:5px"><span aria-hidden="true">🔒</span>N</div><div style="font-size:11px;color:var(--fg-muted)">secrets masked</div></div>
      </div>
      <!-- scroll-spy TOC: brighten the in-view section's label + accent spine -->
      <nav style="display:flex;flex-direction:column;margin-top:auto">
        <div style="font-size:10px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s2)">Contents</div>
        <a href="#sec-overview" style="display:flex;align-items:center;gap:11px;padding:7px 0;text-decoration:none;font-size:13px;font-weight:500;color:var(--fg-muted)"><span style="width:2px;height:15px;background:var(--accent);border-radius:2px"></span><span style="font-family:var(--mono);font-size:11px;width:14px">01</span>Overview</a>
        <!-- …then one entry per rendered section (sitting plan, seam, decision trail, files, contracts, diagram, wireframes, changes, compare, review), numbered in render order — same shape -->
      </nav>
      <!-- with a sitting plan (§17), its per-sitting progress indicator goes here -->
      <div style="display:flex;align-items:center;justify-content:flex-end;padding-top:var(--s4);border-top:1px solid var(--border)">
        <button onclick="toggleTheme()" style="display:inline-flex;align-items:center;gap:7px;padding:5px 11px;border:1px solid var(--border-strong);border-radius:999px;background:var(--bg-elev);color:var(--fg);font-family:var(--sans);font-size:12px;font-weight:550;cursor:pointer">◐ Theme</button>
      </div>
    </aside>

    <!-- MAIN: one scrolling column, full width — no max-width; title and lede keep their own reading measure -->
    <main style="min-width:0;padding:var(--s8) var(--s7)">
      <!-- the blocks of §3–§9, §12, §15's decision trail, §16's seam, and §17's sitting plan drop in here (render only what the change needs), each separated by margin-top:var(--s8) -->
    </main>
  </div>
</div>
```

Each `<section>` carries `style="scroll-margin-top:var(--s7)"` and is separated from the
previous by `margin-top:var(--s8)`. An **overline label** heads each section:

```html
<div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">04</span> &nbsp;Annotated changes</div>
```

---

## 3. Block: overview

Read-intent-first header — the one-line thesis, the 1–3 sentence "what this change is," and
a magnitude bar (segment width = change size, color = flag). The bar's widths are grounded
in `git diff --stat`.

```html
<section id="sec-overview" style="scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--accent);margin-bottom:var(--s4)">Pull request recap</div>
  <h1 style="margin:0;font-size:30px;line-height:1.28;font-weight:600;letter-spacing:-0.02em;max-width:22ch;text-wrap:balance">ONE-LINE THESIS, with the key noun in <span style="color:var(--accent)">accent</span>.</h1>
  <p style="margin:var(--s5) 0 0;font-size:16px;line-height:1.6;color:var(--fg-muted);max-width:64ch;text-wrap:pretty">1–3 sentences of intent — what this change is and why.</p>
  <div style="margin-top:var(--s6)">
    <div style="display:flex;height:9px;gap:3px;border-radius:99px;overflow:hidden">
      <span title="path · load-bearing" style="width:26%;background:var(--flag-load);border-radius:99px"></span>
      <span title="path · new"          style="width:36%;background:var(--flag-new);border-radius:99px"></span>
      <span title="path · risky"        style="width:8%;background:var(--flag-risky);border-radius:99px"></span>
      <span title="path · moved"        style="width:3%;background:var(--flag-moved);border-radius:99px"></span>
      <span title="path · mechanical"   style="width:27%;background:var(--flag-mech);border-radius:99px"></span>
    </div>
    <div style="margin-top:var(--s2);font-size:12px;color:var(--fg-faint)">N lines touched across N files · segment width = change magnitude, color = type</div>
  </div>
</section>
```

---

## 4. Block: file-tree + change-flags

The topology — one row per file: flag · path (mono) · magnitude bar · ±counts. Each row
links to its hunk in §6. The five flag hues are fixed: `new` `moved` `load-bearing`
`mechanical` `risky`. The opt-in sixth callout kind, `framework` (`--flag-fw`, §6), never
appears here, because it labels a line rather than a file.

```html
<section id="sec-files" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">02</span> &nbsp;Changed files</div>
  <div style="display:flex;flex-direction:column;gap:6px">

    <!-- one row per file — flag color set by --flag-* var -->
    <a href="#sec-changes" style="display:grid;grid-template-columns:120px 1fr 120px auto;align-items:center;gap:var(--s4);padding:13px var(--s4);border:1px solid var(--border);border-radius:var(--r2);background:var(--bg-elev);text-decoration:none">
      <span style="justify-self:start;border:1px solid var(--flag-load);color:var(--flag-load);background:color-mix(in srgb,var(--flag-load) 12%,transparent);border-radius:999px;padding:2px 10px;font-size:11px;font-weight:600;white-space:nowrap">load-bearing</span>
      <span style="font-family:var(--mono);font-size:13px;color:var(--fg)">src/auth/session.ts</span>
      <span style="justify-self:end;display:flex;width:54px;height:6px;border-radius:99px;overflow:hidden;gap:2px"><span style="flex:48;background:var(--add)"></span><span style="flex:22;background:var(--del)"></span></span>
      <span style="font-family:var(--mono);font-size:12px;font-variant-numeric:tabular-nums;justify-self:end"><span style="color:var(--add)">+48</span> <span style="color:var(--del)">−22</span></span>
    </a>

    <!-- a moved file shows the rename inline -->
    <a href="#sec-changes" style="display:grid;grid-template-columns:120px 1fr 120px auto;align-items:center;gap:var(--s4);padding:13px var(--s4);border:1px solid var(--border);border-radius:var(--r2);background:var(--bg-elev);text-decoration:none">
      <span style="justify-self:start;border:1px solid var(--flag-moved);color:var(--flag-moved);background:color-mix(in srgb,var(--flag-moved) 12%,transparent);border-radius:999px;padding:2px 10px;font-size:11px;font-weight:600;white-space:nowrap">moved</span>
      <span style="font-family:var(--mono);font-size:13px;color:var(--fg-muted)"><span style="text-decoration:line-through;opacity:.6">authGuard.ts</span> → <span style="color:var(--fg)">middleware/authGuard.ts</span></span>
      <span style="justify-self:end;display:flex;width:54px;height:6px;border-radius:99px;overflow:hidden;gap:2px"><span style="flex:4;background:var(--add)"></span><span style="flex:4;background:var(--del)"></span></span>
      <span style="font-family:var(--mono);font-size:12px;font-variant-numeric:tabular-nums;justify-self:end"><span style="color:var(--add)">+4</span> <span style="color:var(--del)">−4</span></span>
    </a>
  </div>
</section>
```

---

## 5. Block: diagram

Two diagram forms, and the split is by what the picture has to say — not by a global
preference for one technology.

**Decision rule (one line):** a **trivial spine** — one straight flow, a short sequence, "step 1
then step 2," no labeled edges, no branches — takes the **CSS primitive** (`.fc-*`, §1).
Anything **multi-stage or behavioral** — labeled edges, fan-outs, guards, failure states, a
before/after pair of graphs, a dense DAG, an ER or class diagram — takes **Mermaid via CDN**.
When the review context is known to be offline (a plane, an air-gapped sandbox, a CI log), take
the CSS primitive regardless and say in the caption that you did.

**This reverses chrislacey89/skills#131, and the fence it reopens is named rather than stepped over.** chrislacey89/skills#128/chrislacey89/skills#129/
chrislacey89/skills#131 made CSS the default because a Mermaid figure with no network degrades to unparsed source
text, and the surface's invariant was "reads identically with the network off." That failure
mode is real and has not gone away. What changed is evidence about the other side of the trade:
the diagrams that carried the most comprehension in the field — a before/after of a mechanism,
with labeled edges, fan-outs, and styled failure and guard nodes — are exactly the ones the CSS
spine cannot express, and the pack was teaching authors away from them. So §6's invariant is
**scoped rather than deleted**: core blocks — prose, panes, diffs, cards, the feedback loop —
must still read identically offline; a **diagram figure** may degrade, and must say so on its
own face. chrislacey89/skills#129's render-confirm gate is retained unchanged (core §7).

**Every Mermaid figure carries a visible degrade note, except where `visual-rendering-core.md` §6 says otherwise.** Not once in a footer — beside the
figure, where a reader who jumped straight to it will see it:

```html
<div class="mmd-note" style="font-size:11px;color:var(--fg-faint);margin-top:var(--s2)">
  Best rendered with an active internet connection — this figure loads Mermaid from a CDN and
  shows its source text offline. The rest of this file reads identically either way.
</div>
```

**Neither half of this contradicts chrislacey89/skills#83.** chrislacey89/skills#83 chose Mermaid for **GitHub-bound markdown**
(issues, PR bodies), which GitHub renders natively with no CDN at all; that decision stands and
is untouched. The boundary that changed is only inside self-contained HTML, and it is now drawn
by *what the graph needs* rather than by *how it is delivered*.

### Trivial spines — the CSS diagram primitive

A spine of `.fc-node`s separated by `.fc-conn` connectors (add `.fc-lbl` for an edge label,
`.is-dashed` for a derived/handoff edge). Nest a `.fc-fan` inside a node for a parallel row of
children. Node variants: `.is-accent` (the focal step), `.is-artifact` (a file/handoff,
dashed), `.is-muted` (context).

```html
<section id="sec-diagram" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">03</span> &nbsp;Diagram</div>
  <figure style="margin:0">
    <div style="border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);box-shadow:var(--shadow);padding:var(--s8) var(--s6);overflow:auto">
      <div class="fc">
        <div class="fc-node is-muted"><div class="fc-title">session.ts</div></div>
        <div class="fc-conn"><div class="fc-line"></div><div class="fc-lbl">reads token</div><div class="fc-tip">▼</div></div>
        <div class="fc-node is-accent">
          <span class="fc-step">step</span>
          <div class="fc-title">tokenStore.get()</div>
          <div class="fc-sub">Resolves the session token; fans out to its sources.</div>
          <div class="fc-fan">
            <div class="fc-node is-muted"><div class="fc-title">cookie</div></div>
            <div class="fc-node is-muted"><div class="fc-title">header</div></div>
          </div>
        </div>
        <div class="fc-conn is-dashed"><div class="fc-line"></div><div class="fc-lbl">validated</div><div class="fc-tip">▼</div></div>
        <div class="fc-node"><div class="fc-title">middleware/authGuard</div></div>
      </div>
    </div>
    <figcaption style="margin-top:var(--s3);font-size:12px;color:var(--fg-muted)">Fig 1 · one-line caption.</figcaption>
  </figure>
</section>
```

The container is a **full-width block** (not flex-centered); the spine centers itself and each
node stretches to `max-width`. No script, no CDN, no render-confirm step, and no degrade note to
write — it is correct the moment it is written, which is why it stays the answer whenever the
picture is simple enough to be drawn this way and the required answer when the review context is
known to be offline.

### Multi-stage and behavioral graphs — embedded Mermaid (the default for this case)

Author the source via `/mermaid` (which verifies its own render, chrislacey89/skills#94) and embed it in the same
full-width frame; the `.mermaid svg` rule from §1 sizes it. The `<pre class="mermaid">` carries
the source, which Mermaid replaces with an SVG when the CDN loads. **Be honest about the offline
state:** with no network the `<pre>` shows source text, not a diagram — a degraded fallback,
*not* an offline-equivalent render, which is why the degrade note above is required rather than
recommended. **Confirm it renders before presenting** (core §7).

```html
<!-- embed inside the same <section>/<figure>/full-width <div> frame the default example shows -->
<pre class="mermaid" style="margin:0;font-family:var(--mono);font-size:12px;color:var(--fg-muted)">
flowchart LR
  A["session.ts"] -->|"reads token"| B["tokenStore.get()"]
  B --> C["middleware/authGuard"]
</pre>
```

**Label-safety (hand-authored Mermaid).** Mermaid's label grammar is unforgiving; a faithful
copy that ignores it ships a parse-error box instead of a diagram. When you write source by
hand:

- **Quote every node and edge label** — `A["text"]`, `A -->|"text"| B`. Quoting neutralizes
  the characters below.
- **Never leave raw `[ ] # ( ) { }` inside an *unquoted* label.** `[`/`]` are read as
  node-shape syntax; a bare `#` begins an HTML entity code (so `#23` breaks — write
  `"slice 23"`); `(` opens a round-node. Quote the label or rephrase.
- **No literal `<br/>` inside an unquoted label** — wrap the label in quotes first.
- **Author it via `/mermaid`** rather than hand-writing source; its render-verification step
  (chrislacey89/skills#94) catches these before the source reaches the artifact.

**Frame-filling render (enhancement-only; CDN per §6).** When the Mermaid CDN is available,
initialize with `flowchart.useMaxWidth:false` and run a post-render pass so the SVG fills the
frame rather than rendering at its intrinsic (tiny) size:

```html
<!-- enhancement-only: omit and the diagram degrades to source text offline (§6) -->
<script type="module">
  import mermaid from 'https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.esm.min.mjs';
  mermaid.initialize({ startOnLoad: true, flowchart: { useMaxWidth: false } });
  addEventListener('load', () => document.querySelectorAll('.mermaid svg').forEach(svg => {
    svg.removeAttribute('width'); svg.removeAttribute('height');   // drop intrinsic sizing;
    svg.style.width = '100%'; svg.style.height = 'auto';           // let §1's rule fill the frame
  }));
</script>
```

**Hosts that render Mermaid natively need no loader.** Some hosts that publish HTML pages
render `<pre class="mermaid">` natively. On such a host, leave out the loader script above:
the same `<pre>` source becomes the diagram with no CDN request. Leave out the degrade note
too, because the note says the figure loads from a CDN, which is no longer true. Do this only
for a host whose own documentation says it renders Mermaid. Everywhere else, including the
local file, keep the loader and the note.

---

## 6. Block: annotated-diff + callouts

A card per hunk: header (flag · path · one-line intent), a BEFORE/AFTER pair (side by side
when both fit, stacked when one does not) with
**identical scale and frame on both sides** (small-multiples constancy), and callout cards
below. Diff lines carry a 2px colored left spine and a 12%-opacity wash; the line-number
gutter is 36px. Added/removed line backgrounds use `--add-bg` / `--del-bg`. Each annotated
line gets a numbered `.vr-marker`; clicking it activates its callout (see §10). Callouts are
**direct labels** anchored at the line, never a separate legend.

Stable ids per `visual-rendering-core.md` §4: callout cards and their markers share a
`data-feedback-id="c-<file-slug>-L<line>"`.

**Excerpt the unit under discussion, and mark what the excerpt skips.** Two rules keep an
excerpt honest about what it leaves out:

- **Scope it to the method, not the file.** For a new file, or a hunk inside a long function,
  excerpt the function or method the callouts discuss, from its signature to its closing line.
  The rest of the file is in the file tree with its ±count (§4); reproducing it spends the
  reading budget (`visual-rendering-core.md` §5) on lines nobody annotated.
- **A jump in line numbers gets a gap row.** When one pane holds lines that are not adjacent
  (two hunks, or a hunk and its distant context), put a `.vr-gap` row between them naming the
  skipped range. Without it, 33 followed by 37 reads as two adjacent lines, and the reader
  takes the excerpt for the whole function. Each pane marks its own gaps, so a gap can sit on
  one side only.

**A load-bearing callout names the decision it serves.** When the recap opens with a decision
trail (§15), give the callout card an optional `data-decision="dc-<slug>"` naming the trail
entry it carries out, and say so on the card's meta line as a link back to the entry
(`serves <a href="#trail-dc-<slug>">dc-<slug></a>`). Only the card
carries it, never the marker. The serializer reads it (`visual-rendering-core.md` §4), so a
reader's note on the line comes back tied to the commitment. Leave it off a callout that serves
no listed decision: an unlinked callout is information, not a fault.

```html
<section id="sec-changes" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">04</span> &nbsp;Annotated changes</div>

  <div style="border:1px solid var(--border);border-radius:var(--r3);overflow:hidden;background:var(--bg-elev);box-shadow:var(--shadow)">
    <!-- hunk header -->
    <div style="display:flex;align-items:flex-start;gap:var(--s3);padding:var(--s4);border-bottom:1px solid var(--border)">
      <span style="border:1px solid var(--flag-load);color:var(--flag-load);background:color-mix(in srgb,var(--flag-load) 12%,transparent);border-radius:999px;padding:2px 9px;font-size:10px;font-weight:600;white-space:nowrap;margin-top:1px">load-bearing</span>
      <div>
        <div style="font-family:var(--mono);font-size:12.5px;font-weight:600;color:var(--fg)">src/auth/session.ts</div>
        <div style="font-size:12.5px;color:var(--fg-muted);margin-top:2px;text-wrap:pretty">One-line intent summary (authored prose).</div>
      </div>
    </div>

    <!-- split diff: this row is the block's one horizontal scroller; lines never scroll on their own.
         Sides sit together when both fit and stack when one is too long. The row is one scroller, so a long
         BEFORE line scrolled sideways takes AFTER with it. -->
    <div style="display:flex;flex-wrap:wrap;overflow-x:auto">
      <div style="flex:1 0 max-content;min-width:50%;box-sizing:border-box;border-right:1px solid var(--border)">
        <div style="padding:6px var(--s4);font-size:10px;font-weight:600;letter-spacing:.1em;color:var(--del);border-bottom:1px solid var(--border);background:var(--bg-subtle)">BEFORE</div>
        <div style="padding:var(--s2) 0">
          <!-- a removed line: --del spine + --del-bg wash -->
          <div style="display:grid;grid-template-columns:36px 1fr;border-left:2px solid var(--del);background:var(--del-bg)"><span style="text-align:right;padding:1px var(--s2);font-family:var(--mono);font-size:12px;color:var(--fg-faint);user-select:none">33</span><code style="font-family:var(--mono);font-size:12.5px;line-height:1.75;white-space:pre;padding:1px var(--s3);color:var(--fg)">  <span style="color:var(--sx-k)">if</span> (!currentToken) {</code></div>
          <!-- a gap row: the line numbers jump, so say which lines the excerpt skips -->
          <div class="vr-gap" data-gap="34-36" style="display:grid;grid-template-columns:36px 1fr;border-left:2px solid transparent;background:var(--bg-subtle)"><span style="text-align:right;padding:1px var(--s2);font-family:var(--mono);font-size:12px;color:var(--fg-faint);user-select:none">⋯</span><span style="padding:1px var(--s3);font-family:var(--sans);font-size:11px;font-style:italic;color:var(--fg-muted)">lines 34–36 not shown</span></div>
          <!-- a context line: transparent spine, no wash -->
          <div style="display:grid;grid-template-columns:36px 1fr;border-left:2px solid transparent"><span style="text-align:right;padding:1px var(--s2);font-family:var(--mono);font-size:12px;color:var(--fg-faint);user-select:none">37</span><code style="font-family:var(--mono);font-size:12.5px;line-height:1.75;white-space:pre;padding:1px var(--s3);color:var(--fg)">}</code></div>
        </div>
      </div>
      <div style="flex:1 0 max-content;min-width:50%">
        <div style="padding:6px var(--s4);font-size:10px;font-weight:600;letter-spacing:.1em;color:var(--add);border-bottom:1px solid var(--border);background:var(--bg-subtle)">AFTER</div>
        <div style="padding:var(--s2) 0">
          <!-- an added + annotated line: --add spine + --add-bg, plus a numbered marker.
               The row carries .vr-line + id so the marker can wash it on activation. -->
          <div id="line-c-session-ts-L33" class="vr-line" style="display:grid;grid-template-columns:36px 1fr;border-left:2px solid var(--add);background:var(--add-bg)"><span style="text-align:right;padding:1px var(--s2);font-family:var(--mono);font-size:12px;color:var(--fg-faint);user-select:none">33</span><code style="font-family:var(--mono);font-size:12.5px;line-height:1.75;white-space:pre;padding:1px var(--s3);color:var(--fg)">  <span style="color:var(--sx-k)">const</span> token = <span style="color:var(--sx-k)">await</span> tokenStore.<span style="color:var(--sx-f)">get</span>(req.sessionId)<button class="vr-marker" data-feedback-id="c-session-ts-L33" onclick="setActive('c-session-ts-L33')" style="width:17px;height:17px;margin-left:8px;font-size:10px;vertical-align:middle">1</button></code></div>
          <div id="line-c-session-ts-L34" class="vr-line" style="display:grid;grid-template-columns:36px 1fr;border-left:2px solid var(--add);background:var(--add-bg)"><span style="text-align:right;padding:1px var(--s2);font-family:var(--mono);font-size:12px;color:var(--fg-faint);user-select:none">34</span><code style="font-family:var(--mono);font-size:12.5px;line-height:1.75;white-space:pre;padding:1px var(--s3);color:var(--fg)">  <span style="color:var(--sx-k)">if</span> (!token || token.expiresAt &lt;= Date.<span style="color:var(--sx-f)">now</span>()) <span style="color:var(--sx-k)">return</span> res.<span style="color:var(--sx-f)">sendStatus</span>(<span style="color:var(--sx-n)">401</span>)<button class="vr-marker" data-feedback-id="c-session-ts-L34" onclick="setActive('c-session-ts-L34')" style="width:17px;height:17px;margin-left:8px;font-size:10px;vertical-align:middle">2</button></code></div>
        </div>
      </div>
    </div>

    <!-- callouts (direct labels, anchored below the hunk) -->
    <div style="border-top:1px solid var(--border);padding:var(--s4);display:flex;flex-direction:column;gap:var(--s3);background:var(--bg-subtle)">
      <!-- data-decision and the "serves" link: only when the recap has a decision trail (§15) and this
           callout carries out one of its entries. Drop both otherwise. -->
      <div id="callout-c-session-ts-L33" class="vr-callout" data-feedback-id="c-session-ts-L33" data-feedback-kind="callout" data-decision="dc-server-side-sessions" onclick="setActive('c-session-ts-L33')" style="display:flex;gap:var(--s3);padding:var(--s3) var(--s4);cursor:pointer">
        <span class="vr-marker" style="flex:none;width:20px;height:20px;font-size:11px">1</span>
        <div>
          <div style="font-family:var(--mono);font-size:11px;color:var(--fg-muted);margin-bottom:3px"><span style="color:var(--flag-load)">load-bearing</span> · session.ts:33 · serves <a href="#trail-dc-server-side-sessions" onclick="event.stopPropagation()" style="color:var(--accent)">dc-server-side-sessions</a></div>
          <div style="font-size:13.5px;color:var(--fg);line-height:1.5;text-wrap:pretty">The note — one sentence of authored prose anchored to this exact line.</div>
        </div>
      </div>
      <div id="callout-c-session-ts-L34" class="vr-callout" data-feedback-id="c-session-ts-L34" data-feedback-kind="callout" data-decision="dc-refuse-expired-tokens" onclick="setActive('c-session-ts-L34')" style="display:flex;gap:var(--s3);padding:var(--s3) var(--s4);cursor:pointer">
        <span class="vr-marker" style="flex:none;width:20px;height:20px;font-size:11px">2</span>
        <div>
          <div style="font-family:var(--mono);font-size:11px;color:var(--fg-muted);margin-bottom:3px"><span style="color:var(--flag-load)">load-bearing</span> · session.ts:34 · serves <a href="#trail-dc-refuse-expired-tokens" onclick="event.stopPropagation()" style="color:var(--accent)">dc-refuse-expired-tokens</a></div>
          <div style="font-size:13.5px;color:var(--fg);line-height:1.5;text-wrap:pretty">A second callout on the same hunk: same card, its own line and id.</div>
        </div>
      </div>
    </div>
  </div>
</section>
```

**The typed note-pair.** A callout says what a line *does*. When the change also encodes a
*rule* — the mechanism that broke, and the rule the fix now enforces — render the two as
labeled halves beside each other instead of folding both into one sentence, so the reader
can see which half is the diagnosis and which is the guarantee. Three labels, one token
each: **`bad`** (`--del`) for the mechanism that failed, **`good`** (`--add`) for the rule
the fix encodes, **`warn`** (`--risk`) for a caveat that survives the fix. Pure markup — no
JavaScript and no new block; it nests inside the callout card above and inherits that
callout's `data-feedback-id`, so the serializer needs no new id shape. Render one, two, or
all three halves. A note-pair carrying only a `good` half is usually a callout — write it
as one. **The exception is a §12 `exempt` unit**, whose whole content is the reason a site
was deliberately left alone: there is no `bad` half because nothing broke there, and the
`--add` framing is what distinguishes a documented exception from an oversight. Render
that one as a lone `good` half.

```html
<!-- nests inside the .vr-callout card above, under its note line -->
<div class="vr-measure" style="display:grid;gap:var(--s2);margin-top:var(--s3)">
  <div style="display:grid;grid-template-columns:auto minmax(0,1fr);gap:var(--s3);align-items:baseline;border-left:2px solid var(--del);background:var(--del-bg);padding:var(--s2) var(--s3);border-radius:0 var(--r2) var(--r2) 0">
    <span style="font-size:10px;font-weight:700;letter-spacing:.1em;text-transform:uppercase;color:var(--del)">bad</span>
    <span style="font-size:13px;color:var(--fg);line-height:1.5;text-wrap:pretty">The mechanism that broke — one sentence, in the reader's own words.</span>
  </div>
  <div style="display:grid;grid-template-columns:auto minmax(0,1fr);gap:var(--s3);align-items:baseline;border-left:2px solid var(--add);background:var(--add-bg);padding:var(--s2) var(--s3);border-radius:0 var(--r2) var(--r2) 0">
    <span style="font-size:10px;font-weight:700;letter-spacing:.1em;text-transform:uppercase;color:var(--add)">good</span>
    <span style="font-size:13px;color:var(--fg);line-height:1.5;text-wrap:pretty">The rule this line now encodes — what it makes impossible, not what it adds.</span>
  </div>
  <div style="display:grid;grid-template-columns:auto minmax(0,1fr);gap:var(--s3);align-items:baseline;border-left:2px solid var(--risk);background:color-mix(in srgb,var(--risk) 12%,transparent);padding:var(--s2) var(--s3);border-radius:0 var(--r2) var(--r2) 0">
    <span style="font-size:10px;font-weight:700;letter-spacing:.1em;text-transform:uppercase;color:var(--risk)">warn</span>
    <span style="font-size:13px;color:var(--fg);line-height:1.5;text-wrap:pretty">What the fix does not cover — the caveat that outlives it.</span>
  </div>
</div>
```

### The framework callout (opt-in, for a reader learning the framework)

When to turn the layer on and the rules its callouts follow are `visual-rendering-core.md` §3;
this section is the markup. A `framework` callout is a §6 callout with three
differences: its kind label is `framework` in `--flag-fw`, its note is three labeled lines
(**called by**, **when**, **if it fails**), and it ends with a link to the framework's docs
page. It keeps the callout's `c-<file-slug>-L<line>` id and `data-feedback-kind="callout"`,
and its line marker is the usual numbered `.vr-marker`.

It renders question first (core §3): the three questions, then a
`data-feedback-recall` field for the reader's answer, then the labeled lines and the docs
link inside a closed `<details>`. The order on the page is the order of the attempt, so the
field sits above the reveal. Keep the questions the same three on every framework callout;
the reader learns to answer them, and the author compares like with like.

```html
<div id="callout-c-app-ts-L18" class="vr-callout" data-feedback-id="c-app-ts-L18" data-feedback-kind="callout" onclick="setActive('c-app-ts-L18')" style="display:flex;gap:var(--s3);padding:var(--s3) var(--s4);cursor:pointer">
  <span class="vr-marker" style="flex:none;width:20px;height:20px;font-size:11px">2</span>
  <div style="min-width:0">
    <div style="font-family:var(--mono);font-size:11px;color:var(--fg-muted);margin-bottom:3px"><span style="color:var(--flag-fw)">framework</span> · app.ts:18</div>
    <p style="margin:0;font-size:13.5px;line-height:1.5;color:var(--fg);text-wrap:pretty">No line in this diff calls <code style="font-family:var(--mono)">authGuard</code>. What calls it, and when? What happens if it fails?</p>
    <textarea data-feedback-recall onclick="event.stopPropagation()" placeholder="Your answer, before you open it…" style="width:100%;margin-top:var(--s2);min-height:52px;resize:vertical;padding:var(--s2) var(--s3);border:1px solid var(--border);border-radius:var(--r2);background:var(--bg);color:var(--fg);font-family:var(--sans);font-size:12.5px;outline:none"></textarea>
    <details onclick="event.stopPropagation()" style="margin-top:var(--s2)">
    <summary style="cursor:pointer;font-size:12px;font-weight:600;color:var(--flag-fw)">Show the answer</summary>
    <dl style="display:grid;grid-template-columns:auto minmax(0,1fr);gap:4px var(--s3);margin:0;font-size:13px;line-height:1.5">
      <dt style="font-size:10px;font-weight:700;letter-spacing:.1em;text-transform:uppercase;color:var(--flag-fw);padding-top:3px">called by</dt>
      <dd style="margin:0;color:var(--fg);text-wrap:pretty">Express, for every request whose path is <code style="font-family:var(--mono)">/api</code> or starts with <code style="font-family:var(--mono)">/api/</code> (whole path segments, so <code style="font-family:var(--mono)">/apiary</code> does not match).</dd>
      <dt style="font-size:10px;font-weight:700;letter-spacing:.1em;text-transform:uppercase;color:var(--flag-fw);padding-top:3px">when</dt>
      <dd style="margin:0;color:var(--fg);text-wrap:pretty">Before any route handler under <code style="font-family:var(--mono)">/api</code>, in the order the <code style="font-family:var(--mono)">app.use</code> calls appear.</dd>
      <dt style="font-size:10px;font-weight:700;letter-spacing:.1em;text-transform:uppercase;color:var(--flag-fw);padding-top:3px">if it fails</dt>
      <dd style="margin:0;color:var(--fg);text-wrap:pretty">It calls <code style="font-family:var(--mono)">next(err)</code>, Express skips the remaining handlers, and the error handler sends the response. The route handler never runs. (<a href="https://expressjs.com/en/guide/error-handling.html" style="color:var(--flag-fw)">Express docs: Error handling ↗</a>)</dd>
    </dl>
    <a href="https://expressjs.com/en/guide/using-middleware.html" style="display:inline-block;margin-top:var(--s2);font-size:12px;color:var(--flag-fw)">Express docs: Using middleware ↗</a>
    </details>
  </div>
</div>
```

The `stopPropagation` calls keep typing and opening the answer from toggling the card's
active state. A reader who opens the answer without writing anything sends nothing back,
and that is fine: the field is an invitation, not a gate.

**Cited or asserted.** The docs link is what makes the note cited. With no page to link,
drop the link and put an `asserted` chip after the kind label. It is §11's chip, inlined so
the callout doesn't need §11's stylesheet:
`<span style="border:1px solid var(--risk);color:var(--risk);background:color-mix(in srgb,var(--risk) 12%,transparent);border-radius:999px;padding:1px 7px;font-family:var(--sans);font-size:10px;font-weight:600;margin-left:6px">asserted</span>`.
Never link a page that doesn't describe the mechanism just to fill the slot.

**On a line that already has a change callout** (core §3), the framework note nests inside that
card under its note line, like the typed note-pair above: one bordered half in `--flag-fw`, with
the same questions, recall field, and collapsed answer. The card keeps its own kind label and
id, and the serializer reports the attempt on the card's line.

**What runs before the handler: the lifecycle figure.** When the change puts behavior in
the framework's request lifecycle (middleware, a validation hook, an authorization check,
an injected argument), add one figure showing what runs, in order, before the handler the
diff touched. It is usually a trivial spine, so it takes the §5 CSS primitive. Mark each
stage the diff touched with `.is-accent`, and give every stage that has a framework callout
the callout's number, so the figure and the cards point at each other; a stage the diff touched
with only a change callout gets the accent and no number. A stage the diff did not touch cites the
line that registers it, per `visual-rendering-core.md` §1. The figure answers the
callouts' *when*, so place it after the hunk whose callouts it numbers: read there, it checks
the reader's answers instead of handing them out.

```html
<figure style="margin:0">
  <div style="border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);box-shadow:var(--shadow);padding:var(--s6) var(--s6);overflow:auto">
    <div class="fc">
      <div class="fc-node is-muted"><div class="fc-title">request</div><div class="fc-sub">GET /api/session</div></div>
      <div class="fc-conn"><div class="fc-line"></div><div class="fc-tip">▼</div></div>
      <div class="fc-node is-muted"><div class="fc-title">express.json()</div><div class="fc-sub">app.ts:12 · parses the body · not in this diff</div></div>
      <div class="fc-conn"><div class="fc-line"></div><div class="fc-tip">▼</div></div>
      <div class="fc-node is-accent"><span class="fc-step">callout 2</span><div class="fc-title">authGuard</div><div class="fc-sub">app.ts:18 · next(err) here skips everything below</div></div>
      <div class="fc-conn"><div class="fc-line"></div><div class="fc-tip">▼</div></div>
      <div class="fc-node is-accent"><div class="fc-title">route handler</div><div class="fc-sub">session.ts:33 · the code the diff changed</div></div>
    </div>
  </div>
  <figcaption style="margin-top:var(--s3);font-size:12px;color:var(--fg-muted)">Fig 2 · What Express runs before <code style="font-family:var(--mono)">GET /api/session</code> reaches its handler. Accented stages are in this diff.</figcaption>
</figure>
```

**The framework features table.** It closes the overview (§3) and lists every framework
mechanism the diff relies on, including the repeats that got no callout of their own. One
row per mechanism: where the diff uses it (`file:line`, grounded) and the docs page. A row
whose callout is on screen links to it. There is no "what runs it" column: the table sits
above the callouts and would answer their first question before the reader tries.

```html
<table style="width:100%;border-collapse:collapse;font-size:13px;margin-top:var(--s5)">
  <thead><tr style="text-align:left;color:var(--fg-muted);font-size:11px;letter-spacing:.08em;text-transform:uppercase">
    <th style="padding:var(--s2) var(--s3);border-bottom:1px solid var(--border-strong)">Framework feature</th>
    <th style="padding:var(--s2) var(--s3);border-bottom:1px solid var(--border-strong)">Used at</th>
    <th style="padding:var(--s2) var(--s3);border-bottom:1px solid var(--border-strong)">Docs</th>
  </tr></thead>
  <tbody>
    <tr>
      <td style="padding:var(--s2) var(--s3);border-bottom:1px solid var(--border)">Middleware</td>
      <td style="padding:var(--s2) var(--s3);border-bottom:1px solid var(--border);font-family:var(--mono);font-size:12px"><a href="#callout-c-app-ts-L18">app.ts:18</a>, app.ts:24</td>
      <td style="padding:var(--s2) var(--s3);border-bottom:1px solid var(--border)"><a href="https://expressjs.com/en/guide/using-middleware.html" style="color:var(--flag-fw)">Using middleware ↗</a></td>
    </tr>
  </tbody>
</table>
```

The figure and the table are part of the framework layer, so they appear only when it is on.
Neither is a new block: the figure is a §5 diagram and the table belongs to the §3 overview.

A secret-masked value renders as an inert chip, never the value (per
`visual-rendering-core.md` §2): `<span style="…">••• masked</span>`.

---

## 7. Block: before/after comparison + review

**Before/after — labeled columns are the default.** Two identical frames, side by side when
both fit and stacked when one does not, with
`Before` / `After` as column *headers* above each frame — never a label baked inside the
frame, where it reads as part of the product UI and lands in a random corner. Both frames
share the same scale, padding, and density (small-multiples constancy), so the eye reads the
*difference*, not a layout change — a comparison the toggle defeats by hiding one state.
Columns are the structured-comparison primitive: two states of a config, a schema shape, a
rendered surface (§9), or a short code unit — read in one glance, no interaction required.

**Too wide to halve?** Long code lines or a dense full-width table make columns crush. Outside
a per-unit series the row wraps by itself: the frames sit together while both fit and stack
when one does not, each frame as wide as its own longest line. Inside a series the author
decides once for every pair (§12). **Stack the two frames instead — `Before` above, `After` below, identical frame and scale,
both fully visible.** Stacking costs eye travel; hiding one state costs the comparison
itself, which is why there is no toggle here (Tufte: *"The viewer cannot compare what they
cannot see at the same time. Memory is not vision."*). If even stacked frames are
unreadable, the unit is too big — narrow the excerpt to the lines that actually differ.

**The one switch: a behavior comparison coupled to a trace.** Everything above holds for two
states of code, config, a schema, or a rendered surface: those stay co-visible, always. One
comparison may use a switch instead: a before and after of *behavior*, what happens to the data
over time, drawn as small timelines for one or two real cases, on a page that also draws one
item's path through the change as a hop list (§18, *The hop-list form*). The switch is allowed
only when flipping it also moves that list to the hop where the behavior splits, so the reader
sees the timeline change and the hop that changes it together. A switch that drives a
timeline alone is the toggle this section forbids.

- **It names the step it drives.** `data-drives="<trace id>:<step>"`, the id of the §18 hop list and
  the 1-based step whose card holds both branches. Flipping to either state moves the list there;
  nothing moves on page load. A switch without it, or naming a step that is not there or a card
  that does not hold both branches, is a defect.
- **The markup is both states.** With the script removed, the before and after timelines are
  both on the page, stacked and labeled, and the switch does nothing. The script hides one only
  once it runs.
- **Its timeline values follow §18's value rule**: cited to a fixture at `file:line`, or marked
  `data-example` under an `example values` label.

```html
<div class="bh" data-feedback-id="switch-refund-behavior" data-feedback-kind="switch">
  <button class="bh-switch" type="button" role="switch" aria-checked="true"
          data-drives="hops-refund:2">Showing: after</button>
  <div class="bh-state" data-state-of="before"><b>Before</b> · a canceled refund: sent → 422 → nothing recorded</div>
  <div class="bh-state" data-state-of="after"><b>After</b> · a canceled refund: sent → accepted → recorded</div>
</div>
```

**One comparison or many — the ids carry a slug.** The section id is
`sec-compare-<slug>`, where `<slug>` names the unit being compared (`sec-compare-closeout`,
`sec-compare-session-ts`). A recap that compares two states of one thing renders one of
these; a per-unit series (§12) renders one per unit, in the same frame and the same layout, down
the page. A
singular hardcoded id would make the second case collide with the first.

```html
<section id="sec-compare-<slug>" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">05</span> &nbsp;Compare</div>
  <div style="display:flex;flex-wrap:wrap;gap:var(--s4);align-items:start;overflow-x:auto">
    <div style="flex:1 0 max-content;min-width:calc(50% - var(--s2))">
      <div style="font-size:11px;font-weight:600;letter-spacing:.12em;text-transform:uppercase;color:var(--del);margin-bottom:var(--s2)">Before</div>
      <div style="border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);box-shadow:var(--shadow);padding:var(--s4) 0">
        <div style="display:grid;grid-template-columns:40px 1fr"><span style="text-align:right;padding:1px var(--s3);font-family:var(--mono);font-size:12px;color:var(--fg-faint);user-select:none">1</span><code style="font-family:var(--mono);font-size:13px;line-height:1.9;white-space:pre;padding:1px var(--s4);color:var(--fg)"><span style="color:var(--sx-k)">let</span> currentToken = <span style="color:var(--sx-n)">null</span></code></div>
        <!-- …rest of the BEFORE state, one row per line… -->
      </div>
    </div>
    <div style="flex:1 0 max-content;min-width:calc(50% - var(--s2))">
      <div style="font-size:11px;font-weight:600;letter-spacing:.12em;text-transform:uppercase;color:var(--add);margin-bottom:var(--s2)">After</div>
      <div style="border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);box-shadow:var(--shadow);padding:var(--s4) 0">
        <div style="display:grid;grid-template-columns:40px 1fr"><span style="text-align:right;padding:1px var(--s3);font-family:var(--mono);font-size:12px;color:var(--fg-faint);user-select:none">1</span><code style="font-family:var(--mono);font-size:13px;line-height:1.9;white-space:pre;padding:1px var(--s4);color:var(--fg)"><span style="color:var(--sx-k)">const</span> token = <span style="color:var(--sx-k)">await</span> tokenStore.<span style="color:var(--sx-f)">get</span>(req.sessionId)</code></div>
        <!-- …rest of the AFTER state, identical frame and scale… -->
      </div>
    </div>
  </div>
  <p style="margin:var(--s3) 0 0;font-size:12px;color:var(--fg-faint)">Same frame, same scale on both sides — only the content differs.</p>
</section>
```

**Review** — verdict chips + a notes textarea + the **Copy feedback** button. The serializer
and the layered-clipboard ladder are owned by `visual-rendering-core.md` §4 — wire the
button to that `copyFeedback()` and give annotatable units their stable `data-feedback-id`s;
do not reinvent the format here.

```html
<section id="sec-review" style="margin-top:var(--s8);scroll-margin-top:var(--s7);padding-bottom:var(--s8)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">06</span> &nbsp;Your review</div>
  <div style="border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);box-shadow:var(--shadow);padding:var(--s5)">
    <div style="display:flex;gap:var(--s2);margin-bottom:var(--s4);flex-wrap:wrap">
      <button data-verdict-chip="approve" onclick="setVerdict('approve')" style="display:inline-flex;align-items:center;gap:8px;padding:7px 15px;border-radius:999px;border:none;background:var(--bg-subtle);color:var(--fg);font-family:var(--sans);font-size:13px;font-weight:600;cursor:pointer"><span style="width:9px;height:9px;border-radius:999px;background:var(--add)"></span>approve</button>
      <button data-verdict-chip="needs-change" onclick="setVerdict('needs-change')" style="display:inline-flex;align-items:center;gap:8px;padding:7px 15px;border-radius:999px;border:none;background:var(--bg-subtle);color:var(--fg);font-family:var(--sans);font-size:13px;font-weight:600;cursor:pointer"><span style="width:9px;height:9px;border-radius:999px;background:var(--risk)"></span>needs-change</button>
      <button data-verdict-chip="block" onclick="setVerdict('block')" style="display:inline-flex;align-items:center;gap:8px;padding:7px 15px;border-radius:999px;border:none;background:var(--bg-subtle);color:var(--fg);font-family:var(--sans);font-size:13px;font-weight:600;cursor:pointer"><span style="width:9px;height:9px;border-radius:999px;background:var(--del)"></span>block</button>
    </div>
    <textarea data-feedback-note placeholder="Notes, risks, verdicts…" style="width:100%;min-height:120px;resize:vertical;padding:var(--s4);border:1px solid var(--border-strong);border-radius:var(--r2);background:var(--bg-subtle);color:var(--fg);font-family:var(--mono);font-size:13px;line-height:1.65;outline:none"></textarea>
    <div style="display:flex;align-items:center;gap:var(--s3);margin-top:var(--s4)">
      <button onclick="copyFeedback()" style="display:inline-flex;align-items:center;gap:8px;padding:9px 17px;border:none;border-radius:var(--r2);background:var(--accent);color:#fff;font-family:var(--sans);font-size:13px;font-weight:600;cursor:pointer;box-shadow:0 6px 20px -8px var(--accent-glow)">Copy feedback</button>
      <span style="font-size:12px;color:var(--fg-faint)">Copies verdict + notes as plain text.</span>
    </div>
    <!-- the visible pre-selected fallback textarea from §4 lives here too -->
  </div>
</section>
```

---

## 8. Block: contract cards (data-model + api-endpoint)

When the diff changes a schema or an API surface, the **resulting contract is the headline**,
not the SQL or the handler code. A reviewer of a migration wants "the `sessions` table gained
`refresh_token_id` and `expires_at` changed type" before (often instead of) the literal
`ALTER TABLE`. Render the contract as a card, grounded field-by-field in the real
migration/route diff; reach for the literal SQL/handler hunk in §6 only when the exact
statement still matters.

**Field-level flags reuse the diff semantics** so meaning never blurs: `--add` for an added
field/param, `--del` for a removed one, `--risk` for a modified type/shape (a contract
change *is* the compatibility risk the reviewer must weigh), `--flag-moved` for a rename. A
modified field shows its prior type inline as struck-through `was:` text — the diff-aware
detail that turns a schema listing into a schema *change*.

Both card types carry a stable `data-feedback-id` (`dm-<entity-slug>`,
`ep-<method>-<path-slug>` — `visual-rendering-core.md` §4) so reviewer notes serialize with
the rest of the feedback.

**data-model card** — one per changed entity (table, model, collection). Show every field of
a small entity; for a large one show the changed fields plus their nearest unchanged
neighbors as context rows:

```html
<section id="sec-contracts" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">03</span> &nbsp;Contracts</div>

  <div data-feedback-id="dm-sessions" data-feedback-kind="model" style="border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);box-shadow:var(--shadow);overflow:hidden">
    <div style="display:flex;align-items:center;gap:var(--s3);padding:var(--s4);border-bottom:1px solid var(--border)">
      <span style="font-family:var(--mono);font-size:13px;font-weight:600;color:var(--fg)">sessions</span>
      <span style="border:1px solid var(--risk);color:var(--risk);background:color-mix(in srgb,var(--risk) 12%,transparent);border-radius:999px;padding:2px 9px;font-size:10px;font-weight:600">modified</span>
      <span style="margin-left:auto;font-family:var(--mono);font-size:11px;color:var(--fg-muted)">db/migrations/0142_sessions.sql</span>
    </div>
    <div style="font-family:var(--mono);font-size:12.5px;padding:var(--s2) 0">
      <!-- unchanged context row: transparent spine, no wash -->
      <div style="display:grid;grid-template-columns:minmax(0,1.2fr) minmax(0,1fr) 90px;gap:var(--s3);align-items:center;padding:6px var(--s4);border-left:2px solid transparent"><span style="color:var(--fg)">id</span><span style="color:var(--fg-muted)">uuid · pk</span><span></span></div>
      <!-- added field: --add spine + wash -->
      <div style="display:grid;grid-template-columns:minmax(0,1.2fr) minmax(0,1fr) 90px;gap:var(--s3);align-items:center;padding:6px var(--s4);border-left:2px solid var(--add);background:var(--add-bg)"><span style="color:var(--fg)">refresh_token_id</span><span style="color:var(--fg-muted)">uuid · nullable</span><span style="justify-self:end;color:var(--add);font-size:10px;font-weight:600;font-family:var(--sans)">added</span></div>
      <!-- modified field: --risk spine, struck-through prior type -->
      <div style="display:grid;grid-template-columns:minmax(0,1.2fr) minmax(0,1fr) 90px;gap:var(--s3);align-items:center;padding:6px var(--s4);border-left:2px solid var(--risk)"><span style="color:var(--fg)">expires_at</span><span style="color:var(--fg-muted)">timestamptz <span style="color:var(--fg-faint);text-decoration:line-through">was: integer</span></span><span style="justify-self:end;color:var(--risk);font-size:10px;font-weight:600;font-family:var(--sans)">modified</span></div>
      <!-- removed field: --del spine + wash, struck-through name -->
      <div style="display:grid;grid-template-columns:minmax(0,1.2fr) minmax(0,1fr) 90px;gap:var(--s3);align-items:center;padding:6px var(--s4);border-left:2px solid var(--del);background:var(--del-bg)"><span style="color:var(--fg-muted);text-decoration:line-through">legacy_ttl</span><span style="color:var(--fg-faint)">integer</span><span style="justify-self:end;color:var(--del);font-size:10px;font-weight:600;font-family:var(--sans)">removed</span></div>
    </div>
  </div>
</section>
```

**api-endpoint card** — method badge, path, endpoint-level change chip, then one row per
changed param / request field / response field with the same flag treatment. A wholly
removed endpoint renders its path struck-through with a `removed` chip and needs no rows:

```html
<div data-feedback-id="ep-post-api-auth-refresh" data-feedback-kind="endpoint" style="margin-top:var(--s4);border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);box-shadow:var(--shadow);overflow:hidden">
  <div style="display:flex;align-items:center;gap:var(--s3);padding:var(--s4);border-bottom:1px solid var(--border)">
    <span style="font-family:var(--mono);font-size:11px;font-weight:700;padding:3px 8px;border-radius:var(--r1);background:var(--accent-dim);color:var(--accent)">POST</span>
    <span style="font-family:var(--mono);font-size:13px;font-weight:600;color:var(--fg)">/api/auth/refresh</span>
    <span style="border:1px solid var(--add);color:var(--add);background:color-mix(in srgb,var(--add) 12%,transparent);border-radius:999px;padding:2px 9px;font-size:10px;font-weight:600">added</span>
    <span style="margin-left:auto;font-family:var(--mono);font-size:11px;color:var(--fg-muted)">src/routes/auth.ts</span>
  </div>
  <div style="font-family:var(--mono);font-size:12.5px;padding:var(--s2) 0">
    <div style="display:grid;grid-template-columns:110px minmax(0,1.2fr) minmax(0,1fr) 90px;gap:var(--s3);align-items:center;padding:6px var(--s4);border-left:2px solid var(--add);background:var(--add-bg)"><span style="color:var(--fg-faint);font-size:11px">body</span><span style="color:var(--fg)">refreshToken</span><span style="color:var(--fg-muted)">string · required</span><span style="justify-self:end;color:var(--add);font-size:10px;font-weight:600;font-family:var(--sans)">added</span></div>
    <div style="display:grid;grid-template-columns:110px minmax(0,1.2fr) minmax(0,1fr) 90px;gap:var(--s3);align-items:center;padding:6px var(--s4);border-left:2px solid var(--risk)"><span style="color:var(--fg-faint);font-size:11px">200 body</span><span style="color:var(--fg)">expiresAt</span><span style="color:var(--fg-muted)">string (ISO) <span style="color:var(--fg-faint);text-decoration:line-through">was: number</span></span><span style="justify-self:end;color:var(--risk);font-size:10px;font-weight:600;font-family:var(--sans)">modified</span></div>
  </div>
</div>
```

A compatibility-sensitive change gets one short authored sentence directly beside its card
(is it breaking, risky, or non-breaking, and for whom) — that judgment is the prose the
model owns; the fields themselves stay mechanically derived.

---

## 9. Block: UI wireframe

When the diff changes rendered UI — layout, controls, navigation, dialogs, visible states,
design tokens — show the visual delta; code diffs are not a substitute for what the user
will see. Wireframes are a **model-authored** structured block (the Grounding Rule carve-outs
are enumerated once, in `visual-rendering-core.md` §1 — do not restate the count here): every
label, control, and state must come from diff-visible strings and component names, and when
the layout is inferred rather than read from the diff, the caption says so ("layout
inferred").

**Coverage:** show the **entry surface** where the change appears, the **interaction
surface** that opens or changes (popover, dialog, tab, inline editor), and the **resulting
state** — plus role variants when permissions changed. After-only is fine for purely
additive UI; skip wireframes entirely when the UI delta is trivial. Zoom in on the changed
sub-surface with the matching frame variant — never redraw a whole page for a popover
change.

Paste this style block alongside the §1 core only when the recap renders UI changes:

```html
<style>
  /* UI wireframe primitives (§9) — same tokens, no new palette */
  .wf-frame{border:1.5px solid var(--border-strong);border-radius:var(--r3);background:var(--bg);overflow:hidden}
  .wf-frame.is-popover{max-width:320px;border-radius:var(--r2)}
  .wf-frame.is-panel{max-width:360px}
  .wf-frame.is-mobile{max-width:260px;border-radius:18px}
  .wf-chrome{display:flex;align-items:center;gap:var(--s2);padding:8px var(--s3);border-bottom:1px solid var(--border);background:var(--bg-subtle)}
  .wf-dot{width:8px;height:8px;border-radius:99px;background:var(--border-strong)}
  .wf-url{flex:1;font-family:var(--mono);font-size:11px;color:var(--fg-muted);background:var(--bg-inset);border-radius:999px;padding:3px 10px;text-align:center;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
  .wf-body{display:flex;flex-direction:column;gap:var(--s3);padding:var(--s4)}
  .wf-card{border:1px solid var(--border);border-radius:var(--r2);background:var(--bg-elev);padding:var(--s3) var(--s4)}
  .wf-pill{display:inline-block;border:1px solid var(--border-strong);border-radius:999px;padding:2px 10px;font-size:11px;font-weight:600;color:var(--fg-muted)}
  .wf-pill.is-accent{border-color:var(--accent);color:var(--accent);background:var(--accent-dim)}
  .wf-btn{display:inline-flex;align-items:center;justify-content:center;border:1px solid var(--border-strong);border-radius:var(--r1);padding:6px 14px;font-size:12px;font-weight:600;background:var(--bg-elev);color:var(--fg)}
  .wf-btn.is-primary{border-color:var(--accent);background:var(--accent);color:#fff}
  .wf-muted{color:var(--fg-muted);font-size:12px}
  .wf-spacer{flex:1}
</style>
```

**Quality rules** (each exists because its violation has shipped a bad mockup):

- **Tokens, never hex; no decorative shadows.** The theme toggle must flip the wireframe
  too; fake depth reads as content (Tufte).
- **Real product content, never lorem or gray bars.** Labels, counts, and button text come
  from the diff and the code it touches — a wireframe with invented copy violates grounding.
- **Full-width chrome bars.** Headers/toolbars are one flex row spanning the frame with a
  `.wf-spacer` pushing trailing actions to the edge — never a centered clump. In a
  Before/After pair the bar stays full-width in both states; the spacer absorbs the
  difference so surviving controls hold their edge alignment.
- **Pin bottom bars.** Frame = flex column; body gets `flex:1`; the bottom bar sits last —
  never floating mid-frame above an empty band.
- **Comparable before/after.** Preserve the unchanged controls in both states so the
  reviewer sees exactly what moved or appeared, in the position the implementation puts it;
  same frame size, scale, and density on both sides. Label the states with the §7 column
  headers, never inside the frame.
- **Single-line rows stay single-line.** Toolbars, tab rails, breadcrumbs, path chips:
  `white-space:nowrap` on the row, `overflow:hidden;text-overflow:ellipsis` on growable
  labels.
- **Fill the frame.** No large empty bands; shorten copy rather than letting it wrap.

Worked example — a share popover gaining a "Copy link" action, as a §7 column pair
(`data-feedback-id="wf-share-popover"` on the wrapping unit so notes serialize):

```html
<div data-feedback-id="wf-share-popover" data-feedback-kind="wireframe" style="display:grid;grid-template-columns:1fr 1fr;gap:var(--s4);align-items:start;justify-items:center">
  <div style="width:100%;max-width:320px">
    <div style="font-size:11px;font-weight:600;letter-spacing:.12em;text-transform:uppercase;color:var(--del);margin-bottom:var(--s2)">Before</div>
    <div class="wf-frame is-popover">
      <div class="wf-chrome"><strong style="font-size:12.5px">Share document</strong><span class="wf-spacer"></span><span class="wf-muted">✕</span></div>
      <div class="wf-body">
        <input placeholder="Invite by email…" style="border:1px solid var(--border-strong);border-radius:var(--r1);padding:7px 10px;font-size:12px;background:var(--bg-elev);color:var(--fg)">
        <button class="wf-btn is-primary">Send invite</button>
      </div>
    </div>
  </div>
  <div style="width:100%;max-width:320px">
    <div style="font-size:11px;font-weight:600;letter-spacing:.12em;text-transform:uppercase;color:var(--add);margin-bottom:var(--s2)">After</div>
    <div class="wf-frame is-popover">
      <div class="wf-chrome"><strong style="font-size:12.5px">Share document</strong><span class="wf-spacer"></span><span class="wf-muted">✕</span></div>
      <div class="wf-body">
        <input placeholder="Invite by email…" style="border:1px solid var(--border-strong);border-radius:var(--r1);padding:7px 10px;font-size:12px;background:var(--bg-elev);color:var(--fg)">
        <button class="wf-btn is-primary">Send invite</button>
        <div class="wf-card" style="display:flex;align-items:center;gap:var(--s2)"><span style="font-size:12.5px">Copy link</span><span class="wf-spacer"></span><span class="wf-pill is-accent">new</span></div>
      </div>
    </div>
  </div>
</div>
<p style="margin:var(--s3) 0 0;font-size:12px;color:var(--fg-faint)">Labels from ShareDialog.tsx; layout inferred.</p>
```

---

## 10. The minimal vanilla interactions

Three tiny handlers — theme toggle, callout active-state, review verdict. No framework,
no state library; if this grows routing or a store it has become the app the surface exists
to avoid (`visual-rendering-core.md` §4). The §4 `copyFeedback()` serializer is separate and
unchanged. Two blocks bring their own script, each present only with its block: §17's
sitting plan, which counts reviewed hunks per reader and keeps nothing a viewer shares, and
§18's staged scene, which keeps each view's current step and nothing else.

There is deliberately **no** handler that swaps which state is on screen, with one exception: §7's behavior switch, which may hide one timeline only because it also moves a trace to the step that explains it, and whose markup shows both states when no script runs. Every block here
renders all of its states as real elements in the document, so comparison is a glance or a
scroll — never a click that hides one side. That is also the rule §12 is built to respect. §18's
Next moves one frame through steps that are all in the list beside it. It never changes which
frames show.

```html
<script>
  // The theme lives on <html>, where §1's :root rules can see it. With no attribute the
  // page follows the viewer's system theme; the first toggle pins the opposite of it.
  function toggleTheme(){
    const pinned = document.documentElement.dataset.theme;
    const dark = pinned ? pinned === 'dark' : matchMedia('(prefers-color-scheme: dark)').matches;
    document.documentElement.dataset.theme = dark ? 'light' : 'dark';
  }
  let activeId = null;
  function setActive(id){
    if (activeId){
      document.querySelectorAll('[data-feedback-id="'+activeId+'"]').forEach(el=>el.classList.remove('is-active'));
      document.getElementById('line-'+activeId)?.classList.remove('is-active');
    }
    activeId = id;
    document.querySelectorAll('[data-feedback-id="'+id+'"]').forEach(el=>el.classList.add('is-active'));
    document.getElementById('line-'+id)?.classList.add('is-active');
  }
  function setVerdict(v){
    document.querySelectorAll('[data-verdict-chip]').forEach(el=>{
      const on = el.dataset.verdictChip === v;
      el.style.background = on ? 'var(--accent-dim)' : 'var(--bg-subtle)';
      el.style.color = on ? 'var(--accent)' : 'var(--fg)';
      el.dataset.verdict = on ? v : '';        // read by the §4 serializer
    });
  }
</script>
```

---

## 11. Block: options-comparison (forward-looking)

**Scope note — this is the one block that is not about a finished diff.** Every block above
(§3–§9) renders a change that already exists. This one renders N mutually exclusive options that do
*not* exist yet, for any skill that emits an N-way fork: `/design-an-interface`'s candidate
shapes, `/api-design-review`'s REST/RPC/GraphQL weighing, `/improve-pipeline`'s four-way
verdict, `/correct-course`'s supersede/revise/discard, `/pre-merge` Phase 4's finding
disposition. It lives here so it inherits the §1 tokens rather than re-deriving a palette,
and it is numbered last because it is a sibling of the recap blocks, not one of them.

**Read `visual-rendering-core.md` §1 "Forward-looking blocks" before rendering this.** It is
the block's defining constraint, not background: every cell is either **cited** (quoted from
something that already exists, and showing its source) or **asserted** (the model's judgment
about a state that does not exist), asserted cells render visibly weaker, each option shows
its cited/asserted split, and **every option must carry at least one cited cell**. The
threshold for rendering at all — three or more mutually exclusive options,
each carrying three or more attributes, not orderable on one axis — lives in
`next-step-menu.md`, along with the rule that the comparison *shows* and
`AskUserQuestion` *commits*.

**The block may recommend, and a recommendation must show its work.** §11 shows the comparison;
the `AskUserQuestion` menu after it takes the choice (`next-step-menu.md`). Without a way to mark
which column the analysis favors, that recommendation travels in the menu label alone, stripped of
every cell that produced it — so the reader gets N evenly-weighted panels and then a first option
they cannot audit. Mark it with `oc-chip is-rec`.

One condition, and it is not optional: **a recommendation names the attribute rows that carry it.**
Write `recommended — rows 2 and 4 dominate`, never a bare `recommended`. A recommendation is the
single most consequential asserted claim in the block, and an unsourced one is precisely the
unevidenced weight the cited/asserted split exists to prevent — Lie Factor applied to the
conclusion instead of to a cell. **At most one option per matrix carries it.** Two recommendations
are no recommendation, and if the analysis genuinely cannot separate two columns, that tie is the
finding to state in prose.

**The `is-dominated` chip may carry a short qualifier**, because "strictly worse" and "worse but
still viable" lead to different calls and the bare word collapses them: `dominated — still
delivers` reads correctly where `dominated` alone reads as *rule it out*.

**The shape is a matrix, not N independent cards.** Attributes are rows, options are columns,
and the row label is written once on the left instead of repeated inside every card (Tufte:
direct labeling, and less redundant ink). Cells in one band are grid siblings, so they stretch
to the tallest and stay aligned — which is what makes the comparison an eyespan rather than a
scroll. A missing option shows up as visibly empty space in the matrix; a dominated option
shows up as a column that pays a cost in every band and closes no question.

Paste this style block alongside the §1 core only when rendering an options comparison:

```html
<style>
  /* options-comparison primitives (§11) — same tokens, no new palette */
  /* Narrow viewports cannot hold N columns in one eyespan, and stacking the grid would
     group cells by attribute — detaching every cell from its option header. Pan instead:
     the matrix keeps its alignment and its option→cell association, and costs a scroll. */
  .oc-scroll{overflow-x:auto}
  .oc-matrix{display:grid;gap:0;min-width:680px;border:1px solid var(--border);
    border-radius:var(--r3);background:var(--bg-elev);box-shadow:var(--shadow);overflow:hidden}
  .oc-cell{padding:var(--s3) var(--s4);border-top:1px solid var(--border);
    border-left:1px solid var(--border);font-size:13px;color:var(--fg)}
  .oc-cell.is-head{border-top:none;background:var(--bg-subtle);display:flex;flex-direction:column;gap:var(--s2)}
  .oc-rowlabel{padding:var(--s3) var(--s4);border-top:1px solid var(--border);
    font-size:10px;font-weight:600;letter-spacing:.14em;text-transform:uppercase;
    color:var(--fg-faint);font-family:var(--sans)}
  .oc-rowlabel.is-head{border-top:none;background:var(--bg-subtle)}
  .oc-name{font-family:var(--mono);font-size:13px;font-weight:600;color:var(--fg)}
  .oc-split{font-family:var(--mono);font-size:10.5px;color:var(--fg-muted)}
  .oc-chip{display:inline-block;align-self:flex-start;border-radius:999px;padding:2px 9px;
    font-family:var(--sans);font-size:10px;font-weight:600}
  .oc-chip.is-asserted{border:1px solid var(--risk);color:var(--risk);
    background:color-mix(in srgb,var(--risk) 12%,transparent)}
  .oc-chip.is-dominated{border:1px solid var(--del);color:var(--del);
    background:color-mix(in srgb,var(--del) 12%,transparent)}
  .oc-chip.is-rec{border:1px solid var(--accent);color:var(--accent);
    background:var(--accent-dim)}
  /* the support asymmetry, made visual: cited reads normally on a solid neutral spine;
     asserted is muted, italic, and on a dashed --risk spine. Emphasis marks what is NOT
     evidenced, which is what the reader needs to notice. Diff hues stay out of it. */
  .oc-cited{border-left:2px solid var(--fg-faint);padding-left:var(--s3);color:var(--fg)}
  .oc-asserted{border-left:2px dashed var(--risk);padding-left:var(--s3);
    color:var(--fg-muted);font-style:italic}
  .oc-src{display:block;margin-top:var(--s1);font-family:var(--mono);font-size:10.5px;
    color:var(--fg-faint);font-style:normal}
  /* Per-option note. Without a [data-feedback-note] descendant the §4 serializer skips the
     unit outright, so the opt- handles would be inert and the round-trip below fictional. */
  .oc-note{display:block;width:100%;margin-top:auto;padding:4px 7px;border-radius:var(--r1);
    border:1px solid var(--border);background:var(--bg);color:var(--fg);font-family:var(--sans);
    font-size:11.5px;outline:none}
</style>
```

**Worked example (N = 4)** — the real fork this block was written for: PR chrislacey89/skills#239 changed one line
of `pre-merge/review-checklist.md`, review found its principle paragraph (line 182) and its
violation bullet (line 193) disagreeing, and four mutually exclusive dispositions were on the
table. Five attribute bands (resulting 182, resulting 193, buys, costs, take it if) × four
options is the ~20 items that overran the reader in prose. Two of the five are shown here — one
cited-heavy, one wholly asserted; render all five.

```html
<section id="sec-options" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">01</span> &nbsp;Four ways to dispose of the 182/193 mismatch</div>

  <div class="oc-scroll">
    <div class="oc-matrix" style="grid-template-columns:132px repeat(4,minmax(0,1fr))">
      <!-- header band: one cell per option, each with its cited/asserted split -->
      <div class="oc-rowlabel is-head"></div>
      <div class="oc-cell is-head" data-feedback-id="opt-reconcile-182-now" data-feedback-kind="option"><div class="oc-name">A · Reconcile 182 now</div><div class="oc-split">2 cited · 3 asserted</div><input data-feedback-note class="oc-note" placeholder="note…"></div>
      <div class="oc-cell is-head" data-feedback-id="opt-merge-file-followup" data-feedback-kind="option"><div class="oc-name">B · Merge, file follow-up</div><div class="oc-split">2 cited · 3 asserted</div><input data-feedback-note class="oc-note" placeholder="note…"></div>
      <div class="oc-cell is-head" data-feedback-id="opt-soften-193" data-feedback-kind="option"><div class="oc-name">C · Soften 193 to echo 182</div><div class="oc-split">2 cited · 3 asserted</div><span class="oc-chip is-dominated">dominated — closes neither question</span><input data-feedback-note class="oc-note" placeholder="note…"></div>
      <div class="oc-cell is-head" data-feedback-id="opt-revert-wontfix" data-feedback-kind="option"><div class="oc-name">D · Revert, close #238 wontfix</div><div class="oc-split">1 cited · 4 asserted</div><span class="oc-chip is-asserted">mostly asserted</span><input data-feedback-note class="oc-note" placeholder="note…"></div>

      <!-- attribute band: CITED cells — verbatim current text, each showing its source -->
      <div class="oc-rowlabel">Resulting line 182</div>
      <div class="oc-cell"><div class="oc-asserted">…proposed rewrite, drafted for this option…<span class="oc-src">asserted — draft, not yet written</span></div></div>
      <div class="oc-cell"><div class="oc-cited">"…if something breaks you can no longer attribute the cause"<span class="oc-src">pre-merge/review-checklist.md:182 — unchanged</span></div></div>
      <div class="oc-cell"><div class="oc-cited">"…if something breaks you can no longer attribute the cause"<span class="oc-src">pre-merge/review-checklist.md:182 — unchanged</span></div></div>
      <div class="oc-cell"><div class="oc-cited">"…if something breaks you can no longer attribute the cause"<span class="oc-src">pre-merge/review-checklist.md:182 — unchanged</span></div></div>

      <!-- attribute band: ASSERTED cells — judgments about states that do not exist yet -->
      <div class="oc-rowlabel">Costs</div>
      <div class="oc-cell"><div class="oc-asserted">Widens the PR past #238's declared non-goal.<span class="oc-src">asserted</span></div></div>
      <div class="oc-cell"><div class="oc-asserted">Leaves the mismatch live until the follow-up lands.<span class="oc-src">asserted</span></div></div>
      <div class="oc-cell"><div class="oc-asserted">Reinstates the reason #239 just demoted.<span class="oc-src">asserted</span></div></div>
      <div class="oc-cell"><div class="oc-asserted">Discards a change two reviews found correct.<span class="oc-src">asserted</span></div></div>

      <!-- …remaining bands: Resulting line 193, Buys, Take it if… -->
    </div>
  </div>

  <p style="margin:var(--s3) 0 0;font-size:12px;color:var(--fg-faint)">Same attributes, same order, every column — only the option differs. Solid spine = cited, dashed = asserted.</p>
</section>
```

**Choosing is not this block's job.** The comparison ends at understanding; the choice is taken
by the skill's `AskUserQuestion` menu immediately after (`next-step-menu.md`). The
`data-feedback-id="opt-<slug>"` handles exist so a reviewer can attach a *note* to a specific
option and have it serialize with everything else via the §4 `recap-feedback v1` blob. The
`.oc-note` input inside each option header is what makes that true rather than aspirational:
the §4 serializer looks for a `[data-feedback-note]` **descendant of the unit** and returns
early when a unit has neither a verdict nor a note, so a header cell without one is skipped
unconditionally and the handle is inert. Untouched options still cost nothing — an empty input
serializes to nothing.
Do not add per-option "select" buttons; that would put the commit mechanism in a transient
file instead of the menu.

**A markdown table is a legitimate render of this block.** The epistemic work is done by
constancy of design and one eyespan, not by HTML — a table with attributes as rows, options as
columns, and each cell marked cited (with its source) or `asserted` delivers both, costs
nothing, and needs none of this skeleton. Reach for the HTML when the cells carry code, long
resulting text, or enough bands that a chat table stops being scannable. Either way the
artifact stays transient (`visual-rendering-core.md` §8) — gitignored `.context/` or `mktemp`,
never committed.

---

## 12. Block: per-unit series (one root cause, N sites)

**Gate — this is not a default layout.** Render a per-unit series only when the change is
**one root cause repeated across four or more near-identical sites**: one defect
copy-pasted into six skills, one rename swept through nine call sites, one policy applied to
every route. Below four sites the default block-type-major layout (§3–§9) reads faster, and
below one root cause the sites are separate findings that belong in the file tree. The gate
is deliberately high because the evidence behind this block is a single loved artifact — if
it starts firing on diffs §3–§9 served fine, raise the threshold rather than living with it.

**The sweep may be a *sub-population* of the diff, and usually is.** The gate asks whether
one root cause repeats at four or more sites — **not** whether the whole diff is that sweep. A
branch can carry six unrelated items and still contain a ten-site sweep inside one of them,
and that is what the block's first real use hit: the diff as a whole was a verdict's worth of
separate changes, while one file inside it held ten instances of a single defect. When that
happens, render the default blocks (§3–§9) for the diff's shape **and** a per-unit series for
the sweep inside it. The series is a *section* of the recap, not the whole recap. What the
gate forbids is sampling a sweep; it never required the sweep to be everything.

**What it is: §7 repeated under Constancy of Design — not a second comparison primitive.**
Each unit *is* the §7 labeled-columns comparison, rendered in the same frame and at the same
scale as every other unit, with a lede and the §6 typed note-pair attached. Nothing here
introduces a new way to compare two states. If you find yourself designing one, stop: the
doc already has it, and a second one destroys the constancy that makes the units comparable.

**Why the axis, not just more sections.** Under §3–§9 a sweep renders as a file tree of
near-identical rows, and the 3–8 budget then forces you to *sample* it. For a sweep the
population **is** the finding — say, five sites fixed, one deliberately exempt, two nearly
missed — and sampling destroys the one distinction that matters, because a documented
exception becomes indistinguishable from an oversight. Cohen's rule for an oversized review
has the same shape: split it into **complete** sessions, never sample one. The 3–8 budget
still governs *depth within* a unit; it never caps how many units the series renders.

**Three requirements, each load-bearing:**

1. **Every unit is a real `<section>` in the document.** Navigate with §2's existing sticky
   rail and `scroll-margin-top` — no store, no routing, no `innerHTML` swap, no keyboard
   stepper. §10's stop-rule is not relaxed for this block; it is the reason the block is
   shaped this way. With every unit present in the document, a unit-to-unit question is a
   scroll rather than a memory test, which is also what keeps the series clear of Tufte's
   sequential-display anti-pattern.
2. **The all-units matrix is required, not optional.** Scrolling a series indexes *units*,
   and a question asked across units — "which sites got the operator fix too?" — is exactly
   the comparison a sequence cannot answer. So the series **opens** with a matrix (§11's
   `.oc-matrix`, same CSS, no new palette): units are rows, the properties that vary are
   columns. That is Tufte's Rule 4 — a matrix when two independent categorical variables are
   present — and it is what turns the sweep's population into one eyespan. A series without
   it is the anti-pattern with extra steps.
3. **The feedback serializer is retained.** Each unit carries
   `data-feedback-id="u-<unit-slug>"`, `data-feedback-kind="unit"`, and a
   `[data-feedback-note]` input, and the page keeps §7's review block with its **Copy
   feedback** button wired to the core §4 `copyFeedback()`. A surface that renders
   comprehension and drops the round-trip is half a surface.

**The chip strip is what carries the exception.** Each unit header shows one or two chips
naming its kind. The five kinds map to fixed tokens, stated here because a chip strip whose
colors move between recaps stops being readable at a glance — which is the Constancy of Design
property this block leans on:

| chip | token | means |
|---|---|---|
| `fixed` | `--add` | the root cause was removed at this site |
| `exempt` | `--risk` | this site deliberately keeps the old form, and the `good` note says why |
| `missed` | `--del` | the sweep failed to reach this site |
| `open` | `--flag-moved` | found and not yet repaired — still live at the reviewed SHA |
| `mechanical` | `--flag-mech` | touched, but nothing about the root cause changed |

Only `mechanical` comes from the file tree's `--flag-*` ramp; the rest carry diff and risk
semantics, which is what they mean here. **`exempt` and `open` must not share a token**, and
the first real use of this block gave them both `--risk` before catching it: one says *this
site is correct as it stands* and the other says *this site is still broken*, which is the
exact distinction a chip strip exists to make visible without prose. If a recap needs a kind
outside this table, add it here with its own token rather than borrowing a neighbor's. The chips are how a reader tells a documented exception from an
oversight without reading a word of prose, so an `exempt` unit **must** also carry the
reason in its `good` note. An exempt unit with no stated reason is the oversight it is
trying not to look like.

**One layout for the whole series.** A pair that wraps by itself lays out by its own
content, so in a series one unit would sit side by side and the next stack, and the reader
would compare layouts instead of sites. The author decides once, before rendering any
unit: take the longest line, in characters, across every BEFORE and AFTER in the series. At
most **48 characters**, the series is `split`; longer, it is `stacked`. Mark the series
wrapper with that value in `data-layout`, and every pair in it renders the same way. The
figure is the most a frame holds, with its gutter and padding, in half the column at a 1280px
viewport (measured with the §1 mono stack at 13px). A `split` series therefore stacks all its
pairs together below 1280px (the `@media` rule in §1), never some of them. This is the one
place the threshold is stated; the CSS carries only the 1280px breakpoint it implies.

**Prose here is per-unit and short.** Each unit gets a one-sentence lede in the reader's own
words plus the §6 note-pair; the length cap on the §3 overview does not reach it, and the
bar that does is `writing-for-humans.md` — the revision bar and the mental-model test.

```html
<!-- The rail (§2) gains one nav entry per unit, in the same shape as its other
     entries: <a href="#unit-closeout">…</a>. Nothing else about §2 changes. -->
<section id="sec-units" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">07</span> &nbsp;All sites</div>

  <!-- REQUIRED: the all-units matrix. Units are rows; the properties that vary are columns.
       Reuses §11's .oc-* CSS verbatim — paste that style block alongside the §1 core. -->
  <div class="oc-scroll">
    <div class="oc-matrix" style="grid-template-columns:170px repeat(3, minmax(0,1fr))">
      <div class="oc-rowlabel is-head">Site</div>
      <div class="oc-cell is-head"><span class="oc-name">root fix</span></div>
      <div class="oc-cell is-head"><span class="oc-name">operator fix</span></div>
      <div class="oc-cell is-head"><span class="oc-name">note</span></div>

      <div class="oc-rowlabel">execute</div>
      <div class="oc-cell">applied</div>
      <div class="oc-cell">applied</div>
      <div class="oc-cell">—</div>

      <div class="oc-rowlabel">closeout</div>
      <div class="oc-cell">applied</div>
      <div class="oc-cell"><span class="oc-chip is-asserted">exempt</span></div>
      <div class="oc-cell">keeps the old form on purpose — see the unit below</div>
    </div>
  </div>
  <p style="margin:var(--s3) 0 0;font-size:12px;color:var(--fg-faint)">Every site is a row — the population, not a sample. An empty cell is a gap, not an omission.</p>
</section>

<!-- One real <section> per unit. No stage, no innerHTML swap: the rail scrolls to these.
     All of them sit inside ONE .vr-series wrapper, whose data-layout is chosen once (see
     "One layout for the whole series"); every .vr-pair below inherits it. -->
<div class="vr-series" data-layout="split">
<section id="unit-execute" data-feedback-id="u-execute" data-feedback-kind="unit" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="display:flex;align-items:flex-start;gap:var(--s3);margin-bottom:var(--s4);flex-wrap:wrap">
    <span style="border:1px solid var(--add);color:var(--add);background:var(--add-bg);border-radius:999px;padding:2px 9px;font-size:10px;font-weight:600;white-space:nowrap;margin-top:1px">fixed</span>
    <div>
      <div style="font-family:var(--mono);font-size:13px;font-weight:600;color:var(--fg)">execute/SKILL.md:118</div>
      <div class="vr-measure" style="font-size:13.5px;color:var(--fg-muted);margin-top:2px;text-wrap:pretty">One-sentence lede, in the reader's own words — what this site did wrong and what it does now.</div>
    </div>
  </div>
  <!-- the §7 comparison, unchanged: identical frame and scale in every unit -->
  <div class="vr-pair">
    <div>
      <div style="font-size:11px;font-weight:600;letter-spacing:.12em;text-transform:uppercase;color:var(--del);margin-bottom:var(--s2)">Before</div>
      <div style="border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);box-shadow:var(--shadow);padding:var(--s4) 0"><!-- …the BEFORE state, one row per line, exactly as §7… --></div>
    </div>
    <div>
      <div style="font-size:11px;font-weight:600;letter-spacing:.12em;text-transform:uppercase;color:var(--add);margin-bottom:var(--s2)">After</div>
      <div style="border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);box-shadow:var(--shadow);padding:var(--s4) 0"><!-- …the AFTER state, identical frame and scale… --></div>
    </div>
  </div>
  <!-- the §6 typed note-pair, and the note input the §4 serializer reads -->
  <div class="vr-measure" style="display:grid;gap:var(--s2);margin-top:var(--s3)">
    <div style="display:grid;grid-template-columns:auto minmax(0,1fr);gap:var(--s3);align-items:baseline;border-left:2px solid var(--del);background:var(--del-bg);padding:var(--s2) var(--s3);border-radius:0 var(--r2) var(--r2) 0"><span style="font-size:10px;font-weight:700;letter-spacing:.1em;text-transform:uppercase;color:var(--del)">bad</span><span style="font-size:13px;color:var(--fg);line-height:1.5;text-wrap:pretty">The mechanism that broke here.</span></div>
    <div style="display:grid;grid-template-columns:auto minmax(0,1fr);gap:var(--s3);align-items:baseline;border-left:2px solid var(--add);background:var(--add-bg);padding:var(--s2) var(--s3);border-radius:0 var(--r2) var(--r2) 0"><span style="font-size:10px;font-weight:700;letter-spacing:.1em;text-transform:uppercase;color:var(--add)">good</span><span style="font-size:13px;color:var(--fg);line-height:1.5;text-wrap:pretty">The rule this site now encodes.</span></div>
  </div>
  <textarea data-feedback-note placeholder="Notes on this site…" style="width:100%;margin-top:var(--s3);min-height:52px;resize:vertical;padding:var(--s3);border:1px solid var(--border);border-radius:var(--r2);background:var(--bg-subtle);color:var(--fg);font-family:var(--sans);font-size:12.5px;outline:none"></textarea>
</section>

<section id="unit-closeout" data-feedback-id="u-closeout" data-feedback-kind="unit" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="display:flex;align-items:flex-start;gap:var(--s3);margin-bottom:var(--s4);flex-wrap:wrap">
    <span style="border:1px solid var(--risk);color:var(--risk);background:color-mix(in srgb,var(--risk) 12%,transparent);border-radius:999px;padding:2px 9px;font-size:10px;font-weight:600;white-space:nowrap;margin-top:1px">exempt</span>
    <div>
      <div style="font-family:var(--mono);font-size:13px;font-weight:600;color:var(--fg)">closeout/SKILL.md:64</div>
      <div class="vr-measure" style="font-size:13.5px;color:var(--fg-muted);margin-top:2px;text-wrap:pretty">This site keeps the old form on purpose — the lede says why, so the reader never has to guess whether it was missed.</div>
    </div>
  </div>
  <div class="vr-pair"><!-- …the same §7 pair as the unit above: this wrapper, these frames… --></div>
  <div class="vr-measure" style="display:grid;gap:var(--s2);margin-top:var(--s3)">
    <div style="display:grid;grid-template-columns:auto minmax(0,1fr);gap:var(--s3);align-items:baseline;border-left:2px solid var(--add);background:var(--add-bg);padding:var(--s2) var(--s3);border-radius:0 var(--r2) var(--r2) 0"><span style="font-size:10px;font-weight:700;letter-spacing:.1em;text-transform:uppercase;color:var(--add)">good</span><span style="font-size:13px;color:var(--fg);line-height:1.5;text-wrap:pretty">The stated reason this site is exempt — required on every exempt unit.</span></div>
  </div>
  <textarea data-feedback-note placeholder="Notes on this site…" style="width:100%;margin-top:var(--s3);min-height:52px;resize:vertical;padding:var(--s3);border:1px solid var(--border);border-radius:var(--r2);background:var(--bg-subtle);color:var(--fg);font-family:var(--sans);font-size:12.5px;outline:none"></textarea>
</section>

</div><!-- /.vr-series -->

<!-- §7's review block still closes the page: verdict chips, notes, and the Copy feedback
     button wired to the core §4 copyFeedback(). Each unit above serializes as
     `unit#u-<slug>: "…"`. Nothing new is added to the serializer. -->
```

---

## 13. Block: decision card (forward-looking)

**Scope note — the second block that is not about a finished diff.** §11 renders options
nobody has picked; this one renders the ones already picked. It is the forward-looking sibling
of §8's contract cards, and the analogy is exact: a data-model card shows the *resulting
schema* instead of the `ALTER TABLE` that produced it, and a decision card shows the
**resulting commitment** instead of the paragraph that argued for it. The difference is where
the grounding comes from — §8 derives from a real migration diff, and a plan has no diff at
all.

**A decision card is what an options-comparison becomes once someone picks.** The two blocks are
one decision at two times, not two unrelated blocks: §11 renders the fork while it is open, §13
renders the same decision after it closes. On a live decision surface they sit adjacent — the
matrix, then the card the chosen column turns into — and a plan that renders both is showing a
decision's before and after, not duplicating it.

That has one mechanical consequence, and it is the reason to state the relationship at all:
**the winning option's slug carries into the card's id.** The derivation and its worked example
live once, in `visual-rendering-core.md` §4's id registry — ids are what that section is for, and
a second copy here would be a restated operative claim (`restated-claims.md`). What belongs here
is the failure it prevents, which is specific and silent: number the decisions instead (`d-1`,
`d-2`, `d-3`), insert or reorder one, regenerate, and every note the reviewer already pasted back
now attaches to a different decision, with nothing reporting the swap.

**The problem it solves.** A shaped plan states its decisions as prose — `/write-a-prd`'s
`## Implementation Decisions` is a flat bullet list of modules, interfaces, schema changes,
and architectural calls. That list is the part of a plan a reader skims, and skimming it is
free: nothing marks which bullets are load-bearing, which are settled against a source, and
which are the author thinking aloud. The card makes each decision a unit with a fixed shape,
so a reader who was not in the shaping session can see the commitments in one eyespan rather
than reconstructing them from paragraphs.

**Read `visual-rendering-core.md` §1 "Forward-looking blocks" before rendering this.** It is
the defining constraint, not background. Every field is either **cited** — quoted from the
PRD or issue body, the research artifact, or current code at `file:line`, and showing that
source — or visibly **asserted**, the model's judgment about a state that does not exist yet.
**Every card carries at least one cited cell** — a card's fields are its cells — and a decision
grounded in nothing is not a commitment rendered at commitment weight, it is a proposal wearing
one. That is the finding to state rather than a card to draw. The chip bar carries over
unchanged: a card with **two-thirds or more of its cells asserted** wears the `asserted` chip.

**Why grounding matters more here than in §11.** An options matrix announces that nothing is
settled — the reader arrives knowing they are looking at futures. A decision card announces
the opposite, and Lovallo & Kahneman's finding is that inside-view plans read as authoritative
*because* they are vivid and detailed. Rendering a plan's decisions crisply amplifies exactly
that bias unless the render distinguishes settled-and-sourced from proposed. This is Lie
Factor ≤ 1 applied to commitment rather than to magnitude.

**Four fields, in this order, on every card** — Constancy of Design, the same reason §11's
attributes run in the same order down every column:

| Field | What it holds | Typical grounding |
|---|---|---|
| **decided** | The commitment, stated as a resulting shape | cited — the PRD/issue line that settles it |
| **rules out** | What this decision now forecloses | cited when a no-go says so; asserted when it is a consequence nobody wrote down |
| **reverses if** | The condition that would undo it | usually asserted — this is the Shelf Life question, asked at plan time |
| **source** | Where the citation lives | always a real path, issue, or `file:line` |

**When not to render one.** A decision with no consequence is a preference, and a card gives it
weight it has not earned. Render a card for a decision that forecloses something; leave the rest
as prose. A plan with one decision does not need the block at all — the sentence is already the
eyespan.

Cards carry a stable `data-feedback-id` (`dc-<decision-slug>`, `visual-rendering-core.md` §4)
and a note field, so a reviewer's response to a specific decision serializes with everything
else as `decision#dc-<slug>: "…"`.

The card reuses §11's `.oc-cited` / `.oc-asserted` treatments verbatim rather than inventing a
second visual language for the same distinction — paste §11's style block when rendering
either forward-looking block. Only the wrapper below is new:

```html
<style>
  /* decision-card primitives (§13) — same tokens, and §11's cited/asserted spines */
  .dc-card{border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);
    box-shadow:var(--shadow);overflow:hidden;margin-top:var(--s4)}
  .dc-head{display:flex;align-items:center;gap:var(--s3);padding:var(--s4);
    border-bottom:1px solid var(--border)}
  .dc-name{font-family:var(--mono);font-size:13px;font-weight:600;color:var(--fg)}
  .dc-split{margin-left:auto;font-family:var(--mono);font-size:10.5px;color:var(--fg-muted)}
  .dc-row{display:grid;grid-template-columns:104px minmax(0,1fr);gap:var(--s3);
    align-items:baseline;padding:var(--s3) var(--s4);border-top:1px solid var(--border)}
  .dc-row:first-child{border-top:none}
  .dc-label{font-family:var(--sans);font-size:10px;font-weight:600;letter-spacing:.14em;
    text-transform:uppercase;color:var(--fg-faint)}
  .dc-note{display:block;box-sizing:border-box;width:calc(100% - 2*var(--s4));
    margin:0 var(--s4) var(--s4);padding:4px 7px;border-radius:var(--r1);
    border:1px solid var(--border);background:var(--bg);color:var(--fg);
    font-family:var(--sans);font-size:11.5px;outline:none}
</style>
```

**Worked example (2 of the 3 decisions in chrislacey89/skills#317)** — one cited-heavy, one carrying an asserted
consequence. Render every decision that forecloses something, not a sample:

```html
<section id="sec-decisions" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">02</span> &nbsp;Decisions this plan commits to</div>

  <div class="dc-card" data-feedback-id="dc-no-visual-plan-skill" data-feedback-kind="decision">
    <div class="dc-head">
      <span class="dc-name">No /visual-plan skill</span>
      <span class="dc-split">3 cited · 1 asserted</span>
    </div>
    <div class="dc-row"><span class="dc-label">decided</span><span class="oc-cited">The planning bookend ships as forward-looking blocks in this file, rendered by <code>/visual-recap</code>.<span class="oc-src">#245 verdict: “Proceed narrowly — as a block in two existing docs, not a skill.”</span></span></div>
    <div class="dc-row"><span class="dc-label">rules out</span><span class="oc-cited">A second command name, and the six inventory surfaces a new skill must appear in.<span class="oc-src">CLAUDE.md § Inventory-sync rule</span></span></div>
    <div class="dc-row"><span class="dc-label">reverses if</span><span class="oc-asserted">The blocks are rendered often enough that users keep reaching for a separate entry point. The blocks are the expensive part, so a later split is cheap.</span></div>
    <div class="dc-row"><span class="dc-label">source</span><span class="oc-cited">#317 Mediator verdict<span class="oc-src">github.com/chrislacey89/skills/issues/317</span></span></div>
    <textarea class="dc-note" data-feedback-note placeholder="Response to this decision…"></textarea>
  </div>

  <div class="dc-card" data-feedback-id="dc-drop-fidelity-gate" data-feedback-kind="decision">
    <div class="dc-head">
      <span class="dc-name">No render-time fidelity gate</span>
      <span class="dc-split">2 cited · 2 asserted</span>
    </div>
    <div class="dc-row"><span class="dc-label">decided</span><span class="oc-cited">Shape Up’s low-fidelity ceiling governs UI panels, not architecture graphs or decision commitments — so dropping the breadboard and fat-marker blocks drops what the ceiling was aimed at.<span class="oc-src">Shape Up ch. 6: “High-fidelity mockups trigger premature design debates.”</span></span></div>
    <div class="dc-row"><span class="dc-label">rules out</span><span class="oc-asserted">A UI-flow plan surface. If one is wanted later, ch. 4’s ceiling comes back with it.</span></div>
    <div class="dc-row"><span class="dc-label">reverses if</span><span class="oc-asserted">A rendered plan is observed pulling a review into a UI debate.</span></div>
    <div class="dc-row"><span class="dc-label">source</span><span class="oc-cited">#317 revision comment<span class="oc-src">issues/317#issuecomment-5464443853</span></span></div>
    <textarea class="dc-note" data-feedback-note placeholder="Response to this decision…"></textarea>
  </div>
</section>
```

---

## 14. Block: open question

**Scope note — this block existed as an id with no markup.** `visual-rendering-core.md` §4 has
registered `q-<…>` since the core was written, and nothing anywhere defined what an open question
looks like. A surface that renders decisions needs somewhere to put the ones it *cannot* render:
§11 compares options you already know, §13 records a choice already made, and neither holds "we
have not worked this out yet." The field built one anyway, which is how the gap surfaced.

**It carries no cited/asserted mark, and that is the point.** The forward-looking rule in
`visual-rendering-core.md` §1 grades *claims* — does this assertion have a source, and does the
render say so. A question asserts nothing, so there is nothing to ground and no mark to apply.
That is why the open question is **not** a member of the forward-looking class despite being about
the future, and why §1's carve-out list does not grow when this block lands.

What a question does owe the reader is the **context that makes it answerable** — what is already
known, what hangs on the answer, and a default if one exists. A bare question is a prompt; a
question with its stakes attached is a decision waiting to happen.

**Ids are content-derived, like every other unit.** Use `q-<question-slug>` — `q-blocked-run-ok`,
not `q-1`. The core registered `q-<n>` first and that positional form is the one shape in the
registry that violates the registry's own rule (*"never a random or positional id, so the same
unit keeps the same id if the artifact is regenerated"*). Insert a question, regenerate, and every
pasted-back answer shifts by one. Prefer the slug; treat `q-<n>` as legacy.

```html
<style>
  /* open-question primitives (§14) — same tokens, no new palette */
  .oq{display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));gap:var(--s3)}
  .oq-card{border:1px solid var(--border);border-left:3px solid var(--risk);
    border-radius:0 var(--r3) var(--r3) 0;background:var(--bg-elev);padding:var(--s4)}
  .oq-q{font-size:13.5px;font-weight:650;color:var(--fg);margin-bottom:var(--s2);line-height:1.45}
  .oq-ctx{font-size:12.5px;color:var(--fg-muted);line-height:1.6;margin-bottom:var(--s3)}
  /* --fg-muted, not --fg-faint: this line says what happens if nobody answers,
     which is the consequence the reader most needs and the one they are most
     likely to skip. Measured 2.85:1 on --fg-faint (below AA) and 5.77:1 here. */
  .oq-def{font-size:11.5px;color:var(--fg-muted);margin-bottom:var(--s3)}
  .oq-def b{color:var(--fg);font-weight:600}
  .oq-note{display:block;width:100%;box-sizing:border-box;padding:4px 7px;border-radius:var(--r1);
    border:1px solid var(--border);background:var(--bg);color:var(--fg);
    font-family:var(--sans);font-size:11.5px;outline:none}
</style>
```

```html
<section id="sec-open" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">05</span> &nbsp;Still open</div>
  <div class="oq">
    <div class="oq-card" data-feedback-id="q-blocked-run-ok" data-feedback-kind="question">
      <div class="oq-q">Is a blocked run acceptable at all?</div>
      <div class="oq-ctx">Runs that succeed today will fail after this lands. Whether that is a
        regression or the intended gate decides which of the three options above is even eligible.</div>
      <div class="oq-def"><b>If unanswered:</b> assume yes, and gate behind the existing flag.</div>
      <textarea class="oq-note" data-feedback-note placeholder="Your answer…"></textarea>
    </div>
  </div>
</section>
```

**When not to render one.** A question you can answer by reading the code is not open — answer it.
A question with no consequence is trivia. Render the ones where the answer changes what gets built,
and say what happens if nobody answers.

---

## 15. Block: decision trail (scroll mode, a finished diff)

**Scope note — §13's retrospective counterpart.** A decision card renders a commitment a plan
has made. The trail renders the commitments a *finished diff carries out*, so a reviewer can
tell a deliberate choice from an accident before reading the hunks. It sits right after the
overview (§3) in a scroll (§16 and §17 order it against the seam and the sitting plan). A deck has
no trail; it carries the same decisions as quote cards, after the example below.

**Every entry is cited; the code is derived.** What counts as a source, and why there is no
`asserted` entry, is `visual-rendering-core.md` §1. Show each entry's source with §11's
`.oc-cited` / `.oc-src` treatment. The trail never restates what a line does; the callouts it
links to do that, grounded in the real hunk.

**Each entry links to the callouts that carry it out, and each of those callouts names it
back.** The links are anchors to the callout cards (`#callout-c-<file-slug>-L<line>`), and the
card's `data-decision` (§6) names the entry's id. An entry no callout carries out is a finding,
not an entry: either the diff skipped the decision, which the overview's risk paragraph says,
or a load-bearing line is missing its callout. Add the callout.

**List 5–8.** The trail is a reading aid, not a census: list the commitments a reviewer would
otherwise have to reconstruct, the ones that rule something out. With fewer than three, skip
the block and name them in the overview. Past eight, the trail has become a second PR body.

Entries take the `dc-<decision-slug>` id (`visual-rendering-core.md` §4), the same id a plan's
§13 card used for the same decision, and a note field, so a response serializes as
`decision#dc-<slug>: "…"`. A finished-diff recap renders no §13 cards, so the id is unique on
the page; the entry's element id is `trail-dc-<slug>`, so the callout's `serves dc-<slug>`
meta line can link back to it.

```html
<style>
  /* decision-trail primitives (§15) — same tokens; paste §11's .oc-cited / .oc-src too */
  .dt-list{list-style:none;margin:0;padding:0;border:1px solid var(--border);
    border-radius:var(--r3);background:var(--bg-elev);box-shadow:var(--shadow);overflow:hidden}
  .dt-entry{display:grid;gap:var(--s2);padding:var(--s3) var(--s4);border-top:1px solid var(--border)}
  .dt-entry:first-child{border-top:none}
  .dt-name{font-family:var(--mono);font-size:13px;font-weight:600;color:var(--fg)}
  .dt-impl{font-family:var(--mono);font-size:11px;color:var(--fg-muted)}
  .dt-impl a{color:var(--accent)}
  .dt-note{box-sizing:border-box;width:100%;padding:4px 7px;border-radius:var(--r1);
    border:1px solid var(--border);background:var(--bg);color:var(--fg);
    font-family:var(--sans);font-size:11.5px;outline:none}
</style>

<section id="sec-trail" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">02</span> &nbsp;Decisions this change carries out</div>
  <ol class="dt-list">
    <li id="trail-dc-server-side-sessions" class="dt-entry" data-feedback-id="dc-server-side-sessions" data-feedback-kind="decision">
      <span class="dt-name">Sessions stay server-side</span>
      <span class="oc-cited">Each request looks its token up in the token store; nothing session-shaped reaches the client.<span class="oc-src">PRD § Implementation Decisions: “Session state lives server-side, keyed by session id.”</span></span>
      <span class="dt-impl">carried out at <a href="#callout-c-session-ts-L33" onclick="setActive('c-session-ts-L33')">session.ts:33</a></span>
      <textarea class="dt-note" data-feedback-note placeholder="Response to this decision…"></textarea>
    </li>
    <li id="trail-dc-refuse-expired-tokens" class="dt-entry" data-feedback-id="dc-refuse-expired-tokens" data-feedback-kind="decision">
      <span class="dt-name">An expired token is refused, never refreshed in place</span>
      <span class="oc-cited">The request gets a 401 and the client signs in again; nothing extends the token on the server.<span class="oc-src">PR review thread on session.ts:34: “Refreshing here hides the expiry from the client. Send 401 and let it re-auth.”</span></span>
      <span class="dt-impl">carried out at <a href="#callout-c-session-ts-L34" onclick="setActive('c-session-ts-L34')">session.ts:34</a></span>
      <textarea class="dt-note" data-feedback-note placeholder="Response to this decision…"></textarea>
    </li>
  </ol>
</section>
```

The example shows two entries to keep the markup short. A real trail lists five to eight.

**In a deck: quote cards.** Where a decision was made in someone's words (a review comment, an
issue comment, a PRD line), the deck shows those words verbatim on the screen where the change
they caused appears, so the *why* sits next to the change instead of behind a link. One card
per comment, in the order they were written, each with its author, its date, and a link to the
comment. Quote only what was said; a decision nobody wrote down is the screen's lede, not a
card. A quote passes through redaction (`visual-rendering-core.md` §2) first. Each card takes
the id `quote-<slug>`, slugged by the decision, not the person.

```html
<blockquote class="dk-quote" data-feedback-id="quote-refuse-expired-tokens" data-feedback-kind="quote">
  <p>Refreshing here hides the expiry from the client. Send 401 and let it re-auth.</p>
  <footer>reviewer, PR review thread on session.ts:34 · <a href="#">the comment</a></footer>
</blockquote>
<style>
  .dk-quote{margin:var(--s4) 0 0;max-width:var(--measure);padding:var(--s3) var(--s4);border-left:3px solid var(--accent);
    background:var(--bg-subtle);border-radius:0 var(--r2) var(--r2) 0;font-size:14px;line-height:1.6}
  .dk-quote p{margin:0;color:var(--fg)} .dk-quote footer{margin-top:var(--s2);font-size:11.5px;color:var(--fg-muted)}
</style>
```

---

## 16. Block: seam (multi-repo mode)

**Scope note: the block for the line between two repositories.** A multi-repo recap
(`/visual-recap` §1, one `<repo-path>@<base>..<head>` scope per repository) exists for the
findings no single-repo recap can hold: a status value spelled differently on each side, a cap
both sides enforce that must change together, an outcome one side keys by id while the other
returns an ordered list. Each repository's own blocks (§3–§9) read fine on their own. The seam
block puts the two sides of one contract next to each other, so the disagreement is something
the reader sees instead of something they have to remember from two pages back. **It is
required in multi-repo mode** and comes right after the overview (and the sitting plan, §17,
when there is one), before either repository's files. When the recap also carries a decision trail (§15), the seam comes first and the trail
follows it: the seam is the reason the mode exists. A single-repo recap never renders it.

It has two parts, always in this order:

1. **The comparison**: one table per contract that crosses the seam (a route, a queue message,
   an event). One row per field, error code, or limit, with what the sending side puts on the
   wire beside what the accepting side checks. A row whose sides disagree carries
   `data-agree="no"` and the `--del` wash; agreeing rows stay unwashed, so the disagreement is
   the only thing that stands out (Tufte: the smallest effective difference).
2. **The findings**: the comparison shows *what* differs; a finding says *why it matters*. Each
   one takes exactly one chip:
   - **`mismatch`**: the sides disagree today. A value one sends that the other rejects, a field
     one requires that the other never sends, a limit that differs.
   - **`fragile`**: the sides agree today, but only because the same fact is written twice. A cap
     enforced on both sides, an enum copied rather than shared. Change one and the other breaks
     with nothing failing at build time.
   - **`planned`**: a mismatch a later slice or issue already covers. It still renders, because
     a reader who sees the disagreement in the comparison and no finding for it cannot tell a
     known gap from a missed one. It cites the slice or issue that covers it.

**Every row and every finding cites a line on both sides.** Each cite is
`<repo>:<path>:<line>`, read at that scope's head with `git -C <repo> show <head>:<path>`, and
the line may be one the diff never touched: the accepting side's validator is often unchanged
code, and it is exactly the code the reader needs. This is the Grounding Rule
(`visual-rendering-core.md` §1) applied per side; the model still writes only the finding's
note. **A finding you can cite on one side only is not a seam finding.** It is an ordinary
callout in that repository's §6 block. When a side does not handle the field at all, its cell
says so (`not sent`, `not checked`) and cites the line where it would have to be: the request
builder, the validation rules.

**Ids.** The comparison carries `seam-<contract-slug>` (`seam-post-refunds`) and each finding
`sf-<finding-slug>` (`sf-status-spelling`), both registered in `visual-rendering-core.md` §4.
Slug the finding by its subject, never by its chip: a `planned` finding that a later run finds
fixed keeps its id, so the reviewer's note still attaches to it.

```html
<style>
  /* seam primitives (§16): same tokens, no new palette */
  .sm{border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);overflow:hidden}
  .sm-head,.sm-row{display:grid;grid-template-columns:minmax(0,.8fr) minmax(0,1fr) minmax(0,1fr);
    gap:var(--s3);padding:6px var(--s4);align-items:start}
  .sm-head{font-size:11px;font-weight:600;color:var(--fg-muted);border-bottom:1px solid var(--border)}
  .sm-row{font-family:var(--mono);font-size:12.5px;color:var(--fg);border-left:2px solid transparent}
  .sm-row[data-agree="no"]{border-left-color:var(--del);background:var(--del-bg)}
  .sm-cite,.sf-cite{display:block;font-size:11px;color:var(--fg-muted)}
  .sf{border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);
    padding:var(--s4);margin-top:var(--s3)}
  .sf-chip{border:1px solid currentColor;border-radius:999px;padding:2px 9px;
    font-size:10px;font-weight:600;margin-right:var(--s2)}
  .sf-mismatch{color:var(--del)} .sf-fragile{color:var(--risk)} .sf-planned{color:var(--fg-muted)}
  .sf-sides{display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:var(--s3);
    margin-top:var(--s3);font-family:var(--mono)}
  .sf-note{display:block;width:100%;box-sizing:border-box;margin-top:var(--s3);padding:4px 7px;
    border-radius:var(--r1);border:1px solid var(--border);background:var(--bg);color:var(--fg);
    font-family:var(--sans);font-size:11.5px}
</style>
```

```html
<section id="sec-seam" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">02</span> &nbsp;The seam: web → billing</div>

  <div class="sm" data-feedback-id="seam-post-refunds" data-feedback-kind="seam">
    <div class="sm-head"><span>POST /refunds</span><span>web sends</span><span>billing accepts</span></div>
    <div class="sm-row" data-agree="no"><span>status</span><span>'CANCELED'<span class="sm-cite">web:src/refunds/client.ts:41</span></span><span>in: pending, cancelled<span class="sm-cite">billing:app/Http/Requests/RefundRequest.php:22</span></span></div>
    <div class="sm-row"><span>items</span><span>array · max 50<span class="sm-cite">web:src/refunds/limits.ts:3</span></span><span>array · max:50<span class="sm-cite">billing:app/Http/Requests/RefundRequest.php:24</span></span></div>
    <div class="sm-row" data-agree="no"><span>200 outcomes</span><span>reads Record&lt;id, Outcome&gt;<span class="sm-cite">web:src/refunds/client.ts:58</span></span><span>returns Outcome[] (ordered)<span class="sm-cite">billing:app/Http/Controllers/RefundController.php:37</span></span></div>
    <textarea class="sf-note" data-feedback-note placeholder="Note on this contract…"></textarea>
  </div>

  <div class="sf" data-feedback-id="sf-status-spelling" data-feedback-kind="seam-finding">
    <span class="sf-chip sf-mismatch">mismatch</span><b>Every canceled refund fails validation.</b>
    web sends the American spelling and billing's rule lists the British one, so the request is a 422 before any refund logic runs.
    <div class="sf-sides"><span class="sf-cite">web:src/refunds/client.ts:41</span><span class="sf-cite">billing:app/Http/Requests/RefundRequest.php:22</span></div>
    <textarea class="sf-note" data-feedback-note placeholder="Your note…"></textarea>
  </div><!-- /finding -->

  <div class="sf" data-feedback-id="sf-items-cap" data-feedback-kind="seam-finding">
    <span class="sf-chip sf-fragile">fragile</span><b>The 50-item cap is written twice.</b>
    Both sides agree today. Raise one and the other rejects or truncates, and no build or test in either repository fails.
    <div class="sf-sides"><span class="sf-cite">web:src/refunds/limits.ts:3</span><span class="sf-cite">billing:app/Http/Requests/RefundRequest.php:24</span></div>
    <textarea class="sf-note" data-feedback-note placeholder="Your note…"></textarea>
  </div><!-- /finding -->

  <div class="sf" data-feedback-id="sf-outcome-shape" data-feedback-kind="seam-finding">
    <span class="sf-chip sf-planned">planned</span><b>web reads outcomes by id; billing returns a list.</b>
    Slice 3 of the PRD switches web to the ordered list, so this disagreement is known and scheduled, not missed.
    <div class="sf-sides"><span class="sf-cite">web:src/refunds/client.ts:58</span><span class="sf-cite">billing:app/Http/Controllers/RefundController.php:37</span></div>
    <textarea class="sf-note" data-feedback-note placeholder="Your note…"></textarea>
  </div><!-- /finding -->
</section>
```

The `planned` finding's covering slice belongs in its note, linked when it has a URL; that link
is the finding's evidence that the gap is known, and a `planned` chip without one is an
`asserted` claim (`visual-rendering-core.md` §1) wearing a settled chip's color.

**When not to render a finding.** A row that agrees and duplicates nothing gets no finding: the
comparison already shows it, and a finding per row rebuilds the table as prose. Render the rows
where the sides disagree, or agree only by copy.

**In a deck.** A multi-repo deck carries the seam too, and it opens the mechanism group (§D5):
the seam is where the changes on each side have to fit, so it comes after the reader has seen
the changes and before the aftermath. **One screen per contract.** A contract's comparison and
its findings share that screen, because Rule 1 (§D2) forbids a comparison that spans screens;
a second contract gets its own screen. The blocks are this section's `.sm` and `.sf` markup and
ids, unchanged, placed in the screen's block slot (§D4). The screen's overline names the seam
(`THE SEAM · WEB → BILLING`), and every pane on it that shows code puts the repository in front
of the path (`.pane-path`: `billing:app/Http/Requests/RefundRequest.php:22`), because two
repositories share file names:

```html
<section class="screen" id="seam-post-refunds" hidden>
  <p class="ovl">THE SEAM · WEB → BILLING</p>
  <h1>web and billing spell a refund's canceled status differently.</h1>
  <p class="lede">A <b>seam</b> is the line between the two repositories: what web puts on the wire
     beside what billing checks. 1&ndash;3 sentences, every domain term glossed on first use.</p>
  <!-- this section's .sm comparison for POST /refunds, then its .sf findings, verbatim -->
</section>
```

The rail lists each seam screen under the mechanism group, named for its contract.

---

## 17. Block: sitting plan (scroll mode, a diff over one reading budget)

**Scope note: the reading budget as structure, not advice.** The budget
(`visual-rendering-core.md` §5) is a ceiling and a floor: about 100–300 lines of excerpt, 30–60
minutes. A diff whose excerpts need more than one budget can still only be read as one long
page, so the ceiling stays a suggestion. The sitting plan splits that page into **sittings**,
each inside one budget, and lets the reader mark what they have read. Under one budget, skip
it: a plan with one sitting is a table of contents. It comes right after the overview, ahead
of the seam (§16) and the trail (§15), because it is the map of everything below it.

**Group the hunks into sittings, in reading order.** The seam first (§16, in a multi-repo
recap), then failure paths (errors, refusals, rollbacks), then concurrency (locks,
transactions, ordering), then the remaining changes, then tests. Each sitting is complete:
every hunk it names is rendered in full in its §6 card, never sampled (Cohen's rule, the same
one §12 applies to a population). A sitting lists its hunks by the anchor of each hunk's first
callout and states its size in excerpt lines, counted from the excerpts, not estimated.

**Reviewed state belongs to the reader, in their browser.** Each hunk in a sitting carries a
checkbox; checking it counts toward that sitting's `n of m reviewed`, shown on the sitting and
again in the rail (§2), so the reader sees where they stopped before scrolling. The state is a
per-reader convenience, so it is held in `localStorage` under the recap's slug, and every read
and write is wrapped in `try`/`catch`: storage can be blocked, empty, or throw (a private
window, cleared site data, a sandboxed preview). When it does, the page still counts within the
visit and starts at zero next time. Never put reviewed state in the feedback serializer
(`visual-rendering-core.md` §4): it is where the reader is, not what they think, and the
checkboxes carry no `data-feedback-id`.

```html
<style>
  /* sitting-plan primitives (§17): same tokens */
  .st-list{list-style:none;margin:0;padding:0;display:grid;gap:var(--s3)}
  .st{border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);padding:var(--s3) var(--s4)}
  .st-head{display:flex;flex-wrap:wrap;gap:var(--s3);align-items:baseline}
  .st-name{font-weight:600;color:var(--fg)}
  .st-size,.st-count{font-family:var(--mono);font-size:11px;color:var(--fg-muted)}
  .st-hunks{list-style:none;margin:var(--s2) 0 0;padding:0;display:grid;gap:4px;font-family:var(--mono);font-size:12px}
  .st-hunks a{color:var(--accent)}
</style>

<section id="sec-sittings" style="margin-top:var(--s8);scroll-margin-top:var(--s7)">
  <div style="font-size:11px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin-bottom:var(--s4)"><span style="font-family:var(--mono);color:var(--accent)">02</span> &nbsp;Sitting plan</div>
  <ol class="st-list">
    <li id="sitting-failure-paths" class="st" data-sitting="failure-paths">
      <div class="st-head"><span class="st-name">1 · Failure paths</span><span class="st-size">140 excerpt lines</span><span class="st-count" data-sitting-count>0 of 2 reviewed</span></div>
      <ul class="st-hunks">
        <li><label><input type="checkbox" data-reviewed="c-session-ts-L34" onchange="markReviewed(this)"> <a href="#callout-c-session-ts-L34">session.ts:34</a></label></li>
        <li><label><input type="checkbox" data-reviewed="c-app-ts-L18" onchange="markReviewed(this)"> <a href="#callout-c-app-ts-L18">app.ts:18</a></label></li>
      </ul>
    </li>
    <li id="sitting-session-store" class="st" data-sitting="session-store">
      <div class="st-head"><span class="st-name">2 · The session store</span><span class="st-size">210 excerpt lines</span><span class="st-count" data-sitting-count>0 of 1 reviewed</span></div>
      <ul class="st-hunks">
        <li><label><input type="checkbox" data-reviewed="c-session-ts-L33" onchange="markReviewed(this)"> <a href="#callout-c-session-ts-L33">session.ts:33</a></label></li>
      </ul>
    </li>
  </ol>
</section>

<!-- the rail's progress indicator: one line per sitting, under §2's Contents nav -->
<div style="display:grid;gap:4px;margin-top:var(--s4);font-size:12px;color:var(--fg-muted)">
  <div style="font-size:10px;font-weight:600;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint)">Sittings</div>
  <a href="#sitting-failure-paths" style="color:inherit;text-decoration:none">1 · Failure paths <span data-sitting-progress="failure-paths" style="font-family:var(--mono)">0 of 2 reviewed</span></a>
  <a href="#sitting-session-store" style="color:inherit;text-decoration:none">2 · The session store <span data-sitting-progress="session-store" style="font-family:var(--mono)">0 of 1 reviewed</span></a>
</div>

<script>
  // §17: reviewed state is per reader. Storage can be blocked or throw; the page counts without it.
  // RECAP_SLUG is not declared by every page; an undeclared name would throw at load, so fall back to the path.
  const SIT_KEY = 'visual-recap:' + (typeof RECAP_SLUG === 'string' ? RECAP_SLUG : location.pathname) + ':reviewed';
  let reviewed = new Set();
  try { reviewed = new Set(JSON.parse(localStorage.getItem(SIT_KEY) || '[]')); } catch (_) {}
  function saveReviewed(){
    try { localStorage.setItem(SIT_KEY, JSON.stringify([...reviewed])); } catch (_) {}
  }
  function renderSittings(){
    document.querySelectorAll('[data-sitting]').forEach(st => {
      const boxes = [...st.querySelectorAll('[data-reviewed]')];
      boxes.forEach(b => { b.checked = reviewed.has(b.dataset.reviewed); });
      const label = boxes.filter(b => b.checked).length + ' of ' + boxes.length + ' reviewed';
      st.querySelector('[data-sitting-count]').textContent = label;
      const rail = document.querySelector('[data-sitting-progress="' + st.dataset.sitting + '"]');
      if (rail) rail.textContent = label;
    });
  }
  function markReviewed(box){
    if (box.checked) reviewed.add(box.dataset.reviewed); else reviewed.delete(box.dataset.reviewed);
    saveReviewed();
    renderSittings();
  }
  renderSittings();
</script>
```

The example shows two sittings to keep the markup short. A real plan has as many as the
budget needs, each one sized from its own excerpts.

---

## 18. Block: staged scene (forward-looking)

**Scope note: the block for order.** §5's diagram shows what connects to what. A staged scene
shows what happens first, what happens next, and how the same picture differs between a plan's
views: one picture of boxes, chips, and arrows, drawn once per **view**, each view in its own
frame with numbered steps. Pressing Next or Play moves that one view forward: a box lights up,
its text changes, a dot moves to where the work is, and the caption says what happened and what
the step rests on. Beside every frame the same steps are a plain numbered list, always visible.
It draws a plan's order, for the plan subjects `/visual-recap` Step 1 names, and one shape of
finished diff: a change that moves one item across several hops, drawn as *follow one item*
(below). When that path is a straight line, a finished diff's or a plan's, it takes *the hop-list
form* at the end of this block instead of the picture.

**When to draw one.** The plan states an order: steps of a mechanism, a build order, a before
and an after that each happen in sequence. A plan with no ordered steps gets a §5 diagram or
prose, and the page says which. A picture that needs more boxes than can be placed by hand at
reading size, at the width of one frame, is a §5 Mermaid graph. One to three views; which views
a subject gets is `/visual-recap` Step 1's.

**Views are co-visible frames.** Every view is a real, visible `<section>`: side by side when
two fit, stacked when they do not (§7, §10, §D2 Rule 1). No tab, toggle, or handler changes
which view shows. Motion runs inside a frame; the comparison between frames stays a glance or a
scroll.

**Read `visual-rendering-core.md` §1 "Forward-looking blocks" before rendering this.** It is
the block's defining constraint. A step is a cell and a view is an option: each step shows its
source or the `asserted` treatment, each view states its split, and that section's floor and
chip bar apply to each view unchanged. A chipped view carries `vr-scene-chip` in its header. An
example value follows the same section's rule: `data-example` on the value, the `example
values` label in that frame, and an asserted step where the value appears. A field the plan
never named stays unnamed in the picture ("a field, not yet named"); never invent the name.

**The data.** One JSON block per scene, inside its figure:

| Key | Holds |
|---|---|
| `id` | the slug. The figure's id is `scene-<slug>` and a view's is `scene-<slug>/<view id>` (`visual-rendering-core.md` §4) |
| `w`, `h`, `aria` | the canvas, drawn to read at the width of one frame, and one sentence saying what the picture shows |
| `items` | `k` (`node`, `chip`, `edge`, `box`, `label`), `id`, `x`, `y`, `w`, `h`, `t` (title), `s` (subtitle), `only` (comma-separated view ids, absent for every view), `isNew` (a fixed `NEW` tag, `vr-scene-new`). An edge runs from `x,y` to `x+w,y+h` |
| `views` | `id`, `label`, `sub`, `tone` (`fail`, `ok`, `risk`), `init`, and `steps` |
| a step | `c` (the caption), `src` (ids of blocks on this page, `file:line`, or an issue and its section), `asserted`, `set` (item id to state), `text` (`<item id>.t` or `<item id>.s` to new text), `at` (the item the dot rests on) |

A state is one of `focus`, `ok`, `fail`, `risk`, `maybe`, `dim`, `new`, or `""` to clear it, and
each draws the mark the key shows, so color is never the only signal. A view at step *n* is
`init` plus steps 0 to *n*, applied in order. Nothing else is stored.

**The markup is the last frame.** Author each view's SVG, caption, and list in the document as
that view stands after its last step, with one `<g data-item>` per item the view shows, each on
one line. With the script removed the page still shows every frame and every list. With it, each
view opens on its first step and waits for the reader. Text from an issue or a conversation goes
through redaction (`visual-rendering-core.md` §2), is HTML-escaped in the markup, and writes `<`
as `\u003c` in the JSON.

**Follow one item: the finished-diff mapping.** A finished diff whose behavior is a path (a
request built on one side of a seam and checked on the other, a record passing through
layers) is hard to read hunk by hunk, because no hunk shows the order. This scene follows one
item through that path, and it is how a deck teaches a reader still learning the domain
(`/visual-recap` Step 1). Draw it only when the diff touches two or more hops of one path. Its
rules:

- **One step per hop the diff touches**, in the order the item reaches them. A hop the diff did
  not change but the item still passes through (often the accepting side's validator) is a step
  too, and cites the unchanged line, as §16 does.
- **Each step's first source is the hop**: the `file:line` of the hunk or line that handles it,
  written `<repo>:<path>:<line>` in multi-repo mode. It is read from the diff, so it is derived
  (`visual-rendering-core.md` §1, *a finished-diff scene grades the hop and the value apart*).
  The before view cites lines at the base ref; the after view cites them at the head.
- **Each value the item carries is cited or an example.** A value taken from a fixture or test
  in the diff cites that `file:line` as the step's second source. Any other value carries
  `data-example` in the markup, the frame says `example values` on its face, and the step that
  shows it is asserted, as §18's example-value rule above already says.
- **Before and after are two co-visible views**, `before` and `after`, with a `fail` or `risk`
  tone on the side that misbehaves. Never one view whose steps flip between them. A hop list
  shows both inside the card where they split instead (*The hop-list form*, below).

The data takes the same keys as a plan's scene. A finished-diff scene's steps, from the §16
example's refund:

```json
{"id": "refund-follow", "w": 340, "h": 250, "aria": "One canceled refund, from web's request builder through billing's validator to billing's ledger, before and after the change.",
 "items": [
  {"k": "node", "id": "web", "x": 40, "y": 20, "w": 260, "h": 46, "t": "web", "s": "builds the refund request"},
  {"k": "edge", "id": "wire", "x": 170, "y": 66, "w": 0, "h": 36},
  {"k": "node", "id": "rules", "x": 40, "y": 102, "w": 260, "h": 46, "t": "billing", "s": "validates the request"},
  {"k": "edge", "id": "handoff", "x": 170, "y": 148, "w": 0, "h": 36},
  {"k": "node", "id": "ledger", "x": 40, "y": 184, "w": 260, "h": 46, "t": "billing ledger", "s": "records the refund"}],
 "views": [
  {"id": "before", "label": "Before", "sub": "at the base ref", "tone": "fail", "init": {}, "steps": [
   {"c": "web sends the refund with status 'canceled'.", "src": ["web:src/refunds/client.ts:41", "web:tests/refunds/client.test.ts:18"], "asserted": false, "set": {"web": "focus"}, "at": "web"},
   {"c": "billing's rule lists only 'cancelled', so the request is a 422.", "src": ["billing:app/Http/Requests/RefundRequest.php:22"], "asserted": false, "set": {"web": "", "rules": "fail"}, "at": "rules"},
   {"c": "Nothing reaches the ledger.", "src": ["billing:app/Http/Controllers/RefundController.php:37"], "asserted": false, "set": {"ledger": "dim"}, "at": "rules"}]},
  {"id": "after", "label": "After", "sub": "at the head", "tone": "ok", "init": {}, "steps": [
   {"c": "web sends the refund with status 'canceled'.", "src": ["web:src/refunds/client.ts:41", "web:tests/refunds/client.test.ts:18"], "asserted": false, "set": {"web": "focus"}, "at": "web"},
   {"c": "billing's rule now lists 'canceled', so the request passes.", "src": ["billing:app/Http/Requests/RefundRequest.php:22"], "asserted": false, "set": {"web": "", "rules": "ok"}, "at": "rules"},
   {"c": "The ledger records it as refund r_1042.", "src": ["billing:app/Http/Controllers/RefundController.php:37"], "asserted": true, "set": {"rules": "", "ledger": "ok"}, "at": "ledger"}]}]}
```

The first two steps of each view carry values the diff's own test fixes, so they are cited. The
refund id in the last step appears nowhere in the diff, so it is an example value: the step is
asserted, the id carries `data-example` in the markup, and the after frame says `example values`.
The markup, the list, and the script are the plan example's below, unchanged.

**The worked example is the plan in chrislacey89/skills#798, as it was written.** Copy the style
once per page, a figure per scene, and the script once, after the last figure.

```html
<style>
  /* staged-scene primitives (§18): §1 tokens only */
  .vr-scene{margin:0;font-family:var(--sans);color:var(--fg)}
  .vr-scene-title{font-size:15px;font-weight:650;margin-bottom:var(--s3)}
  .vr-scene-key{display:flex;flex-wrap:wrap;gap:var(--s2) var(--s4);align-items:center;
    font-size:13px;color:var(--fg-muted);margin-bottom:var(--s3)}
  .vr-scene-key>span{display:inline-flex;align-items:center;gap:var(--s2)}
  .vr-scene-sw{display:inline-flex;align-items:center;justify-content:center;min-width:28px;height:20px;
    padding:0 var(--s1);border:2px solid currentColor;border-radius:var(--r1);
    background:var(--bg-elev);font:700 11px/1 var(--mono)}
  .vr-scene-sw[data-state="maybe"]{border-style:dashed}
  .vr-scene-sw[data-state="dim"]{border-style:dotted}
  .vr-scene-sw.is-dot{min-width:0;width:12px;height:12px;padding:0;border-radius:999px;background:var(--accent);color:var(--accent)}

  /* one rule per state, shared by the key's swatches and the marks they explain */
  .vr-scene [data-item]{color:var(--border-strong)}
  .vr-scene [data-state="focus"]{color:var(--accent)}
  .vr-scene [data-state="ok"]{color:var(--add)}
  .vr-scene [data-state="fail"]{color:var(--del)}
  .vr-scene [data-state="risk"]{color:var(--risk)}
  .vr-scene [data-state="maybe"]{color:var(--fg-muted)}
  .vr-scene [data-state="dim"]{color:var(--fg-faint)}
  .vr-scene [data-state="new"]{color:var(--flag-new)}

  /* frames wrap: side by side when two fit, stacked when they do not, one scale for all */
  .vr-scene-views{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,340px),1fr));
    gap:var(--s4);align-items:start;margin-top:var(--s3)}
  .vr-scene-view{min-width:0;padding:var(--s3);border:1px solid var(--border);
    border-top:3px solid var(--border-strong);border-radius:var(--r3);background:var(--bg-elev)}
  .vr-scene-view[data-tone="fail"]{border-top-color:var(--del)}
  .vr-scene-view[data-tone="ok"]{border-top-color:var(--add)}
  .vr-scene-view[data-tone="risk"]{border-top-color:var(--risk)}
  .vr-scene-head{display:flex;flex-wrap:wrap;gap:var(--s1) var(--s2);align-items:baseline;min-height:40px;font-size:13px}
  .vr-scene-sub{color:var(--fg-muted)}
  .vr-scene-split{margin-left:auto;font:10.5px var(--mono);color:var(--fg-muted)}
  .vr-scene-chip{padding:1px var(--s2);border:1px solid var(--risk);border-radius:999px;
    color:var(--risk);font:700 10px var(--mono)}

  .vr-scene-view svg{display:block;width:100%;max-width:480px;height:auto;margin:0 auto;overflow:visible}
  .vr-scene-sh{fill:var(--bg-subtle);stroke:currentColor;stroke-width:1.5}
  [data-kind="box"]>.vr-scene-sh{fill:none;stroke-dasharray:7 4}
  [data-state]:not([data-state=""])>.vr-scene-sh{stroke-width:2.5}
  [data-state="maybe"]>.vr-scene-sh{stroke-dasharray:6 4}
  [data-state="dim"]>.vr-scene-sh{stroke-dasharray:2 4}
  .vr-scene-hd{fill:currentColor}
  .vr-scene-g{fill:currentColor;text-anchor:end;font:700 12px var(--mono)}
  .vr-scene-new{fill:var(--flag-new);font:700 10px var(--mono)}
  .vr-scene-ex{fill:var(--risk);font:700 11px var(--mono)}
  .vr-scene text[data-slot]{fill:var(--fg-muted);font:600 11px var(--sans)}
  .vr-scene-tx{height:100%;display:flex;flex-direction:column;justify-content:center;
    padding:0 26px;text-align:center;line-height:1.25;color:var(--fg)}
  .vr-scene-tx b{font-size:13px;font-weight:600}
  .vr-scene-tx span{font-size:11px;color:var(--fg-muted)}
  .vr-scene [data-example]{font-style:italic;text-decoration:underline dashed var(--risk)}
  .vr-scene-dot{fill:var(--accent);stroke:var(--bg-elev);stroke-width:2}

  .vr-scene-ctl{display:flex;gap:var(--s2);margin-top:var(--s2)}
  .vr-scene-ctl button{padding:var(--s1) var(--s3);border:1px solid var(--border-strong);
    border-radius:var(--r2);background:var(--bg-subtle);color:var(--fg);font:12px var(--sans);cursor:pointer}
  .vr-scene-cap{min-height:88px;margin:var(--s2) 0;padding:var(--s2) var(--s3);
    border-left:2px solid var(--accent);font-size:13px;line-height:1.5}
  .vr-scene-cap[data-asserted="true"]{border-left:2px dashed var(--risk);color:var(--fg-muted);font-style:italic}
  .vr-scene-n{display:block;font:700 10.5px var(--mono);color:var(--fg-muted)}
  .vr-scene-src{display:block;font:10.5px var(--mono);color:var(--fg-muted);font-style:normal;overflow-wrap:anywhere}
  .vr-scene-steps{margin:0;padding-left:var(--s5);font-size:12.5px;line-height:1.45}
  .vr-scene-steps li{padding:var(--s1) var(--s2);border-left:2px solid var(--fg-faint);margin-bottom:var(--s1)}
  .vr-scene-steps li.asserted{border-left:2px dashed var(--risk);color:var(--fg-muted);font-style:italic}
  .vr-scene-steps li[aria-current="step"]{background:var(--accent-dim)}
  .vr-scene-note{display:block;width:100%;margin-top:var(--s2);padding:4px 7px;border:1px solid var(--border);
    border-radius:var(--r1);background:var(--bg);color:var(--fg);font:11.5px var(--sans)}

  /* motion starts with the reader's first press, never on load */
  [data-moving] [data-item]{transition:color .3s ease}
  [data-moving] .vr-scene-dot{transition:transform .4s ease}
  @media (prefers-reduced-motion: reduce){
    .vr-scene *,.vr-scene *::before,.vr-scene *::after{transition:none!important;animation:none!important}
  }
</style>

<figure class="vr-scene" data-feedback-id="scene-plan-in-order" data-feedback-kind="scene">
  <figcaption class="vr-scene-title">How a plan's order reaches its reader</figcaption>
  <div class="vr-scene-key">
    <span><span class="vr-scene-sw" data-state="focus">▸</span>here now</span>
    <span><span class="vr-scene-sw" data-state="ok">✓</span>works</span>
    <span><span class="vr-scene-sw" data-state="fail">✕</span>breaks</span>
    <span><span class="vr-scene-sw" data-state="risk">!</span>at risk</span>
    <span><span class="vr-scene-sw" data-state="maybe">?</span>assumed</span>
    <span><span class="vr-scene-sw" data-state="dim">–</span>in the background</span>
    <span><span class="vr-scene-sw" data-state="new">NEW</span>added by the plan</span>
    <span><span class="vr-scene-sw is-dot"></span>where the work is</span>
    <span><i data-example>underlined</i>an example value</span>
  </div>
  <textarea class="vr-scene-note" data-feedback-note placeholder="Response to the whole scene…"></textarea>
  <div class="vr-scene-views">
    <section class="vr-scene-view" data-view="today" data-tone="fail" data-feedback-id="scene-plan-in-order/today" data-feedback-kind="scene-view">
      <div class="vr-scene-head"><b>✕ Today</b><span class="vr-scene-sub">the problem</span><span class="vr-scene-split">3 cited · 0 asserted</span></div>
      <svg role="img" viewBox="0 0 340 300" aria-label="Today a plan reaches the reader as a diagram, and the reader rebuilds the order from prose.">
        <g data-item="page" data-kind="box" data-state=""><rect class="vr-scene-sh" x="30" y="88" width="280" height="204" rx="12"/><text data-slot="t" x="40" y="105">the page</text><text class="vr-scene-g" x="304" y="105"></text></g>
        <g data-item="down" data-kind="edge" data-state=""><line class="vr-scene-sh" x1="170" y1="74" x2="170" y2="104"/><polygon class="vr-scene-hd" points="165,104 175,104 170,112"/><text class="vr-scene-g" x="164" y="86"></text></g>
        <g data-item="order-from" data-kind="edge" data-state=""><line class="vr-scene-sh" x1="170" y1="160" x2="170" y2="176"/><polygon class="vr-scene-hd" points="165,176 175,176 170,184"/><text class="vr-scene-g" x="164" y="176"></text></g>
        <g data-item="reader" data-kind="label" data-state=""><text data-slot="t" x="186" y="176">the reader gets</text><text class="vr-scene-g" x="300" y="176"></text></g>
        <g data-item="plan" data-kind="node" data-state=""><rect class="vr-scene-sh" x="50" y="28" width="240" height="46" rx="8"/><foreignObject x="50" y="28" width="240" height="46"><div class="vr-scene-tx"><b data-slot="t">The plan</b><span data-slot="s">a shape, a PRD, or slices</span></div></foreignObject><text class="vr-scene-g" x="284" y="43"></text></g>
        <g data-item="picture" data-kind="node" data-state="risk"><rect class="vr-scene-sh" x="50" y="112" width="240" height="48" rx="8"/><foreignObject x="50" y="112" width="240" height="48"><div class="vr-scene-tx"><b data-slot="t">Diagram</b><span data-slot="s">what connects to what</span></div></foreignObject><text class="vr-scene-g" x="284" y="127">!</text></g>
        <g data-item="order" data-kind="node" data-state="fail"><rect class="vr-scene-sh" x="50" y="184" width="240" height="48" rx="8"/><foreignObject x="50" y="184" width="240" height="48"><div class="vr-scene-tx"><b data-slot="t">The order</b><span data-slot="s">rebuilt from prose</span></div></foreignObject><text class="vr-scene-g" x="284" y="199">✕</text></g>
        <circle class="vr-scene-dot" r="6" style="transform:translate(50px,208px)"/>
      </svg>
      <p class="vr-scene-cap" aria-live="polite" data-asserted="false"><span class="vr-scene-n">step 3 of 3</span><span class="vr-scene-c">A reader who was not there rebuilds the order from prose.</span><span class="vr-scene-src">chrislacey89/skills#798 Problem</span></p>
      <ol class="vr-scene-steps">
        <li data-src="chrislacey89/skills#798 Problem"><span class="vr-scene-c">A plan reaches its reader as cards and a diagram.</span><span class="vr-scene-src">chrislacey89/skills#798 Problem</span></li>
        <li data-src="chrislacey89/skills#798 Problem"><span class="vr-scene-c">The diagram shows what connects to what, not what happens first.</span><span class="vr-scene-src">chrislacey89/skills#798 Problem</span></li>
        <li data-src="chrislacey89/skills#798 Problem"><span class="vr-scene-c">A reader who was not there rebuilds the order from prose.</span><span class="vr-scene-src">chrislacey89/skills#798 Problem</span></li>
      </ol>
      <textarea class="vr-scene-note" data-feedback-note placeholder="Response to this view…"></textarea>
    </section>

    <section class="vr-scene-view" data-view="choices" data-tone="ok" data-feedback-id="scene-plan-in-order/choices" data-feedback-kind="scene-view">
      <div class="vr-scene-head"><b>✓ Choices</b><span class="vr-scene-sub">added up</span><span class="vr-scene-split">3 cited · 1 asserted</span></div>
      <svg role="img" viewBox="0 0 340 300" aria-label="With the choices added up, the plan is drawn as a staged scene whose order is numbered beside each frame.">
        <text class="vr-scene-ex" x="8" y="16">example values</text>
        <g data-item="page" data-kind="box" data-state=""><rect class="vr-scene-sh" x="30" y="88" width="280" height="204" rx="12"/><text data-slot="t" x="40" y="105">the page</text><text class="vr-scene-g" x="304" y="105"></text></g>
        <g data-item="down" data-kind="edge" data-state=""><line class="vr-scene-sh" x1="170" y1="74" x2="170" y2="104"/><polygon class="vr-scene-hd" points="165,104 175,104 170,112"/><text class="vr-scene-g" x="164" y="86"></text></g>
        <g data-item="order-from" data-kind="edge" data-state="ok"><line class="vr-scene-sh" x1="170" y1="160" x2="170" y2="176"/><polygon class="vr-scene-hd" points="165,176 175,176 170,184"/><text class="vr-scene-g" x="164" y="176">✓</text></g>
        <g data-item="reader" data-kind="label" data-state=""><text data-slot="t" x="186" y="176">the reader gets</text><text class="vr-scene-g" x="300" y="176"></text></g>
        <g data-item="plan" data-kind="node" data-state=""><rect class="vr-scene-sh" x="50" y="28" width="240" height="46" rx="8"/><foreignObject x="50" y="28" width="240" height="46"><div class="vr-scene-tx"><b data-slot="t">The plan</b><span data-slot="s">a shape, a PRD, or slices</span></div></foreignObject><text class="vr-scene-g" x="284" y="43"></text></g>
        <g data-item="picture" data-kind="node" data-state="new"><rect class="vr-scene-sh" x="50" y="112" width="240" height="48" rx="8"/><foreignObject x="50" y="112" width="240" height="48"><div class="vr-scene-tx"><b data-slot="t">Staged scene</b><span data-slot="s">one frame per view</span></div></foreignObject><text class="vr-scene-g" x="284" y="127">NEW</text></g>
        <g data-item="order" data-kind="node" data-state="ok"><rect class="vr-scene-sh" x="50" y="184" width="240" height="48" rx="8"/><foreignObject x="50" y="184" width="240" height="48"><div class="vr-scene-tx"><b data-slot="t">The order</b><span data-slot="s">numbered beside each frame</span></div></foreignObject><text class="vr-scene-g" x="284" y="199">✓</text></g>
        <g data-item="file" data-kind="chip" data-state="dim"><rect class="vr-scene-sh" x="85" y="250" width="170" height="30" rx="15"/><foreignObject x="85" y="250" width="170" height="30"><div class="vr-scene-tx"><b data-slot="t" data-example>recap.html</b></div></foreignObject><text class="vr-scene-g" x="245" y="269">–</text><text class="vr-scene-new" x="98" y="248">NEW</text></g>
        <circle class="vr-scene-dot" r="6" style="transform:translate(85px,265px)"/>
      </svg>
      <p class="vr-scene-cap" aria-live="polite" data-asserted="true"><span class="vr-scene-n">step 4 of 4</span><span class="vr-scene-c">The reader opens one file, recap.html in this example.</span><span class="vr-scene-src">asserted</span></p>
      <ol class="vr-scene-steps">
        <li data-src="chrislacey89/skills#798 Solution"><span class="vr-scene-c">Naming the subject picks a staged scene. There is no flag.</span><span class="vr-scene-src">chrislacey89/skills#798 Solution</span></li>
        <li data-src="chrislacey89/skills#798 Solution"><span class="vr-scene-c">Each view is its own frame, and all are on the page at once.</span><span class="vr-scene-src">chrislacey89/skills#798 Solution</span></li>
        <li data-src="chrislacey89/skills#798 Solution"><span class="vr-scene-c">Beside every frame the same steps are a numbered list.</span><span class="vr-scene-src">chrislacey89/skills#798 Solution</span></li>
        <li class="asserted"><span class="vr-scene-c">The reader opens one file, recap.html in this example.</span><span class="vr-scene-src">asserted</span></li>
      </ol>
      <textarea class="vr-scene-note" data-feedback-note placeholder="Response to this view…"></textarea>
    </section>

    <section class="vr-scene-view" data-view="assumptions" data-tone="risk" data-feedback-id="scene-plan-in-order/assumptions" data-feedback-kind="scene-view">
      <div class="vr-scene-head"><b>! Assumptions</b><span class="vr-scene-sub">where each sits</span><span class="vr-scene-chip">asserted</span><span class="vr-scene-split">1 cited · 2 asserted</span></div>
      <svg role="img" viewBox="0 0 340 300" aria-label="The assumptions sit on the staged scene, on the width of the page that holds it, and on the numbered order.">
        <g data-item="page" data-kind="box" data-state="risk"><rect class="vr-scene-sh" x="30" y="88" width="280" height="204" rx="12"/><text data-slot="t" x="40" y="105">the page</text><text class="vr-scene-g" x="304" y="105">!</text></g>
        <g data-item="down" data-kind="edge" data-state=""><line class="vr-scene-sh" x1="170" y1="74" x2="170" y2="104"/><polygon class="vr-scene-hd" points="165,104 175,104 170,112"/><text class="vr-scene-g" x="164" y="86"></text></g>
        <g data-item="order-from" data-kind="edge" data-state=""><line class="vr-scene-sh" x1="170" y1="160" x2="170" y2="176"/><polygon class="vr-scene-hd" points="165,176 175,176 170,184"/><text class="vr-scene-g" x="164" y="176"></text></g>
        <g data-item="reader" data-kind="label" data-state=""><text data-slot="t" x="186" y="176">the reader gets</text><text class="vr-scene-g" x="300" y="176"></text></g>
        <g data-item="plan" data-kind="node" data-state=""><rect class="vr-scene-sh" x="50" y="28" width="240" height="46" rx="8"/><foreignObject x="50" y="28" width="240" height="46"><div class="vr-scene-tx"><b data-slot="t">The plan</b><span data-slot="s">a shape, a PRD, or slices</span></div></foreignObject><text class="vr-scene-g" x="284" y="43"></text></g>
        <g data-item="picture" data-kind="node" data-state="maybe"><rect class="vr-scene-sh" x="50" y="112" width="240" height="48" rx="8"/><foreignObject x="50" y="112" width="240" height="48"><div class="vr-scene-tx"><b data-slot="t">Staged scene</b><span data-slot="s">co-visible frames, not yet built</span></div></foreignObject><text class="vr-scene-g" x="284" y="127">?</text></g>
        <g data-item="order" data-kind="node" data-state="maybe"><rect class="vr-scene-sh" x="50" y="184" width="240" height="48" rx="8"/><foreignObject x="50" y="184" width="240" height="48"><div class="vr-scene-tx"><b data-slot="t">The order</b><span data-slot="s">the list alone is enough</span></div></foreignObject><text class="vr-scene-g" x="284" y="199">?</text></g>
        <circle class="vr-scene-dot" r="6" style="transform:translate(50px,208px)"/>
      </svg>
      <p class="vr-scene-cap" aria-live="polite" data-asserted="true"><span class="vr-scene-n">step 3 of 3</span><span class="vr-scene-c">With motion off, the list alone is enough to follow the order.</span><span class="vr-scene-src">asserted</span></p>
      <ol class="vr-scene-steps">
        <li data-src="chrislacey89/skills#798 Uncertainty / Confidence"><span class="vr-scene-c">Co-visible frames have not been built.</span><span class="vr-scene-src">chrislacey89/skills#798 Uncertainty / Confidence</span></li>
        <li class="asserted"><span class="vr-scene-c">A frame half a page wide is still large enough to read.</span><span class="vr-scene-src">asserted</span></li>
        <li class="asserted"><span class="vr-scene-c">With motion off, the list alone is enough to follow the order.</span><span class="vr-scene-src">asserted</span></li>
      </ol>
      <textarea class="vr-scene-note" data-feedback-note placeholder="Response to this view…"></textarea>
    </section>
  </div>
<script type="application/json" data-scene>
{"id": "plan-in-order", "w": 340, "h": 300, "aria": "A plan, the picture a reader gets of it, and where its order comes from.",
 "items": [
  {"k": "box", "id": "page", "x": 30, "y": 88, "w": 280, "h": 204, "t": "the page"},
  {"k": "edge", "id": "down", "x": 170, "y": 74, "w": 0, "h": 38},
  {"k": "edge", "id": "order-from", "x": 170, "y": 160, "w": 0, "h": 24},
  {"k": "label", "id": "reader", "x": 186, "y": 176, "t": "the reader gets"},
  {"k": "node", "id": "plan", "x": 50, "y": 28, "w": 240, "h": 46, "t": "The plan", "s": "a shape, a PRD, or slices"},
  {"k": "node", "id": "picture", "x": 50, "y": 112, "w": 240, "h": 48, "t": "Diagram", "s": "what connects to what"},
  {"k": "node", "id": "order", "x": 50, "y": 184, "w": 240, "h": 48, "t": "The order", "s": "rebuilt from prose"},
  {"k": "chip", "id": "file", "x": 85, "y": 250, "w": 170, "h": 30, "t": "recap.html", "only": "choices", "isNew": true}
 ],
 "views": [
  {"id": "today", "label": "Today", "sub": "the problem", "tone": "fail", "init": {"set": {}}, "steps": [
   {"c": "A plan reaches its reader as cards and a diagram.", "src": ["chrislacey89/skills#798 Problem"], "asserted": false, "set": {"plan": "focus"}, "at": "plan"},
   {"c": "The diagram shows what connects to what, not what happens first.", "src": ["chrislacey89/skills#798 Problem"], "asserted": false, "set": {"plan": "", "picture": "risk"}, "at": "picture"},
   {"c": "A reader who was not there rebuilds the order from prose.", "src": ["chrislacey89/skills#798 Problem"], "asserted": false, "set": {"order": "fail"}, "at": "order"}
  ]},
  {"id": "choices", "label": "Choices", "sub": "added up", "tone": "ok", "init": {"set": {}}, "steps": [
   {"c": "Naming the subject picks a staged scene. There is no flag.", "src": ["chrislacey89/skills#798 Solution"], "asserted": false, "set": {"plan": "focus"}, "text": {"picture.t": "Staged scene", "picture.s": "one frame per view"}, "at": "plan"},
   {"c": "Each view is its own frame, and all are on the page at once.", "src": ["chrislacey89/skills#798 Solution"], "asserted": false, "set": {"plan": "", "picture": "new"}, "at": "picture"},
   {"c": "Beside every frame the same steps are a numbered list.", "src": ["chrislacey89/skills#798 Solution"], "asserted": false, "set": {"order-from": "ok", "order": "ok"}, "text": {"order.s": "numbered beside each frame"}, "at": "order"},
   {"c": "The reader opens one file, recap.html in this example.", "src": [], "asserted": true, "set": {"file": "dim"}, "at": "file"}
  ]},
  {"id": "assumptions", "label": "Assumptions", "sub": "where each sits", "tone": "risk", "init": {"set": {}}, "steps": [
   {"c": "Co-visible frames have not been built.", "src": ["chrislacey89/skills#798 Uncertainty / Confidence"], "asserted": false, "set": {"picture": "maybe"}, "text": {"picture.t": "Staged scene", "picture.s": "co-visible frames, not yet built", "order.s": "numbered beside each frame"}, "at": "picture"},
   {"c": "A frame half a page wide is still large enough to read.", "src": [], "asserted": true, "set": {"page": "risk"}, "at": "page"},
   {"c": "With motion off, the list alone is enough to follow the order.", "src": [], "asserted": true, "set": {"order": "maybe"}, "text": {"order.s": "the list alone is enough"}, "at": "order"}
  ]}
 ]}
</script>
</figure>

<script>
  // §18: the one thing kept is each view's current step. Every frame stays on screen.
  (() => {
    const MARK = { focus: '▸', ok: '✓', fail: '✕', risk: '!', maybe: '?', dim: '–', new: 'NEW' };
    const PACE = 2200;
    document.querySelectorAll('figure.vr-scene').forEach(fig => {
      const scene = JSON.parse(fig.querySelector('script[data-scene]').textContent);
      const item = new Map(scene.items.map(i => [i.id, i]));
      scene.views.forEach(v => wire({ view: fig.querySelector('[data-view="' + v.id + '"]'), spec: v, item }));
    });

    function wire({ view, spec, item }){
      const last = spec.steps.length - 1;
      const cap = view.querySelector('.vr-scene-cap');
      const dot = view.querySelector('.vr-scene-dot');
      const ctl = document.createElement('div');
      ctl.setAttribute('class', 'vr-scene-ctl');
      button({ act: 'back', label: 'Back', onPress: () => move(-1) });
      const playButton = button({ act: 'play', label: 'Play', onPress: play });
      button({ act: 'next', label: 'Next', onPress: () => move(1) });
      cap.before(ctl);
      let step = 0, timer = null;
      render();

      function button({ act, label, onPress }){
        const b = document.createElement('button');
        b.setAttribute('type', 'button');
        b.setAttribute('data-act', act);
        b.setAttribute('aria-label', label + ': ' + spec.label);
        b.textContent = label;
        b.addEventListener('click', onPress);
        ctl.append(b);
        return b;
      }
      function move(by){
        stop();
        view.setAttribute('data-moving', '');
        step = Math.min(last, Math.max(0, step + by));
        render();
      }
      function play(){
        if (timer) return stop();
        view.setAttribute('data-moving', '');
        if (step === last) { step = 0; render(); }
        if (step === last) return;
        playButton.textContent = 'Pause';
        timer = setTimeout(tick, PACE);
      }
      function tick(){
        step += 1;
        render();
        if (step < last) timer = setTimeout(tick, PACE); else stop();
      }
      function stop(){
        clearTimeout(timer);
        timer = null;
        playButton.textContent = 'Play';
      }
      // the state at step n is init plus steps 0..n, applied in order
      function render(){
        const set = {}, text = {};
        let at = null;
        [spec.init || {}, ...spec.steps.slice(0, step + 1)].forEach(d => {
          Object.assign(set, d.set);
          Object.assign(text, d.text);
          if (d.at) at = d.at;
        });
        view.querySelectorAll('[data-item]').forEach(g => {
          const id = g.dataset.item, state = set[id] || '';
          g.dataset.state = state;
          g.querySelector('.vr-scene-g').textContent = MARK[state] || '';
          g.querySelectorAll('[data-slot]').forEach(el => {
            el.textContent = text[id + '.' + el.dataset.slot] ?? item.get(id)[el.dataset.slot] ?? '';
          });
        });
        const now = spec.steps[step], src = (now.src || []).join('; ');
        cap.dataset.asserted = now.asserted === true;
        cap.querySelector('.vr-scene-n').textContent = 'step ' + (step + 1) + ' of ' + (last + 1);
        cap.querySelector('.vr-scene-c').textContent = now.c;
        cap.querySelector('.vr-scene-src').textContent =
          now.asserted ? (src ? 'asserted · ' + src : 'asserted') : src;
        view.querySelectorAll('li').forEach((li, i) => {
          if (i === step) li.setAttribute('aria-current', 'step'); else li.removeAttribute('aria-current');
        });
        if (!dot) return;
        const t = item.get(at);
        dot.setAttribute('r', t ? '6' : '0');
        if (t) dot.style.transform = 'translate(' + (t.x + (t.k === 'edge' ? t.w / 2 : 0)) + 'px,' + (t.y + (t.h || 0) / 2) + 'px)';
      }
    }
  })();
</script>
```

**The hop-list form.** A trace whose path is a straight line, no branch and no loop, is drawn as a
hop list: one vertical list of numbered cards, one card per hop, each showing the item's data as
it stands at that hop. A path that branches stays the picture above. The list also serves a plan
that changes what happens to one item, with `Today` and `As specified` in place of `Before` and
`After`.

**Where it starts and ends.** Start where a person or a caller acts, and end where someone sees
the result, even when the diff covers only the middle. A hop outside the diff is a card tagged
`code unchanged`. It cites its own line when there is a checkout of its repository to read,
written `<repo>:<path>:<line>`; otherwise it cites the contract or test that states what crosses
there. A check that neither changes the item nor decides anything about it is not a card: fold it
into the sentence of the hop it guards. Aim for four to seven cards. Past seven, two neighbors are
usually one move: a lookup and the check on its result, or the same read made for two people.

**What each card carries**, in this order:

1. **Where the item is.** `2 · billing`, or `1 · web → billing` when the hop is a call. The left
   border is the color of the party the payload comes from: the sender of a request, the store a
   row sits in, the service that answers. The label names that party, so color is never the only
   signal. A party is a repository or an outside system such as a legacy database. In a trace that
   never leaves one repository it is a layer (the request class, the service, the table), because
   one repository's name on every card says nothing.
2. **One bold sentence: who does what to the item.** `billing checks the status against its
   list.`, never a heading such as `Validation`. Up to two plain sentences may follow, for why the
   hop exists or what it guards. Method names and arguments belong in the payload or the source
   line. Say what happens on this path. What the code used to do belongs in a `Before` branch or
   nowhere: `it no longer asks` sends the reader looking for a version they never saw.
3. **The payload: the item's data in the form it has there.** A request (verb, path, body), a
   table row (a comment naming the table, then `column: value`), the one rule it is checked
   against, a response, or the message a person reads. A call or a lookup shows the question and
   its answer in one panel: the request or query, then `→` and what came back. Show only the
   fields this hop reads or changes, write `…` for the rest, and shorten a long id to the few
   characters that tell it apart. It is data, not a code excerpt: the callouts carry code. Every
   card has one. A hop with no data to show is usually two hops written as one, or no hop at all.
   A field whose name does not say what it holds gets its meaning beside it in every card that
   shows it, `ref2 (the buyer)`, since nobody remembers it from two cards ago; a code a person
   would not know gets the same. A value worked out from another shows how (`week 5, from
   2026-W05`), and an answer that depends on one part of a rule puts that part in `<b>`, so the
   reader never has to solve it.
4. **Both behaviors, at the hop where they split.** That card holds a `Before` branch and an
   `After` branch, both visible, each with its own payload, and the part that differs is marked:
   `<del>` in the old one, `<ins>` in the new one, and nothing else in color. The `Before` branch
   says once how far the old behavior gets (`steps 3 to 6 never run`). From there the list follows
   the new path, and a later card has a `Before` branch only when the old behavior reaches that
   hop too and does something else there, which is usually the last card, where someone sees the
   result. When the whole behavior is new there is no before, and a `Before` that says nothing
   existed is noise. Split the new behavior's own two cases instead, the one that works and the
   one that fails (`data-when="ok"` and `data-when="fail"`), and label each with what happened
   (`Answered`, `The read failed`). That pair wears no `<del>` or `<ins>`, because neither case
   replaces the other.
5. **What the change did to the code here**, as a tag: `new: …`, `changed: …`, `code unchanged`,
   or `not built yet: …` for a hop another change still has to add. Name the thing (`changed: the
   accepted spelling`). It is about the code, not the outcome: a card can show a new result from
   unchanged code. A card can wear two. A hop that is not built yet is asserted, and cites the
   line it will replace or the plan that names it.
6. **The source**, folded behind the word `source` beside the tag: the hop's `file:line` first, as
   the mapping above says, then the fixture its values come from. It is there to check the card,
   not to read it, and every cold reader of an open version called it noise. What the reader must
   see without a click is how far to trust the card, and that is already on its face: an example
   value is underlined, and a hop that does not exist says `not built yet`. The word `asserted`
   stays in the markup, since it is this skill's term and not the reader's.

**A value that travels is marked everywhere it appears.** Services rename the same value (`id`,
then `refund_id`), and that is where a reader loses the item. Give each value that appears in two
or more cards `data-carry="<name>"`, one name per value, whatever the field around it is called.
It wears a faint background in every card, so the eye can run down the trail, and pointing at it
or tabbing to it outlines every place that one value appears. Follow one to three values, the
item's own identity first: with more, nothing stands out. Use one name only where the code passes
the value on; two values that merely look equal get two names.

Grounding is the mapping's, card by card: the card's `data-src` starts with its hop's `file:line`;
a value comes from a fixture cited in the same `data-src`, or it carries `data-example`, its card
has the `asserted` class, and the list says `example values`. Payload text goes through redaction
and HTML escaping like the rest of the page.

**Before the cards: the ending, the route, who is who**, in that order. A reader cannot weigh a
step without knowing where it leads or whom it is about. All of it should fit on the first screen
with the top of the first card, so a lede above the list is two or three sentences at most, and
only what these three do not already say.

*The ending.* Under the title, two endings in words a person outside the team would use: what
happens to this item without the change, and what happens with it. `Before:` and `After:` for a
fix, `Without it:` and `With it:` for something new, and `Once it is built:` when a hop is still
missing. Both are required. A reader told only the new ending makes up the old one, and usually
gets it wrong.

*The route.* One stop per step in order, each in its party's color, with the party's name and what
happens there in two to five words (`2 billing` `checks the spelling`). Read in a row, the stops
are the whole story, so write them first and check that they are. The stop where the old behavior
ends says so (`before: stops here`). A stop is a link to its card, so it works with no script;
with it, choosing a stop makes that step the current one. The route is also the key to the colors,
and the line under it says so, then explains the marks these cards use and no others: a followed
value, an example value, what differs, and the deciding part of a rule.

*Who is who.* Three to six names with their meaning in a few words: the people, ids, and values
the trace follows, then each domain word the bold sentences and the route depend on. Two values
that could be mistaken for one another, such as two users, are always both here, and each says how
it differs from the other and why both matter here. If the result turns on that relation (the
buyer and the cardholder are two people, and the money goes back to the cardholder), say it in the
ending line or the lede: it is the one fact the reader cannot work out. A followed value carries
its `data-carry` here too, so pointing at its name shows its whole trail. A glossary on another
screen does not replace this: the reader is on this one. Take the words the way the cards use
them, and if a word needs more than a few words to explain, use a plainer word in the cards.

Stops and borders take `--party-a` to `--party-e` in the order the parties first appear. These
tokens carry no status, and a party keeps its color down the whole list. Past five parties, split
the trace in two. Back and Next move through the list, with a `Step n of N` label, and stay in view
at the bottom of the window while the list is taller than it. The current card is outlined, and no
card is ever faded or hidden: a reader who scrolls instead of pressing Next must find every card at
full strength. The markup outlines none and its label reads `Step N of N`, so the list reads whole
with no script. The id is `hops-<slug>`,
a card's is `hops-<slug>-<step>`, and a §7 behavior switch drives the list by its id. The script
below also runs that switch; leave its second half out when the page has none.

```html
<figure class="vr-hops" id="hops-refund" data-feedback-id="hops-refund" data-feedback-kind="hops">
  <figcaption class="vr-hops-title">One canceled refund, from the customer's click to what the customer sees</figcaption>
  <p class="vr-hops-end"><span><b>Before:</b> billing refuses the request, and the customer sees an error.</span><span><b>After:</b> the refund is canceled, and the customer is told so.</span></p>
  <ol class="vr-hops-route" aria-label="The route, one stop per step">
    <li><a class="vr-hops-go" href="#hops-refund-1" style="--hop:var(--party-a)"><b>1 web</b> sends the refund</a></li>
    <li><a class="vr-hops-go" href="#hops-refund-2" style="--hop:var(--party-b)"><b>2 billing</b> checks the spelling<span class="vr-hops-stop">before: stops here</span></a></li>
    <li><a class="vr-hops-go" href="#hops-refund-3" style="--hop:var(--party-c)"><b>3 ledger</b> records it</a></li>
    <li><a class="vr-hops-go" href="#hops-refund-4" style="--hop:var(--party-a)"><b>4 web</b> tells the customer</a></li>
  </ol>
  <dl class="vr-hops-cast">
    <div><dt data-carry="refund" data-example tabindex="0">r_1042</dt><dd>the refund this customer canceled</dd></div>
    <div><dt data-carry="status" tabindex="0">canceled</dt><dd>the status web gives it</dd></div>
    <div><dt>ledger</dt><dd>billing's permanent record of every refund</dd></div>
  </dl>
  <p class="vr-hops-key">
    <span>color: the system the refund is in</span>
    <span><span class="vr-hops-carry">value</span> the same value in every card</span>
    <span><span data-example>r_1042</span> an example, not from the change</span>
    <span><del>was</del> <ins>is</ins> what differs</span>
  </p>
  <ol class="vr-hops-list">
    <li class="vr-hop asserted" id="hops-refund-1" data-step="1" data-party="web" style="--hop:var(--party-a)" data-src="web:src/refunds/client.ts:41; web:tests/refunds/client.test.ts:18">
      <span class="vr-hop-n">1 · web &rarr; billing</span>
      <p class="vr-hop-say"><b>The customer cancels a refund, and web sends it to billing.</b> web spells the status the American way, with one L.</p>
      <div class="vr-hop-pay"><span class="vr-verb" data-verb="POST">POST</span> /refunds  { <span class="pk">"id"</span>: <span class="ps" data-carry="refund" data-example tabindex="0">"r_1042"</span>, <span class="pk">"status"</span>: <span class="ps" data-carry="status" tabindex="0">"canceled"</span> }</div>
      <span class="vr-hop-tag">code unchanged</span>
      <details class="vr-hop-src"><summary>source</summary>web:src/refunds/client.ts:41 · web:tests/refunds/client.test.ts:18</details>
    </li>
    <li class="vr-hop" id="hops-refund-2" data-step="2" data-party="billing" style="--hop:var(--party-b)" data-src="billing:app/Http/Requests/RefundRequest.php:22; web:tests/refunds/client.test.ts:18">
      <span class="vr-hop-n">2 · billing</span>
      <p class="vr-hop-say"><b>billing checks the status against its list of allowed spellings.</b> Nothing else in billing runs until this check passes.</p>
      <div class="vr-hop-when" data-when="before"><b>Before.</b> The list has only the British spelling, so billing refuses the request and step 3 never runs.
        <div class="vr-hop-pay"><span class="pk">allowed</span>:  pending, <del>cancelled</del>
<span class="pk">received</span>: <span class="ps" data-carry="status" tabindex="0">canceled</span>
<span class="pc">&rarr;</span> <del>422, refused</del></div></div>
      <div class="vr-hop-when" data-when="after"><b>After.</b> The list has web's spelling, so the request passes.
        <div class="vr-hop-pay"><span class="pk">allowed</span>:  pending, <ins>canceled</ins>
<span class="pk">received</span>: <span class="ps" data-carry="status" tabindex="0">canceled</span>
<span class="pc">&rarr;</span> <ins>accepted</ins></div></div>
      <span class="vr-hop-tag is-changed">changed: the accepted spelling</span>
      <details class="vr-hop-src"><summary>source</summary>billing:app/Http/Requests/RefundRequest.php:22 · web:tests/refunds/client.test.ts:18</details>
    </li>
    <li class="vr-hop asserted" id="hops-refund-3" data-step="3" data-party="ledger" style="--hop:var(--party-c)" data-src="billing:app/Http/Controllers/RefundController.php:37; web:tests/refunds/client.test.ts:18">
      <span class="vr-hop-n">3 · billing &rarr; ledger</span>
      <p class="vr-hop-say"><b>billing writes the refund to its ledger.</b> The ledger calls the same id <code>refund_id</code>.</p>
      <div class="vr-hop-pay"><span class="pc">-- the ledger's refunds table, one new row</span>
<span class="pk">refund_id</span>: <span class="ps" data-carry="refund" data-example tabindex="0">r_1042</span>   <span class="pk">status</span>: <span class="ps" data-carry="status" tabindex="0">canceled</span></div>
      <span class="vr-hop-tag">code unchanged</span>
      <details class="vr-hop-src"><summary>source</summary>billing:app/Http/Controllers/RefundController.php:37 · web:tests/refunds/client.test.ts:18</details>
    </li>
    <li class="vr-hop asserted" id="hops-refund-4" data-step="4" data-party="web" style="--hop:var(--party-a)" data-src="web:src/refunds/RefundRow.tsx:12">
      <span class="vr-hop-n">4 · web</span>
      <p class="vr-hop-say"><b>web shows the customer what happened to the refund.</b></p>
      <div class="vr-hop-when" data-when="before"><b>Before.</b> An error, and the refund looks as if it was never canceled.
        <div class="vr-hop-pay">Refund <span class="ps" data-carry="refund" data-example tabindex="0">r_1042</span>  <del>Something went wrong. Try again.</del></div></div>
      <div class="vr-hop-when" data-when="after"><b>After.</b> The cancellation, on the refund's own row.
        <div class="vr-hop-pay">Refund <span class="ps" data-carry="refund" data-example tabindex="0">r_1042</span>  <ins>Canceled</ins></div></div>
      <span class="vr-hop-tag">code unchanged</span>
      <details class="vr-hop-src"><summary>source</summary>web:src/refunds/RefundRow.tsx:12</details>
    </li>
  </ol>
  <p class="vr-hops-ex">example values: the refund id, marked with a dashed underline</p>
  <div class="vr-hops-ctl"><button type="button" data-hops="back">Back</button><button type="button" data-hops="next">Next</button><span class="vr-hops-at" aria-live="polite">Step 4 of 4</span></div>
</figure>
<style>
  .vr-hops{margin:0;font-family:var(--sans);color:var(--fg)} .vr-hops-title{font-size:17px;font-weight:650;margin-bottom:var(--s3)}
  .vr-hops-key{display:flex;flex-wrap:wrap;gap:var(--s2) var(--s5);margin:0 0 var(--s4);font-size:13px;color:var(--fg-muted)}
  .vr-hops-end{display:grid;gap:var(--s2);max-width:var(--measure);margin:0 0 var(--s5);font-size:15px;line-height:1.55;color:var(--fg-muted)} .vr-hops-end span{padding-left:var(--s3);border-left:3px solid var(--del)} .vr-hops-end span+span{border-left-color:var(--add)} .vr-hops-end b{color:var(--fg)}
  .vr-hops-cast{display:grid;grid-template-columns:max-content minmax(0,1fr);gap:var(--s2) var(--s4);margin:0 0 var(--s4);font-size:14px;line-height:1.5} .vr-hops-cast div{display:contents} .vr-hops-cast dt{justify-self:start;align-self:start;white-space:nowrap;font:600 13px/1.6 var(--mono);color:var(--fg)} .vr-hops-cast dd{margin:0;max-width:var(--measure);color:var(--fg-muted)}
  .vr-hops-route{list-style:none;display:flex;flex-wrap:wrap;gap:var(--s3) 0;margin:0 0 var(--s3);padding:0}
  .vr-hops-route li{display:flex;align-items:center} .vr-hops-route li+li::before{content:"";width:var(--s4);height:2px;background:var(--border-strong)}
  .vr-hops-go{display:block;padding:6px 12px;border:1px solid var(--border);border-top:4px solid var(--hop);border-radius:var(--r1);background:var(--bg-elev);color:var(--fg-muted);font-size:13px;line-height:1.4;text-decoration:none} .vr-hops-go b{display:block;font:700 12px/1.5 var(--mono);color:var(--fg)}
  .vr-hops-go[aria-current="step"]{box-shadow:0 0 0 2px var(--accent)}
  .vr-hops-stop{display:block;color:var(--del);font-weight:600}
  .vr-hops-list{list-style:none;margin:0;padding:0;display:grid;gap:var(--s3)}
  .vr-hop{padding:var(--s4) var(--s5);border:1px solid var(--border);border-left:5px solid var(--hop);border-radius:var(--r2);background:var(--bg-elev);font-size:15px;line-height:1.55}
  .vr-hop.is-now{box-shadow:0 0 0 2px var(--accent)}
  .vr-hop-n{display:block;font:700 12px/1.4 var(--mono);color:var(--fg-muted)}
  .vr-hop-say{max-width:var(--measure);margin:var(--s1) 0 0;color:var(--fg-muted)} .vr-hop-say b{color:var(--fg)}
  .vr-hop code{font-family:var(--mono);font-size:.92em;color:var(--fg)}
  .vr-hop-pay{width:fit-content;max-width:100%;box-sizing:border-box;margin:var(--s3) 0 0;padding:var(--s3) var(--s4);border:1px solid var(--border);border-radius:var(--r2);background:var(--bg-inset);color:var(--fg);font:13px/1.8 var(--mono);white-space:pre-wrap;overflow-wrap:anywhere}
  .vr-hop-pay .pk{color:var(--sx-v)} .vr-hop-pay .ps{color:var(--sx-s)} .vr-hop-pay .pn{color:var(--sx-n)} .vr-hop-pay .pc{color:var(--fg-muted)}
  .vr-verb{--verb:var(--fg-muted);display:inline-block;margin-right:var(--s1);padding:0 var(--s2);border-radius:var(--r1);background:color-mix(in srgb,var(--verb) 78%,var(--fg));color:var(--bg);font-weight:700;font-size:11px}
  .vr-verb[data-verb="GET"]{--verb:var(--flag-new)} .vr-verb[data-verb="POST"]{--verb:var(--add)} .vr-verb[data-verb="PUT"]{--verb:var(--risk)} .vr-verb[data-verb="PATCH"]{--verb:var(--flag-fw)} .vr-verb[data-verb="DELETE"]{--verb:var(--del)}
  .vr-hop-when{margin-top:var(--s3);padding-left:var(--s3);border-left:2px solid var(--border-strong);color:var(--fg-muted)} .vr-hop-when b{color:var(--fg)}
  .vr-hop-when[data-when="before"],.vr-hop-when[data-when="fail"]{border-left-color:var(--del)} .vr-hop-when[data-when="after"],.vr-hop-when[data-when="ok"]{border-left-color:var(--add)}
  .vr-hop-tag{display:inline-block;margin:var(--s3) var(--s2) 0 0;padding:1px 10px;border:1px solid var(--border-strong);border-radius:999px;font-size:12px;font-weight:600;color:var(--fg-muted)}
  .vr-hop-tag.is-new{border-color:var(--add);color:var(--add)} .vr-hop-tag.is-changed{border-color:var(--risk);color:var(--risk)} .vr-hop-tag.is-todo{border-style:dashed}
  .vr-hop-src{display:inline-block;max-width:100%;vertical-align:top;margin-top:var(--s3);font:12px/1.7 var(--mono);color:var(--fg-muted);overflow-wrap:anywhere} .vr-hop-src summary{cursor:pointer;width:fit-content;text-decoration:underline dotted;text-underline-offset:3px}
  .vr-hops [data-example]{border-bottom:1px dashed currentColor}
  .vr-hops [data-carry],.vr-hops-carry{padding:1px 4px;border-radius:4px;background:var(--accent-dim);cursor:default} .vr-hops [data-carry]:focus-visible,.vr-hops .is-lit{outline:2px solid var(--accent);outline-offset:1px}
  .vr-hops del,.vr-hops ins{padding:1px 4px;border-radius:4px;text-decoration:none;font-weight:700} .vr-hops del{background:var(--del-bg);color:var(--del);box-shadow:inset 0 -2px var(--del)} .vr-hops ins{background:var(--add-bg);color:var(--add);box-shadow:inset 0 -2px var(--add)}
  .vr-hops-ex{font-size:13px;color:var(--fg-muted)} .vr-hops-ctl{position:sticky;bottom:0;z-index:1;display:flex;gap:var(--s2);align-items:center;margin:var(--s3) -4px 0;padding:var(--s3) 4px;background:var(--bg)}
  .vr-hops-ctl button,.bh-switch{padding:6px 14px;border:1px solid var(--border-strong);border-radius:var(--r1);background:var(--bg-elev);color:var(--fg);font:600 13px var(--sans);cursor:pointer}
  .vr-hops-at{margin-left:var(--s2);font-size:14px;color:var(--fg-muted)}
  @media print{.vr-hops-ctl{display:none}}
</style>
<script>
  // §18 hop list: the one thing kept is each list's current step. No card is faded or hidden.
  (function () {
    document.querySelectorAll('.vr-hops').forEach(function (fig) {
      var cards = fig.querySelectorAll('.vr-hop'), at = fig.querySelector('.vr-hops-at'), n = cards.length;
      var vals = fig.querySelectorAll('[data-carry]'), stops = fig.querySelectorAll('.vr-hops-go');
      function show(k) {
        fig.dataset.step = k;
        cards.forEach(function (c, i) { c.classList.toggle('is-now', i === k - 1); });
        stops.forEach(function (a, i) { a.setAttribute('aria-current', i === k - 1 ? 'step' : 'false'); });
        at.textContent = 'Step ' + Math.min(k, n) + ' of ' + n;
      }
      function light(name) {
        vals.forEach(function (v) { v.classList.toggle('is-lit', v.dataset.carry === name); });
      }
      fig.goTo = show;
      // A step the reader asked for is brought into view; loading the page scrolls nothing.
      function step(k) { show(k); cards[k - 1].scrollIntoView({ block: 'center' }); }
      fig.querySelector('[data-hops="back"]').onclick = function () { step(Math.max(1, +fig.dataset.step - 1)); };
      fig.querySelector('[data-hops="next"]').onclick = function () { step(Math.min(n, +fig.dataset.step + 1)); };
      stops.forEach(function (a, i) { a.onclick = function () { step(i + 1); return false; }; });
      vals.forEach(function (v) {
        v.onmouseenter = v.onfocus = function () { light(v.dataset.carry); };
        v.onmouseleave = v.onblur = function () { light(null); };
      });
      show(1);
    });
    // §7 behavior switch: flips the timelines and moves the list to the hop where they split.
    document.querySelectorAll('.bh').forEach(function (box) {
      var sw = box.querySelector('.bh-switch'), to = sw.dataset.drives.split(':');
      function set(after, drive) {
        sw.setAttribute('aria-checked', after ? 'true' : 'false');
        sw.textContent = 'Showing: ' + (after ? 'after' : 'before');
        box.querySelectorAll('.bh-state').forEach(function (s) { s.hidden = s.dataset.stateOf !== (after ? 'after' : 'before'); });
        var trace = document.getElementById(to[0]);
        if (drive && trace && trace.goTo) trace.goTo(+to[1]);
      }
      sw.onclick = function () { set(sw.getAttribute('aria-checked') !== 'true', true); };
      set(true);
    });
  })();
</script>
```

- **Do** give every step a source or the `asserted` mark, in the data and in the list, with the
  same caption in both.
- **Do** put the key above the first frame, with swatches drawn like the marks they explain.
- **Don't** put a view behind a tab, a toggle, or any control, and don't start playback on load. §7's behavior switch is the one control that hides a state, and only with a trace step it drives.
- **Don't** let the picture carry a point its list does not: losing the figure never loses the
  finding (`visual-rendering-core.md` §6).
- **Don't** add state beyond each view's current step, read storage, or make a network call.

---

## 19. Block: reading path (read the code after the trace)

A hop list (§18) shows what happens to one item. It does not show where in the code each step
happens, and a reader who will review that code still has to find it. A **reading path** is the
code read in order: four to seven **stops**, each a short excerpt with its real line numbers, a
plain title, and a note. At two or three of the stops, the reader predicts what the code does
before the stop explains it. The stops a reader got wrong, or was unsure of, become questions to
bring to the author.

Use it after a hop list, when the reader will review or maintain code they did not write. Leave it
out for a change the reader already knows, and for a diff whose hunks are the point: §6's
annotated diffs walk a change file by file, and a reading path walks the code in the order it runs,
including lines the diff left alone. In a deck, each stop is a screen after the trace's screen.

**The stops.** The first stop is where the request or the call enters the code. The stops after it
follow the order the trace's hops run, and the last one is what the code does not do yet, when the
change leaves something for later work. Each stop's title is what the stop answers, in plain words
(`What billing accepts`, never `RefundRequest::rules`). Under it come the file and its line range,
the trace step it belongs to (`from step 2`), and the excerpt: the real lines, copied from the
file at the head being reviewed, with the lines the note talks about highlighted. Ten to twenty
lines is enough. When the note needs two places in one long function, show the two ranges, not
the whole function. A hop card whose code a stop explains links to it (`read the code`), so the
reader can move from the trace to the code and back.

**Where to ask for a prediction.** Ask only where a reader's first guess is likely to be wrong,
since a question everyone gets right teaches nothing. Before choosing, read the work item's notes,
the PR description, and the tests, along with the code, because the best questions usually come
from these:

- a behavior that deliberately differs from the code it replaces;
- a decision recorded in the notes that the code alone does not explain;
- a what-if that a test pins (`if line 22 lost this check, which test fails?`);
- something the change leaves for later work, which a reader would assume is already done.

Never ask at the first stop, because the reader has nothing to guess from yet, and never at every
stop. Give two to four choices, each one a reading of the code that a real reader could make, and
make the wrong choices the misreadings that are likely (*The Programmer's Brain*, Hermans, on misconceptions:
a wrong guess the reader states is a misconception they can correct, and one they never state
stays). A **Just show me** link always opens the answer without choosing.

**Every answer cites its proof**: the line it rests on, a test's `file:line`, or the recorded
decision (the notes, the PR, a §15 trail entry). A prediction whose answer you cannot cite is your
guess presented as a fact: do not ask it. The answer holds the stop's note, the proof, and one
**review question**, the question the reader would bring to the author, with its `file:line`.
Answers are model-authored and cited, like the decision trail (`visual-rendering-core.md` §1);
there is no asserted answer.

**Answering.** Choosing marks the reader's choice and the right one, each with a word as well as a
color (`your pick`, `the answer`), and opens the answer. Choosing right sets the stop's verdict to
`got-it`; choosing wrong sets it to `unsure`, and the reader can change either with **Got it** or
**Still unsure**. Opening the answer with **Just show me** sets nothing until the reader chooses
one of those. There is no score, because the point is the questions the reader leaves with.

**The questions panel.** Beside the stops, a panel lists the review question of every stop whose
verdict is `unsure`, each linking to its stop, and it updates as the reader answers. The page's
Copy feedback button (`visual-rendering-core.md` §4) carries the same verdicts: each stop with a
prediction is a feedback unit, `read-<slug>/<stop-slug>`, and the choice the reader made is its
`recall` part, so whoever reads the feedback sees what the reader guessed.

**With no script, nothing is lost.** Each answer is a native `<details>` that opens by its summary,
the choice buttons do nothing, and the panel says the questions need the script. Printing opens
every answer. The answer stays closed until the reader asks for it, which is the one thing this
block hides, as a framework callout's answer does (`visual-rendering-core.md` §3), and for the same
reason: a reader who sees the answer first only recognizes it the next time.

Grounding: a stop's `data-src` is its file and line range, and every line number in its excerpt
lies in that range. The example below is the refund change from §18's hop list, and its code is an
example, so its stops carry `asserted`.

```html
<a class="vr-hop-read" href="#read-refund-accepts">read the code</a>
<!-- ↑ inside a §18 hop card, after its tag: the card's link to the stop that explains it -->

<figure class="vr-read" id="read-refund">
  <figcaption class="vr-read-title">Reading the refund change, in the order it runs</figcaption>
  <p class="vr-read-lede">Two stops. At the second one, call what the code does before it tells you.</p>
  <div class="vr-read-cols">
    <div class="vr-read-stops">
      <section class="vr-read-stop asserted" id="read-refund-route" data-src="billing:routes/api.php:14-16">
        <h3 class="vr-read-h"><span class="vr-read-n">1</span> Where the request comes in</h3>
        <p class="vr-read-file">billing:routes/api.php:14–16 · from step 1</p>
        <pre class="vr-read-code"><span class="vr-ln" data-n="14">Route::middleware('auth:web')-&gt;group(function () {</span>
<span class="vr-ln is-hl" data-n="15">    Route::post('/refunds', [RefundController::class, 'store']);</span>
<span class="vr-ln" data-n="16">});</span></pre>
        <p class="vr-read-say"><b>web's request reaches <code>RefundController::store</code>.</b> Laravel checks the request against <code>RefundRequest</code>'s rules before <code>store</code> runs, so that is the next stop.</p>
      </section>
      <section class="vr-read-stop asserted" id="read-refund-accepts" data-feedback-id="read-refund/accepts" data-feedback-kind="read" data-src="billing:app/Http/Requests/RefundRequest.php:18-24">
        <h3 class="vr-read-h"><span class="vr-read-n">2</span> What billing accepts</h3>
        <p class="vr-read-file">billing:app/Http/Requests/RefundRequest.php:18–24 · from step 2</p>
        <pre class="vr-read-code"><span class="vr-ln" data-n="18">public function rules(): array</span>
<span class="vr-ln" data-n="19">{</span>
<span class="vr-ln" data-n="20">    return [</span>
<span class="vr-ln" data-n="21">        'id' =&gt; ['required', 'string'],</span>
<span class="vr-ln is-hl" data-n="22">        'status' =&gt; ['required', Rule::in(['pending', 'canceled'])],</span>
<span class="vr-ln" data-n="23">    ];</span>
<span class="vr-ln" data-n="24">}</span></pre>
        <div class="vr-read-ask">
          <p class="vr-read-q"><b>Call it first.</b> A web build released before this change still sends <code>cancelled</code>, with two Ls. What does billing answer now?</p>
          <ol class="vr-read-picks">
            <li><button type="button" data-pick>It accepts it</button></li>
            <li><button type="button" data-pick data-right>422, refused</button></li>
            <li><button type="button" data-pick>It rewrites it to <code>canceled</code></button></li>
          </ol>
          <details class="vr-read-answer">
            <summary>Just show me</summary>
            <p><b>422, refused.</b> Line 22 lists one spelling, and the change replaced the old one rather than adding the new one beside it. Nothing rewrites a status before the check.</p>
            <p class="vr-read-proof">proof: billing:tests/Feature/RefundRequestTest.php:31</p>
            <p class="vr-read-review"><b>Review question:</b> should billing keep accepting <code>cancelled</code> until every web build sends the new spelling? (RefundRequest.php:22)</p>
            <p class="vr-read-sure"><button type="button" data-sure="got-it">Got it</button><button type="button" data-sure="unsure">Still unsure</button></p>
          </details>
          <input type="hidden" data-feedback-recall>
        </div>
      </section>
    </div>
    <aside class="vr-read-qs" aria-live="polite">
      <h3 class="vr-read-qs-h">Your questions</h3>
      <p class="vr-read-qs-none">A stop you miss or mark unsure adds its question here. Without the script, each answer's review question is under its stop.</p>
      <ol class="vr-read-qs-list"></ol>
    </aside>
  </div>
  <p class="vr-read-ex">example code: these files are not from a real change</p>
</figure>
<style>
  .vr-read{margin:0;font-family:var(--sans);color:var(--fg)} .vr-read-title{font-size:17px;font-weight:650}
  .vr-read-lede{max-width:var(--measure);margin:var(--s2) 0 var(--s4);font-size:15px;line-height:1.55;color:var(--fg-muted)}
  .vr-read-cols{display:grid;grid-template-columns:minmax(0,1fr) minmax(220px,300px);gap:var(--s5);align-items:start}
  @media (max-width:900px){.vr-read-cols{grid-template-columns:minmax(0,1fr)}}
  .vr-read-stops{display:grid;grid-template-columns:minmax(0,1fr);gap:var(--s4)}
  .vr-read-stop{padding:var(--s4) var(--s5);border:1px solid var(--border);border-radius:var(--r2);background:var(--bg-elev);font-size:15px;line-height:1.55;scroll-margin-top:var(--s5)}
  .vr-read-h{display:flex;gap:var(--s2);align-items:baseline;margin:0;font-size:16px;font-weight:650}
  .vr-read-n{font:700 12px/1.4 var(--mono);color:var(--fg-muted)}
  .vr-read-file,.vr-read-proof{margin:var(--s1) 0 0;font:12px/1.6 var(--mono);color:var(--fg-muted);overflow-wrap:anywhere}
  .vr-read-code{margin:var(--s3) 0 0;padding:var(--s3) 0;border:1px solid var(--border);border-radius:var(--r2);background:var(--bg-inset);font:13px/1.7 var(--mono);color:var(--fg);white-space:normal;overflow-x:auto}
  .vr-ln{display:block;min-width:max-content;padding:0 var(--s4) 0 0;white-space:pre;border-left:3px solid transparent} .vr-ln::before{content:attr(data-n);display:inline-block;width:4ch;margin-right:var(--s3);text-align:right;color:var(--fg-muted)}
  .vr-ln.is-hl{border-left-color:var(--accent);background:var(--accent-dim)}
  .vr-read-say,.vr-read-q,.vr-read-answer p{max-width:var(--measure);margin:var(--s3) 0 0;color:var(--fg-muted)} .vr-read-stop b{color:var(--fg)}
  .vr-read-stop code{font-family:var(--mono);font-size:.92em;color:var(--fg)}
  .vr-read-ask{margin-top:var(--s3);padding:var(--s3) var(--s4);border-left:3px solid var(--accent);background:var(--bg-inset);border-radius:0 var(--r2) var(--r2) 0}
  .vr-read-picks{list-style:none;display:flex;flex-wrap:wrap;gap:var(--s2);margin:var(--s3) 0 0;padding:0}
  .vr-read button{padding:6px 14px;border:1px solid var(--border-strong);border-radius:var(--r1);background:var(--bg-elev);color:var(--fg);font:600 13px var(--sans);cursor:pointer}
  .vr-read button:disabled{cursor:default}
  .vr-read-picks .is-right{border-color:var(--add)} .vr-read-picks .is-right::after{content:" · the answer";color:var(--add)}
  .vr-read-picks .is-picked::after{content:" · your pick";color:var(--del)} .vr-read-picks .is-picked.is-right::after{content:" · your pick, right";color:var(--add)}
  .vr-read-picks .is-picked:not(.is-right){border-color:var(--del)}
  .vr-read-answer{margin-top:var(--s3)} .vr-read-answer summary{width:fit-content;cursor:pointer;color:var(--accent);font-weight:600}
  .vr-read-sure{display:flex;gap:var(--s2)} .vr-read-sure [aria-pressed="true"]{border-color:var(--accent);box-shadow:0 0 0 1px var(--accent)}
  .vr-read-qs{position:sticky;top:var(--s4);padding:var(--s4);border:1px solid var(--border);border-radius:var(--r2);background:var(--bg-elev);font-size:14px;line-height:1.5}
  .vr-read-qs-h{margin:0;font-size:15px} .vr-read-qs-none{margin:var(--s2) 0 0;color:var(--fg-muted)}
  .vr-read-qs-list{margin:var(--s2) 0 0;padding-left:var(--s4)} .vr-read-qs-list li+li{margin-top:var(--s2)} .vr-read-qs-list a{color:var(--fg)}
  .vr-read-ex{font-size:13px;color:var(--fg-muted)}
  .vr-hop-read{display:inline-block;margin:var(--s3) 0 0 var(--s2);font-size:13px;color:var(--accent)}
  @media print{.vr-read-picks,.vr-read-sure,.vr-read-qs{display:none}}
</style>
<script>
  // §19 reading path: a stop's verdict and the reader's choice are its only state.
  (function () {
    document.querySelectorAll('.vr-read').forEach(function (fig) {
      var list = fig.querySelector('.vr-read-qs-list'), none = fig.querySelector('.vr-read-qs-none');
      function refresh() {
        list.replaceChildren();
        fig.querySelectorAll('.vr-read-stop').forEach(function (stop) {
          stop.querySelectorAll('[data-sure]').forEach(function (b) {
            b.setAttribute('aria-pressed', b.dataset.sure === stop.dataset.verdict ? 'true' : 'false');
          });
          if (stop.dataset.verdict !== 'unsure') return;
          var li = document.createElement('li'), a = document.createElement('a');
          a.href = '#' + stop.id;
          a.textContent = stop.querySelector('.vr-read-review').textContent.replace(/^Review question:\s*/, '');
          li.appendChild(a);
          list.appendChild(li);
        });
        none.textContent = list.children.length ? '' : 'A stop you miss or mark unsure adds its question here.';
      }
      fig.querySelectorAll('.vr-read-ask').forEach(function (ask) {
        var stop = ask.closest('.vr-read-stop'), picks = ask.querySelectorAll('[data-pick]');
        picks.forEach(function (b) {
          b.onclick = function () {
            picks.forEach(function (o) { o.disabled = true; o.classList.toggle('is-right', o.hasAttribute('data-right')); });
            b.classList.add('is-picked');
            ask.querySelector('[data-feedback-recall]').value = b.textContent.trim();
            stop.dataset.verdict = b.hasAttribute('data-right') ? 'got-it' : 'unsure';
            ask.querySelector('.vr-read-answer').open = true;
            refresh();
          };
        });
        ask.querySelectorAll('[data-sure]').forEach(function (b) {
          b.onclick = function () { stop.dataset.verdict = b.dataset.sure; refresh(); };
        });
      });
      refresh();
    });
    window.addEventListener('beforeprint', function () {
      document.querySelectorAll('.vr-read-answer').forEach(function (d) { d.open = true; });
    });
  })();
</script>
```

- **Do** read the work item's notes and the tests before choosing where to ask, and cite every
  answer.
- **Do** copy each excerpt from the file at the head under review, line numbers included.
- **Don't** ask at every stop, keep a score, or hide anything but an answer.
- **Don't** read storage or make a network call: a stop's verdict lives in the page until it is
  closed, and the feedback carries it out.

---

## Do's and Don'ts

- **Do** copy the §1 token core verbatim and keep the variable names — that fixed system is
  what makes two recaps look like the same surface. Deviate in *content*, not in *tokens*.
- **Do** use the violet `--accent` only for interaction and the active state — one signal,
  used sparingly.
- **Don't** color syntax tokens with `--add` / `--del`; reserve those hues for diff
  semantics so meaning never blurs.
- **Do** annotate only the changes that matter — 3–8 *key files/hunks* (a **depth** budget:
  it bounds annotation within a unit and never caps how many units §12 renders), each with a one-line
  intent summary and a few high-signal callouts, focused excerpts of ~150 lines max (the
  core's reading budget: a ceiling *and* a floor).
- **Don't** add decorative drop shadows or gradients beyond `--shadow`; separate with
  whitespace, a hairline, or a tonal step (Tufte: subtract weight).
- **Do** keep both themes equal — every semantic color is already WCAG-AA-tuned in §1;
  verify any color you add against its surface in light *and* dark.
- **Don't** let the container compete with the code: no heavy borders or card chrome around
  the diff.
- **Don't** put `overflow` on a code line. Long lines keep `white-space:pre` and the block that
  holds them is the one horizontal scroller, so a block has a single scrollbar along its bottom
  edge and the row washes reach the end of the longest line. Before/after pairs wrap instead of
  squeezing: side by side when both fit, stacked when one does not, so a long BEFORE line does
  not crush AFTER into a sliver. The pair row is one scroller, so a long line scrolled sideways
  takes both frames with it. Per-line `overflow-x:auto` paints a
  scrollbar under every long line, and scrolls each line out of step with its neighbors.
- **Don't** introduce a third font family or a web font — two native system stacks only, so
  the file reads identically offline.
- **Don't** render an options comparison (§11) whose columns all read the same weight when
  their support doesn't — an all-asserted column beside a mostly-cited one, drawn identically,
  is the Lie Factor the block exists to prevent. Mark every cell cited or asserted, show each
  option's split, and drop any option with nothing citable.
- **Don't** draw a decision card (§13) for a decision that forecloses nothing — a preference
  rendered at commitment weight is the same Lie Factor as an all-asserted options column, and a
  card whose fields carry no source is a proposal wearing a commitment's shape. Cite or mark
  every field, and state the ungrounded decision as prose instead of padding a card.
- **Don't** turn this skeleton into a shipped/versioned/imported component library — it is a
  copyable reference, exactly like the §4 serializer. If you reach for an npm package, a
  build step, or a CDN runtime, pull it back.

---

# Part II — the walkthrough deck (narrative mode)

Everything above renders a change the reviewer will **audit**: parallel hunks, contract cards,
line-anchored callouts, a topology to check against. This part specifies the second canonical
mode — a **paged walkthrough deck** for a change the reviewer has to be **argued through**: one
causal arc, one idea per screen, the before/after pair inside the screen.

It is here because the field built it twice without being asked to. On PR chrislacey89/skills#299 an agent produced
a paged deck unprompted; on PR chrislacey89/skills#297 an agent rendered the canonical scroll first, was shown
chrislacey89/skills#299's deck, and rebuilt to match. Two independent sessions, no coordination, the same override.
A format arrived at twice that the canon does not describe is a gap in the canon, not an
authoring lapse — so the deck is specified rather than re-derived per run, which is the argument
that produced this document in the first place (chrislacey89/skills#126/chrislacey89/skills#127).

The deck **inherits everything and changes two things.** It inherits the §1 token core verbatim,
the Grounding Rule, secret-redaction, the reading budget, and the transient-artifact rule. It
changes the **shell** and the **reading order**. It introduces no new palette, no new block
semantics, and no runtime dependency.

---

## §D1. Mode selection (answer this before rendering anything)

**Is there one story the screens advance, or is the reader still learning the domain? → deck.
Is the reviewer auditing parallel hunks? → scroll.**

| Take the **deck** when | Take the **scroll** when |
|---|---|
| The change has a causal arc — a premise, a sequence of moves that depend on each other, a mechanism that pins them, an aftermath | The reviewer's job is to check a topology — which files moved, which contracts changed, which hunks are load-bearing |
| A reviewer needs the *why* before any hunk means anything | A reviewer already holds the why and needs the *where* |
| The change is a sweep with one thesis, or a review's own story | The change is a set of independent edits with no single thesis |
| The prose is doing the work and the code excerpts are evidence for it | The code is doing the work and the prose is a label on it |

When both fit, take the scroll — it is the cheaper artifact and the reviewer can always be
walked through it in chat. The exception is a reader still learning the domain the change
touches: they take the deck even when the diff looks like an audit, because the scroll's prose
assumes the project's language and the premise screen (§D6) is where they get it. When neither fits because the diff is small or obvious, render
nothing; the skip gate outranks both modes.

**The deck does not replace the scroll for narrative-shaped code audits.** A deck screen still
carries the scroll's blocks — the same panes, the same cards, the same callouts. What differs is
that they arrive one argument at a time instead of all at once.

---

## §D2. The two rules that bound paging

Paging buys sequence and costs simultaneity, and Tufte names the cost by name: *"The viewer
cannot compare what they cannot see at the same time. Memory is not vision."* Both rules below
exist to keep the deck from spending what it cannot afford. They are not style preferences —
a deck that breaks either one is worse than the scroll it replaced.

**Rule 1 — no comparison may span screens.** Any before/after pair, any A-vs-B, any
option-comparison shares a single screen. Paging separates **topics**; it never separates the
halves of a comparison. This is why `.panes` (§D5) is a wrapping pair, side by side when both fit and stacked when one
does not, rather than a toggle:
the comparison is the payload, and the payload is never the thing you page away from. A staged
scene (§18) sits on a single deck screen, all of its views on that screen.

**Rule 2 — never page a population.** When N sites are near-identical instances of one cause,
the population *is* the finding, and N screens turn "five fixed, one deliberately exempt, two
found late" into a memory test the reviewer cannot pass. A population belongs in one screen as a
co-visible series or matrix, with per-unit before/afters inside it — which is exactly **§12's
per-unit series**, dropped into a single deck screen rather than spread across N of them. Page
*between* topics; never page *within* a set the reader is being asked to compare across.

That is the seam between the two modes rather than a competition: §12 decides *how a population
renders*, this rule decides *that it renders in one place*. A sweep of four or more
near-identical sites takes §12's matrix whichever mode it lands in.

Together the two rules say the same thing from opposite ends: **the deck pages arguments, not
evidence.**

---

## §D3. The shell (rail + stage), and paging without a router

The deck shell is a grouped sticky rail beside a single stage. The rail carries brand, one
`.navitem` per screen with a subtitle, and the key hints; the stage carries a progress bar,
prev/next, a counter, and the current screen.

**Every screen is a real `<section>` in the document, present in the markup from the start.**
Paging shows one and hides the rest by toggling `hidden`. There is no template array, no
`innerHTML` assignment, and no render function that rebuilds the stage — a store plus routing is
the app this whole surface exists to avoid (`visual-rendering-core.md` §4), and it is what §12
refuses. The single integer `cur` is a *view* index over a document that is entirely there.

That distinction is load-bearing for four separate reasons, and every one of them is a thing a
reviewer will actually do:

- **Show-all is one keystroke.** `A` unhides every screen into one scrolling column — the deck
  collapses into the scroll. The reviewer who wants simultaneity is never trapped in sequence,
  which is the honest answer to Rule 1's residual.
- **Browser find can reach the whole change.** A `hidden` screen is `display:none`, which most
  browsers' find skips — so `A` first, then `⌘F`, and the search covers everything. That is a
  keystroke; with an `innerHTML` router eight-ninths of the artifact is not in the document at
  all, and no keystroke recovers it.
- **Print and PDF work**, because `@media print` can unhide everything.
- **The §4 serializer sees every unit.** `querySelectorAll('[data-feedback-id]')` returns
  elements on hidden screens too, so feedback written on screen 2 still serializes from screen 9.
  A router loses it the moment you page away.

```html
<style>
  /* deck shell (§D3) — same §1 tokens, no new palette */
  .dk{display:grid;grid-template-columns:290px minmax(0,1fr);align-items:start}
  @media (max-width:960px){.dk{grid-template-columns:1fr} .dk aside{position:static;height:auto}}
  .dk aside{position:sticky;top:0;height:100vh;overflow-y:auto;border-right:1px solid var(--border);background:var(--bg-subtle);padding:var(--s5) var(--s4)}
  .dk main{padding:var(--s7) var(--s7) var(--s8);min-width:0}
  .dk-grp{font-size:10px;font-weight:700;letter-spacing:.16em;text-transform:uppercase;color:var(--fg-faint);margin:var(--s5) 0 var(--s2);padding-left:var(--s2)}
  .dk-grp:first-of-type{margin-top:0}
  .navitem{display:block;width:100%;text-align:left;border:1px solid transparent;background:none;color:var(--fg-muted);font-family:var(--sans);font-size:13px;padding:var(--s2) var(--s3);border-radius:var(--r2);cursor:pointer;margin-bottom:2px;line-height:1.35}
  .navitem:hover{background:var(--bg-inset);color:var(--fg)}
  .navitem.on{background:var(--accent-dim);border-color:var(--accent);color:var(--fg)}
  .navitem .nm{font-family:var(--mono);font-size:12.5px;font-weight:600;display:block}
  .navitem .sb{font-size:11px;color:var(--fg-faint);display:block;margin-top:2px}
  .keyhint{margin-top:var(--s6);font-size:11px;color:var(--fg-faint);line-height:1.7;border-top:1px solid var(--border);padding-top:var(--s4)}
  kbd{font-family:var(--mono);font-size:10px;border:1px solid var(--border-strong);border-bottom-width:2px;border-radius:4px;padding:1px 5px;background:var(--bg-inset);color:var(--fg-muted)}
  .topbar{display:flex;align-items:center;gap:var(--s3);margin-bottom:var(--s6);flex-wrap:wrap}
  .prog{flex:1;height:3px;background:var(--bg-inset);border-radius:999px;overflow:hidden;min-width:120px}
  .prog i{display:block;height:100%;background:var(--accent);transition:width .25s ease}
  .pgbtn{border:1px solid var(--border-strong);background:var(--bg-elev);color:var(--fg-muted);border-radius:var(--r2);padding:var(--s2) var(--s3);font-size:12px;cursor:pointer;font-family:var(--sans)}
  .pgbtn:hover:not(:disabled){color:var(--fg);border-color:var(--accent)}
  .pgbtn:disabled{opacity:.35;cursor:default}
  .count{font-family:var(--mono);font-size:11px;color:var(--fg-faint);letter-spacing:.06em}
  /* show-all: the deck collapsing back into the scroll */
  .dk.all .screen[hidden]{display:block}
  .dk.all .screen{margin-bottom:var(--s8);border-bottom:1px solid var(--border);padding-bottom:var(--s8)}
  @media print{.dk aside,.topbar{display:none} .screen[hidden]{display:block}}
</style>

<div class="dk" id="dk" style="min-height:100vh;background:var(--bg);color:var(--fg);font-family:var(--sans)">
  <aside>
    <div class="brand"><span class="mk">297</span><span class="tx">Change-by-change</span></div>
    <div class="brand-sub">PR #297 · closes #293 · 8 commits</div>
    <nav id="dk-nav">
      <div class="dk-grp">Start here</div>
      <button class="navitem" data-to="premise"><span class="nm">The premise</span><span class="sb">one disease, five instances</span></button>
      <button class="navitem" data-to="picture"><span class="nm">the picture</span><span class="sb">before/after, drawn</span></button>
      <!-- …one .navitem per screen; `data-to` names that screen's id (§D8 resolves it,
           so rail order is a reading choice, not a wiring constraint). A .dk-grp heads
           each new arc group and is not a .navitem, so it never enters the count. -->
    </nav>
    <div class="keyhint">
      <kbd>J</kbd>/<kbd>&darr;</kbd> next &nbsp; <kbd>K</kbd>/<kbd>&uarr;</kbd> prev<br>
      <kbd>1</kbd>&ndash;<kbd>9</kbd> jump &nbsp; <kbd>A</kbd> show all<br><kbd>T</kbd> light / dark
    </div>
  </aside>

  <main>
    <div class="topbar">
      <button class="pgbtn" id="dk-prev">&larr; Prev</button>
      <button class="pgbtn" id="dk-next">Next &rarr;</button>
      <div class="prog"><i id="dk-bar"></i></div>
      <span class="count" id="dk-cnt"></span>
      <button class="pgbtn" id="dk-all">Show all</button>
    </div>

    <!-- every screen is here from the start; paging only toggles [hidden] -->
    <section class="screen" id="premise"> … </section>
    <section class="screen" id="picture" hidden> … </section>
    <!-- … -->

    <footer id="dk-foot"></footer>
  </main>
</div>
```

---

## §D4. The screen model

One screen is one idea. Its slots are fixed so two decks read the same way; render only the
slots the screen needs, in this order.

| Slot | Markup | What it carries | Grounded or authored |
|---|---|---|---|
| `id` | `<section id>` | stable, kebab-case, the paging and deep-link handle | authored (stable across regenerations) |
| group | `.dk-grp` in the rail | the arc stage this screen belongs to (§D5) | authored |
| nav label + subtitle | `.navitem .nm` / `.sb` | the rail's two-line entry; the subtitle is what puts "where am I in this argument" in the artifact rather than the reader's head (Norman, *knowledge in the world*) | authored |
| `kind` | `.ovl` overline | the screen's register — `CONTEXT · ISSUE #293`, `CHANGE 3 OF 6`, `MECHANISM` | mixed: the number is derived, the label authored |
| headline | `<h1>` | one sentence, the claim this screen proves | authored |
| lede | `.lede` | 1–3 sentences; **every domain term glossed on first use** (§D6) | authored |
| chips | `.chip` | 2–4 status pills — `fix` / `op` / `keep` / `miss` | authored flags over derived facts |
| panes | `.panes` | the before/after pair, together on this screen (Rule 1), side by side or stacked | hunk text derived; pane headers authored |
| blocks | `.mmd-wrap` / `.term` / `.defs` / any §3–§12 block, the §16 seam, or a §18 scene | diagram, terminal transcript, definition table, contract card, per-unit series, a contract across repositories, one item followed through a change | per the block's own rule |
| notes | `.note` + `.good`/`.warn`/`.bad` | a typed aside — what to notice, what nearly went wrong | authored |
| keyline | `.keyline` | **one sentence**, the lesson this screen leaves behind. At most one per screen, and not on every screen | authored |
| stats | `.stat` | 3–5 tabular figures — files, net diff, commits, checks | derived (`git diff --stat`, CI) |

**The keyline is rationed on purpose.** It is the accent-bordered box, and a deck where every
screen has one has no emphasis at all — the same subtraction-of-weight rule the scroll applies to
borders (`visual-rendering-core.md` §5). Use it where the screen genuinely leaves a portable
lesson.

```html
<style>
  /* screen primitives (§D4) — see §1 for every color used here */
  .ovl{font-size:11px;font-weight:700;letter-spacing:.16em;text-transform:uppercase;color:var(--accent);margin:0 0 var(--s2)}
  .screen h1{font-size:31px;font-weight:600;letter-spacing:-0.022em;margin:0 0 var(--s3);line-height:1.15}
  .lede{color:var(--fg-muted);font-size:15.5px;line-height:1.65;margin:0 0 var(--s5);max-width:var(--measure);text-wrap:pretty}
  .lede b{color:var(--fg)}
  .chips{display:flex;gap:var(--s2);flex-wrap:wrap;margin-bottom:var(--s4)}
  .chip{font-size:10.5px;font-weight:700;letter-spacing:.08em;text-transform:uppercase;padding:3px 9px;border-radius:999px;border:1px solid var(--border-strong);color:var(--fg-muted);background:var(--bg-elev)}
  .chip.fix{color:var(--add);border-color:var(--add);background:var(--add-bg)}
  .chip.op{color:var(--risk);border-color:var(--risk);background:color-mix(in srgb,var(--risk) 12%,transparent)}
  .chip.keep{color:var(--accent);border-color:var(--accent);background:var(--accent-dim)}
  .chip.miss{color:var(--del);border-color:var(--del);background:var(--del-bg)}
  .panes{display:flex;flex-wrap:wrap;gap:var(--s4);overflow-x:auto}
  .pane{border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);overflow:hidden;box-shadow:var(--shadow);flex:1 0 max-content;min-width:calc(50% - var(--s2))}
  .pane-hd{display:flex;align-items:center;gap:var(--s2);padding:var(--s3) var(--s4);border-bottom:1px solid var(--border);font-size:11px;font-weight:700;letter-spacing:.16em;text-transform:uppercase;background:var(--bg-subtle)}
  .pane.b .pane-hd{color:var(--del)} .pane.a .pane-hd{color:var(--add)}
  .pane-path{margin-left:auto;font-family:var(--mono);font-size:10.5px;font-weight:400;letter-spacing:0;text-transform:none;color:var(--fg-faint)}
  .pane .code{margin:0;font-family:var(--mono);font-size:12.5px;line-height:1.75;padding:var(--s3) 0}
  .pane .ln{display:block;padding:0 var(--s4);white-space:pre}
  .pane .ln.d{background:var(--del-bg)} .pane .ln.a{background:var(--add-bg)}
  .note{max-width:var(--measure);border-left:3px solid var(--accent);background:var(--bg-subtle);padding:var(--s3) var(--s4);border-radius:0 var(--r2) var(--r2) 0;font-size:13.5px;line-height:1.65;color:var(--fg-muted);margin-top:var(--s4);text-wrap:pretty}
  .note.warn{border-left-color:var(--risk)} .note.bad{border-left-color:var(--del)} .note.good{border-left-color:var(--add)}
  .note .lbl{display:block;font-size:10.5px;font-weight:700;letter-spacing:.14em;text-transform:uppercase;color:var(--accent);margin-bottom:var(--s1)}
  .note.warn .lbl{color:var(--risk)} .note.bad .lbl{color:var(--del)} .note.good .lbl{color:var(--add)}
  .keyline{font-size:15px;line-height:1.6;color:var(--fg);border:1px solid var(--accent);background:var(--accent-dim);border-radius:var(--r3);padding:var(--s4) var(--s5);margin-top:var(--s5);text-wrap:pretty}
  .keyline .lbl{display:block;font-size:10.5px;font-weight:700;letter-spacing:.14em;text-transform:uppercase;color:var(--accent);margin-bottom:var(--s2)}
  .stats{display:flex;gap:var(--s3);flex-wrap:wrap;margin-top:var(--s4)}
  .stat{flex:1 1 130px;border:1px solid var(--border);border-radius:var(--r2);background:var(--bg-elev);padding:var(--s3) var(--s4)}
  .stat .v{font-size:20px;font-weight:680;font-variant-numeric:tabular-nums;letter-spacing:-0.01em}
  .stat .k{font-size:11px;color:var(--fg-muted);margin-top:2px}
  .stat.bad .v{color:var(--del)} .stat.good .v{color:var(--add)}
  .term{border:1px solid var(--border);border-radius:var(--r3);background:var(--bg-elev);overflow:hidden;box-shadow:var(--shadow);margin:var(--s4) 0}
  .term-hd{display:flex;align-items:center;gap:var(--s2);padding:var(--s2) var(--s4);border-bottom:1px solid var(--border);background:var(--bg-subtle);font-size:11px;font-weight:700;letter-spacing:.14em;text-transform:uppercase;color:var(--fg-muted)}
  /* the pre is the one scroller, and its lines share one grid column as wide as the longest line,
     so every wash reaches the end of that line */
  .term pre{margin:0;font-family:var(--mono);font-size:12.5px;line-height:1.9;padding:var(--s3) 0;overflow-x:auto;display:grid;grid-template-columns:minmax(max-content,1fr)}
  .term .tl{display:block;padding:0 var(--s4);white-space:pre;color:var(--fg-muted)}
  .term .tl.cmd{color:var(--fg);font-weight:500}
  .term .tl.cmd::before{content:"$ ";color:var(--accent);font-weight:700}
  .term .tl.ok{background:var(--add-bg)} .term .tl.no{background:var(--del-bg)}
  .term .tl.ok .an{color:var(--add);font-weight:600;padding-left:var(--s2)}
  .term .tl.no .an{color:var(--del);font-weight:600;padding-left:var(--s2)}
</style>
```

One screen, whole:

```html
<section class="screen" id="contract" hidden>
  <p class="ovl">CHANGE 1 OF 6 · THE CONTEXT CONTRACT</p>
  <h1>&ldquo;Nothing else&rdquo; was false for several of the lenses.</h1>
  <div class="chips"><span class="chip fix">fixed</span><span class="chip keep">gate kept</span></div>
  <p class="lede">A <b>lens</b> is one of the review dimensions in
     <code>review-checklist.md</code>&hellip; 1&ndash;3 sentences, every domain term glossed the
     first time it appears.</p>

  <div class="panes">
    <div class="pane b"><div class="pane-hd"><span class="dot" style="background:var(--del)"></span>Before<span class="pane-path">pre-merge/SKILL.md:118</span></div>
      <pre class="code"><span class="ln d">Hand the sub-agent these four items. Nothing else.</span></pre></div>
    <div class="pane a"><div class="pane-hd"><span class="dot" style="background:var(--add)"></span>After<span class="pane-path">pre-merge/SKILL.md:118</span></div>
      <pre class="code"><span class="ln a">Hand the sub-agent these four items, plus whatever</span><span class="ln a">its dimension's row in the checklist declares.</span></pre></div>
  </div>

  <div class="note good"><span class="lbl">Why it matters</span>Some dimensions needed the repo, the
    issue bodies, or npm &mdash; and the contract forbade all three.</div>
  <div class="keyline"><span class="lbl">The lesson</span>A contract that is cheaper to violate than to
    honor is not a contract.</div>
</section>
```

---

## §D5. The arc

Four groups, in this order. The rail's `.dk-grp` headings are these names (or the change's own
words for them); the reader is told the arc up front on the first screen.

1. **Premise** — *why any of this matters*, before a single hunk. One or two screens: the
   situation, and optionally the same story as a picture (§D7). Nothing here is a change; this is
   the ground the changes stand on. This screen is the one most likely to be authored badly, so
   §D6 gives it a rule set.
2. **The changes** — one screen per move, in the order the moves depend on each other, **not** the
   order the commits landed. Each screen: what was true, what is true now, why the second is
   better. This is where `.panes` earns the deck.
3. **The mechanism** — what pins the changes so they cannot silently regress: the contract test,
   the hook, the schema constraint. If a change has no mechanism, this group is where you say so
   in as many words, rather than leaving its absence to be inferred. In multi-repo mode the seam
   screens (§16) open this group: where the two sides must agree is the first thing that has to
   hold. A *follow one item* trace (§18) sits here too when it shows the path the item takes,
   as a hop list, or as a scene when it branches. A §7 behavior switch goes on the same screen as the
   hop list it drives, since a list on a hidden screen moves where the reader cannot see it.
4. **Aftermath** — what was fixed versus filed, what is deliberately still open, what the reviewer
   is being asked to decide, and the lesson that rode along. This is also where the **Copy
   feedback** block goes when the deck is being handed off rather than walked through in the room
   (`visual-rendering-core.md` §4) — one block, on the last screen, not a control on every screen.

A deck missing group 3 or group 4 is usually a deck that should have been the scroll: without a
mechanism and an aftermath there is no arc, only a list.

---

## §D6. The premise screen, and its `/re-pitch` pairing

The premise screen is a **retelling for a reader who does not hold the context** — which is the
job `/re-pitch` does in chat. The two are the same move in two media, and the field evidence for
this is direct: on PR chrislacey89/skills#297 a `/re-pitch` was run mid-session and its framing became the deck's
opening screen.

Write the premise screen under `/re-pitch`'s rule set:

- **One anchor sentence first** — the whole change in a sentence a reader can carry.
- **Every domain term glossed on first use**, in the sentence that uses it. That gloss is
  never dropped.
- **A glossary card, only for a reader learning the domain** (`/visual-recap` Step 1). It sits
  on the premise screen beside the first-use glosses, never instead of them: one line per term,
  in the order the terms first appear, each line the same gloss the sentence gives. It is
  something to return to on a later screen, not something to read before the story starts, so
  the anchor sentence still comes first. A deck for a reader who already holds the domain has
  no glossary card, and a scroll never has one.

```html
<dl class="dk-gloss" data-feedback-id="gloss" data-feedback-kind="glossary">
  <dt>seam</dt><dd>the line between web and billing: what one sends, what the other checks</dd>
  <dt>outcome</dt><dd>billing's answer for one refund: recorded, rejected, or pending</dd>
</dl>
<style>
  .dk-gloss{display:grid;grid-template-columns:max-content 1fr;gap:var(--s1) var(--s4);margin:var(--s4) 0 0;
    max-width:var(--measure);padding:var(--s3) var(--s4);border:1px solid var(--border);border-radius:var(--r2);
    background:var(--bg-subtle);font-size:13px;line-height:1.55}
  .dk-gloss dt{font-family:var(--mono);font-weight:600;color:var(--fg)} .dk-gloss dd{margin:0;color:var(--fg-muted)}
</style>
```
- **Sentences capped.** A premise screen that runs long has become the thing it exists to
  replace.
- **No forward references.** Nothing on the premise screen may depend on a screen the reader has
  not reached.

`SKILL.md` may **recommend** `/re-pitch` when the audience signals the change feels abstract. It
never invokes it — same rule as every other cross-skill seam in the pack.

---

## §D7. Diagrams in a deck

Deck diagrams are usually the picture of *the whole mechanism before and after* — labeled edges,
fan-outs, styled failure and guard nodes, two graphs the reader compares. That is the
multi-stage/behavioral case, so the default is **Mermaid via CDN with the visible degrade note**,
except where `visual-rendering-core.md` §6 says otherwise (`visual-rendering-core.md` §5, §6;
markup and label-safety in §5 above). The `.fc-*` primitive
stays the right answer for a trivial spine, and is the *recommended* answer when the review
context is known to be offline.

Under Rule 1 a before/after diagram pair is a comparison, so both graphs live on one screen —
`.mmd-wrap` twice inside the same `<section>`, each with its own caption.

Two deck-specific consequences of the CDN opt-in:

- **The degrade note is per figure and on its face**, not once in a footer. A reader who pages
  straight to screen 6 must see it there.
- **Re-run Mermaid when a screen becomes visible**, because a diagram inside a `hidden` section
  has no layout box and renders at zero size. Initialize with `startOnLoad:false` and call
  `run({nodes})` for the screen you just revealed — see §D8.

---

## §D8. The interactions (the whole script)

Prev/next, rail jump, number keys, show-all, theme, and the Mermaid re-run. That is all of it. If
this grows a store, a router, or an `innerHTML` assignment, it has become the app this surface
exists to avoid (`visual-rendering-core.md` §4) — pull it back. The §4 `copyFeedback()`
serializer is separate and unchanged.

```html
<script>
  const dk = document.getElementById('dk');
  function toggleTheme(){   // same as Part I §10: the theme lives on <html>
    const pinned = document.documentElement.dataset.theme;
    const dark = pinned ? pinned === 'dark' : matchMedia('(prefers-color-scheme: dark)').matches;
    document.documentElement.dataset.theme = dark ? 'light' : 'dark';
  }
  const screens = [...dk.querySelectorAll('.screen')];
  const items = [...dk.querySelectorAll('.navitem')];
  const indexOf = id => screens.findIndex(s => s.id === id);
  let cur = 0;

  function show(i){
    cur = Math.max(0, Math.min(screens.length - 1, i));
    dk.classList.remove('all');
    screens.forEach((s, j) => { s.hidden = j !== cur; });
    items.forEach(b => b.classList.toggle('on', b.dataset.to === screens[cur].id));
    document.getElementById('dk-bar').style.width = ((cur + 1) / screens.length * 100) + '%';
    document.getElementById('dk-cnt').textContent = (cur + 1) + ' / ' + screens.length;
    document.getElementById('dk-prev').disabled = cur === 0;
    document.getElementById('dk-next').disabled = cur === screens.length - 1;
    // a diagram inside a hidden section has no layout box, so lay it out on reveal
    if (window.__mmd) { try { window.__mmd.run({ nodes: screens[cur].querySelectorAll('.mermaid') }); } catch (e) {} }
    window.scrollTo({ top: 0, behavior: 'instant' });
  }
  function showAll(){
    dk.classList.add('all');
    if (window.__mmd) { try { window.__mmd.run({ nodes: dk.querySelectorAll('.mermaid') }); } catch (e) {} }
  }
  items.forEach(b => b.addEventListener('click', () => show(indexOf(b.dataset.to))));
  document.getElementById('dk-prev').addEventListener('click', () => show(cur - 1));
  document.getElementById('dk-next').addEventListener('click', () => show(cur + 1));
  document.getElementById('dk-all').addEventListener('click', showAll);
  addEventListener('keydown', e => {
    if (e.metaKey || e.ctrlKey || e.altKey || /^(INPUT|TEXTAREA)$/.test(e.target.tagName)) return;
    const k = e.key.toLowerCase();
    if (k === 'j' || e.key === 'ArrowDown' || e.key === 'ArrowRight') { e.preventDefault(); show(cur + 1); }
    else if (k === 'k' || e.key === 'ArrowUp' || e.key === 'ArrowLeft') { e.preventDefault(); show(cur - 1); }
    else if (k === 'a') showAll();
    else if (k === 't') toggleTheme();
    else if (/^[1-9]$/.test(k) && +k - 1 < screens.length) show(+k - 1);
  });
  show(0);
</script>
```

The `INPUT|TEXTAREA` guard is not optional: without it, typing the letter `a` into a
`[data-feedback-note]` field pages the deck out from under the reviewer mid-sentence.

**The rail binds by `data-to`, never by position.** Each `.navitem` names the `id` of the
screen it opens, and `indexOf` resolves it; the rail's `.dk-grp` headings sit between the
buttons and are not `.navitem`s, so they never enter the count. The positional alternative —
`items.forEach((b, j) => … show(j))` — reads fine and creates an invariant nothing states:
that the two lists stay the same length in the same order forever. Add a rail entry for a
screen you have not written yet, or reorder one list, and every button below the seam opens
the wrong screen while the deck still looks correct. That is the failure this skeleton is
supposed to be immune to, so it is bound out rather than warned about. An `id` in `data-to`
that matches no screen is an authoring error and shows up immediately: the button opens
screen 1 and never lights up.

---

## §D9. Deck Do's and Don'ts

- **Do** put the whole arc in the rail before the reader starts — group headings and per-item
  subtitles. A deck whose rail is a flat list of nine identical labels has spent the paging cost
  and bought nothing.
- **Don't** page a comparison or a population (§D2). If you catch yourself writing "screen 4 vs
  screen 5," you have written the anti-pattern.
- **Do** keep every screen in the DOM and page by `hidden`. Show-all, browser find, print, and
  the feedback serializer all depend on it.
- **Don't** give every screen a keyline; the box means nothing when everything wears it.
- **Do** order the change screens by dependency, not by commit date — the deck is an argument,
  and an argument has an order the history does not.
- **Don't** let the deck outgrow the reading budget (`visual-rendering-core.md` §5). More screens
  is not more coverage; ~8–12 screens is a walkthrough, 30 is a document nobody finishes.
