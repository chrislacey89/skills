#!/usr/bin/env bash
# The needles here are HTML and JavaScript, full of quotes and dollars.
# shellcheck disable=SC2016
# test-reading-path-contract.sh — contract test for /visual-recap's reading
# path (visual-recap-design.md §19).
#
#   bash scripts/test-reading-path-contract.sh               run the suite
#   bash scripts/test-reading-path-contract.sh --emit <file> write the §19
#                                                            example as a page
#
# THE DRIFT CLASS: a quiz that teaches a wrong answer. A reading path asks the
# reader to predict what code does, so an answer with no proof, a stop whose
# excerpt shows lines it does not cite, or a script that loses the reader's
# choice turns a comprehension aid into a confident mistake. The example is
# copied into artifacts, so what is wrong in it ships in every reading path.
#
# WHAT IT PINS, extracted from the real files rather than restated:
#   1. §19 follows §18 and is the last numbered block of Part I, and core §1,
#      core §3, core §4, and SKILL.md carry it.
#   2. The example, as markup: every stop cites a file and a line range, every
#      excerpt line number lies in it, and one or more lines are highlighted;
#      the first stop asks nothing, and not every stop asks; each prediction
#      has two to four choices with exactly one marked right, an answer in a
#      native <details>, a proof with a file:line, a review question, and a
#      recall field, and its stop is a feedback unit named read-<slug>/...;
#      a stop that asks nothing is not a unit; the hop card's link lands on a
#      stop; every CSS token is defined in §1.
#   3. The script: no markup written as a string, no storage, no network, and,
#      under node, run against the example: loading changes nothing, a wrong
#      choice opens the answer, marks both choices, records the choice as the
#      recall, and puts the stop's review question in the panel; Got it takes
#      it out again; a right choice adds nothing.
#
# WHAT IT DOES NOT CHECK: that an answer is true, or that a question is worth
# asking. Those are the author's, and §19 says how to choose them.
#
# node is optional locally: without it the markup and script checks print one
# SKIP line and the registration checks still run. CI has node.

set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY

emit_to=""
case "${1:-}" in
    "") ;;
    --emit)
        [ -n "${2:-}" ] || { printf 'usage: bash scripts/test-reading-path-contract.sh [--emit <file>]\n' >&2; exit 2; }
        case "$2" in /*) emit_to="$2" ;; *) emit_to="$PWD/$2" ;; esac ;;
    *) printf 'usage: bash scripts/test-reading-path-contract.sh [--emit <file>]\n' >&2; exit 2 ;;
esac

repo_root="$(cd "$(dirname "$0")/.." && pwd -P)"
cd "$repo_root" || exit 1
DESIGN=docs/visual-recap-design.md
CORE=docs/visual-rendering-core.md
SKILL=visual-recap/SKILL.md

pass=0; fail=0
section() { printf '\n=== %s ===\n' "$1"; }
ok()    { printf '  ok   %s\n' "$1"; pass=$((pass + 1)); }
bad()   { printf '  FAIL %s\n' "$1"; [ -n "${2:-}" ] && printf '       %s\n' "$2"; fail=$((fail + 1)); }
check() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1" "expected [$2], got [$3]"; fi; }
fatal() { printf '  FATAL %s\n' "$1" >&2; printf '\n---\n%d passed, %d failed\n' "$pass" "$((fail + 1))"; exit 1; }

span() { awk -v s="$1" -v e="$2" 'on && $0 ~ e {exit} !on && $0 ~ s {on = 1} on'; }
first_html_fence() { awk '/^```html$/ {on = 1; next} on && /^```$/ {exit} on'; }

s19="$(span '^## 19[.] Block: reading path' '^## ' <"$DESIGN")"
[ -n "$s19" ] || fatal "$DESIGN has no §19 reading path"
example="$(first_html_fence <<<"$s19")"
[ -n "$example" ] || fatal "§19 has no html example"
script="$(awk '/^<script>$/ {on = 1; next} on && /^<\/script>$/ {exit} on' <<<"$example")"
css="$(awk '/^<style>$/ {on = 1; next} on && /^<\/style>$/ {exit} on' <<<"$example")"
[ -n "$script" ] || fatal "§19 has no script"
[ -n "$css" ] || fatal "§19 has no style block"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

if [ -n "$emit_to" ]; then
    tokens="$(span '^## 1[.] ' '^## 2[.] ' <"$DESIGN" | awk '/^<style>$/ {on = 1; next} on && /^<\/style>$/ {exit} on')"
    printf '<!DOCTYPE html>\n<html lang="en" data-theme="dark"><head><meta charset="utf-8"><title>§19 reading path</title>\n<style>\n%s\nbody{margin:0;padding:32px;background:var(--bg);color:var(--fg);font-family:var(--sans)}\n</style></head><body>\n%s\n</body></html>\n' "$tokens" "$example" >"$emit_to"
    printf 'wrote %s\n' "$emit_to"
    exit 0
fi

# -----------------------------------------------------------------------------
section "§19 is the last numbered block of Part I and is registered"
# -----------------------------------------------------------------------------
check "§19 follows §18 and nothing numbered follows it" "18 19" \
    "$(sed -n '/^# Part II/q; p' "$DESIGN" | sed -nE 's/^## ([0-9]+)[.] .*/\1/p' | tail -2 | paste -sd' ' -)"
check "Do's and Don'ts follows §19" "## Do's and Don'ts" \
    "$(awk '/^## 19[.] / {on = 1; next} on && /^## / {print; exit}' "$DESIGN")"
if grep -qE '^\| \*\*reading path\*\* \|' "$CORE"; then ok "core §3's table has a reading path row"; else bad "core §3's table has no reading path row"; fi
registry="$(span '^### Stable ids' '^### The Copy-feedback' <"$CORE")"
if grep -qF '`read-<slug>/<stop-slug>`' <<<"$registry"; then ok "core §4 registers read-<slug>/<stop-slug>"; else bad "core §4 does not register read-<slug>/<stop-slug>"; fi
if grep -qF 'visual-recap-design.md` §19' < <(span '^## 1[.] ' '^## 2[.] ' <"$CORE"); then ok "core §1 grades the reading path's answers"; else bad "core §1 does not name §19"; fi
if grep -qF 'visual-recap-design.md` §19' "$SKILL"; then ok "SKILL.md points at §19"; else bad "SKILL.md does not point at §19"; fi

# -----------------------------------------------------------------------------
section "the script writes no markup, reads no storage, and calls no network"
# -----------------------------------------------------------------------------
found="$(grep -nE 'innerHTML|outerHTML|insertAdjacentHTML|document[.]write|fetch[(]|XMLHttpRequest|WebSocket|localStorage|sessionStorage|indexedDB|cookie' <<<"$script" || true)"
if [ -z "$found" ]; then ok "the script is closed to markup strings, storage, and the network"; else bad "the script reaches outside the page" "$found"; fi

# -----------------------------------------------------------------------------
section "every CSS token is defined in §1"
# -----------------------------------------------------------------------------
defined="$(span '^## 1[.] ' '^## 2[.] ' <"$DESIGN" | grep -oE -- '--[a-z0-9-]+:' | tr -d ':' | sort -u)"
used="$(grep -oE 'var\(--[a-z0-9-]+' <<<"$css" | sed 's/var(//' | sort -u)"
missing="$(comm -23 <(printf '%s\n' "$used") <(printf '%s\n' "$defined"))"
if [ -z "$missing" ]; then ok "the CSS uses only §1 tokens"; else bad "the CSS uses tokens §1 does not define" "$(tr '\n' ' ' <<<"$missing")"; fi

# -----------------------------------------------------------------------------
section "the example's markup, and its script run under node"
# -----------------------------------------------------------------------------
if ! command -v node >/dev/null 2>&1; then
    printf '  SKIP markup and script checks: node is not on PATH\n'
else
    printf '%s\n' "$example" >"$tmp/page.html"
    printf '%s\n' "$script" >"$tmp/read.js"
    cat >"$tmp/run.js" <<'JS'
const fs = require('fs');
const [file, scriptFile, mode] = process.argv.slice(2);
const key = k => 'data-' + k.replace(/[A-Z]/g, c => '-' + c.toLowerCase());
const decode = s => s.replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&amp;/g, '&');
class El {
  constructor(tag, attrs = {}, text = '') {
    Object.assign(this, { tag, attrs, text, kids: [], parent: null, on: {}, disabled: false, open: false, value: '' });
    this.dataset = new Proxy({}, { get: (_, k) => this.attrs[key(k)], set: (_, k, v) => { this.attrs[key(k)] = String(v); return true; } });
  }
  get id() { return this.attrs.id; }
  get children() { return this.kids.filter(k => k.tag !== '#'); }
  getAttribute(k) { return k in this.attrs ? this.attrs[k] : null; }
  setAttribute(k, v) { this.attrs[k] = String(v); }
  hasAttribute(k) { return k in this.attrs; }
  get textContent() { return this.tag === '#' ? this.text : this.kids.map(k => k.textContent).join(''); }
  set textContent(v) { this.kids = [new El('#', {}, String(v))]; }
  appendChild(e) { e.parent = this; this.kids.push(e); return e; }
  replaceChildren() { this.kids = []; }
  get classList() {
    const get = () => new Set((this.attrs.class || '').split(' ').filter(Boolean));
    const put = s => { this.attrs.class = [...s].join(' '); };
    return {
      add: n => { const s = get(); s.add(n); put(s); },
      toggle: (n, on) => { const s = get(); if (on) s.add(n); else s.delete(n); put(s); },
      contains: n => get().has(n),
    };
  }
  matches(sel) {
    const m = /^([a-z]*)((?:\.[\w-]+)*)(?:\[([\w-]+)(?:="([^"]*)")?\])?$/.exec(sel);
    if (!m) throw new Error('selector not supported by the test document: ' + sel);
    const classes = m[2].split('.').filter(Boolean), have = (this.attrs.class || '').split(' ');
    return this.tag !== '#' && (!m[1] || this.tag === m[1]) && classes.every(c => have.includes(c))
      && (!m[3] || (m[3] in this.attrs && (m[4] === undefined || this.attrs[m[3]] === m[4])));
  }
  closest(sel) { let p = this; while (p && !(p.tag !== 'root' && p.matches(sel))) p = p.parent; return p; }
  querySelectorAll(sel) { return this.kids.flatMap(k => [...(k.matches(sel) ? [k] : []), ...k.querySelectorAll(sel)]); }
  querySelector(sel) { return this.querySelectorAll(sel)[0] || null; }
}
function load(f) {
  const root = new El('root');
  let at = root;
  for (const t of fs.readFileSync(f, 'utf8').match(/<!--[\s\S]*?-->|<style>[\s\S]*?<\/style>|<script>[\s\S]*?<\/script>|<\/[^>]+>|<[^>]+>|[^<]+/g)) {
    if (t.startsWith('<!') || t.startsWith('<style>') || t.startsWith('<script>')) continue;
    if (t.startsWith('</')) {
      const tag = t.slice(2, -1);
      let p = at;
      while (p && p.tag !== tag) p = p.parent;
      if (p && p.parent) at = p.parent;
    } else if (t.startsWith('<')) {
      const tag = /^<([^\s/>]+)/.exec(t)[1];
      const attrs = {};
      for (const a of t.slice(tag.length + 1).matchAll(/([^\s=\/>"]+)(?:="([^"]*)")?/g)) attrs[a[1]] = decode(a[2] ?? '');
      const el = new El(tag, attrs);
      at.appendChild(el);
      if (!t.endsWith('/>') && !['meta', 'br', 'input'].includes(tag)) at = el;
    } else at.appendChild(new El('#', {}, decode(t)));
  }
  return root;
}
const root = load(file);
const say = (good, what) => console.log((good ? 'ok ' : 'FAIL ') + what);
const fig = root.querySelector('figure.vr-read');
const slug = (fig.attrs.id || '').replace(/^read-/, '');
const stops = fig.querySelectorAll('section.vr-read-stop');

// --- the markup ---
say(stops.length >= 2, `the example has ${stops.length} stops`);
stops.forEach((s, i) => {
  const name = s.attrs.id || `stop ${i + 1}`;
  const src = /^[\w.-]+:[^:\s]+:(\d+)-(\d+)$/.exec(s.attrs['data-src'] || '');
  say(!!src, `${name}: data-src is <repo>:<path>:<from>-<to>`);
  say((s.attrs.id || '').startsWith(`read-${slug}-`), `${name}: its id is read-${slug}-<stop>`);
  const lines = s.querySelectorAll('span.vr-ln');
  const out = lines.filter(l => !src || +l.attrs['data-n'] < +src[1] || +l.attrs['data-n'] > +src[2]);
  say(lines.length > 0 && out.length === 0, `${name}: every excerpt line number lies in its range`);
  say(s.querySelectorAll('span.is-hl').length > 0, `${name}: the excerpt highlights a line`);
  const ask = s.querySelector('div.vr-read-ask');
  if (!ask) { say(!('data-feedback-id' in s.attrs), `${name}: a stop that asks nothing is not a feedback unit`); return; }
  const picks = ask.querySelectorAll('button[data-pick]');
  say(picks.length >= 2 && picks.length <= 4, `${name}: two to four choices`);
  say(picks.filter(p => 'data-right' in p.attrs).length === 1, `${name}: exactly one choice is marked right`);
  const ans = ask.querySelector('details.vr-read-answer');
  say(!!ans && !!ans.querySelector('summary'), `${name}: the answer is a native <details> with a summary`);
  say(!!ans && /[\w.-]+:[^\s:]+:\d+/.test((ans.querySelector('p.vr-read-proof') || { textContent: '' }).textContent), `${name}: the answer cites a file:line proof`);
  say(!!ans && !!ans.querySelector('p.vr-read-review'), `${name}: the answer holds a review question`);
  say(!!ask.querySelector('input[data-feedback-recall]'), `${name}: the stop has a recall field`);
  say(s.attrs['data-feedback-kind'] === 'read' && (s.attrs['data-feedback-id'] || '').startsWith(`read-${slug}/`), `${name}: it is a feedback unit read-${slug}/<stop>`);
});
const asks = stops.filter(s => s.querySelector('div.vr-read-ask'));
say(!stops[0].querySelector('div.vr-read-ask'), 'the first stop asks nothing');
say(asks.length >= 1 && asks.length < stops.length, 'some stops ask and not every stop does');
const hopLinks = root.querySelectorAll('a.vr-hop-read');
say(hopLinks.length > 0 && hopLinks.every(a => stops.some(s => '#' + s.attrs.id === a.attrs.href)), "the hop card's link lands on a stop");
say(stops.every(s => (s.attrs.class || '').split(' ').includes('asserted')) && /example/.test((fig.querySelector('p.vr-read-ex') || { textContent: '' }).textContent),
  'the example code is marked asserted and labeled');

// --- the script ---
const listeners = {};
new Function('document', 'window', fs.readFileSync(scriptFile, 'utf8'))(
  { querySelectorAll: s => root.querySelectorAll(s), querySelector: s => root.querySelector(s), createElement: t => new El(t) },
  { addEventListener: (k, fn) => { listeners[k] = fn; } });
const list = fig.querySelector('ol.vr-read-qs-list');
const stop = asks[0], ask = stop.querySelector('div.vr-read-ask');
const picks = ask.querySelectorAll('button[data-pick]');
const right = picks.find(p => 'data-right' in p.attrs), wrong = picks.find(p => !('data-right' in p.attrs));
const review = stop.querySelector('p.vr-read-review').textContent.replace(/^Review question:\s*/, '');
say(list.children.length === 0 && !('data-verdict' in stop.attrs) && !ask.querySelector('details').open, 'loading answers nothing and opens nothing');
(wrong.onclick || (() => { throw new Error('a choice has no click handler'); }))();
say(ask.querySelector('details').open, 'a choice opens the answer');
say(wrong.classList.contains('is-picked') && right.classList.contains('is-right') && picks.every(p => p.disabled), 'a choice marks the pick and the answer, and locks the choices');
say(ask.querySelector('input[data-feedback-recall]').value === wrong.textContent.trim(), 'the choice is recorded as the recall');
say(stop.attrs['data-verdict'] === 'unsure', 'a wrong choice leaves the stop unsure');
say(list.children.length === 1 && list.children[0].querySelector('a').href === '#' + stop.attrs.id
  && list.children[0].textContent === review, "a wrong choice puts the stop's review question in the panel, linked to the stop");
ask.querySelector('button[data-sure="got-it"]').onclick();
say(stop.attrs['data-verdict'] === 'got-it' && list.children.length === 0, 'Got it takes the question out again');
ask.querySelector('button[data-sure="unsure"]').onclick();
say(list.children.length === 1, 'Still unsure puts it back');
const fresh = load(file), fstop = fresh.querySelectorAll('section.vr-read-stop').filter(s => s.querySelector('div.vr-read-ask'))[0];
new Function('document', 'window', fs.readFileSync(scriptFile, 'utf8'))(
  { querySelectorAll: s => fresh.querySelectorAll(s), querySelector: s => fresh.querySelector(s), createElement: t => new El(t) },
  { addEventListener: () => {} });
fstop.querySelectorAll('button[data-pick]').find(p => 'data-right' in p.attrs).onclick();
say(fstop.attrs['data-verdict'] === 'got-it' && fresh.querySelector('ol.vr-read-qs-list').children.length === 0, 'a right choice adds no question');
listeners.beforeprint && listeners.beforeprint();
say(!!listeners.beforeprint && root.querySelectorAll('details.vr-read-answer').every(d => d.open), 'printing opens every answer');
JS
    if node "$tmp/run.js" "$tmp/page.html" "$tmp/read.js" >"$tmp/run.out" 2>"$tmp/run.err"; then
        while IFS= read -r line; do
            case "$line" in
                "ok "*) ok "${line#ok }" ;;
                "FAIL "*) bad "${line#FAIL }" ;;
            esac
        done <"$tmp/run.out"
    else
        bad "the example's checks ran under node" "$(cat "$tmp/run.err")"
    fi

    # Self-test: the line-range check must catch an excerpt line outside its range.
    sed 's/data-n="22"/data-n="99"/' "$tmp/page.html" >"$tmp/planted.html"
    if grep -q '^FAIL .*every excerpt line number lies in its range' < <(node "$tmp/run.js" "$tmp/planted.html" "$tmp/read.js" 2>/dev/null); then
        ok "self-test, caught: an excerpt line outside its stop's range"
    else
        bad "self-test, missed: an excerpt line outside its stop's range"
    fi
    # Self-test: the one-right-answer check must catch a second right choice.
    sed 's/<button type="button" data-pick>It accepts it/<button type="button" data-pick data-right>It accepts it/' "$tmp/page.html" >"$tmp/planted2.html"
    if grep -q '^FAIL .*exactly one choice is marked right' < <(node "$tmp/run.js" "$tmp/planted2.html" "$tmp/read.js" 2>/dev/null); then
        ok "self-test, caught: a second choice marked right"
    else
        bad "self-test, missed: a second choice marked right"
    fi
fi

printf '\n---\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
