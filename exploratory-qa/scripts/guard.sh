#!/usr/bin/env bash
# guard.sh — the PreToolUse hook /exploratory-qa declares in its frontmatter.
#
# It reads one tool call as JSON on stdin and decides it. Exit 0 allows the
# call; exit 2 refuses it, with the reason on stderr. It refuses by default:
# a tool, a command, or a URL it does not recognize is refused, and so is a
# call it cannot parse. That is the opposite of the pack's git guard, which
# allows what it cannot read, because this guard's job is to keep an
# unattended session off every system that is not declared disposable.
#
# What it allows:
#   - reading: Read, Glob, Grep, LS, ToolSearch, TodoWrite, AskUserQuestion
#   - writing a file under the run's debrief/ folder, and nowhere else
#   - Bash: this skill's eqa.sh (preflight, run-dir, brief, seed, query), and
#     read-only git (diff, log, show, status, merge-base, rev-parse), with no
#     shell metacharacters in the command
#   - the Playwright MCP browser tools that read or act on the open page (a
#     filename argument only under the run's debrief/ folder, as for Write);
#     browser_navigate and a browser_tabs url only to an origin the profile
#     lists, and only after preflight has passed
# It refuses browser_run_code_unsafe, browser_evaluate and browser_file_upload,
# every other MCP tool, web tools, sub-agents and skills.
#
# The profile is <sidecar>/exploratory-qa/profile.json, written by a person.
# The run's folder is <sidecar>/exploratory-qa/runs/<session id>/; eqa.sh
# preflight writes preflight.ok there when every check passes.
# scripts/test-exploratory-qa-guard.sh pins every rule above.

set -f
set -u

deny() {
    printf 'exploratory-qa guard refused this call: %s\n' "$1" >&2
    exit 2
}

command -v jq >/dev/null 2>&1 || deny "jq is not installed, so the call cannot be read"

INPUT="$(cat)"
TOOL="$(printf '%s' "$INPUT" | jq -r '.tool_name // empty' 2>/dev/null)" || deny "the hook input is not JSON"
[ -n "$TOOL" ] || deny "the hook input names no tool"
SESSION="$(printf '%s' "$INPUT" | jq -r '.session_id // empty' 2>/dev/null)"

field() { printf '%s' "$INPUT" | jq -r --arg k "$1" '.tool_input[$k] // empty | tostring' 2>/dev/null; }

# Reading needs nothing else: no profile, no preflight.
case "$TOOL" in
    Read|Glob|Grep|LS|ToolSearch|TodoWrite|AskUserQuestion) exit 0 ;;
esac

SKILL_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SKILL_DIR_P="$(cd "$SKILL_DIR" && pwd -P)"
SC="$SKILL_DIR/references/sidecar.sh"

# Without a profile the run cannot start, and the hook stays armed. Say so here:
# adding the profile does not release the session, and every call off the allow
# list is still refused.
HELD="this session is held by /exploratory-qa until the conversation is cleared; do the setup elsewhere, then start a fresh session"
STORE="$(bash "$SC" path exploratory-qa 2>/dev/null)" || deny "no sidecar resolves for this checkout, so there is no profile; $HELD"
PROFILE="$STORE/profile.json"
[ -f "$PROFILE" ] || deny "no profile at $PROFILE; a person writes it before the run; $HELD"
jq -e '(.origins | type) == "array" and (.origins | length) > 0' "$PROFILE" >/dev/null 2>&1 \
    || deny "the profile at $PROFILE lists no origins"

case "$SESSION" in
    ''|*/*|.*) deny "the hook input carries no usable session id" ;;
esac
RUN="$STORE/runs/$SESSION"
PREFLIGHT_OK="$RUN/preflight.ok"

# A URL's origin as scheme://host:port, lowercase, with the default port
# filled in. Prints nothing for a URL that is not plain http(s), or whose
# authority carries userinfo, a percent-escape, a backslash, or whitespace.
origin_of() {
    local url="$1" scheme rest auth host port
    case "$url" in
        http://*) scheme=http; rest="${url#http://}" ;;
        https://*) scheme=https; rest="${url#https://}" ;;
        HTTP://*|HTTPS://*|Http://*|Https://*) return 0 ;;
        *) return 0 ;;
    esac
    auth="${rest%%[/?#]*}"
    case "$auth" in
        ''|*@*|*%*|*\\*|*' '*) return 0 ;;
    esac
    auth="$(printf '%s' "$auth" | tr '[:upper:]' '[:lower:]')"
    case "$auth" in
        \[*\]:*) host="${auth%]:*}]"; port="${auth##*]:}" ;;
        \[*\]) host="$auth"; port="" ;;
        *:*:*) return 0 ;;
        *:*) host="${auth%%:*}"; port="${auth#*:}" ;;
        *) host="$auth"; port="" ;;
    esac
    if [ -z "$port" ]; then
        if [ "$scheme" = https ]; then port=443; else port=80; fi
    fi
    case "$port" in *[!0-9]*) return 0 ;; esac
    printf '%s://%s:%s\n' "$scheme" "$host" "$port"
}

url_allowed() {
    local want o
    want="$(origin_of "$1")"
    [ -n "$want" ] || return 1
    while IFS= read -r o; do
        [ -n "$o" ] || continue
        [ "$(origin_of "$o")" = "$want" ] && return 0
    done <<EOF
$(jq -r '.origins[]' "$PROFILE")
EOF
    return 1
}

need_preflight() {
    [ -f "$PREFLIGHT_OK" ] || deny "preflight has not passed for this session; run eqa.sh preflight first"
}

# A path a tool would write must be absolute, free of . and .. segments, and
# under this run's debrief/ folder. Write and the browser tools' filename
# argument share this one check.
debrief_path_only() {
    local what="$1" p="$2"
    case "$p" in
        /*) ;;
        *) deny "$what needs an absolute path" ;;
    esac
    case "$p" in
        */../*|*/..|*/./*|*/.) deny "$what path has a . or .. segment: $p" ;;
    esac
    case "$p" in
        "$RUN/debrief/"?*) return 0 ;;
    esac
    deny "$what may write only under $RUN/debrief/, not $p"
}

case "$TOOL" in
    Write|Edit|MultiEdit|NotebookEdit)
        p="$(field file_path)"
        [ -n "$p" ] || p="$(field notebook_path)"
        debrief_path_only "$TOOL" "$p"
        exit 0
        ;;

    Bash)
        cmd="$(field command)"
        [ -n "$cmd" ] || deny "empty command"
        case "$cmd" in
            *[\;\&\|\$\`\<\>\(\)\{\}\*\?\[\]\!\~\'\"\\]*|*$'\n'*|*$'\t'*|*$'\r'*)
                deny "the command carries a shell metacharacter or quote; run eqa.sh or read-only git as plain words"
                ;;
        esac
        # Word splitting is the point: the command is split into its words, and
        # set -f above keeps any word from expanding as a glob.
        # shellcheck disable=SC2086
        set -- $cmd
        if [ "${1:-}" = bash ] && { [ "${2:-}" = "$SKILL_DIR/scripts/eqa.sh" ] || [ "${2:-}" = "$SKILL_DIR_P/scripts/eqa.sh" ]; }; then
            case "${3:-}" in
                preflight|run-dir|brief) exit 0 ;;
                seed|query) need_preflight; exit 0 ;;
                *) deny "eqa.sh has no subcommand '${3:-}'" ;;
            esac
        fi
        if [ "${1:-}" = git ]; then
            case "${2:-}" in
                diff|log|show|status|merge-base|rev-parse)
                    for a in "$@"; do
                        case "$a" in
                            --output*|--ext-diff|--textconv|--exec*|--upload-pack*|--git-dir*|--work-tree*)
                                deny "git option $a is not read-only here" ;;
                        esac
                    done
                    exit 0
                    ;;
            esac
            deny "only read-only git (diff, log, show, status, merge-base, rev-parse) runs here"
        fi
        deny "Bash runs only this skill's eqa.sh and read-only git; '${1:-}' is neither"
        ;;

    mcp__*playwright*__browser_*)
        action="${TOOL##*__browser_}"
        # take_screenshot, snapshot, console_messages, network_requests,
        # network_request and find save to a filename the server resolves
        # against the workspace root; hold it to the same rule as Write.
        fn="$(field filename)"
        [ -z "$fn" ] || debrief_path_only "browser_$action filename" "$fn"
        # Without a filename take_screenshot saves page-{timestamp}.png into the
        # server's output directory, which this guard cannot place under debrief/.
        [ "$action" != take_screenshot ] || [ -n "$fn" ] \
            || deny "browser_take_screenshot needs an absolute filename under $RUN/debrief/"
        case "$action" in
            navigate)
                need_preflight
                u="$(field url)"
                url_allowed "$u" || deny "browser_navigate to an origin the profile does not list: $u"
                exit 0
                ;;
            tabs)
                u="$(field url)"
                if [ -n "$u" ]; then
                    need_preflight
                    url_allowed "$u" || deny "browser_tabs url to an origin the profile does not list: $u"
                fi
                exit 0
                ;;
            snapshot|click|type|fill_form|select_option|hover|press_key|navigate_back|wait_for|take_screenshot|console_messages|network_requests|network_request|resize|handle_dialog|close|find|drag|emulate_media)
                exit 0
                ;;
            drop)
                # paths drops local files onto the page, which file_upload is refused for.
                [ "$(printf '%s' "$INPUT" | jq -r '(.tool_input.paths // []) | length' 2>/dev/null)" = 0 ] \
                    || deny "browser_drop with paths would send local files into the page"
                exit 0
                ;;
        esac
        deny "browser_$action is not on the guard's list (run_code_unsafe, evaluate and file_upload can reach past it)"
        ;;
esac

deny "$TOOL is not a tool this session may use"
