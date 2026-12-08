#!/usr/bin/env bash
# eqa.sh — the only commands an /exploratory-qa session runs through Bash.
#
#   eqa.sh preflight       check the environment, the app and its stubs against
#                          the profile; on a pass, write the run's preflight.ok
#   eqa.sh run-dir         print this session's run folder
#   eqa.sh brief           print the brief, the profile's test accounts and stubs,
#                          and the repo's hazards
#   eqa.sh seed <scenario> run the profile's seed command with <scenario>
#   eqa.sh query <name>    run the profile's read-only query <name>
#
# The commands it runs come from <sidecar>/exploratory-qa/profile.json, which a
# person writes. The session passes only a scenario or a query name, so it never
# holds database credentials or composes a command of its own. guard.sh lets
# seed and query run only after preflight has passed in the same session.
#
# Exits 0 on success, 1 when a check fails or a command fails, 2 on bad usage.
# scripts/test-exploratory-qa-guard.sh pins preflight's checks.

set -u

die() { printf 'eqa: %s\n' "$1" >&2; exit 1; }
usage() { printf 'usage: eqa.sh <preflight|run-dir|brief|seed <scenario>|query <name>>\n' >&2; exit 2; }

command -v jq >/dev/null 2>&1 || die "jq is not installed"

SKILL_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SC="$SKILL_DIR/references/sidecar.sh"
STORE="$(bash "$SC" path exploratory-qa)" || die "no sidecar resolves for this checkout"
PROFILE="$STORE/profile.json"
SESSION="${CLAUDE_CODE_SESSION_ID:-}"
case "$SESSION" in
    ''|*/*|.*) die "CLAUDE_CODE_SESSION_ID is not set, so this run has no folder" ;;
esac
RUN="$STORE/runs/$SESSION"

[ $# -ge 1 ] || usage
sub="$1"; shift

require_profile() {
    [ -f "$PROFILE" ] || die "no profile at $PROFILE. Write one first; the skill's Profile section shows its shape"
    jq -e 'type == "object"' "$PROFILE" >/dev/null 2>&1 || die "the profile at $PROFILE is not a JSON object"
}

require_preflight() {
    [ -f "$RUN/preflight.ok" ] || die "preflight has not passed for this session"
}

# Environment variable names that usually hold a credential or point at a
# shared system. Values are never printed.
SECRET_NAMES='(TOKEN|SECRET|PASSWORD|PASSWD|API_KEY|APIKEY|ACCESS_KEY|PRIVATE_KEY|CREDENTIAL|AUTH|DATABASE_URL|_DSN|_URI|SESSION_KEY)'

preflight() {
    local failed=0 allow name o ip addrs out line key val re
    require_profile
    jq -e '(.origins | type) == "array" and (.origins | length) > 0' "$PROFILE" >/dev/null \
        || die "the profile lists no origins"
    jq -e '(.preflight | type) == "string" and (.preflight | length) > 0' "$PROFILE" >/dev/null \
        || die "the profile has no preflight command"
    jq -e '(.expect | type) == "object" and (.expect | length) > 0' "$PROFILE" >/dev/null \
        || die "the profile has no expect checks"
    jq -e 'all(.expect[]; type == "string" and length > 0)' "$PROFILE" >/dev/null \
        || die "an expect check has an empty pattern, which matches anything"

    echo "== environment"
    allow="$(jq -r '(.env_allow // [])[]' "$PROFILE")"
    while IFS= read -r name; do
        [ -n "$name" ] || continue
        if printf '%s\n' "$allow" | grep -qxF -- "$name"; then continue; fi
        echo "FAIL inherited variable $name looks like a credential or a shared target (value not shown)"
        failed=1
    done <<EOF
$(env | sed -n 's/^\([A-Za-z_][A-Za-z0-9_]*\)=.*/\1/p' | grep -Ei -- "$SECRET_NAMES")
EOF
    [ "$failed" -eq 1 ] || echo "ok   no inherited credential-like variables"

    echo "== origins"
    command -v curl >/dev/null 2>&1 || die "curl is not installed, so the origins cannot be checked"
    addrs="$(jq -r '(.addresses // ["127.0.0.1", "::1"])[]' "$PROFILE")"
    while IFS= read -r o; do
        [ -n "$o" ] || continue
        ip="$(curl -sS -o /dev/null --max-time 5 --max-redirs 0 -w '%{remote_ip}' -- "$o" 2>/dev/null)"
        if [ -z "$ip" ]; then
            echo "FAIL $o did not answer"
            failed=1
        elif printf '%s\n' "$addrs" | grep -qxF -- "$ip"; then
            echo "ok   $o answered from $ip"
        else
            echo "FAIL $o answered from $ip, which the profile's addresses do not list"
            failed=1
        fi
    done <<EOF
$(jq -r '.origins[]' "$PROFILE")
EOF

    echo "== the app's effective settings"
    out="$(bash -c "$(jq -r '.preflight' "$PROFILE")" 2>&1)" || { printf '%s\n' "$out"; die "the profile's preflight command failed"; }
    printf '%s\n' "$out" | sed 's/^/     /'
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        key="${line%%	*}"; re="${line#*	}"
        val="$(printf '%s\n' "$out" | sed -n "s/^$key=//p" | head -n 1)"
        if ! printf '%s\n' "$out" | grep -q "^$key="; then
            echo "FAIL $key was not printed by the preflight command"
            failed=1
        elif printf '%s' "$val" | grep -Eq -- "$re"; then
            echo "ok   $key=$val matches $re"
        else
            echo "FAIL $key=$val does not match $re"
            failed=1
        fi
    done <<EOF
$(jq -r '.expect | to_entries[] | "\(.key)\t\(.value)"' "$PROFILE")
EOF

    echo "== stubbed integrations"
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        if jq -e --arg k "$line" '.expect | has($k)' "$PROFILE" >/dev/null; then
            echo "ok   confirmed by the expect check $line"
        else
            echo "FAIL a stubbed integration names $line, which no expect check confirms"
            failed=1
        fi
    done <<EOF
$(jq -r '(.stubbed // [])[] | (.confirm // "") | if . == "" then "(none)" else . end' "$PROFILE")
EOF

    if [ "$failed" -ne 0 ]; then
        rm -f "$RUN/preflight.ok"
        die "preflight failed; do not explore. Fix the environment or the profile, then run preflight again"
    fi
    mkdir -p "$RUN/debrief" || die "cannot create $RUN/debrief"
    { date -u +%Y-%m-%dT%H:%M:%SZ; printf '%s\n' "$out"; } > "$RUN/preflight.ok" || die "cannot write $RUN/preflight.ok"
    echo "preflight passed. Run folder: $RUN"
}

run_profile_command() {
    local cmd="$1" arg="$2"
    bash -c "$cmd \"\$1\"" eqa "$arg"
}

case "$sub" in
    preflight) [ $# -eq 0 ] || usage; preflight ;;
    run-dir) [ $# -eq 0 ] || usage; printf '%s\n' "$RUN" ;;
    brief)
        [ $# -eq 0 ] || usage
        require_profile
        [ -f "$STORE/brief.md" ] || die "no brief at $STORE/brief.md; a person writes it before the run"
        cat "$STORE/brief.md"
        printf "\n## Test accounts\n"
        jq -r ".accounts // [] | .[] | \"- \\(.login) (\\(.role // \"no role given\"))\"" "$PROFILE"
        printf "\n## Stubbed integrations\n"
        jq -r ".stubbed // [] | .[] | \"- \\(.integration): \\(.how // \"\") (confirmed by \\(.confirm // \"nothing\"))\"" "$PROFILE"
        printf "\n## Repo hazards\n"
        bash "$SC" profile 2>/dev/null | sed -n "/^Hazards/,/^[A-Z][a-z]*:/p" | sed "\$d"
        ;;
    seed)
        [ $# -eq 1 ] || usage
        require_profile; require_preflight
        cmd="$(jq -r '.seed // empty' "$PROFILE")"
        [ -n "$cmd" ] || die "the profile declares no seed command"
        printf '%s seed %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1" >> "$RUN/seed.log"
        run_profile_command "$cmd" "$1"
        ;;
    query)
        [ $# -eq 1 ] || usage
        require_profile; require_preflight
        cmd="$(jq -r --arg n "$1" '(.queries // {})[$n] // empty' "$PROFILE")"
        [ -n "$cmd" ] || die "the profile declares no query named $1"
        bash -c "$cmd"
        ;;
    *) usage ;;
esac
