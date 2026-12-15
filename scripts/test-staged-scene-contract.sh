#!/usr/bin/env bash
# The needles here are HTML, JavaScript, and jq, full of quotes and dollars.
# shellcheck disable=SC2016
# test-staged-scene-contract.sh — contract test for /visual-recap's staged
# scene (visual-recap-design.md §18, chrislacey89/skills#798).
#
#   bash scripts/test-staged-scene-contract.sh               run the suite
#   bash scripts/test-staged-scene-contract.sh --emit <file> write the §18
#                                                            example as a page
#
# THE DRIFT CLASS: a vivid picture that carries more than the plan does. A
# scene draws what does not exist yet and shows it moving, so it reads as
# settled. It stays honest through structure, and every piece of that structure
# is easy to lose when the example is edited: a step with no source, a view put
# behind a control, a list that falls behind its frame, a static frame that
# disagrees with the data the script plays. The example is copied verbatim into
# artifacts, so what is wrong in it ships in every scene.
#
# THE STATE IS WRITTEN TWICE, on purpose. The markup holds each view's last
# frame so the page reads with no script, and the data holds the steps the
# script plays. The suite computes each last frame from the data and compares
# it with the markup, which is what keeps the two one picture.
#
# WHAT IT PINS, extracted from the real files rather than restated:
#   1. §18 is the last numbered block, and core §3, core §4, and SKILL.md
#      carry it.
#   2. The example, as markup alone: views present and visible, the key above
#      them, one list item per step with the same caption and source, every
#      step cited or marked, each view's split and chip, the example-values
#      label, every token defined in §1.
#   3. The script: closed to the network and to storage, no handle on what is
#      visible, and, under node, parsed and run: nothing plays by itself, Next
#      moves one view one step, and the last step is the authored frame.
#   4. SKILL.md Step 1 maps each category of shape/SKILL.md's closing summary,
#      each heading of write-a-prd/SKILL.md's pitch template, and, for a
#      slice set, each field the read block prints and each part of
#      prd-to-issues/SKILL.md's Boundary Map. Slice fixtures are built from
#      that skill's issue template, so a renamed section fails here.
#   5. The read blocks, RUN as written under bash and zsh against a stub gh and
#      scratch sidecars. Every refusal exits nonzero with a reason on stderr
#      and nothing on stdout, so a failed read never looks like an empty plan.
#      The rule for what counts as a PRD is pinned to the one /execute reads.
#   6. §18's finished-diff data (follow one item, chrislacey89/skills#849):
#      two views, before then after, and every step cites the file:line of
#      its hop and names only items the scene draws. The hop-list form: each
#      card cites its hop, an example value is asserted, the markup is the
#      last step, the script is closed, for the before list and the after
#      list alike. A §7 behavior switch names a step in each of the two
#      traces (data-drives), flipping it moves the list of the state it
#      flips to and nothing moves on load, and its markup carries both states.
#
# WHAT IT DOES NOT CHECK: that a caption is true or that a picture is clear.
# No prose is searched for a rule's wording
# (docs/solutions/testing-patterns/a-planted-term-cannot-discriminate-meaning-2026-09-04.md).
# The one number it reads from prose is core §1's chip bar, and it stops when
# that is no longer two-thirds.
#
# node is optional locally: without it the parse check, which also runs the
# script it parsed, prints one SKIP line and everything else still runs.

set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY

emit_to=""
case "${1:-}" in
    "") ;;
    --emit)
        [ -n "${2:-}" ] || { printf 'usage: bash scripts/test-staged-scene-contract.sh [--emit <file>]\n' >&2; exit 2; }
        case "$2" in /*) emit_to="$2" ;; *) emit_to="$PWD/$2" ;; esac ;;
    *) printf 'usage: bash scripts/test-staged-scene-contract.sh [--emit <file>]\n' >&2; exit 2 ;;
esac

repo_root="$(cd "$(dirname "$0")/.." && pwd -P)"
cd "$repo_root" || exit 1
DESIGN=docs/visual-recap-design.md
CORE=docs/visual-rendering-core.md
SKILL=visual-recap/SKILL.md
SHAPE=shape/SKILL.md
PITCH=write-a-prd/SKILL.md
EXECUTE=execute/SKILL.md
SLICER="prd-to-issues/SKILL.md"

pass=0; fail=0
section() { printf '\n=== %s ===\n' "$1"; }
ok()    { printf '  ok   %s\n' "$1"; pass=$((pass + 1)); }
bad()   { printf '  FAIL %s\n' "$1"; [ -n "${2:-}" ] && printf '       %s\n' "$2"; fail=$((fail + 1)); }
check() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1" "expected [$2], got [$3]"; fi; }
clean() { if [ -z "$2" ]; then ok "$1"; else bad "$1" "$2"; fi; }
flags() { if [ -n "$2" ]; then ok "self-test, caught: $1"; else bad "self-test, missed: $1" "the detector printed nothing for a broken copy"; fi; }
fatal() { printf '  FATAL %s\n' "$1" >&2; printf '\n---\n%d passed, %d failed\n' "$pass" "$((fail + 1))"; exit 1; }

# --- readers -----------------------------------------------------------------

# span <start-regex> <end-regex>: stdin from the start line up to the end line.
span() { awk -v s="$1" -v e="$2" 'on && $0 ~ e {exit} !on && $0 ~ s {on = 1} on'; }
# html_fences: the bodies of every html fence, in order.
html_fences() { awk '/^```html$/ {on = 1; next} on && /^```$/ {on = 0; next} on'; }
first_html_fence() { awk '/^```html$/ {on = 1; next} on && /^```$/ {exit} on'; }
scene_data() { awk '/^<script type="application\/json" data-scene>$/ {on = 1; next} on && /^<\/script>$/ {exit} on'; }
scene_script() { awk '/^<script>$/ {on = 1; next} on && /^<\/script>$/ {exit} on'; }
scene_css() { awk '/^<style>$/ {on = 1; next} on && /^<\/style>$/ {exit} on'; }
without_scripts() { awk '/^<script/ {on = 1} !on {print} /^<\/script>$/ {on = 0}'; }
# view_markup <id>: one view's section, from the markup on stdin.
view_markup() { awk -v v="data-view=\"$1\"" '/<section / && index($0, v) {on = 1} on {print} on && /<\/section>/ {exit}'; }
# attr <name>: that attribute's value on each line that has it.
attr() { sed -nE "s/.* $1=\"([^\"]*)\".*/\1/p"; }
# inner <marker>: the text of the first element on each line whose tag has the marker.
inner() { sed -nE "s/.*<[^>]*$1[^>]*>([^<]*)<.*/\1/p"; }
# marked_block <first line>: the bash fence that opens with that line.
marked_block() {
    awk -v m="$1" '
        /^```bash$/ { inb = 1; first = 1; buf = ""; next }
        inb && /^```$/ { if (keep) { printf "%s", buf; exit } inb = 0; next }
        inb { if (first && $0 == m) keep = 1; first = 0; buf = buf $0 "\n" }'
}
unescape() { sed -e 's/&lt;/</g; s/&gt;/>/g; s/&quot;/"/g; s/&amp;/\&/g'; }

design_s18="$(span '^## 18[.] Block: staged scene' '^## ' <"$DESIGN")"
[ -n "$design_s18" ] || fatal "$DESIGN has no '## 18. Block: staged scene' section"
# The plan example is every html fence before the hop-list form; that form has its own checks.
example="$(awk '/^[*][*]The hop-list form[.][*][*]/ {exit} {print}' <<<"$design_s18" | html_fences)"
[ -n "$example" ] || fatal "§18 has no html example"
tokens="$(span '^## 1[.] ' '^## 2[.] ' <"$DESIGN" | first_html_fence)"
[ -n "$tokens" ] || fatal "§1 has no token block"

page() {
    printf '%s\n' '<!doctype html>' '<html lang="en">' '<meta charset="utf-8">' \
        '<meta name="viewport" content="width=device-width, initial-scale=1">' \
        '<title>Staged scene example</title>'
    printf '%s\n' "$tokens"
    printf '%s\n' '<body style="background:var(--bg);color:var(--fg);font-family:var(--sans);padding:var(--s4)">'
    printf '%s\n' "$example" '</body>' '</html>'
}

if [ -n "$emit_to" ]; then
    page >"$emit_to" || { printf 'could not write %s\n' "$emit_to" >&2; exit 1; }
    printf 'wrote %s\n' "$emit_to"
    exit 0
fi

command -v jq >/dev/null 2>&1 || fatal "jq is required"
tmp="$(mktemp -d)" || fatal "could not create a temp directory"
tmp="$(cd "$tmp" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT

markup="$(without_scripts <<<"$example")"
data="$(scene_data <<<"$example")"
script="$(scene_script <<<"$example")"
css="$(scene_css <<<"$example")"
[ -n "$script" ] || fatal "§18 has no script"
[ -n "$css" ] || fatal "§18 has no style block"
jq -e '.views | type == "array" and length > 0' <<<"$data" >/dev/null 2>&1 || fatal "§18's scene data is not JSON with views"
slug="$(jq -r '.id' <<<"$data")"
view_ids="$(jq -r '.views[].id' <<<"$data")"

# -----------------------------------------------------------------------------
section "§18 is the last numbered block and is registered"
# -----------------------------------------------------------------------------
check "§18 follows §17 and nothing numbered follows it" "17 18" \
    "$(sed -n '/^# Part II/q; p' "$DESIGN" | sed -nE 's/^## ([0-9]+)[.] .*/\1/p' | tail -2 | paste -sd' ' -)"
check "Do's and Don'ts follows §18" "## Do's and Don'ts" \
    "$(awk '/^## 18[.] / {on = 1; next} on && /^## / {print; exit}' "$DESIGN")"
if grep -qF '§18' < <(span '^## §D2[.] ' '^## §D3[.] ' <"$DESIGN"); then ok "§D2 places §18 in a deck"; else bad "§D2 does not mention §18"; fi
if grep -qE '^\| \*\*staged scene\*\* \|.*forward-looking' "$CORE"; then ok "core §3's table has a forward-looking staged scene row"; else bad "core §3's table has no forward-looking staged scene row"; fi

class="$(span '^### Forward-looking blocks' '^---$' <"$CORE")"
members="$(sed -nE 's/^- the \*\*([^*]+)\*\*.*/\1/p' <<<"$class" | sort)"
rows="$(sed -nE '/forward-looking/ s/^\| \*\*([^*]+)\*\* \|.*/\1/p' "$CORE" | sort)"
check "core §1's class list is §3's forward-looking rows" "$rows" "$members"
if grep -qxF 'staged scene' <<<"$members"; then ok "core §1 lists the staged scene in the class"; else bad "core §1's class list lacks the staged scene" "$members"; fi
if grep -qF 'visual-recap-design.md` §18' < <(span '^## 6[.] ' '^## 7[.] ' <"$CORE"); then ok "core §6 names §18"; else bad "core §6 does not name §18"; fi

registry="$(span '^### Stable ids' '^### The Copy-feedback' <"$CORE")"
for shape in 'scene-<slug>' 'scene-<slug>/<view>'; do
    if grep -qF "\`$shape\`" <<<"$registry"; then ok "core §4 registers $shape"; else bad "core §4 does not register $shape"; fi
done

# -----------------------------------------------------------------------------
section "every view is in the document and visible, with the script removed"
# -----------------------------------------------------------------------------
n_views="$(jq '.views | length' <<<"$data")"
if [ "$n_views" -ge 2 ]; then ok "the example has $n_views views"; else bad "the example has fewer than two views"; fi
check "the markup has one frame per view, in the data's order" "$view_ids" "$(grep -F '<section class="vr-scene-view"' <<<"$markup" | attr data-view)"

# visibility_defects <markup> <css> <script>: one line per way to hide a view.
visibility_defects() {
    local elements
    elements="$(awk '/^<style>$/ {on = 1} !on {print} /^<\/style>$/ {on = 0}' <<<"$1")"
    grep -nE '[[:space:]]hidden([=[:space:]>]|$)|display:[[:space:]]*none|visibility:[[:space:]]*(hidden|collapse)|opacity:[[:space:]]*0([;}" ]|$)|<details|role="tab|type="radio"' <<<"$elements" | sed 's/^/markup /'
    grep -nE 'display:[[:space:]]*none|visibility:[[:space:]]*(hidden|collapse)|opacity:[[:space:]]*0([;} ]|$)|content-visibility' <<<"$2" | sed 's/^/css /'
    grep -nE 'hidden|display|visibility|opacity|classList|className|cssText|innerHTML|outerHTML|replaceChildren|[.]remove[(]' <<<"$3" | sed 's/^/script /'
}
clean "nothing in the markup, CSS, or script can hide a view" "$(visibility_defects "$markup" "$css" "$script")"
flags "a hidden view" "$(visibility_defects "${markup/<section class=\"vr-scene-view\"/<section hidden class=\"vr-scene-view\"}" "$css" "$script")"
flags "a display:none rule" "$(visibility_defects "$markup" "$css
.vr-scene-view.is-off{display:none}" "$script")"
flags "a handler that toggles a class" "$(visibility_defects "$markup" "$css" "$script
view.classList.toggle('is-off');")"

key_line="$(grep -nF 'class="vr-scene-key"' <<<"$markup" | head -1 | cut -d: -f1)"
first_view="$(grep -nF '<section class="vr-scene-view"' <<<"$markup" | head -1 | cut -d: -f1)"
if [ "${key_line:-999999}" -lt "${first_view:-0}" ]; then ok "the key sits above the first frame"; else bad "the key is not above the first frame"; fi

check "the figure's id has the registered shape" "scene-$slug" "$(grep -F '<figure class="vr-scene"' <<<"$markup" | attr data-feedback-id)"
fig_note="$(grep -nF 'data-feedback-note' <<<"$markup" | head -1 | cut -d: -f1)"
if [ "${fig_note:-999999}" -lt "${first_view:-0}" ]; then ok "the scene's own note is the first one the serializer finds"; else bad "the scene has no note of its own before its views"; fi

while IFS= read -r v; do
    [ -n "$v" ] || continue
    vm="$(view_markup "$v" <<<"$markup")"
    check "$v: the view's id" "scene-$slug/$v" "$(grep -F '<section ' <<<"$vm" | attr data-feedback-id)"
    for part in '<svg role="img"' 'aria-label="' 'class="vr-scene-cap" aria-live="polite"' '<ol class="vr-scene-steps">' 'data-feedback-note'; do
        if grep -qF -- "$part" <<<"$vm"; then ok "$v: the script-free page has $part"; else bad "$v: the script-free page lacks $part"; fi
    done
done <<<"$view_ids"

# -----------------------------------------------------------------------------
section "every step is cited or visibly asserted"
# -----------------------------------------------------------------------------
unmarked_items() {
    local li
    while IFS= read -r li; do
        grep -qE ' data-src="[^"]+"' <<<"$li" && continue
        grep -qE '<li[^>]* class="([^"]* )?asserted( [^"]*)?"' <<<"$li" && continue
        printf '%s\n' "$li"
    done < <(grep -E '<li[ >]')
}
# listed_steps: caption, source, and mark for each list item. A function
# because bash 3.2 cannot parse a case inside a command substitution.
listed_steps() {
    local li mark
    while IFS= read -r li; do
        mark=cited
        case "$li" in *'class="asserted"'*) mark=asserted ;; esac
        printf '%s | %s | %s\n' "$(inner 'class="vr-scene-c"' <<<"$li" | unescape)" "$(attr data-src <<<"$li" | unescape)" "$mark"
    done < <(grep -E '<li[ >]')
}
unmarked_steps() {
    jq -r '.views[] | .id as $v | .steps[]
        | select(.asserted != true and (((.src // []) | map(select(length > 0)) | length) == 0))
        | $v + ": " + .c'
}
clean "every list item has a source or the asserted class" "$(unmarked_items <<<"$markup")"
clean "every step in the data has a source or asserted: true" "$(unmarked_steps <<<"$data")"
one_src="$(grep -F '<li data-src="' <<<"$markup" | head -1 | attr data-src)"
[ -n "$one_src" ] || fatal "the example has no cited list item to build a fixture from"
flags "one list item's source removed" "$(unmarked_items <<<"${markup/<li data-src=\"$one_src\"/<li}")"
flags "one step's source removed" "$(jq '(first(.views[].steps[] | select(.asserted != true))).src = []' <<<"$data" | unmarked_steps)"

if grep -qF 'two-thirds or more of its cells asserted' <<<"$class"; then ok "core §1's chip bar is the one this suite computes"; else fatal "core §1's chip bar is no longer two-thirds; update the arithmetic here with it"; fi
if grep -qF 'visual-rendering-core.md` §1' <<<"$design_s18"; then ok "§18 points at core §1"; else bad "§18 does not point at core §1"; fi
clean "§18 does not restate the bar's number" "$(grep -niE 'two[ -]thirds|2/3|66 ?%|67 ?%' <<<"$design_s18")"

# chip_defect <chips> <asserted> <total>
chip_defect() {
    local want=0
    [ $((3 * $2)) -ge $((2 * $3)) ] && want=1
    [ "$1" -eq "$want" ] || printf '%s chips for %s of %s asserted\n' "$1" "$2" "$3"
}
chipped=0
while IFS= read -r v; do
    [ -n "$v" ] || continue
    vm="$(view_markup "$v" <<<"$markup")"
    total="$(jq --arg v "$v" '.views[] | select(.id == $v) | .steps | length' <<<"$data")"
    asserted="$(jq --arg v "$v" '[.views[] | select(.id == $v) | .steps[] | select(.asserted == true)] | length' <<<"$data")"
    check "$v: one list item per step" "$total" "$(grep -cE '<li[ >]' <<<"$vm")"
    check "$v: captions, sources, and marks match the data" \
        "$(jq -r --arg v "$v" '.views[] | select(.id == $v) | .steps[] | [.c, ((.src // []) | join("; ")), (if .asserted == true then "asserted" else "cited" end)] | join(" | ")' <<<"$data")" \
        "$(listed_steps <<<"$vm")"
    check "$v: the stated split" "$((total - asserted)) cited · $asserted asserted" "$(inner 'class="vr-scene-split"' <<<"$vm")"
    if [ "$asserted" -lt "$total" ]; then ok "$v: at least one cited step"; else bad "$v: no cited step"; fi
    chips="$(grep -cF 'class="vr-scene-chip"' <<<"$vm")"
    clean "$v: chipped exactly when core §1's bar says so" "$(chip_defect "$chips" "$asserted" "$total")"
    chipped=$((chipped + chips))
done <<<"$view_ids"
if [ "$chipped" -ge 1 ]; then ok "the example shows a chipped view to copy"; else bad "the example shows no chipped view"; fi
flags "two of three asserted and no chip" "$(chip_defect 0 2 3)"
flags "one of three asserted and a chip" "$(chip_defect 1 1 3)"
clean "two of three asserted and a chip passes" "$(chip_defect 1 2 3)"

# -----------------------------------------------------------------------------
section "each static frame is the last step of its data"
# -----------------------------------------------------------------------------
states='focus ok fail risk maybe dim new'
clean "the data uses the closed set of states" "$(jq -r --arg s "$states" '
    ($s | split(" ") + [""]) as $known
    | .views[] | (.init // {}), .steps[] | (.set // {})[] | . as $x
    | select(($known | index([$x])) == null)' <<<"$data")"

# expected_frame <view>: id|state|title|subtitle for each item the view shows.
expected_frame() {
    jq -r --arg v "$1" '
        .items as $items
        | (.views[] | select(.id == $v)) as $view
        | (reduce (($view.init // {}), $view.steps[]) as $d ({set: {}, text: {}};
            .set += ($d.set // {}) | .text += ($d.text // {}))) as $last
        | $items[]
        | select((.only // "") as $o | $o == "" or (($o | split(",") | index($v)) != null))
        | [.id, ($last.set[.id] // ""), ($last.text[.id + ".t"] // .t // ""), ($last.text[.id + ".s"] // .s // "")]
        | join("|")' <<<"$data"
}
drawn_frame() {
    local row
    while IFS= read -r row; do
        printf '%s|%s|%s|%s\n' "$(attr data-item <<<"$row")" "$(attr data-state <<<"$row")" \
            "$(inner 'data-slot="t"' <<<"$row" | unescape)" "$(inner 'data-slot="s"' <<<"$row" | unescape)"
    done < <(grep -F ' data-item="')
}
glyph_of() { grep -F "class=\"vr-scene-sw\" data-state=\"$1\"" <<<"$markup" | head -1 | inner 'class="vr-scene-sw"'; }

seen_glyphs=""
for st in $states; do
    g="$(glyph_of "$st")"
    if [ -n "$g" ]; then ok "the key draws '$st' with a glyph or tag"; else bad "the key has no glyph or tag for '$st'"; fi
    if grep -qF "\"$g\"" <<<"$script" || grep -qF "'$g'" <<<"$script"; then ok "the script draws the key's mark for '$st'"; else bad "the script does not draw the key's mark for '$st'"; fi
    if grep -qF "[data-state=\"$st\"]" <<<"$css"; then ok "the CSS styles '$st'"; else bad "the CSS has no rule for '$st'"; fi
    seen_glyphs="$seen_glyphs$g
"
done
clean "no two states share a mark" "$(sed '/^$/d' <<<"$seen_glyphs" | sort | uniq -d)"

while IFS= read -r v; do
    [ -n "$v" ] || continue
    vm="$(view_markup "$v" <<<"$markup")"
    check "$v: items, states, and text equal the last step" "$(expected_frame "$v")" "$(drawn_frame <<<"$vm")"
    while IFS= read -r row; do
        id="$(attr data-item <<<"$row")"; st="$(attr data-state <<<"$row")"
        want=""; [ -z "$st" ] || want="$(glyph_of "$st")"
        check "$v: $id draws the mark of its state" "$want" "$(inner 'class="vr-scene-g"' <<<"$row")"
    done < <(grep -F ' data-item="' <<<"$vm")
    marked="$(grep -cF 'data-example' <<<"$vm")"
    label="$(grep -cF 'class="vr-scene-ex"' <<<"$vm")"
    if { [ "$marked" -gt 0 ] && [ "$label" -eq 1 ]; } || { [ "$marked" -eq 0 ] && [ "$label" -eq 0 ]; }; then
        ok "$v: the example-values label is there exactly when an example value is"
    else
        bad "$v: example values and their label disagree" "$marked marked, $label labels"
    fi
done <<<"$view_ids"
if grep -qF 'data-example' <<<"$markup"; then ok "the example shows a marked example value"; else bad "the example shows no marked example value"; fi

# -----------------------------------------------------------------------------
section "§1 tokens only, and motion is opt-out"
# -----------------------------------------------------------------------------
undefined_tokens() {
    local used
    used="$(grep -oE 'var[(]--[a-z0-9-]+' | sed 's/var(//' | sort -u)"
    while IFS= read -r t; do
        [ -n "$t" ] || continue
        grep -qF -- "$t:" <<<"$tokens" || printf '%s\n' "$t"
    done <<<"$used"
}
clean "every token §18 uses is defined in §1" "$(undefined_tokens <<<"$example")"
flags "a token §1 does not define" "$(undefined_tokens <<<"$example
.x{color:var(--editor-keyword)}")"
clean "§18 defines no color of its own" "$(grep -nE '#[0-9a-fA-F]{6}([^0-9a-zA-Z_-]|$)|(rgba?|hsla?)[(]' <<<"$css")"

reduced="$(awk '/@media[ ]*[(]prefers-reduced-motion:[ ]*reduce[)]/ {on = 1} on' <<<"$css")"
for rule in 'transition:none' 'animation:none'; do
    if grep -qF "$rule!important" <<<"$reduced"; then ok "reduced motion sets $rule"; else bad "reduced motion does not set $rule"; fi
done
clean "no transition is stronger than the reduced-motion rule" \
    "$(grep -nE '(transition|animation):[^;}]*!important' <<<"$css" | grep -vE '(transition|animation):none!important' )"

# -----------------------------------------------------------------------------
section "the script is closed, and plays only when asked"
# -----------------------------------------------------------------------------
closed_defects() {
    local word
    for word in 'fetch(' 'import ' 'import(' 'http' 'localStorage' 'sessionStorage' 'indexedDB' 'XMLHttpRequest' 'WebSocket' 'sendBeacon' '.cookie' 'new Image'; do
        if grep -qF -- "$word" <<<"$1"; then printf '%s\n' "$word"; fi
    done
}
clean "no network call and no storage" "$(closed_defects "$script")"
flags "a fetch" "$(closed_defects "$script
fetch(where);")"
autoplay_defects() {
    grep -nE 'setInterval|requestAnimationFrame|autoplay|IntersectionObserver|DOMContentLoaded|[.]animate[(]|[.]click[(]' <<<"$1"
    # tick is the only thing that advances by itself, and only play starts it.
    grep -nE 'setTimeout' <<<"$1" | grep -vF 'setTimeout(tick,'
    grep -nE '(^|[^A-Za-z])play[(][)]' <<<"$1" | grep -vE 'function play[(][)]'
}
clean "the script starts no playback by itself" "$(autoplay_defects "$script")"
flags "a call to play at load" "$(autoplay_defects "$script
play();")"

if ! command -v node >/dev/null 2>&1; then
    printf '  SKIP parse check: node is not on PATH, so the §18 script was not parsed and run\n'
else
    printf '%s\n' "$script" >"$tmp/scene.js"
    if node --check "$tmp/scene.js" 2>"$tmp/parse.err"; then
        ok "the script parses under node --check"
        page >"$tmp/page.html"
        # A document just big enough for the script: a tree, the selectors it
        # uses, and a clock that records what was scheduled.
        # The stand-in page the plan scene's script and the hop list's script both run in.
        cat >"$tmp/dom.js" <<'JS'
const fs = require('fs');
const key = k => 'data-' + k.replace(/[A-Z]/g, c => '-' + c.toLowerCase());
const decode = s => s.replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&amp;/g, '&');
class El {
  constructor(tag, attrs = {}, text = '') {
    Object.assign(this, { tag, attrs, text, kids: [], parent: null, on: {} });
    this.dataset = new Proxy({}, { get: (_, k) => this.attrs[key(k)], set: (_, k, v) => { this.attrs[key(k)] = String(v); return true; } });
    this.style = new Proxy({}, { set: (_, k, v) => { if (k !== 'transform') throw new Error('script set style.' + k); this.attrs.style = k + ':' + v; return true; } });
  }
  getAttribute(k) { return k in this.attrs ? this.attrs[k] : null; }
  setAttribute(k, v) { this.attrs[k] = String(v); }
  removeAttribute(k) { delete this.attrs[k]; }
  get textContent() { return this.tag === '#' ? this.text : this.kids.map(k => k.textContent).join(''); }
  set textContent(v) { this.kids = [new El('#', {}, String(v))]; }
  append(...els) { els.forEach(e => { e.parent = this; this.kids.push(e); }); }
  before(e) { e.parent = this.parent; this.parent.kids.splice(this.parent.kids.indexOf(this), 0, e); }
  addEventListener(k, fn) { this.on[k] = fn; }
  get classList() {
    return { toggle: (name, on) => {
      const set = new Set((this.attrs.class || '').split(' ').filter(Boolean));
      if (on) set.add(name); else set.delete(name);
      this.attrs.class = [...set].join(' ');
    } };
  }
  matches(sel) {
    const m = /^([a-z]*)(?:\.([\w-]+))?(?:\[([\w-]+)(?:="([^"]*)")?\])?$/.exec(sel);
    if (!m) throw new Error('selector not supported by the test document: ' + sel);
    return this.tag !== '#' && (!m[1] || this.tag === m[1])
      && (!m[2] || (this.attrs.class || '').split(' ').includes(m[2]))
      && (!m[3] || (m[3] in this.attrs && (m[4] === undefined || this.attrs[m[3]] === m[4])));
  }
  querySelectorAll(sel) { return this.kids.flatMap(k => [...(k.matches(sel) ? [k] : []), ...k.querySelectorAll(sel)]); }
  querySelector(sel) { return this.querySelectorAll(sel)[0] || null; }
}
function load(file) {
  const root = new El('root');
  let at = root;
  for (const t of fs.readFileSync(file, 'utf8').match(/<!--[\s\S]*?-->|<style>[\s\S]*?<\/style>|<script>[\s\S]*?<\/script>|<\/[^>]+>|<[^>]+>|[^<]+/g)) {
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
      at.append(el);
      if (!t.endsWith('/>') && !['meta', 'br', 'input'].includes(tag)) at = el;
    } else at.append(new El('#', {}, decode(t)));
  }
  return root;
}
module.exports = { El, load };
JS
        cat >"$tmp/run.js" <<'JS'
const fs = require('fs');
const [file, scriptFile, mode] = process.argv.slice(2);
const { El, load } = require('./dom.js');
const root = load(file);
const fig = root.querySelector('figure.vr-scene');
if (mode === 'probe') {
  // The planted page: does its data still parse with the </script> caption in it?
  let parsed = null;
  try { parsed = JSON.parse(fig.querySelector('script[data-scene]').textContent); } catch (e) { /* cut short */ }
  console.log(parsed && parsed.views.some(v => v.steps.some(s => s.c.includes('</script>'))) ? 'whole' : 'cut');
  process.exit(0);
}
const views = fig.querySelectorAll('.vr-scene-view');
const frame = v => JSON.stringify([
  v.querySelectorAll('[data-item]').map(g => [g.attrs['data-item'], g.attrs['data-state'],
    g.querySelector('.vr-scene-g').textContent, g.querySelectorAll('[data-slot]').map(s => s.textContent)]),
  ['.vr-scene-n', '.vr-scene-c', '.vr-scene-src'].map(s => v.querySelector('.vr-scene-cap').querySelector(s).textContent),
  v.querySelector('.vr-scene-cap').attrs['data-asserted'],
  v.querySelectorAll('.vr-scene-dot').map(d => [d.attrs.r, d.attrs.style]),
]);
const authored = views.map(frame);
const timers = [];
new Function('document', 'setTimeout', 'clearTimeout', fs.readFileSync(scriptFile, 'utf8'))(
  { querySelectorAll: s => root.querySelectorAll(s), querySelector: s => root.querySelector(s), createElement: t => new El(t) },
  fn => timers.push(fn), id => { if (id) timers[id - 1] = null; });
const say = (good, what) => console.log((good ? 'ok ' : 'FAIL ') + what);
say(timers.length === 0, 'loading schedules nothing');
say(views.every(v => !('data-moving' in v.attrs)), 'loading turns no motion on');
const press = (v, name) => v.querySelector(`button[data-act="${name}"]`).on.click();
const data = JSON.parse(fig.querySelector('script[data-scene]').textContent);
const first = views.map(frame);
press(views[0], 'next');
say(frame(views[0]) !== first[0] && views.slice(1).every((v, i) => frame(v) === first[i + 1]), 'Next moves its own view and no other');
say(views[0].querySelector('.vr-scene-n').textContent === `step 2 of ${data.views[0].steps.length}`, 'Next moves one step');
press(views[0], 'back');
say(frame(views[0]) === first[0], 'Back returns to the step before');
views.forEach((v, i) => {
  data.views[i].steps.forEach(() => press(v, 'next'));
  say(frame(v) === authored[i], `${data.views[i].id}: its last step is the authored frame`);
});
say(timers.length === 0, 'Next and Back schedule nothing');
press(views[0], 'play');
for (let i = 0; i < timers.length && i < 99; i++) if (timers[i]) timers[i]();
say(timers.length > 0 && timers.length < 99 && frame(views[0]) === authored[0], 'Play runs to the last step and stops');
say(root.querySelectorAll('.vr-scene-view').every(v => !('hidden' in v.attrs)) && views.length === data.views.length, 'every view is still there');
JS
        if node "$tmp/run.js" "$tmp/page.html" "$tmp/scene.js" >"$tmp/run.out" 2>"$tmp/run.err"; then
            while IFS= read -r line; do
                case "$line" in "ok "*) ok "run: ${line#ok }" ;; *) bad "run: ${line#FAIL }" ;; esac
            done <"$tmp/run.out"
        else
            bad "the script runs against the example" "$(cat "$tmp/run.err")"
        fi
        # The </script> probe. The example has no such caption, so a planted
        # copy of its data gains one step whose caption says </script>, the
        # page is emitted from that copy, and the run above parses it. The
        # caption says it twice, so an escape that stops after the first <
        # leaves the second one to cut the data.
        # planted_data: the data with that step, as one line.
        planted_data() {
            jq -c '.views[0].steps += [{"c": "A caption that says </script> stays inside the data, and so does a second </script>.", "src": [], "asserted": true}]' <<<"$data"
        }
        escape_lt() {
            sed 's/</\\u003c/g'
        }
        # planted_page <data file>: the page, with that file as the scene data.
        planted_page() {
            local planted
            planted="$(awk -v f="$1" '/^<script type="application\/json" data-scene>$/ {print; while ((getline l < f) > 0) print l; skip = 1; next} skip && /^<\/script>$/ {skip = 0} !skip' <<<"$example")"
            local example="$planted"
            page
        }
        # probe <data file>: run the page emitted with that file as its data.
        probe() {
            planted_page "$1" >"$tmp/planted.html"
            node "$tmp/run.js" "$tmp/planted.html" "$tmp/scene.js" probe 2>&1
        }
        planted_data | escape_lt >"$tmp/planted-escaped.json"
        planted_data >"$tmp/planted-plain.json"
        check "run: a </script> caption with every < written as \\u003c leaves the data whole" whole "$(probe "$tmp/planted-escaped.json")"
        check "self-test, caught: a </script> caption written with a plain <" cut "$(probe "$tmp/planted-plain.json")"
    else
        bad "the script parses under node --check" "$(cat "$tmp/parse.err")"
    fi
fi

# -----------------------------------------------------------------------------
section "SKILL.md Step 1 maps a shape's closing summary"
# -----------------------------------------------------------------------------
step1="$(span '^### 1[.] ' '^### 2[.] ' <"$SKILL")"
if grep -qF '§18' <<<"$step1"; then ok "Step 1 points at §18"; else bad "Step 1 does not point at §18"; fi
if grep -qF '§18' < <(span '^## Handoff' '^#[^#]' <"$SKILL"); then ok "Handoff points at §18"; else bad "Handoff does not point at §18"; fi

# subject <name>: that subject's part of Step 1.
subject() { span "^#### Subject: $1" '^#### |^### ' <<<"$step1"; }
# unmapped <mapping> <names>: each name with no `| **name** | <block or prose> |` row.
unmapped() {
    local name
    while IFS= read -r name; do
        [ -n "$name" ] || continue
        case "
$1" in
            *"
| **$name** | "[!\ \|]*) ;;
            *) printf '%s\n' "$name" ;;
        esac
    done <<<"$2"
}

categories="$(span '^[*][*]Present a closing summary' '^[*][*]Confidence tags' <"$SHAPE" | sed -nE 's/^- \*\*([^*]+)\*\*.*/\1/p')"
[ -n "$categories" ] || fatal "could not read the closing summary's categories from $SHAPE"
shape_map="$(subject 'a .*/shape' | grep '^|')"
clean "every closing-summary category has a row" "$(unmapped "$shape_map" "$categories")"
flags "a category with no row" "$(unmapped "$shape_map" "$categories
A category with no row")"
tags="$(span '^[*][*]Confidence tags' '^Ask the user' <"$SHAPE" | sed -nE 's/^\| `([A-Za-z]+)` \|.*/\1/p')"
[ -n "$tags" ] || fatal "could not read the confidence tags from $SHAPE"
assumption_row="$(grep -F '| **Assumptions** |' <<<"$shape_map")"
while IFS= read -r tag; do
    if grep -qF "\`$tag\`" <<<"$assumption_row"; then ok "the Assumptions row places $tag"; else bad "the Assumptions row does not place $tag"; fi
done <<<"$tags"

# -----------------------------------------------------------------------------
section "SKILL.md Step 1 maps a PRD"
# -----------------------------------------------------------------------------
pitch="$(span '^<pitch-template>$' '^</pitch-template>$' <"$PITCH" | tail -n +2)"
headings="$(sed -nE 's/^## (.+)$/\1/p' <<<"$pitch")"
[ -n "$headings" ] || fatal "could not read the pitch template's headings from $PITCH"
prd_map="$(subject 'a PRD' | grep '^|')"
clean "every pitch-template heading has a row" "$(unmapped "$prd_map" "$headings")"
flags "a heading with no row" "$(unmapped "$prd_map" "$headings
A heading with no row")"

# -----------------------------------------------------------------------------
section "the read blocks are shaped to be run"
# -----------------------------------------------------------------------------
read_prd="$(marked_block '# visual-recap: read prd' <"$SKILL")"
[ -n "$read_prd" ] || fatal "$SKILL has no bash block opening '# visual-recap: read prd'"
prd_rule() { grep -oE '\^#\+ \*[(][^)]*[)][^"]*"' | sort -u; }
execute_rule="$(prd_rule <"$EXECUTE")"
[ -n "$execute_rule" ] || fatal "could not read the PRD heading rule from $EXECUTE"
check "the PRD heading rule is /execute's" "$execute_rule" "$(prd_rule <<<"$read_prd")"

read_slices="$(marked_block '# visual-recap: read slices' <"$SKILL")"
[ -n "$read_slices" ] || fatal "$SKILL has no bash block opening '# visual-recap: read slices'"
# resolves <block>: the lines that turn an id into a shaped PRD, or refuse.
resolves() { awk '/^SC="/ {on = 1} on {print} on && /is not a shaped PRD/ {exit}' <<<"$1"; }
check "read slices resolves the PRD exactly as read prd does" "$(resolves "$read_prd")" "$(resolves "$read_slices")"

wf=.github/workflows/validate-skills.yml
zsh_step="$(grep -n 'name: Install zsh' "$wf" | head -1 | cut -d: -f1)"
this_step="$(grep -n 'run: bash scripts/test-staged-scene-contract.sh' "$wf" | head -1 | cut -d: -f1)"
if [ -n "$zsh_step" ] && [ "$zsh_step" -lt "${this_step:-0}" ]; then ok "CI installs zsh before this suite"; else bad "CI does not install zsh before this suite"; fi

# --- fixtures for running them -----------------------------------------------

REAL_SC="$repo_root/visual-recap/references/sidecar.sh"
[ -f "$REAL_SC" ] || fatal "$REAL_SC is missing; run scripts/sync-skill-references.sh"
export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL="$tmp/gitconfig"
git config --file "$GIT_CONFIG_GLOBAL" user.name "Scene Tester"
git config --file "$GIT_CONFIG_GLOBAL" user.email "tester@example.com"
git config --file "$GIT_CONFIG_GLOBAL" init.defaultBranch main
export SKILL_KIT_SIDECAR_ROOT="$tmp/sidecars"
export SKILL_KIT_RESEARCH_ARCHIVE="$tmp/archive"

mkdir -p "$tmp/bin"
export GH_LOG="$tmp/gh.log" GH_FIXTURES="$tmp/gh"
cat >"$tmp/bin/gh" <<'GH'
#!/bin/sh
echo "$*" >>"$GH_LOG"
case "$1 $2" in
    "issue view") file="$GH_FIXTURES/issue-$3.json" ;;
    "issue list") file="$GH_FIXTURES/list.json" ;;
    *) echo "gh stub: unexpected: $*" >&2; exit 1 ;;
esac
[ -f "$file" ] || { echo "gh stub: cannot resolve $*" >&2; exit 1; }
cat "$file"
GH
chmod +x "$tmp/bin/gh"
printf '#!/usr/bin/env bash\necho "refused" >&2\nexit 1\n' >"$tmp/refusing-sidecar.sh"
# work create refuses an empty body, so only a hand-edited item has one.
cat >"$tmp/empty-body-sidecar.sh" <<'STUB'
#!/usr/bin/env bash
case "$1" in
    backend) echo sidecar ;;
    *) echo '{"id":"W-1","kind":"prd","body":""}' ;;
esac
STUB

projects=0
# mk_project: a scratch repo with a root commit of its own, in $P.
mk_project() {
    projects=$((projects + 1)); P="$tmp/proj$projects"
    git init -q "$P" || fatal "could not create $P"
    git -C "$P" commit -q --allow-empty -m "root $P" || fatal "could not commit in $P"
    git -C "$P" remote add origin "https://github.com/acme/scene$projects.git"
    : >"$GH_LOG"
    rm -rf "$GH_FIXTURES"; mkdir -p "$GH_FIXTURES"
}
mk_guest() {
    mk_project
    (cd "$P" && bash "$REAL_SC" init --name "scene$projects" --mode guest --write sidecar --in-tree-path none --no-migrate-archive) >/dev/null 2>&1 \
        || fatal "could not init a guest sidecar in $P"
}
# gh_issue <number> <body> [issues|pull]
gh_issue() {
    jq -n --arg n "$1" --arg b "$2" --arg kind "${3:-issues}" \
        '{number: ($n | tonumber), url: ("https://github.com/acme/app/" + $kind + "/" + $n), body: $b}' >"$GH_FIXTURES/issue-$1.json"
}
# work <body> <work create args...>: prints the new id.
work() {
    printf '%s\n' "$1" >"$tmp/body"; shift
    (cd "$P" && bash "$REAL_SC" work create "$@" --body-file "$tmp/body" 2>/dev/null)
}
# run_block <block> <PRD id> [sidecar.sh]: the block as written, placeholders
# filled, under $run_shell; stdout in $out, stderr in $err, exit in $rc.
run_block() {
    local filled
    filled="$(awk -v id="$2" -v sc="${3:-$REAL_SC}" '
        /^PRD="<prd id>"$/ { print "PRD=\"" id "\""; next }
        /^SC="/  { print "SC=\"" sc "\""; next }
        { print }' <<<"$1")"
    if [ "$run_shell" = zsh ]; then
        # -f: no startup file, so nothing puts a real gh ahead of the stub.
        (cd "$P" && PATH="$tmp/bin:$PATH" zsh -f -c "$filled") >"$tmp/out" 2>"$tmp/err"; rc=$?
    else
        (cd "$P" && PATH="$tmp/bin:$PATH" bash -c "$filled") >"$tmp/out" 2>"$tmp/err"; rc=$?
    fi
    out="$(cat "$tmp/out")"; err="$(cat "$tmp/err")"
}
# refused <label>: the last run failed loudly and printed nothing to read.
refused() {
    if [ "$rc" -ne 0 ] && [ -z "$out" ] && [ -n "$err" ]; then ok "$run_shell: $1: refused"
    else bad "$run_shell: $1: not refused" "rc=$rc stdout=[$out] stderr=[$err]"; fi
}

slice_body='## Parent PRD

#12

## User Stories Addressed

- User story 1

## User Stories'
bet_body='## Current maturity

research-ready

## Appetite

Two weeks'

read_prd_arms() {
    local body id
    body="$pitch
A literal backslash \\n and a percent %s stay as written."

    mk_project
    gh_issue 12 "$body"
    run_block "$read_prd" '#12'
    check "$run_shell: github: exits 0" 0 "$rc"
    check "$run_shell: github: prints the issue's body" "$body" "$out"
    run_block "$read_prd" 12
    check "$run_shell: github: a bare number reads the same body" "$body" "$out"
    gh_issue 13 "$slice_body"
    run_block "$read_prd" '#13'; refused "github: a slice"
    gh_issue 14 "$bet_body"
    run_block "$read_prd" '#14'; refused "github: a research-ready bet"
    gh_issue 15 "$body" pull
    run_block "$read_prd" '#15'; refused "github: a pull request"
    gh_issue 16 "An ordinary bug report."
    run_block "$read_prd" '#16'; refused "github: an ordinary issue"
    gh_issue 17 ""
    run_block "$read_prd" '#17'; refused "github: an empty body"
    run_block "$read_prd" '#99'; refused "github: no such issue"
    run_block "$read_prd" 'W-1'; refused "github: a work item id"
    run_block "$read_prd" '<prd id>'; refused "github: the placeholder left in"
    gh_issue 18 "$body

\`\`\`markdown
## Parent PRD
\`\`\`"
    run_block "$read_prd" '#18'
    check "$run_shell: github: a PRD quoting the slice template is still a PRD" 0 "$rc"
    : >"$GH_LOG"
    run_block "$read_prd" '#12' "$tmp/refusing-sidecar.sh"; refused "a backend that refuses"
    check "$run_shell: a refusing backend never reaches gh" "" "$(cat "$GH_LOG")"

    mk_guest
    id="$(work "$body" --kind prd)"
    run_block "$read_prd" "$id"
    check "$run_shell: sidecar: exits 0" 0 "$rc"
    check "$run_shell: sidecar: prints the work item's body" "$body" "$out"
    run_block "$read_prd" "$(work "$slice_body" --kind slice --parent "$id")"; refused "sidecar: a slice"
    run_block "$read_prd" "$(work "$bet_body" --kind prd --maturity research-ready)"; refused "sidecar: a research-ready bet"
    run_block "$read_prd" W-99; refused "sidecar: no such work item"
    run_block "$read_prd" '#12'; refused "sidecar: an issue number"
    run_block "$read_prd" W-1 "$tmp/empty-body-sidecar.sh"; refused "sidecar: an empty body"
    check "$run_shell: sidecar: gh is never called" "" "$(cat "$GH_LOG")"
}

# each_shell <arms>: the arms under bash, and under zsh.
each_shell() {
    run_shell=bash; "$1"
    if command -v zsh >/dev/null 2>&1; then run_shell=zsh; "$1"
    elif [ -n "${CI:-}" ]; then bad "zsh arm" "zsh is not on PATH and CI is set, so the blocks were not run under zsh"
    else printf '  SKIP zsh arm: zsh is not on PATH, so the blocks were not run under zsh\n'; fi
}

section "read prd, run as written on both backends"
each_shell read_prd_arms

template="$(span '^<issue-template>$' '^</issue-template>$' <"$SLICER" | tail -n +2)"
[ -n "$template" ] || fatal "could not read the slice template from $SLICER"
for needed in '#<prd-issue-number>' '- Blocked by #<issue-number>' 'A concise description of this vertical slice'; do
    if ! grep -qF -- "$needed" <<<"$template"; then fatal "the slice template no longer has: $needed"; fi
done

# slice_from_template <parent id> <blocker ids, space separated> <title> <AFK|HITL|"">
slice_from_template() {
    awk -v parent="$1" -v blockers="$2" -v title="$3" -v type="$4" '
        $0 == "#<prd-issue-number>" { print parent; next }
        /^A concise description of this vertical slice/ {
            print title
            if (type != "") { print ""; print "**Type:** " type }
            next
        }
        /^- Blocked by #<issue-number>/ {
            n = split(blockers, b, " ")
            for (i = 1; i <= n; i++) print "- Blocked by " b[i]
            if (n == 0) print "None — can start immediately"
            next
        }
        { print }' <<<"$template"
}
# listed <number> <title> <OPEN|CLOSED> <body> [blocker url]...: one gh issue list row.
listed() {
    local number="$1" title="$2" state="$3" body="$4"
    shift 4
    jq -nc --arg n "$number" --arg t "$title" --arg s "$state" --arg b "$body" '
        {number: ($n | tonumber), title: $t, state: $s, body: $b,
         url: ("https://github.com/acme/app/issues/" + $n),
         blockedBy: {totalCount: ($ARGS.positional | length),
                     nodes: ($ARGS.positional | map({url: .}))}}' --args "$@"
}
# stderr_names <id>: how many stderr lines name that id.
stderr_names() { grep -cE "(^|[^0-9A-Za-z])$1([^0-9]|\$)" <<<"$err"; }

read_slices_arms() {
    local app=https://github.com/acme/app/issues prd a b c d one two three

    # --- github
    mk_project
    gh_issue 12 "$pitch"
    {
        listed 20 "Last" OPEN "$(slice_from_template '#12' '#23 other/lib#21' Last HITL)" "$app/23" https://github.com/other/lib/issues/21
        listed 23 "Third" OPEN "$(slice_from_template '#12' '#22 #40' Third '')"
        listed 22 "Second" OPEN "$(slice_from_template '#12' '' Second AFK)" "$app/21"
        listed 21 "First, \"quoted\" <tag>" CLOSED "$(slice_from_template '#12' '' First AFK)"
        listed 24 "Mentions it" OPEN "$(slice_from_template '#50' '#12' 'Builds on #12.' AFK)"
        listed 25 "A longer number" OPEN "$(slice_from_template '#120' '' Longer AFK)"
        listed 26 "Quotes a slice" OPEN "$(printf 'Like this:\n\n```\n## Parent PRD\n\n#12\n```\n')"
        listed 27 "Same number, other repo" OPEN "$(slice_from_template 'other/lib#12' '' Elsewhere AFK)"
        listed 12 "The PRD" OPEN "$pitch"
        listed 28 "No body" OPEN ""
        # The PRD's number ahead of the section, and with no section at all.
        listed 29 "Names it first" OPEN "$(printf 'Follows #12.\n\n'; slice_from_template '#50' '' 'Other work.' AFK)"
        listed 30 "Names it in prose" OPEN "The Parent PRD for that work is #12."
    } | jq -s . >"$GH_FIXTURES/list.json"
    : >"$GH_LOG"
    run_block "$read_slices" '#12'
    check "$run_shell: github: exits 0" 0 "$rc"
    check "$run_shell: github: one object, of the documented shape" "prd,slices|blocked_by,id,state,title,type" \
        "$(jq -r '(keys | join(",")) + "|" + ([.slices[] | keys | join(",")] | unique | join(";"))' <<<"$out")"
    check "$run_shell: github: the PRD's id" '#12' "$(jq -r .prd <<<"$out")"
    check "$run_shell: github: only issues whose Parent PRD names it, in dependency order" '#21,#22,#23,#20' \
        "$(jq -r '[.slices[].id] | join(",")' <<<"$out")"
    check "$run_shell: github: states" 'closed,open,open,open' "$(jq -r '[.slices[].state] | join(",")' <<<"$out")"
    check "$run_shell: github: types" 'AFK,AFK,,HITL' "$(jq -r '[.slices[].type] | join(",")' <<<"$out")"
    check "$run_shell: github: titles are untouched" 'First, "quoted" <tag>' "$(jq -r '.slices[0].title' <<<"$out")"
    check "$run_shell: github: edges win, prose fills in where none are wired, outside blockers stay" \
        '|#21|#22 #40|#23 other/lib#21' "$(jq -r '[.slices[].blocked_by | sort | join(" ")] | join("|")' <<<"$out")"
    check "$run_shell: github: a slice whose prose differs from its edges is named" 1 "$(stderr_names '#22')"
    check "$run_shell: github: a slice with only prose is not" 0 "$(stderr_names '#23')"
    check "$run_shell: github: closed issues are asked for" 1 "$(grep -c '^issue list .*--state all' "$GH_LOG")"
    run_block "$read_slices" 12
    check "$run_shell: github: a bare number is the same PRD" '#12' "$(jq -r .prd <<<"$out")"

    printf '[]\n' >"$GH_FIXTURES/list.json"
    run_block "$read_slices" '#12'
    check "$run_shell: github: no slices is an empty list" '{"prd":"#12","slices":[]}' "$(jq -c . <<<"$out")"

    {
        listed 31 A OPEN "$(slice_from_template '#12' '#32' A AFK)"
        listed 32 B OPEN "$(slice_from_template '#12' '#33' B AFK)"
        listed 33 C OPEN "$(slice_from_template '#12' '#31' C AFK)"
        listed 34 D OPEN "$(slice_from_template '#12' '#33' D AFK)"
    } | jq -s . >"$GH_FIXTURES/list.json"
    run_block "$read_slices" '#12'; refused "github: a cycle"
    check "$run_shell: github: the cycle names its slices, not what waits on it" '1 1 1 0' \
        "$(stderr_names '#31') $(stderr_names '#32') $(stderr_names '#33') $(stderr_names '#34')"

    listed 35 Self OPEN "$(slice_from_template '#12' '#35' Self AFK)" | jq -s . >"$GH_FIXTURES/list.json"
    run_block "$read_slices" '#12'; refused "github: a slice blocked by itself"

    listed 36 Cut OPEN "$(slice_from_template '#12' '#1' Cut AFK)" "$app/1" | jq -s '.[0].blockedBy.totalCount = 60' >"$GH_FIXTURES/list.json"
    run_block "$read_slices" '#12'; refused "github: a blocker list cut short"

    jq -nc '[range(0; 10000) | {number: ., body: ""}]' >"$GH_FIXTURES/list.json"
    run_block "$read_slices" '#12'; refused "github: an issue list cut short"

    rm "$GH_FIXTURES/list.json"
    run_block "$read_slices" '#12'; refused "github: a failed list"
    printf '[]\n' >"$GH_FIXTURES/list.json"
    run_block "$read_slices" '#99'; refused "github: no such PRD is not an empty set"
    gh_issue 13 "$slice_body"
    run_block "$read_slices" '#13'; refused "github: a slice is not a PRD"
    run_block "$read_slices" W-1; refused "github: a work item id"
    run_block "$read_slices" '#12' "$tmp/refusing-sidecar.sh"; refused "a backend that refuses"

    # --- sidecar
    mk_guest
    prd="$(work "$pitch" --kind prd)"
    a="$(work "$(slice_from_template "$prd" '' 'The store. It holds items.' AFK)" --kind slice --parent "$prd")"
    b="$(work "$(slice_from_template "$prd" "$a" 'The reader.' HITL)" --kind slice --parent "$prd" --blocked-by "$a")"
    one="$(work "$pitch" --kind prd)"
    two="$(work "$(slice_from_template "$one" '' "Another plan, which mentions $prd." AFK)" --kind slice --parent "$one")"
    c="$(work "$(slice_from_template "$prd" '' 'The page.' '')" --kind slice --parent "$prd" --blocked-by "$two")"
    d="$(work "$(slice_from_template "$prd" "$c" 'The check.' AFK)" --kind slice --parent "$prd")"
    (cd "$P" && bash "$REAL_SC" work set "$a" blocked_by "$d" && bash "$REAL_SC" work close "$d") >/dev/null 2>&1 \
        || fatal "could not set up the sidecar slices"
    : >"$GH_LOG"
    run_block "$read_slices" "$prd"
    check "$run_shell: sidecar: exits 0" 0 "$rc"
    check "$run_shell: sidecar: the same shape" "prd,slices|blocked_by,id,state,title,type" \
        "$(jq -r '(keys | join(",")) + "|" + ([.slices[] | keys | join(",")] | unique | join(";"))' <<<"$out")"
    check "$run_shell: sidecar: this PRD's slices, closed ones too, in dependency order" "$c,$d,$a,$b" \
        "$(jq -r '[.slices[].id] | join(",")' <<<"$out")"
    check "$run_shell: sidecar: states" 'open,closed,open,open' "$(jq -r '[.slices[].state] | join(",")' <<<"$out")"
    check "$run_shell: sidecar: types" ',AFK,AFK,HITL' "$(jq -r '[.slices[].type] | join(",")' <<<"$out")"
    check "$run_shell: sidecar: a title is the first sentence of What to Build" 'The store' \
        "$(jq -r '.slices[2].title' <<<"$out")"
    check "$run_shell: sidecar: the field wins over the prose, outside blockers stay" "$two||$d|$a" \
        "$(jq -r '[.slices[].blocked_by | join(" ")] | join("|")' <<<"$out")"
    for three in "$a" "$c" "$d"; do
        check "$run_shell: sidecar: $three's differing prose is named on one line" 1 "$(grep -c "^$three: " <<<"$err")"
    done
    check "$run_shell: sidecar: a matching slice is not named" 0 "$(grep -c "^$b: " <<<"$err")"
    # A slice closed --not-planned was never built: it must not read as a closed one.
    (cd "$P" && bash "$REAL_SC" work close "$b" --not-planned) >/dev/null 2>&1 || fatal "could not close $b as not planned"
    run_block "$read_slices" "$prd"
    check "$run_shell: sidecar: a slice closed as not planned reads as not-planned" 'open,closed,open,not-planned' \
        "$(jq -r '[.slices[].state] | join(",")' <<<"$out")"
    run_block "$read_slices" "$(work "$pitch" --kind prd)"
    check "$run_shell: sidecar: no slices is an empty list" '[]' "$(jq -c .slices <<<"$out")"
    run_block "$read_slices" "$a"; refused "sidecar: a slice is not a PRD"
    run_block "$read_slices" W-99; refused "sidecar: no such PRD"
    run_block "$read_slices" W-1 "$tmp/cyclic-sidecar.sh"; refused "sidecar: a cycle"
    check "$run_shell: sidecar: the cycle names its slices" '1 1' "$(stderr_names W-2) $(stderr_names W-3)"
    run_block "$read_slices" W-1 "$tmp/half-read-sidecar.sh"; refused "sidecar: a slice that cannot be read"
    run_block "$read_slices" W-1 "$tmp/unlisted-sidecar.sh"; refused "sidecar: a failed list"
    check "$run_shell: sidecar: gh is never called" "" "$(cat "$GH_LOG")"
}

# work set refuses a cycle, so only a hand-edited store has one.
cat >"$tmp/cyclic-sidecar.sh" <<'STUB'
#!/usr/bin/env bash
case "$*" in
    "backend "*) echo sidecar ;;
    "work list "*) printf 'W-2\nW-3\n' ;;
    "work view W-1 "*) echo '{"id":"W-1","kind":"prd","body":"## Appetite"}' ;;
    "work view W-2 "*) echo '{"id":"W-2","kind":"slice","state":"open","blocked_by":["W-3"],"body":"## Blocked by\n\n- Blocked by W-3"}' ;;
    "work view W-3 "*) echo '{"id":"W-3","kind":"slice","state":"open","blocked_by":["W-2"],"body":"## Blocked by\n\n- Blocked by W-2"}' ;;
esac
STUB
cat >"$tmp/half-read-sidecar.sh" <<'STUB'
#!/usr/bin/env bash
case "$*" in
    "backend "*) echo sidecar ;;
    "work list "*) printf 'W-2\nW-3\n' ;;
    "work view W-1 "*) echo '{"id":"W-1","kind":"prd","body":"## Appetite"}' ;;
    "work view W-2 "*) echo '{"id":"W-2","kind":"slice","state":"open","blocked_by":[],"body":""}' ;;
    *) echo "does not parse" >&2; exit 1 ;;
esac
STUB
cat >"$tmp/unlisted-sidecar.sh" <<'STUB'
#!/usr/bin/env bash
case "$*" in
    "backend "*) echo sidecar ;;
    "work view W-1 "*) echo '{"id":"W-1","kind":"prd","body":"## Appetite"}' ;;
    *) echo "cannot list" >&2; exit 1 ;;
esac
STUB

section "read slices, run as written on both backends"
each_shell read_slices_arms

section "SKILL.md Step 1 maps a slice set"
run_shell=bash
mk_project
gh_issue 12 "$pitch"
listed 21 One OPEN "$(slice_from_template '#12' '' One AFK)" | jq -s . >"$GH_FIXTURES/list.json"
run_block "$read_slices" '#12'
fields="$(jq -r '.slices[0] | keys[]' <<<"$out")"
[ -n "$fields" ] || fatal "read slices printed no fields to map"
parts="$(span '^## Boundary Map' '^## ' <<<"$template" | sed -nE 's/^### (.+)$/\1/p')"
[ -n "$parts" ] || fatal "could not read the Boundary Map's parts from $SLICER"
slice_map="$(subject 'the slice set' | grep '^|')"
clean "every field and Boundary Map part has a row" "$(unmapped "$slice_map" "$fields
$parts")"
flags "a field with no row" "$(unmapped "$slice_map" "$fields
a_field_with_no_row")"

# -----------------------------------------------------------------------------
section "a finished-diff scene: every step cites its hop"
# -----------------------------------------------------------------------------
# The follow-one-item data in §18. Its hops are derived from the diff, so a step
# whose sources hold no file:line (repo-prefixed or not) has lost its grounding.
diff_scene="$(awk '/^```json$/ {on = 1; next} on && /^```$/ {exit} on' <<<"$design_s18")"
jq -e '.views | type == "array"' <<<"$diff_scene" >/dev/null 2>&1 || fatal "§18 has no finished-diff scene data in a json fence"
check "the finished-diff scene has two views, before then after" "before after" \
    "$(jq -r '[.views[].id] | join(" ")' <<<"$diff_scene")"
clean "every finished-diff step has a source or asserted: true" "$(unmarked_steps <<<"$diff_scene")"
# hopless_steps: each step whose first source is not a <repo>:<path>:<line> or <path>:<line> cite.
hopless_steps() {
    jq -r '.views[] | .id as $v | .steps[]
        | select(((.src // [])[0] // "" | test("^([A-Za-z0-9._-]+:)?[^ :]+:[0-9]+(-[0-9]+)?$")) | not)
        | $v + ": " + .c'
}
clean "every finished-diff step starts its sources with the file:line of its hop" "$(hopless_steps <<<"$diff_scene")"
flags "a step whose hop cite is not first" "$(jq '.views[0].steps[0].src = ["chrislacey89/skills#849 Problem", "web:src/refunds/client.ts:41"]' <<<"$diff_scene" | hopless_steps)"
# misbehaving_views: each view toned fail or risk whose steps never mark an item fail or risk.
misbehaving_views() {
    jq -r '[.views[] | select(.tone == "fail" or .tone == "risk")] as $bad
        | if ($bad | length) == 0 then "no view carries a fail or risk tone"
          else $bad[] | select(([.steps[] | (.set // {}) | to_entries[] | .value] | any(. == "fail" or . == "risk")) | not)
               | .id + ": toned " + .tone + " but no step marks an item " + .tone end'
}
clean "a finished-diff view carries a fail or risk tone, and its steps show it" "$(misbehaving_views <<<"$diff_scene")"
flags "no view toned fail or risk" "$(jq '.views[0].tone = "ok"' <<<"$diff_scene" | misbehaving_views)"
flags "a fail tone no step shows" "$(jq '.views[0].steps[].set |= with_entries(select(.value != "fail"))' <<<"$diff_scene" | misbehaving_views)"
flags "a step citing only an issue" "$(jq '.views[0].steps[0].src = ["chrislacey89/skills#849 Problem"]' <<<"$diff_scene" | hopless_steps)"
flags "a step with no sources" "$(jq '.views[0].steps[0].src = []' <<<"$diff_scene" | hopless_steps)"
# Each step's set and at keys name an item the scene draws.
dangling="$(jq -r '[.items[].id] as $ids | .views[] | .id as $v | .steps[]
    | ([.at] + ((.set // {}) | keys)) | map(select(. != null and (. as $k | $ids | index($k) | not)))[]
    | $v + ": " + .' <<<"$diff_scene")"
clean "every finished-diff step names items the scene draws" "$dangling"

# -----------------------------------------------------------------------------
section "the hop-list form: every card grounded, nothing hidden"
# -----------------------------------------------------------------------------
hops="$(awk '/^[*][*]The hop-list form[.][*][*]/ {on = 1} on' <<<"$design_s18" | first_html_fence)"
[ -n "$hops" ] || fatal "§18 has no hop-list example after '**The hop-list form.**'"
hops_markup="$(without_scripts <<<"$hops")"
# fig_of <id>: one figure's markup, from the markup on stdin.
fig_of() { awk -v id="id=\"$1\"" '/<figure / && index($0, id) {on = 1} on {print} on && /<\/figure>/ {exit}'; }
# hop_defects: a card whose data-src does not start with a file:line, or whose
# example value is not marked asserted.
hop_defects() {
    local li first
    while IFS= read -r li; do
        [ -n "$li" ] || continue
        first="$(attr data-src <<<"$li" | sed 's/;.*//')"
        grep -qE '^([A-Za-z0-9._-]+:)?[^ :]+:[0-9]+(-[0-9]+)?$' <<<"$first" || printf 'no hop cite: %s\n' "$(attr data-step <<<"$li")"
        if grep -qF 'data-example' <<<"$li" && ! grep -qE 'class="vr-hop asserted"' <<<"$li"; then
            printf 'example value not asserted: %s\n' "$(attr data-step <<<"$li")"
        fi
    done <<<"$1"
}
# repo_defects: a card with no data-repo, or whose label does not name it.
repo_defects() {
    local li repo
    while IFS= read -r li; do
        [ -n "$li" ] || continue
        repo="$(attr data-repo <<<"$li")"
        [ -n "$repo" ] || { printf 'no repository: %s\n' "$(attr data-step <<<"$li")"; continue; }
        grep -qF "· $repo<" <<<"$li" || printf 'label does not name %s: %s\n' "$repo" "$(attr data-step <<<"$li")"
    done <<<"$1"
}
# missing_controls <markup>: each of back, next and all with no button in the
# markup. The script names all three in its selectors, so it is stripped here,
# inside the check, and not left to the caller (#851).
missing_controls() {
    local b m
    m="$(without_scripts <<<"$1")"
    for b in back next all; do
        grep -qF "data-hops=\"$b\"" <<<"$m" || printf 'no %s control\n' "$b"
    done
}
# Before and after are two lists; each is held to the same checks.
for which in before after; do
    list="$(fig_of "hops-refund-$which" <<<"$hops_markup")"
    [ -n "$list" ] || fatal "the hop-list example has no hops-refund-$which list"
    cards="$(grep -E '<li class="vr-hop[ "]' <<<"$list")"
    n_cards="$(grep -c . <<<"$cards")"
    clean "$which list: every hop card names its repository" "$(repo_defects "$cards")"
    flags "$which list: a card with no repository" "$(repo_defects "$(sed '1s/ data-repo="[^"]*"//' <<<"$cards")")"
    flags "$which list: a card whose label omits its repository" "$(repo_defects "$(sed '1s/ · [a-z]*</ · </' <<<"$cards")")"
    clean "$which list: every hop card starts its data-src with its hop's file:line" "$(hop_defects "$cards")"
    flags "$which list: a card citing only an issue" "$(hop_defects "$(sed '1s/data-src="[^"]*"/data-src="chrislacey89\/skills#849"/' <<<"$cards")")"
    if grep -qF 'data-example' <<<"$cards"; then
        flags "$which list: an example value on an unasserted card" "$(hop_defects "${cards//class=\"vr-hop asserted\"/class=\"vr-hop\"}")"
        if grep -qF '>example values<' <<<"$list"; then ok "$which list: the list says example values"; else bad "$which list: an example value with no 'example values' label"; fi
    fi
    check "$which list: cards are numbered 1 to N in order" "$(seq 1 "$n_cards" | paste -sd' ' -)" "$(attr data-step <<<"$cards" | paste -sd' ' -)"
    clean "$which list: the list has its back, next and all controls" "$(missing_controls "$list")"
    flags "$which list: a list whose Show all button is gone from the markup" "$(missing_controls "$(sed 's/<button type="button" data-hops="all">[^<]*<\/button>//' <<<"$list")")"
    check "$which list: the markup is the last step" "Step $n_cards of $n_cards" "$(inner 'class="vr-hops-at"' <<<"$list")"
    clean "$which list: no card is dimmed or hidden in the markup" "$(grep -nE 'is-dim|is-now| hidden' <<<"$cards")"
done
# The self-test above feeds markup with no script in it. This one feeds the
# whole fence, script and all, with every Show all button gone: a check that
# stopped stripping the script would find data-hops="all" in its selectors.
flags "a fence whose Show all buttons are gone, script still in it" "$(missing_controls "$(sed 's/<button type="button" data-hops="all">[^<]*<\/button>//g' <<<"$hops")")"

# repo_color_defects <markup>: a repository whose cards use more than one
# border color across every list in the markup, or a color that is not a token
# the §1 core defines.
repo_color_defects() {
    local cards pairs repo colors tok card
    cards="$(grep -E '<li class="vr-hop[ "]' <<<"$1")"
    # A card the pattern cannot read would drop out of the pairs and leave the
    # property passing; name every card it skips.
    while IFS= read -r card; do
        [ -n "$card" ] || continue
        grep -qE 'data-repo="[^"]*" style="--hop:var[(]--[a-z-]+[)]"' <<<"$card" || printf 'card with no readable repository and color: %s\n' "$card"
    done <<<"$cards"
    pairs="$(sed -nE 's/.*data-repo="([^"]*)" style="--hop:var[(](--[a-z-]+)[)]".*/\1 \2/p' <<<"$cards" | sort -u)"
    while IFS= read -r repo; do
        [ -n "$repo" ] || continue
        colors="$(awk -v r="$repo" '$1 == r {print $2}' <<<"$pairs" | paste -sd' ' -)"
        [ "$(wc -w <<<"$colors" | tr -d ' ')" -eq 1 ] || printf '%s has more than one color: %s\n' "$repo" "$colors"
    done < <(cut -d' ' -f1 <<<"$pairs" | sort -u)
    while IFS= read -r tok; do
        [ -n "$tok" ] || continue
        grep -qE "^ *$tok:" "$DESIGN" || printf 'not a token the core defines: %s\n' "$tok"
    done < <(cut -d' ' -f2 <<<"$pairs" | sort -u)
}
clean "each repository keeps one defined color across the hop lists" "$(repo_color_defects "$hops_markup")"
flags "a repository recolored in one list" "$(repo_color_defects "$(sed '/id="hops-refund-before"/,/<\/figure>/s/--hop:var(--flag-moved)/--hop:var(--flag-new)/' <<<"$hops_markup")")"
flags "a card with a raw color instead of a token" "$(repo_color_defects "$(sed -E '/<li class="vr-hop[ "]/s/style="--hop:var[(][^)]*[)]"/style="--hop:hsl(10 80% 50%)"/' <<<"$hops_markup")")"
flags "a card whose style comes before its repository" "$(repo_color_defects "$(sed -E '/<li class="vr-hop[ "]/s/(data-repo="[^"]*") (style="[^"]*")/\2 \1/' <<<"$hops_markup")")"
flags "a card colored with a token the core does not define" "$(repo_color_defects "${hops_markup//--flag-moved/--flag-risk}")"

hop_script="$(scene_script <<<"$hops")"
[ -n "$hop_script" ] || fatal "the hop-list example has no script"
clean "the hop-list script makes no network call and keeps no storage" "$(closed_defects "$hop_script")"
clean "the hop-list script starts no playback by itself" "$(autoplay_defects "$hop_script")"

# -----------------------------------------------------------------------------
section "a behavior switch names the trace step it drives"
# -----------------------------------------------------------------------------
# switch_defects <doc>: each bh-switch that does not name exactly two different
# traces, or names one absent from the doc or a step past that trace's last
# card. Which of the two is the before list is not read here; the node run
# below catches a swapped order on the example.
switch_defects() {
    local line d pair id step have n
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        d="$(sed -nE 's/.*data-drives="([^"]*)".*/\1/p' <<<"$line")"
        [ -n "$d" ] || { printf 'no data-drives: %s\n' "$line"; continue; }
        n="$(wc -w <<<"$d" | tr -d ' ')"
        [ "$n" -eq 2 ] || { printf 'not a before and an after trace: %s\n' "$d"; continue; }
        [ "$(tr ' ' '\n' <<<"$d" | cut -d: -f1 | sort -u | wc -l | tr -d ' ')" -eq 2 ] || printf 'the same trace twice: %s\n' "$d"
        for pair in $d; do
            case "$pair" in
                *:*) ;;
                *) printf 'no step: %s\n' "$pair"; continue ;;
            esac
            id="${pair%%:*}"; step="${pair##*:}"
            have="$(awk -v id="[ <]id=\"$id\"" '$0 ~ id {on = 1} on && /<li class="vr-hop[ "]/ {n++} on && /<\/figure>/ {print n + 0; exit}' <<<"$1")"
            if [ -z "$have" ]; then printf 'drives a trace not on the page: %s\n' "$pair"; continue; fi
            case "$step" in ''|*[!0-9]*) printf 'not a step number: %s\n' "$pair"; continue ;; esac
            if [ "$step" -lt 1 ] || [ "$step" -gt "$have" ]; then printf 'step past the trace: %s of %s\n' "$pair" "$have"; fi
        done
    done < <(grep -E 'class="bh-switch"' <<<"$1")
}
design_all="$(cat "$DESIGN")"
n_switch="$(grep -cE 'class="bh-switch"' <<<"$design_all")"
if [ "$n_switch" -ge 1 ]; then ok "the design doc shows a behavior switch to copy"; else bad "the design doc shows no behavior switch"; fi
# The switch's attributes may wrap: join each button onto one line first.
switch_lines() { awk '/<button class="bh-switch"/ {buf = ""; on = 1} on {buf = buf " " $0} on && />/ {print buf; on = 0}' <<<"$1"; }
clean "every behavior switch drives a step its trace has" "$(switch_defects "$(switch_lines "$design_all")
$hops")"
flags "a switch with no data-drives" "$(switch_defects '<button class="bh-switch" type="button">Showing: after</button>')"
flags "a switch with only one trace" "$(switch_defects "<button class=\"bh-switch\" data-drives=\"hops-refund-after:2\">x</button>
$hops")"
flags "a switch past the trace's last step" "$(switch_defects "<button class=\"bh-switch\" data-drives=\"hops-refund-before:9 hops-refund-after:2\">x</button>
$hops")"
flags "a switch whose trace id survives only inside data-feedback-id" "$(switch_defects "<button class=\"bh-switch\" data-drives=\"hops-refund-before:1 hops-refund-after:1\">x</button>
${hops//' id="hops-refund-before"'/}")"
flags "a switch naming one trace twice" "$(switch_defects "<button class=\"bh-switch\" data-drives=\"hops-refund-after:1 hops-refund-after:2\">x</button>
$hops")"
flags "a switch naming a trace not on the page" "$(switch_defects "<button class=\"bh-switch\" data-drives=\"hops-nowhere:1 hops-refund-after:1\">x</button>
$hops")"
bh="$(span '^[*][*]The one switch' '^```$' <"$DESIGN" | sed '1,/^```html$/d')"
for st in before after; do
    if grep -qF "data-state-of=\"$st\"" <<<"$bh"; then ok "the switch's markup carries its $st state"; else bad "the switch's markup is missing its $st state"; fi
done
clean "neither state is hidden in the markup" "$(grep -n 'bh-state[^>]* hidden' <<<"$bh")"

# The hop list and the switch, run: the script is loaded in the stand-in page
# with the example's markup, then driven the way a reader would.
if [ -f "$tmp/dom.js" ]; then
    printf '%s\n' "$hop_script" >"$tmp/hops.js"
    { printf '%s\n' "$hops_markup"; printf '%s\n' "$bh"; } >"$tmp/hops.html"
    cat >"$tmp/hops-run.js" <<'JS'
const fs = require('fs');
const [file, scriptFile] = process.argv.slice(2);
const { load } = require('./dom.js');
const root = load(file);
const find = (el, id) => el.attrs.id === id ? el : el.kids.map(k => find(k, id)).find(Boolean);
new Function('document', fs.readFileSync(scriptFile, 'utf8'))({
  querySelectorAll: s => root.querySelectorAll(s),
  querySelector: s => root.querySelector(s),
  getElementById: id => find(root, id) || null,
});
const say = (good, what) => console.log((good ? 'ok ' : 'FAIL ') + what);
const [figB, figA] = ['hops-refund-before', 'hops-refund-after'].map(id => find(root, id));
const cardsOf = fig => fig.querySelectorAll('.vr-hop');
const label = fig => fig.querySelector('.vr-hops-at').textContent;
const classes = c => (c.attrs.class || '').split(' ');
// lit(fig, k): the cards at and before step k are not dimmed, the cards after are, and only card k is the current one.
const lit = (fig, k) => cardsOf(fig).every((c, i) => classes(c).includes('is-dim') === (i >= k) && classes(c).includes('is-now') === (i === k - 1));
const at = (fig, k) => label(fig) === `Step ${k} of 3` && lit(fig, k);
const hid = () => [figB, figA].some(f => cardsOf(f).some(c => 'hidden' in c.attrs || c.hidden));
const press = (fig, name) => fig.querySelector(`button[data-hops="${name}"]`).onclick();
const box = root.querySelector('.bh');
const sw = box.querySelector('.bh-switch');
const shown = () => box.querySelectorAll('.bh-state').filter(s => !s.hidden).map(s => s.attrs['data-state-of']).join();
say(at(figB, 1) && at(figA, 1), 'loading lights the first card of each list and moves neither');
say(shown() === 'after', 'loading shows the after state');
sw.onclick();
say(shown() === 'before' && at(figB, 2) && at(figA, 1), 'switching to before moves the before list to the step the switch names and leaves the after list');
say(sw.textContent === 'Showing: before' && sw.getAttribute('aria-checked') === 'false', 'switching to before labels the switch before and unchecks it');
press(figB, 'next');
say(at(figB, 3), 'Next lights the next card of the before list');
sw.onclick();
say(shown() === 'after' && at(figA, 2) && at(figB, 3), 'switching to after moves the after list to the step the switch names and leaves the before list');
say(sw.textContent === 'Showing: after' && sw.getAttribute('aria-checked') === 'true', 'switching to after labels the switch after and checks it');
sw.onclick();
say(shown() === 'before' && at(figB, 2), 'switching to before again moves the before list back to its step');
press(figA, 'next');
say(at(figA, 3), 'Next lights the next card');
press(figA, 'next');
say(at(figA, 3), 'Next stops at the last card');
press(figA, 'back');
say(at(figA, 2), 'Back returns to the card before');
press(figA, 'all');
say(label(figA) === 'Step 3 of 3' && cardsOf(figA).every(c => !classes(c).includes('is-dim')), 'Show all leaves no card dimmed');
press(figA, 'back'); press(figA, 'back'); press(figA, 'back');
say(at(figA, 1), 'Back stops at the first card');
say(!hid() && cardsOf(figA).length === 3 && cardsOf(figB).length === 3, 'no card is ever hidden, only dimmed');
JS
    if node "$tmp/hops-run.js" "$tmp/hops.html" "$tmp/hops.js" >"$tmp/hops.out" 2>"$tmp/hops.err"; then
        while IFS= read -r line; do
            case "$line" in "ok "*) ok "hop run: ${line#ok }" ;; *) bad "hop run: ${line#FAIL }" ;; esac
        done <"$tmp/hops.out"
    else
        bad "the hop-list script runs against the example" "$(cat "$tmp/hops.err")"
    fi
    # Self-tests: a changed copy of the script must fail the run.
    hop_run_fails() {
        printf '%s\n' "$1" >"$tmp/hops-mutant.js"
        local out
        out="$(node "$tmp/hops-run.js" "$tmp/hops.html" "$tmp/hops-mutant.js" 2>&1)"
        grep -qE '^FAIL |Error' <<<"$out"
    }
    if hop_run_fails "${hop_script//"i >= k"/"i < k"}"; then ok "self-test, caught: the wrong cards dimmed"; else bad "self-test, missed: the wrong cards dimmed"; fi
    if hop_run_fails "${hop_script//"c.classList.toggle('is-dim', i >= k);"/"c.hidden = i >= k;"}"; then ok "self-test, caught: cards hidden instead of dimmed"; else bad "self-test, missed: cards hidden instead of dimmed"; fi
    if hop_run_fails "${hop_script//"if (drive && trace && trace.goTo) trace.goTo(+to[1]);"/}"; then ok "self-test, caught: the switch leaves the traces where they were"; else bad "self-test, missed: the switch leaves the traces where they were"; fi
    if hop_run_fails "${hop_script//"d[after ? 1 : 0]"/"d[1]"}"; then ok "self-test, caught: the switch moves only the after list"; else bad "self-test, missed: the switch moves only the after list"; fi
    if hop_run_fails "${hop_script//"(after ? 'after' : 'before');"/"(after ? 'before' : 'after');"}"; then ok "self-test, caught: the switch's label names the other state"; else bad "self-test, missed: the switch's label names the other state"; fi
    if hop_run_fails "${hop_script//"after ? 'true' : 'false'"/"after ? 'false' : 'true'"}"; then ok "self-test, caught: aria-checked inverted"; else bad "self-test, missed: aria-checked inverted"; fi
    if hop_run_fails "${hop_script//"if (drive && trace"/"if (trace"}"; then ok "self-test, caught: the switch moves a trace on page load"; else bad "self-test, missed: the switch moves a trace on page load"; fi
elif command -v node >/dev/null 2>&1; then
    printf '  SKIP hop run: the plan scene script failed node --check above, so the stand-in page was never written\n'
else
    printf '  SKIP hop run: node is not on PATH, so the hop-list script was not run\n'
fi

printf '\n---\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
