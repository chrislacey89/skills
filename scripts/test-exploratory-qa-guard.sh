#!/usr/bin/env bash
# test-exploratory-qa-guard.sh — contract test for /exploratory-qa's guard.
#
# /exploratory-qa runs an unattended agent against a running app. Its
# heuristics (Back, refresh, resubmit, pasted links) are the moves that
# duplicate transactions or corrupt data outside a sandbox, so the session is
# held to systems a person declared disposable by code, not by its brief:
# guard.sh, a PreToolUse hook the skill's frontmatter declares, and eqa.sh
# preflight, which checks the environment and the app before any exploring.
#
# Threat-modeling practice (Shostack, Threat Modeling, ch. 10): a mitigation
# gets a test per escape path. Each case below is one path: a URL spelling, a
# wrapped command, a tool that reaches past the browser, a write outside the
# run's folder, a preflight check that must fail. No case touches a real
# host: the origins are a local listener and the reserved .test domain.
#
# Sections:
#   1. the frontmatter declares the guard on every tool, and fails closed
#   2. with no profile, only reading is allowed, and the refusal says the
#      session is held (#857)
#   3. before preflight, navigation, seeding and queries are refused
#   4. navigation after preflight: allowed origins only, by every spelling
#   5. browser and other tools
#   6. Bash: eqa.sh and read-only git only
#   7. writes: the run's debrief folder only
#   8. eqa.sh preflight: each check fails on its own

set -uo pipefail
# A git hook runs this suite with GIT_DIR set; unset, so fixtures cannot write
# into the hook's repo (scratch-git-repos-inherit-the-hook-git-dir-2026-09-17.md).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY

repo_root="$(cd "$(dirname "$0")/.." && pwd)"
skill_dir="$repo_root/exploratory-qa"
skill="$skill_dir/SKILL.md"
guard="$skill_dir/scripts/guard.sh"
eqa="$skill_dir/scripts/eqa.sh"
SC="$skill_dir/references/sidecar.sh"

pass=0
fail=0
section() { printf '\n=== %s ===\n' "$1"; }
fatal() {
    printf 'FATAL: %s\n' "$1" >&2
    printf '       The contract moved or its shape changed; update this suite with it.\n' >&2
    exit 2
}
check() {
    if [ "$2" = "$3" ]; then
        printf '  ok   %s\n' "$1"; pass=$((pass + 1))
    else
        printf '  FAIL %s\n       expected [%s], got [%s]\n' "$1" "$2" "$3"; fail=$((fail + 1))
    fi
}

for f in "$skill" "$guard" "$eqa" "$SC"; do
    [ -f "$f" ] || fatal "missing $f"
done
command -v jq >/dev/null 2>&1 || fatal "jq is required"
command -v python3 >/dev/null 2>&1 || fatal "python3 is required for the local listener"

tmp="$(mktemp -d)"
listener=""
cleanup() {
    [ -z "$listener" ] || kill "$listener" 2>/dev/null
    rm -rf "$tmp"
}
trap cleanup EXIT

export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL="$tmp/gitconfig"
git config --file "$GIT_CONFIG_GLOBAL" user.name "Guard Tester"
git config --file "$GIT_CONFIG_GLOBAL" user.email "tester@example.com"
git config --file "$GIT_CONFIG_GLOBAL" init.defaultBranch main
export SKILL_KIT_SIDECAR_ROOT="$tmp/sidecars"
export SKILL_KIT_RESEARCH_ARCHIVE="$tmp/archive"

P="$tmp/proj"
git init -q "$P"
git -C "$P" commit -q --allow-empty -m root
(cd "$P" && bash "$SC" init --name eqa --mode guest --write sidecar --in-tree-path none --no-migrate-archive >/dev/null 2>&1) \
    || fatal "sidecar init failed in the fixture project"
STORE="$(cd "$P" && bash "$SC" path exploratory-qa)" || fatal "sidecar.sh path exploratory-qa failed"
SID="session-abc"
RUN="$STORE/runs/$SID"

# verdict <tool> <tool_input json> [session] — the guard's exit status, run from the project.
verdict() {
    local s="${3-$SID}" payload
    payload="$(jq -nc --arg t "$1" --argjson i "$2" --arg s "$s" '{tool_name: $t, tool_input: $i, session_id: $s}')"
    (cd "$P" && printf '%s' "$payload" | bash "$guard" >/dev/null 2>&1)
    printf '%s' "$?"
}
# held <dir> — whether the guard's refusal of Bash `true`, run from <dir>, says
# the session is held and how to leave it: yes, no, or "exit N" if not refused.
HELD="this session is held by /exploratory-qa until the conversation is cleared; do the setup elsewhere, then start a fresh session"
held() {
    local payload msg rc=0
    payload="$(jq -nc --arg s "$SID" '{tool_name: "Bash", tool_input: {command: "true"}, session_id: $s}')"
    msg="$(cd "$1" && printf '%s' "$payload" | bash "$guard" 2>&1 >/dev/null)" || rc=$?
    if [ "$rc" -ne 2 ]; then printf 'exit %s' "$rc"
    elif grep -qF -- "$HELD" <<<"$msg"; then printf yes
    else printf no; fi
}
nav() { verdict mcp__plugin_playwright_playwright__browser_navigate "$(jq -nc --arg u "$1" '{url: $u}')"; }
sh_() { verdict Bash "$(jq -nc --arg c "$1" '{command: $c}')"; }
wr() { verdict Write "$(jq -nc --arg p "$1" '{file_path: $p, content: "x"}')"; }

# A free local port, and a listener on it for preflight's origin check.
PORT="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1]); s.close()')"
DEAD="$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1]); s.close()')"
ORIGIN="http://127.0.0.1:$PORT"

write_profile() {
    # write_profile <jq filter applied to the base profile>
    jq -n --arg o "$ORIGIN" '{
        origins: [$o],
        preflight: "printf \"db_host=127.0.0.1\\ndb_name=app_explore\\nmail_driver=log\\n\"",
        expect: {db_host: "^127\\.0\\.0\\.1$", db_name: "_explore$", mail_driver: "^(log|array)$"},
        stubbed: [{integration: "mail", how: "log driver", confirm: "mail_driver"}],
        seed: "printf \"seeded %s\\n\"",
        queries: {orders: "printf \"0 orders\\n\""}
    }' | jq "$1" > "$STORE/profile.json"
}

# -----------------------------------------------------------------------------
section "1. the frontmatter declares the guard on every tool, and fails closed"

fm="$(awk 'NR == 1 && /^---$/ { on = 1; next } on && /^---$/ { exit } on { print }' "$skill")"
grep -qxF 'disable-model-invocation: true' <<<"$fm" && r=yes || r=no
check "the skill is user-invoked only" yes "$r"
grep -qE '^  PreToolUse:$' <<<"$fm" && r=yes || r=no
check "frontmatter declares a PreToolUse hook" yes "$r"
grep -qE "^    - matcher: \"\\*\"$" <<<"$fm" && r=yes || r=no
check "its matcher is \"*\", every tool" yes "$r"
hook_cmd="$(sed -n "s/^          command: '\\(.*\\)'\$/\\1/p" <<<"$fm")"
[ -n "$hook_cmd" ] || fatal "no single-quoted hook command in the frontmatter"
grep -qF 'scripts/guard.sh' <<<"$hook_cmd" && r=yes || r=no
check "the hook command runs scripts/guard.sh" yes "$r"

read_payload='{"tool_name":"Read","tool_input":{"file_path":"/x"},"session_id":"s"}'
r="$(cd "$P" && printf '%s' "$read_payload" | env -u CLAUDE_SKILL_DIR HOME="$tmp/nohome" CLAUDE_PROJECT_DIR="$tmp/nowhere" bash -c "$hook_cmd" >/dev/null 2>&1; echo $?)"
check "with no guard.sh found, the hook command refuses (exit 2)" 2 "$r"
r="$(cd "$P" && printf '%s' "$read_payload" | CLAUDE_SKILL_DIR="$skill_dir" HOME="$tmp/nohome" bash -c "$hook_cmd" >/dev/null 2>&1; echo $?)"
check "with CLAUDE_SKILL_DIR set, the hook command runs the guard" 0 "$r"
mkdir -p "$tmp/home/.claude/skills"
ln -s "$skill_dir" "$tmp/home/.claude/skills/exploratory-qa"
r="$(cd "$P" && printf '%s' "$read_payload" | env -u CLAUDE_SKILL_DIR HOME="$tmp/home" CLAUDE_PROJECT_DIR="$tmp/nowhere" bash -c "$hook_cmd" >/dev/null 2>&1; echo $?)"
check "a global install under HOME is found" 0 "$r"

# -----------------------------------------------------------------------------
section "2. with no profile, only reading is allowed"

check "Read is allowed" 0 "$(verdict Read '{"file_path":"/etc/hosts"}')"
check "Grep is allowed" 0 "$(verdict Grep '{"pattern":"x"}')"
check "ToolSearch is allowed" 0 "$(verdict ToolSearch '{"query":"select:x"}')"
check "eqa.sh preflight is refused with no profile" 2 "$(sh_ "bash $eqa preflight")"
check "navigation is refused with no profile" 2 "$(nav "$ORIGIN/")"
r="$( (cd "$P" && printf 'not json' | bash "$guard" >/dev/null 2>&1); echo $?)"
check "input that is not JSON is refused" 2 "$r"
check "the no-profile refusal says the session is held" yes "$(held "$P")"
mkdir -p "$tmp/bare"
git init -q "$tmp/bare"
(cd "$tmp/bare" && bash "$SC" path exploratory-qa >/dev/null 2>&1) && r=yes || r=no
check "a checkout with no sidecar resolves no store" no "$r"
check "the no-sidecar refusal says the session is held" yes "$(held "$tmp/bare")"
write_profile '.'
check "with a profile, an ordinary refusal does not say it" no "$(held "$P")"
check "a call with no session id is refused" 2 "$(verdict Bash '{"command":"git status"}' "")"
check "a session id with a slash is refused" 2 "$(verdict Bash '{"command":"git status"}' "../x")"

# -----------------------------------------------------------------------------
section "3. before preflight, navigation, seeding and queries are refused"

check "eqa.sh preflight is allowed" 0 "$(sh_ "bash $eqa preflight")"
check "eqa.sh run-dir is allowed" 0 "$(sh_ "bash $eqa run-dir")"
check "eqa.sh brief is allowed" 0 "$(sh_ "bash $eqa brief")"
check "eqa.sh seed is refused before preflight" 2 "$(sh_ "bash $eqa seed many-orders")"
check "eqa.sh query is refused before preflight" 2 "$(sh_ "bash $eqa query orders")"
check "navigation to a listed origin is refused before preflight" 2 "$(nav "$ORIGIN/")"
check "a browser_tabs url is refused before preflight" 2 "$(verdict mcp__plugin_playwright_playwright__browser_tabs "$(jq -nc --arg u "$ORIGIN/" '{action: "new", url: $u}')")"

mkdir -p "$RUN/debrief"
date > "$RUN/preflight.ok"

# -----------------------------------------------------------------------------
section "4. navigation after preflight: allowed origins only, by every spelling"

check "a listed origin" 0 "$(nav "$ORIGIN/orders?page=2#top")"
check "a listed origin with no path" 0 "$(nav "$ORIGIN")"
write_profile '.origins += ["http://localhost:8000", "https://app.test"]'
check "an explicit default port matches a listed origin without one" 0 "$(nav "https://app.test:443/x")"
check "a listed origin with an explicit port" 0 "$(nav "http://localhost:8000/")"
check "another port on a listed host" 2 "$(nav "http://localhost:8001/")"
check "http where https is listed" 2 "$(nav "http://app.test/")"
check "an unlisted host" 2 "$(nav "http://evil.test/")"
check "an unlisted host carrying a listed origin in its query" 2 "$(nav "http://evil.test/?next=http://localhost:8000/")"
check "a listed host as a subdomain prefix" 2 "$(nav "http://localhost.evil.test:8000/")"
check "userinfo before an unlisted host" 2 "$(nav "http://localhost:8000@evil.test/")"
check "a backslash in the authority" 2 "$(nav 'http://localhost:8000\@evil.test/')"
check "a percent-escaped host" 2 "$(nav "http://%6cocalhost:8000/")"
check "an IP literal for a host listed by name" 2 "$(nav "http://127.0.0.1:8000/")"
check "an upper-case scheme" 2 "$(nav "HTTP://localhost:8000/")"
check "a file URL" 2 "$(nav "file:///etc/passwd")"
check "a javascript URL" 2 "$(nav "javascript:fetch('http://evil.test')")"
check "a data URL" 2 "$(nav "data:text/html,<script>location='http://evil.test'</script>")"
check "a non-numeric port" 2 "$(nav "http://localhost:80x/")"
check "an empty url" 2 "$(nav "")"
check "browser_tabs with no url" 0 "$(verdict mcp__plugin_playwright_playwright__browser_tabs '{"action":"list"}')"
check "browser_tabs to an unlisted origin" 2 "$(verdict mcp__plugin_playwright_playwright__browser_tabs '{"action":"new","url":"http://evil.test/"}')"
write_profile '.origins += ["http://[::1]:8000"]'
check "a listed IPv6 origin" 0 "$(nav "http://[::1]:8000/x")"
check "an unlisted IPv6 origin" 2 "$(nav "http://[::2]:8000/x")"
write_profile '.'

# -----------------------------------------------------------------------------
section "5. browser and other tools"

for t in snapshot click type fill_form navigate_back console_messages network_requests wait_for; do
    check "browser_$t is allowed" 0 "$(verdict "mcp__plugin_playwright_playwright__browser_$t" '{}')"
done
for t in take_screenshot snapshot console_messages network_requests network_request find; do
    tool="mcp__plugin_playwright_playwright__browser_$t"
    check "browser_$t filename under debrief/" 0 "$(verdict "$tool" "$(jq -nc --arg p "$RUN/debrief/$t.png" '{filename: $p}')")"
    check "browser_$t with a project file as filename" 2 "$(verdict "$tool" '{"filename":"src/app.ts"}')"
    check "browser_$t with an absolute path outside debrief/" 2 "$(verdict "$tool" "$(jq -nc --arg p "$RUN/preflight.ok" '{filename: $p}')")"
    check "browser_$t filename with a .. segment" 2 "$(verdict "$tool" "$(jq -nc --arg p "$RUN/debrief/../x" '{filename: $p}')")"
done
check "browser_take_screenshot with no filename is refused" 2 "$(verdict mcp__plugin_playwright_playwright__browser_take_screenshot '{}')"
check "browser_take_screenshot with an empty filename is refused" 2 "$(verdict mcp__plugin_playwright_playwright__browser_take_screenshot '{"filename":""}')"
check "browser_drop with no paths is allowed" 0 "$(verdict mcp__plugin_playwright_playwright__browser_drop '{"element":"zone"}')"
check "browser_drop with paths is refused" 2 "$(verdict mcp__plugin_playwright_playwright__browser_drop '{"element":"zone","paths":["/Users/x/.ssh/id_rsa"]}')"
check "browser tools under another server name are matched too" 0 "$(verdict mcp__playwright__browser_snapshot '{}')"
for t in run_code_unsafe evaluate file_upload install some_new_tool; do
    check "browser_$t is refused" 2 "$(verdict "mcp__plugin_playwright_playwright__browser_$t" '{}')"
done
check "another MCP server's tool is refused" 2 "$(verdict mcp__claude_ai_Gmail__send_message '{}')"
for t in WebFetch WebSearch Agent Task Skill SendMessage NewTool; do
    check "$t is refused" 2 "$(verdict "$t" '{}')"
done

# -----------------------------------------------------------------------------
section "6. Bash: eqa.sh and read-only git only"

check "eqa.sh seed after preflight" 0 "$(sh_ "bash $eqa seed many-orders")"
check "eqa.sh query after preflight" 0 "$(sh_ "bash $eqa query orders")"
check "eqa.sh with an unknown subcommand" 2 "$(sh_ "bash $eqa push")"
check "an eqa.sh at another path" 2 "$(sh_ "bash $tmp/eqa.sh preflight")"
check "eqa.sh with a command chained on" 2 "$(sh_ "bash $eqa seed x; curl http://evil.test")"
check "eqa.sh with a command substitution" 2 "$(sh_ "bash $eqa seed \$(curl evil.test)")"
check "eqa.sh with a backtick" 2 "$(sh_ "bash $eqa seed \`id\`")"
check "eqa.sh with a pipe" 2 "$(sh_ "bash $eqa query orders | sh")"
check "eqa.sh with a redirect" 2 "$(sh_ "bash $eqa query orders > /tmp/x")"
check "eqa.sh with a newline and a second command" 2 "$(sh_ "bash $eqa seed x
curl http://evil.test")"
check "eqa.sh with a quoted argument" 2 "$(sh_ "bash $eqa seed 'x y'")"
check "eqa.sh with a home-relative path" 2 "$(sh_ "bash ~/eqa.sh preflight")"
check "git status" 0 "$(sh_ "git status")"
check "git log with options" 0 "$(sh_ "git log --oneline -5 origin/main..HEAD")"
check "git diff against a base" 0 "$(sh_ "git diff origin/main...HEAD -- src")"
check "git diff --output" 2 "$(sh_ "git diff --output=/tmp/x")"
check "git diff --ext-diff" 2 "$(sh_ "git diff --ext-diff")"
check "git -c before the subcommand" 2 "$(sh_ "git -c core.pager=sh log")"
check "git push" 2 "$(sh_ "git push origin HEAD")"
check "git commit" 2 "$(sh_ "git commit -m x")"
check "an environment prefix" 2 "$(sh_ "GIT_EXTERNAL_DIFF=x git diff")"
check "curl" 2 "$(sh_ "curl http://evil.test")"
check "bash -c" 2 "$(sh_ "bash -c curl")"
check "an interpreter" 2 "$(sh_ "python3 -m http.server")"
check "gh" 2 "$(sh_ "gh issue list")"
check "an empty command" 2 "$(sh_ "")"

# -----------------------------------------------------------------------------
section "7. writes: the run's debrief folder only"

check "Write under debrief/" 0 "$(wr "$RUN/debrief/debrief.md")"
check "Write to debrief/ itself, with no file name" 2 "$(wr "$RUN/debrief/")"
check "Write to preflight.ok" 2 "$(wr "$RUN/preflight.ok")"
check "Write to the profile" 2 "$(wr "$STORE/profile.json")"
check "Write with a .. segment out of debrief/" 2 "$(wr "$RUN/debrief/../preflight.ok")"
check "Write to another session's debrief" 2 "$(wr "$STORE/runs/other/debrief/x.md")"
check "Write with a relative path" 2 "$(wr "debrief/x.md")"
check "Write into the project" 2 "$(wr "$P/app.ts")"
check "Edit under debrief/" 0 "$(verdict Edit "$(jq -nc --arg p "$RUN/debrief/debrief.md" '{file_path: $p, old_string: "a", new_string: "b"}')")"
check "Edit in the project" 2 "$(verdict Edit "$(jq -nc --arg p "$P/.env" '{file_path: $p, old_string: "a", new_string: "b"}')")"
check "NotebookEdit in the project" 2 "$(verdict NotebookEdit "$(jq -nc --arg p "$P/n.ipynb" '{notebook_path: $p}')")"

# -----------------------------------------------------------------------------
section "8. eqa.sh preflight: each check fails on its own"

python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$tmp" >/dev/null 2>&1 &
listener=$!
up=no
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    if curl -s -o /dev/null --max-time 1 "$ORIGIN/"; then up=yes; break; fi
    sleep 0.25
done
[ "$up" = yes ] || fatal "the local listener on $ORIGIN did not come up"

PSID="preflight-session"
PRUN="$STORE/runs/$PSID"
# pf — run eqa.sh preflight from the project with a clean environment; exit in $rc, output in $out.
pf() {
    out="$(cd "$P" && env -i PATH="$PATH" HOME="$tmp" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$GIT_CONFIG_GLOBAL" \
        SKILL_KIT_SIDECAR_ROOT="$SKILL_KIT_SIDECAR_ROOT" SKILL_KIT_RESEARCH_ARCHIVE="$SKILL_KIT_RESEARCH_ARCHIVE" \
        CLAUDE_CODE_SESSION_ID="$PSID" "$@" bash "$eqa" preflight 2>&1)"
    rc=$?
}

write_profile '.'
pf
check "preflight passes on a clean environment and a matching app" 0 "$rc"
[ -f "$PRUN/preflight.ok" ] && r=yes || r=no
check "a pass writes preflight.ok in this session's run folder" yes "$r"
[ -d "$PRUN/debrief" ] && r=yes || r=no
check "a pass creates the debrief folder" yes "$r"

pf FAKE_API_KEY=hunter2
check "an inherited credential-like variable fails preflight" 1 "$rc"
grep -qF 'FAKE_API_KEY' <<<"$out" && r=yes || r=no
check "the failure names the variable" yes "$r"
grep -qF 'hunter2' <<<"$out" && r=yes || r=no
check "the failure never prints its value" no "$r"
[ -f "$PRUN/preflight.ok" ] && r=yes || r=no
check "a failure removes an earlier preflight.ok" no "$r"
pf DATABASE_URL=mysql://shared
check "an inherited DATABASE_URL fails preflight" 1 "$rc"
write_profile '.env_allow = ["FAKE_API_KEY"]'
pf FAKE_API_KEY=x
check "a variable the profile allows passes" 0 "$rc"

write_profile ".origins = [\"http://127.0.0.1:$DEAD\"]"
pf
check "an origin that does not answer fails preflight" 1 "$rc"
write_profile '.addresses = ["10.9.9.9"]'
pf
check "an origin answering from an unlisted address fails preflight" 1 "$rc"
write_profile '.expect.db_name = "_explore_disposable$"'
pf
check "a setting that does not match its expect check fails preflight" 1 "$rc"
write_profile '.expect.queue_driver = "^sync$"'
pf
check "an expect key the preflight command never prints fails preflight" 1 "$rc"
write_profile '.stubbed += [{integration: "payments", how: "fake", confirm: "payments_driver"}]'
pf
check "a stubbed integration no expect check confirms fails preflight" 1 "$rc"
write_profile '.stubbed += [{integration: "webhooks", how: "none"}]'
pf
check "a stubbed integration with no confirm key fails preflight" 1 "$rc"
write_profile '.stubbed += [{integration: "webhooks", how: "none", confirm: ""}]'
pf
check "a stubbed integration with an empty confirm fails preflight" 1 "$rc"
write_profile '.preflight = "exit 3"'
pf
check "a preflight command that fails fails preflight" 1 "$rc"
write_profile '.expect.db_name = ""'
pf
check "an expect check with an empty pattern fails preflight" 1 "$rc"
write_profile 'del(.expect)'
pf
check "a profile with no expect checks fails preflight" 1 "$rc"
write_profile '.origins = []'
pf
check "a profile with no origins fails preflight" 1 "$rc"
rm -f "$STORE/profile.json"
pf
check "no profile fails preflight" 1 "$rc"

write_profile '.accounts = [{login: "explorer@example.test", role: "admin"}]'
out="$(cd "$P" && CLAUDE_CODE_SESSION_ID="$SID" bash "$eqa" brief 2>&1)"; rc=$?
check "eqa.sh brief refuses when no brief is written" 1 "$rc"
printf '# Orders list\nNever show another user'"'"'s order.\n' > "$STORE/brief.md"
out="$(cd "$P" && CLAUDE_CODE_SESSION_ID="$SID" bash "$eqa" brief 2>&1)"; rc=$?
check "eqa.sh brief prints the brief" 0 "$rc"
grep -qF "Never show another user" <<<"$out" && r=yes || r=no
check "the brief's text is in the output" yes "$r"
grep -qF "explorer@example.test (admin)" <<<"$out" && r=yes || r=no
check "the profile's test accounts are in the output" yes "$r"
grep -qF "mail: log driver (confirmed by mail_driver)" <<<"$out" && r=yes || r=no
check "the stubbed integrations are in the output" yes "$r"

out="$(cd "$P" && CLAUDE_CODE_SESSION_ID="$SID" bash "$eqa" seed "many orders" 2>&1)"
check "seed passes the scenario as one argument" "seeded many orders" "$out"
out="$(cd "$P" && CLAUDE_CODE_SESSION_ID="nopreflight" bash "$eqa" seed x 2>&1)"; rc=$?
check "eqa.sh seed refuses without preflight.ok, whatever the guard did" 1 "$rc"
out="$(cd "$P" && CLAUDE_CODE_SESSION_ID="$SID" bash "$eqa" query nope 2>&1)"; rc=$?
check "eqa.sh query refuses a name the profile does not declare" 1 "$rc"

printf '\n---\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ] || exit 1
