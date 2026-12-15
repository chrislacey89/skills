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
#   1. §18 follows §17 and comes before §19, and core §3, core §4, and SKILL.md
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
#      its hop and names only items the scene draws. The hop-list form: one
#      list whose every card names the party the item is at, cites its hop,
#      and carries a bold sentence, a payload, and a change tag; a card
#      that splits shows both branches; each party has one color of its own
#      from §1, and the route above the cards matches them; a carried value appears in two or more cards
#      and lights in all of them. A §7 behavior switch names the card where
#      the behavior splits (data-drives), flipping it moves the list there and
#      nothing moves on load, and its markup carries both states.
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
section "§18 follows §17 and is registered"
# -----------------------------------------------------------------------------
# §19 (the reading path, pinned by test-reading-path-contract.sh) follows it.
check "§18 follows §17, and §19 follows §18" "17 18 19" \
    "$(sed -n '/^# Part II/q; p' "$DESIGN" | sed -nE 's/^## ([0-9]+)[.] .*/\1/p' | grep -A1 -B1 -x 18 | paste -sd' ' -)"
check "§19 follows §18" "## 19. Block: reading path (read the code after the trace)" \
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
# cards_of: each hop card joined onto one line, from the markup on stdin. A card
# is found by its class wherever the attribute sits, so none is skipped unread.
cards_of() { awk '/<li [^>]*class="vr-hop[ "]/ {on = 1; buf = ""} on {buf = buf " " $0} on && /<\/li>/ {print buf; on = 0}'; }
# step_of <card>: the card's data-step, for a message.
step_of() { attr data-step <<<"$1"; }
# each_card <function> <cards>: run the detector on every card.
each_card() {
    local li
    while IFS= read -r li; do [ -z "$li" ] || "$1" "$li"; done <<<"$2"
}
# A card whose data-src does not start with a file:line, or whose example value
# is not marked asserted.
ground_defect() {
    local first
    first="$(attr data-src <<<"$1" | sed 's/;.*//')"
    grep -qE '^([A-Za-z0-9._-]+:)?[^ :]+:[0-9]+(-[0-9]+)?$' <<<"$first" || printf 'no hop cite: %s\n' "$(step_of "$1")"
    if grep -qF 'data-example' <<<"$1" && ! grep -qE 'class="vr-hop asserted"' <<<"$1"; then
        printf 'example value not asserted: %s\n' "$(step_of "$1")"
    fi
}
# A card with no party, or whose label does not name it.
party_defect() {
    local party
    party="$(attr data-party <<<"$1")"
    [ -n "$party" ] || { printf 'no party: %s\n' "$(step_of "$1")"; return; }
    grep -qE "class=\"vr-hop-n\">[^<]* $party( |<)" <<<"$1" || printf 'label does not name %s: %s\n' "$party" "$(step_of "$1")"
}
# A card missing one of the parts §18 lists: the bold sentence, the payload, the
# change tag, the source line. A tag that claims a change names the thing.
part_defect() {
    grep -qE 'class="vr-hop-say"><b>[^<]+[.?]</b>' <<<"$1" || printf 'no bold sentence: %s\n' "$(step_of "$1")"
    grep -qE 'class="vr-hop-pay">[^ ]' <<<"$1" || printf 'no payload: %s\n' "$(step_of "$1")"
    grep -qE 'class="vr-hop-tag">code unchanged<|class="vr-hop-tag is-new">new: [^<]|class="vr-hop-tag is-changed">changed: [^<]|class="vr-hop-tag is-todo">not built yet: [^<]' <<<"$1" \
        || printf 'no change tag: %s\n' "$(step_of "$1")"
    grep -qE '<details class="vr-hop-src"><summary>source</summary>[^<]' <<<"$1" || printf 'no source: %s\n' "$(step_of "$1")"
}
# A card whose branches are not a whole pair (before and after, or ok and
# fail), a before and after that mark no difference, or a branch hidden in the
# markup.
branch_defect() {
    local w
    w="$(grep -oE 'data-when="[^"]*"' <<<"$1" | sed 's/data-when="//;s/"//' | sort | paste -sd' ' -)"
    case "$w" in
        ''|'fail ok') ;;
        'after before')
            if ! grep -qF '<del>' <<<"$1" || ! grep -qF '<ins>' <<<"$1"; then printf 'no marked difference: %s\n' "$(step_of "$1")"; fi ;;
        *) printf 'branches are not a pair (%s): %s\n' "$w" "$(step_of "$1")" ;;
    esac
    if grep -qE 'data-when="[a-z]*"[^>]* hidden' <<<"$1"; then printf 'hidden branch: %s\n' "$(step_of "$1")"; fi
}
cards="$(cards_of <<<"$hops_markup")"
n_cards="$(grep -c . <<<"$cards")"
[ "$n_cards" -ge 2 ] || fatal "the hop-list example has fewer than two cards"
check "every card in the markup was read" "$(grep -cE '<li ' <<<"$hops_markup")" "$n_cards"
check "there is one list, not a before list beside an after list" 1 "$(grep -c 'class="vr-hops-list"' <<<"$hops_markup")"
check "cards are numbered 1 to N in order" "$(seq 1 "$n_cards" | paste -sd' ' -)" "$(attr data-step <<<"$cards" | paste -sd' ' -)"
clean "every card starts its data-src with its hop's file:line" "$(each_card ground_defect "$cards")"
flags "a card citing only an issue" "$(each_card ground_defect "$(sed '1s/data-src="[^"]*"/data-src="chrislacey89\/skills#849"/' <<<"$cards")")"
flags "an example value on an unasserted card" "$(each_card ground_defect "${cards//class=\"vr-hop asserted\"/class=\"vr-hop\"}")"
clean "every card's label names the party the item is at" "$(each_card party_defect "$cards")"
flags "a card with no party" "$(each_card party_defect "$(sed '1s/ data-party="[^"]*"//' <<<"$cards")")"
flags "a card whose label omits its party" "$(each_card party_defect "$(sed '1s/1 · [a-z]* /1 · /' <<<"$cards")")"
clean "every card has its sentence, payload, change tag, and source line" "$(each_card part_defect "$cards")"
for part in 'vr-hop-say' 'vr-hop-pay' 'vr-hop-tag' 'vr-hop-src'; do
    flags "a card with no $part" "$(each_card part_defect "$(sed "1s/class=\"$part/class=\"x/g" <<<"$cards")")"
done
flags "a change tag that does not name the thing" "$(each_card part_defect "${cards//changed: the accepted spelling/changed}")"
clean "a card that splits shows both branches" "$(each_card branch_defect "$cards")"
if grep -qF 'data-when="before"' <<<"$cards"; then ok "the example shows a hop where the behavior splits"; else bad "the example shows no hop where the behavior splits"; fi
flags "a card with only its after branch" "$(each_card branch_defect "${cards//data-when=\"before\"/data-x}")"
flags "a before and after with nothing marked as different" "$(each_card branch_defect "$(sed -E 's/<\/?(del|ins)>//g' <<<"$cards")")"
flags "a branch hidden in the markup" "$(each_card branch_defect "${cards//data-when=\"before\"/data-when=\"before\" hidden}")"
if grep -qF 'vr-hops-ex">example values' <<<"$hops_markup"; then ok "the list says example values"; else bad "an example value with no 'example values' label"; fi
check "the markup is the last step" "Step $n_cards of $n_cards" "$(inner 'class="vr-hops-at"' <<<"$hops_markup")"
clean "no card is outlined, lit, or hidden in the markup" "$(grep -nE 'is-now|is-lit|<li [^>]* hidden' <<<"$cards")"
# faded <text>: a rule that fades cards. A reader who scrolls past the current
# step must find every card at full strength.
faded() { grep -oE '[.]vr-hops?[-. {][^}]*opacity:[^;}]*' <<<"$1"; }
clean "no style fades a card" "$(faded "$hops")"
flags "a style that fades the cards after the current one" "$(faded "${hops/.vr-hop.is-now{/.vr-hop.is-dim{opacity:.5\} .vr-hop.is-now{}")"

# route_defects <markup>: the route's stops and the cards disagree on count,
# order, party, color, or the card each stop links to.
route_defects() {
    local want got
    want="$(while IFS= read -r li; do
        printf '#%s %s %s %s\n' "$(attr id <<<"$li")" "$(sed -nE 's/.* style="--hop:([^"]*)".*/\1/p' <<<"$li")" "$(step_of "$li")" "$(attr data-party <<<"$li")"
    done <<<"$(cards_of <<<"$1")")"
    got="$(awk '/class="vr-hops-route"/ {on = 1} on {print} on && /<\/ol>/ {exit}' <<<"$1" | sed -nE 's/.*<a class="vr-hops-go" href="([^"]*)" style="--hop:([^"]*)"><b>([^<]*)<\/b> [^<]+<.*/\1 \2 \3/p')"
    [ "$want" = "$got" ] || diff <(printf '%s\n' "$want") <(printf '%s\n' "$got")
}
clean "the route has one stop per card, in its party's name and color, saying what happens there" "$(route_defects "$hops_markup")"
flags "a route missing a stop" "$(route_defects "$(sed '/href="#hops-refund-3"/d' <<<"$hops_markup")")"
flags "a stop that names a party and not what it does" "$(route_defects "$(sed 's/<\/b> checks the spelling/<\/b>/' <<<"$hops_markup")")"
flags "a stop that links to another card" "$(route_defects "${hops_markup//href=\"#hops-refund-3\"/href=\"#hops-refund-2\"}")"
flags "a stop in another party's color" "$(route_defects "$(sed '/href="#hops-refund-3"/s/--party-c/--party-a/' <<<"$hops_markup")")"
if [ "$(grep -n 'class="vr-hops-end"' <<<"$hops_markup" | cut -d: -f1)" -lt "$(grep -n 'class="vr-hops-route"' <<<"$hops_markup" | cut -d: -f1)" ]; then ok "the ending is stated before the route"; else bad "the ending is not stated before the route"; fi
# The ending names both outcomes, not only the new one.
check "the ending says what happens both ways" 2 "$(grep -F 'class="vr-hops-end"' <<<"$hops_markup" | grep -oE '<span><b>[A-Z][^<]*:</b> [^<]+' | grep -c .)"
if grep -qF 'class="vr-hops-stop"' <<<"$hops_markup"; then ok "the route says where the old behavior ends"; else bad "the route does not say where the old behavior ends"; fi

# missing_controls <markup>: each of back and next with no button in the
# markup. The script names both in its selectors, so it is stripped here,
# inside the check, and not left to the caller (#851).
missing_controls() {
    local b m
    m="$(without_scripts <<<"$1")"
    for b in back next; do
        grep -qF "data-hops=\"$b\"" <<<"$m" || printf 'no %s control\n' "$b"
    done
}
clean "the list has its back and next controls" "$(missing_controls "$hops")"
flags "a fence whose Next button is gone, script still in it" "$(missing_controls "$(sed 's/<button type="button" data-hops="next">[^<]*<\/button>//g' <<<"$hops")")"

# party_color_defects <markup>: a party with more than one border color, two
# parties sharing one, or a color that is not a --party-* token §1 defines. A
# card whose color cannot be read is named, never skipped.
party_color_defects() {
    local all pairs card party tok dup
    all="$(cards_of <<<"$1")"
    pairs=""
    while IFS= read -r card; do
        [ -n "$card" ] || continue
        party="$(attr data-party <<<"$card")"
        tok="$(sed -nE 's/.* style="--hop:var[(](--party-[a-z])[)]".*/\1/p' <<<"$card")"
        if [ -z "$party" ] || [ -z "$tok" ]; then printf 'card with no readable party and color: %s\n' "$(step_of "$card")"; continue; fi
        pairs="$pairs$party $tok"$'\n'
    done <<<"$all"
    pairs="$(sort -u <<<"$pairs" | sed '/^$/d')"
    dup="$(cut -d' ' -f1 <<<"$pairs" | uniq -d)"
    [ -z "$dup" ] || printf 'party with more than one color: %s\n' "$dup"
    dup="$(cut -d' ' -f2 <<<"$pairs" | sort | uniq -d)"
    [ -z "$dup" ] || printf 'two parties share a color: %s\n' "$dup"
    while read -r party tok; do
        [ -n "$party" ] || continue
        grep -qE "^ *$tok:" "$DESIGN" || printf 'not a token the core defines: %s\n' "$tok"
    done <<<"$pairs"
}
clean "each party keeps one color of its own, defined in §1" "$(party_color_defects "$hops_markup")"
flags "a party recolored on one card" "$(party_color_defects "$(sed '/data-step="4"/s/--party-a/--party-d/' <<<"$hops_markup")")"
flags "two parties in one color" "$(party_color_defects "${hops_markup//--party-b/--party-a}")"
flags "a card in a status color" "$(party_color_defects "$(sed '/data-step="2"/s/--party-b/--flag-new/' <<<"$hops_markup")")"
flags "a card with a raw color" "$(party_color_defects "$(sed '/data-step="2"/s/var(--party-b)/hsl(10 80% 50%)/' <<<"$hops_markup")")"
flags "a party token the core does not define" "$(party_color_defects "${hops_markup//--party-b/--party-z}")"
# The prose names the range; a token outside it, or a letter short of it, is a promise §1 breaks.
named="$(grep -oE -- '`--party-[a-z]` to `--party-[a-z]`' <<<"$design_s18" | tr -d '`')"
check "§18 names the range of party tokens §1 defines" "$(grep -oE '^ *--party-[a-z]:' <<<"$tokens" | tr -d ' :' | sort -u | sed -n '1p;$p' | paste -sd' ' -)" "${named/ to / }"

# cast_defects <markup>: a followed value the reader is never introduced to
# before the cards, or a name with no meaning beside it.
cast_defects() {
    local cast name
    cast="$(awk '/class="vr-hops-cast"/ {on = 1} on {print} on && /<\/dl>/ {exit}' <<<"$1")"
    [ -n "$cast" ] || { printf 'nobody is introduced\n'; return; }
    while IFS= read -r name; do
        [ -z "$name" ] || grep -qF -- "$name" <<<"$cast" || printf 'followed but never introduced: %s\n' "$name"
    done <<<"$(grep -oE 'data-carry="[^"]*"' <<<"$(cards_of <<<"$1")" | sort -u)"
    grep -F '<dt' <<<"$cast" | grep -vE '</dt><dd>[^<]+</dd>'
}
clean "every followed value is introduced before the cards" "$(cast_defects "$hops_markup")"
flags "a followed value that is never introduced" "$(cast_defects "$(sed '/<dt data-carry="refund"/d' <<<"$hops_markup")")"
flags "a name with no meaning" "$(cast_defects "${hops_markup//<dd>the status web gives it</<dd><}")"

# carry_defects <cards>: a carried value that appears in only one card, so
# pointing at it lights nothing else, or that the keyboard cannot reach.
carry_defects() {
    local names name
    names="$(grep -oE 'data-carry="[^"]*"' <<<"$1" | sort -u)"
    [ -n "$names" ] || printf 'no carried value\n'
    while IFS= read -r name; do
        [ -n "$name" ] || continue
        [ "$(grep -cF -- "$name" <<<"$1")" -ge 2 ] || printf 'in one card only: %s\n' "$name"
    done <<<"$names"
    grep -oE '<[a-z]+ [^>]*data-carry="[^>]*>' <<<"$1" | grep -vF 'tabindex="0"'
}
clean "every carried value appears in two or more cards and takes focus" "$(carry_defects "$cards")"
flags "a value carried nowhere" "$(carry_defects "$(sed '1s/data-carry="status"/data-carry="lonely"/' <<<"$cards")")"
flags "a carried value the keyboard cannot reach" "$(carry_defects "${cards// tabindex=\"0\"/}")"

hops_css="$(scene_css <<<"$hops")"
[ -n "$hops_css" ] || fatal "the hop-list example has no style block"
clean "every token the hop list uses is defined in §1 or set on the list itself" "$(undefined_tokens <<<"$hops" | grep -vxE -- '--hop|--verb')"
clean "the hop list defines no color of its own" "$(grep -nE '#[0-9a-fA-F]{6}([^0-9a-zA-Z_-]|$)|(rgba?|hsla?)[(]' <<<"$hops_css")"
# Every class the markup wears has a rule, except the spans the rules reach by position.
unstyled="$(grep -oE 'class="[^"]*"' <<<"$hops_markup" | sed 's/class="//;s/"//' | tr ' ' '\n' | sort -u | while IFS= read -r c; do grep -qE "[.]$c([^a-zA-Z0-9_-]|\$)" <<<"$hops_css" || printf '%s\n' "$c"; done)"
check "every class the hop list wears has a style" "asserted" "$unstyled"

hop_script="$(scene_script <<<"$hops")"
[ -n "$hop_script" ] || fatal "the hop-list example has no script"
clean "the hop-list script makes no network call and keeps no storage" "$(closed_defects "$hop_script")"
clean "the hop-list script starts no playback by itself" "$(autoplay_defects "$hop_script")"

# -----------------------------------------------------------------------------
section "a behavior switch names the trace step it drives"
# -----------------------------------------------------------------------------
# switch_defects <doc>: each bh-switch that does not name one list and one step,
# or names a list absent from the doc, a step past its last card, or a card
# that does not hold both branches.
switch_defects() {
    local line d id step fig card
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        d="$(sed -nE 's/.*data-drives="([^"]*)".*/\1/p' <<<"$line")"
        [ -n "$d" ] || { printf 'no data-drives: %s\n' "$line"; continue; }
        grep -qE '^[^ :]+:[1-9][0-9]*$' <<<"$d" || { printf 'not one list and one step: %s\n' "$d"; continue; }
        id="${d%%:*}"; step="${d##*:}"
        fig="$(awk -v id=" id=\"$id\"" '/<figure / && index($0, id) {on = 1} on {print} on && /<\/figure>/ {exit}' <<<"$1")"
        [ -n "$fig" ] || { printf 'drives a list not on the page: %s\n' "$d"; continue; }
        card="$(cards_of <<<"$fig" | grep -F " data-step=\"$step\"")"
        [ -n "$card" ] || { printf 'step past the list: %s\n' "$d"; continue; }
        if ! grep -qF 'data-when="before"' <<<"$card" || ! grep -qF 'data-when="after"' <<<"$card"; then printf 'that card does not split: %s\n' "$d"; fi
    done < <(grep -E 'class="bh-switch"' <<<"$1")
}
design_all="$(cat "$DESIGN")"
n_switch="$(grep -cE 'class="bh-switch"' <<<"$design_all")"
if [ "$n_switch" -ge 1 ]; then ok "the design doc shows a behavior switch to copy"; else bad "the design doc shows no behavior switch"; fi
# The switch's attributes may wrap: join each button onto one line first.
switch_lines() { awk '/<button class="bh-switch"/ {buf = ""; on = 1} on {buf = buf " " $0} on && />/ {print buf; on = 0}' <<<"$1"; }
clean "every behavior switch drives the card where the behavior splits" "$(switch_defects "$(switch_lines "$design_all")
$hops_markup")"
# drives <value>: what the detector says about a switch with that data-drives.
drives() { switch_defects "<button class=\"bh-switch\" data-drives=\"$1\">x</button>
${2:-$hops_markup}"; }
flags "a switch with no data-drives" "$(switch_defects '<button class="bh-switch" type="button">Showing: after</button>')"
flags "a switch naming two lists" "$(drives 'hops-refund:2 hops-refund:3')"
flags "a switch past the list's last step" "$(drives 'hops-refund:9')"
flags "a switch naming a list not on the page" "$(drives 'hops-nowhere:1')"
flags "a switch naming a card that does not split" "$(drives 'hops-refund:1')"
flags "a switch whose list id survives only inside data-feedback-id" "$(drives 'hops-refund:2' "${hops_markup//' id="hops-refund"'/}")"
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
const { El, load } = require('./dom.js');
const scrolled = [];
El.prototype.scrollIntoView = function () { scrolled.push(this); };
const root = load(file);
const find = (el, id) => el.attrs.id === id ? el : el.kids.map(k => find(k, id)).find(Boolean);
new Function('document', fs.readFileSync(scriptFile, 'utf8'))({
  querySelectorAll: s => root.querySelectorAll(s),
  querySelector: s => root.querySelector(s),
  getElementById: id => find(root, id) || null,
});
const say = (good, what) => console.log((good ? 'ok ' : 'FAIL ') + what);
const fig = find(root, 'hops-refund');
const cards = fig.querySelectorAll('.vr-hop');
const N = cards.length;
const label = () => fig.querySelector('.vr-hops-at').textContent;
const classes = c => (c.attrs.class || '').split(' ');
// at(k): the label says k, only card k is current, and the current mark is the only class the script puts on a card.
const at = k => label() === `Step ${k} of ${N}` && cards.every((c, i) => classes(c).filter(x => x && x !== 'vr-hop' && x !== 'asserted').join() === (i === k - 1 ? 'is-now' : ''));
const press = name => fig.querySelector(`button[data-hops="${name}"]`).onclick();
const box = root.querySelector('.bh');
const sw = box.querySelector('.bh-switch');
const shown = () => box.querySelectorAll('.bh-state').filter(s => !s.hidden).map(s => s.attrs['data-state-of']).join();
const vals = fig.querySelectorAll('[data-carry]');
const lit = () => vals.filter(v => classes(v).includes('is-lit'));
const stops = fig.querySelectorAll('.vr-hops-go');
const here = () => stops.map((a, i) => a.attrs['aria-current'] === 'step' ? i + 1 : 0).filter(Boolean).join();
const split = +sw.attrs['data-drives'].split(':')[1];
say(at(1) && lit().length === 0, 'loading lights the first card and no value');
say(scrolled.length === 0, 'loading scrolls nothing');
say(shown() === 'after', 'loading shows the after state');
say(stops[N - 2].onclick() === false && at(N - 1) && here() === String(N - 1) && scrolled.pop() === cards[N - 2], 'choosing a stop lights its card and marks the stop');
press('next');
say(here() === String(N), 'Next moves the mark along the route');
sw.onclick();
say(shown() === 'before' && at(split), 'switching to before moves the list to the card where the behavior splits');
say(sw.textContent === 'Showing: before' && sw.getAttribute('aria-checked') === 'false', 'switching to before labels the switch before and unchecks it');
press('back');
say(at(split - 1), 'Back returns to the card before');
sw.onclick();
say(shown() === 'after' && at(split), 'switching to after moves the list there again');
say(sw.textContent === 'Showing: after' && sw.getAttribute('aria-checked') === 'true', 'switching to after labels the switch after and checks it');
press('next');
say(at(split + 1) && scrolled.at(-1) === cards[split], 'Next lights the next card and brings it into view');
for (let i = 0; i < N; i++) press('next');
say(at(N), 'Next stops at the last card');
for (let i = 0; i < N + 1; i++) press('back');
say(at(1), 'Back stops at the first card');
const v = vals[0], same = vals.filter(x => x.attrs['data-carry'] === v.attrs['data-carry']);
for (const [on, off, how] of [['onmouseenter', 'onmouseleave', 'pointing at'], ['onfocus', 'onblur', 'tabbing to']]) {
  v[on]();
  say(same.length > 1 && lit().length === same.length && same.every(x => lit().includes(x)), `${how} a value lights every place it appears, and nothing else`);
  v[off]();
  say(lit().length === 0, `leaving a value after ${how} it lights nothing`);
}
say(!fig.querySelectorAll('[data-when]').concat(cards).some(c => 'hidden' in c.attrs || c.hidden), 'no card and no branch is ever hidden');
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
    if hop_run_fails "${hop_script//"c.classList.toggle('is-now', i === k - 1);"/"c.classList.toggle('is-now', i === k);"}"; then ok "self-test, caught: the wrong card outlined"; else bad "self-test, missed: the wrong card outlined"; fi
    if hop_run_fails "${hop_script//"c.classList.toggle('is-now', i === k - 1);"/"c.classList.toggle('is-now', i === k - 1); c.classList.toggle('is-dim', i >= k);"}"; then ok "self-test, caught: later cards marked to fade"; else bad "self-test, missed: later cards marked to fade"; fi
    if hop_run_fails "${hop_script//"c.classList.toggle('is-now', i === k - 1);"/"c.classList.toggle('is-now', i === k - 1); c.hidden = i >= k;"}"; then ok "self-test, caught: later cards hidden"; else bad "self-test, missed: later cards hidden"; fi
    if hop_run_fails "${hop_script//"if (drive && trace && trace.goTo) trace.goTo(+to[1]);"/}"; then ok "self-test, caught: the switch leaves the list where it was"; else bad "self-test, missed: the switch leaves the list where it was"; fi
    if hop_run_fails "${hop_script//"a.onclick = function () { step(i + 1); return false; };"/}"; then ok "self-test, caught: a stop that does nothing"; else bad "self-test, missed: a stop that does nothing"; fi
    if hop_run_fails "${hop_script//"v.dataset.carry === name"/"name !== null"}"; then ok "self-test, caught: pointing at one value lights them all"; else bad "self-test, missed: pointing at one value lights them all"; fi
    if hop_run_fails "${hop_script//"v.onmouseenter = v.onfocus ="/"v.onmouseenter ="}"; then ok "self-test, caught: a value the keyboard does not light"; else bad "self-test, missed: a value the keyboard does not light"; fi
    if hop_run_fails "${hop_script//"      show(1);"/"      step(1);"}"; then ok "self-test, caught: loading scrolls the page"; else bad "self-test, missed: loading scrolls the page"; fi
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
