#!/usr/bin/env bash
# test-state-backend.sh — runs the real init-pipeline/scripts/sidecar.sh
# `backend` and `stamp` verbs against scratch repos (#407, #521).
#
# THE DRIFT CLASS. `backend <artifact>` is the one routing rule every skill
# asks before it writes pack state, and docs/state-backend.md is where that
# rule is written down. A rule stated in a doc and implemented in a script
# drifts the moment one is edited without the other, and the failure is
# silent in the worst direction: a guest repo routed to `github` gets pack
# text written into a client's PR body, and an owned repo routed to `sidecar`
# loses a stamp nobody reads. So the truth table below is RUN, across
# owned/guest × forge kinds × no sidecar, not restated.
#
# THE STAMP CONTRACT. `stamp write` is the sidecar twin of /pre-merge Phase 4's
# PR-body marker, and /closeout Step 2 compares it with the branch head by
# string equality. So `stamp read` must return exactly the 40-hex SHA written,
# nothing for another branch, and nothing (exit 0) for a stamp it cannot
# trust; a short or malformed value would compare unequal forever, which is a
# gate that cries wolf. Branch names are not safe filenames (`feat/x`,
# unicode), so the file is named by a reversible slug and the reader matches
# on the JSON `branch` field.
#
# THE FOOTPRINT. Every verb must leave the project's `git status --porcelain`
# empty: a stamp is state about the project, never state in it.
#
# Fixtures are built after unsetting the inherited git environment, with a
# private global config, so a hook's GIT_DIR or the runner's identity cannot
# leak in (scratch-git-repos-inherit-the-hook-git-dir-2026-09-17.md).

set -u
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
repo_root="$(cd "$(dirname "$0")/.." && pwd -P)"
SC="$repo_root/init-pipeline/scripts/sidecar.sh"
DOC="$repo_root/docs/state-backend.md"
[ -f "$SC" ] || { printf 'FATAL %s is missing\n' "$SC"; exit 1; }
[ -f "$DOC" ] || { printf 'FATAL %s is missing\n' "$DOC"; exit 1; }

tmp="$(mktemp -d)"
tmp="$(cd "$tmp" && pwd -P)"
# chmod first: an arm that dies mid-way leaves a mode-000 fixture rm cannot enter.
trap 'chmod -R u+rwx "$tmp" 2>/dev/null; rm -rf "$tmp"' EXIT

export GIT_CONFIG_NOSYSTEM=1
export GIT_CONFIG_GLOBAL="$tmp/gitconfig"
git config --file "$GIT_CONFIG_GLOBAL" user.name "Backend Tester"
git config --file "$GIT_CONFIG_GLOBAL" user.email "tester@example.com"
git config --file "$GIT_CONFIG_GLOBAL" init.defaultBranch main
export SKILL_KIT_SIDECAR_ROOT="$tmp/sidecars"
export SKILL_KIT_RESEARCH_ARCHIVE="$tmp/archive"

pass=0
fail=0
skip=0
ok()  { printf '  ok   %s\n' "$1"; pass=$((pass + 1)); }
# An arm that did not run is a skip, never a pass (#548): a pass count that
# includes it reports coverage the run did not have.
skipped() { printf '  SKIP %s\n' "$1"; skip=$((skip + 1)); }
bad() { printf '  FAIL %s\n' "$1"; printf '       %s\n' "$2"; fail=$((fail + 1)); }
section() { printf '\n=== %s ===\n' "$1"; }
check() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1" "expected [$2], got [$3]"; fi; }

# runo <dir> <args...> — run sidecar.sh from <dir>; stdout in $out, exit in $rc,
# stderr in $err.
runo() {
    local d="$1"; shift
    out="$(cd "$d" && bash "$SC" "$@" 2>"$tmp/stderr")"; rc=$?
    err="$(cat "$tmp/stderr")"
}

n=0
# mkproj <remote-url|none> — a scratch project with its own root commit, in $P.
# Sets a global rather than printing, so the counter survives: a $(mkproj)
# subshell would hand every caller the same path.
mkproj() {
    n=$((n + 1))
    P="$tmp/proj$n"
    git init -q "$P"
    git -C "$P" commit -q --allow-empty -m "root $P"
    [ "$1" = none ] || git -C "$P" remote add origin "$1"
}

# clean <label> <project> — the project tree and index are untouched.
clean() { check "$1" "" "$(git -C "$2" status --porcelain)"; }

# -----------------------------------------------------------------------------
section "backend: no sidecar resolves"

mkproj https://github.com/acme/widgets.git
for a in prds slices stamp; do
    runo "$P" backend "$a"
    check "no sidecar: backend $a prints github" github "$out"
    check "no sidecar: backend $a exits 0" 0 "$rc"
done
check "no sidecar: the SIDECAR MISS line is not echoed (a miss is the github answer, not an error)" "" "$err"
clean "no sidecar: backend leaves the project clean" "$P"

runo "$tmp" backend stamp
check "outside a git repository, backend exits nonzero rather than guessing" 1 "$rc"
runo "$P" backend milestones
check "an unknown artifact is a usage error" 2 "$rc"
runo "$P" backend
check "a missing artifact is a usage error" 2 "$rc"

# -----------------------------------------------------------------------------
section "backend: jq absent is a refusal, never the github default"

# A guest sidecar on a github remote answers `sidecar` (the control). With a
# PATH that holds every real binary except jq, the same repo must be refused:
# without jq no sidecar matches, and the miss would otherwise read as `github`.
nojq="$tmp/nojq-bin"; mkdir -p "$nojq"
for d in /opt/homebrew/bin /usr/bin /bin; do
    [ -d "$d" ] || continue
    for f in "$d"/*; do
        b="${f##*/}"; [ "$b" = jq ] && continue
        [ -e "$nojq/$b" ] || ln -s "$f" "$nojq/$b"
    done
done
mkproj https://github.com/acme/nojq.git
runo "$P" init --name nojq --mode guest --write sidecar --in-tree-path none --no-migrate-archive
[ "$rc" -eq 0 ] || bad "init guest for the no-jq arm" "$err"
for a in prds slices stamp; do
    runo "$P" backend "$a"
    check "jq present (control): guest backend $a → sidecar" sidecar "$out"
    saved_path="$PATH"
    PATH="$nojq" runo "$P" backend "$a"
    PATH="$saved_path"
    check "jq absent: backend $a exits 1" 1 "$rc"
    check "jq absent: backend $a prints nothing on stdout (not github)" "" "$out"
    case "$err" in *jq*) ok "jq absent: backend $a names jq on stderr" ;; *) bad "jq absent: backend $a names jq on stderr" "got [$err]" ;; esac
done
if PATH="$nojq" command -v jq >/dev/null 2>&1; then bad "the jq-less PATH really has no jq" "jq found"; else ok "the jq-less PATH really has no jq"; fi
clean "jq absent: backend leaves the project clean" "$P"

# -----------------------------------------------------------------------------
section "backend: an unreadable sidecar.json is a refusal, never the github default"

# jq is present but cannot read the sidecar: a corrupt file, or a jq that errors.
# Either must not read as "no sidecar", whose answer is `github`.
mkproj https://github.com/acme/corrupt.git
runo "$P" init --name corrupt --mode guest --write sidecar --in-tree-path none --no-migrate-archive
[ "$rc" -eq 0 ] || bad "init guest for the unreadable-sidecar arms" "$err"
badjq="$tmp/badjq-bin"; mkdir -p "$badjq"
for d in /opt/homebrew/bin /usr/bin /bin; do
    [ -d "$d" ] || continue
    for f in "$d"/*; do
        b="${f##*/}"; [ "$b" = jq ] && continue
        [ -e "$badjq/$b" ] || ln -s "$f" "$badjq/$b"
    done
done
printf '#!/bin/sh\nexit 3\n' > "$badjq/jq"; chmod +x "$badjq/jq"
cp "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json" "$tmp/corrupt-good.json"
for a in prds slices stamp; do
    runo "$P" backend "$a"
    check "well-formed sidecar (control): guest backend $a → sidecar" sidecar "$out"
    saved_path="$PATH"
    PATH="$badjq" runo "$P" backend "$a"
    PATH="$saved_path"
    check "jq exits 3: backend $a exits nonzero" 1 "$rc"
    check "jq exits 3: backend $a prints nothing on stdout (not github)" "" "$out"
    printf '{"keys": [' > "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json"
    runo "$P" backend "$a"
    cp "$tmp/corrupt-good.json" "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json"
    check "corrupt sidecar.json: backend $a exits nonzero" 1 "$rc"
    check "corrupt sidecar.json: backend $a prints nothing on stdout (not github)" "" "$out"
    case "$err" in *sidecar.json*) ok "corrupt sidecar.json: backend $a names the file on stderr" ;; *) bad "corrupt sidecar.json: backend $a names the file on stderr" "got [$err]" ;; esac
done
runo "$P" resolve
check "corrupt sidecar.json restored: resolve succeeds again" 0 "$rc"

# A file jq cannot open (mode 000, or owned by another user) must be refused
# like a corrupt one. `owners_of` guards with `[ -f ]`, so the file reaches jq,
# which fails; a guard of `[ -r ]` would skip it as "not found", and the miss
# would answer `github` (#530: a /fix-findings breaker made exactly that edit
# and both suites stayed green). uid 0 reads mode-000 files, so root skips.
if [ "$(id -u)" -eq 0 ]; then
    skipped "unreadable sidecar.json: root reads mode-000 files, so the arm cannot run"
else
    chmod 000 "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json"
    for a in prds slices stamp; do
        runo "$P" backend "$a"
        check "unreadable sidecar.json: backend $a exits 1" 1 "$rc"
        check "unreadable sidecar.json: backend $a prints nothing on stdout (not github)" "" "$out"
        case "$err" in *corrupt/sidecar.json*) ok "unreadable sidecar.json: backend $a names the file on stderr" ;; *) bad "unreadable sidecar.json: backend $a names the file on stderr" "got [$err]" ;; esac
    done
    chmod 644 "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json"
    runo "$P" backend stamp
    check "unreadable sidecar.json restored: backend stamp answers sidecar again" sidecar "$out"
fi

# Files jq parses without a syntax error but cannot answer a key lookup from:
# an empty file holds no JSON value at all, a "keys" that is a number cannot be
# searched, a "keys" that is a string would be searched as a substring by
# `index` (claiming any key it contains, and reading as a clean miss for one it
# does not), `false` would pass `// []` as an empty list, and a file holding
# two values has no one answer (`jq -e` exits on
# the last value it reads, so with the key's value first the file read as a
# clean miss). Each could be this repo's sidecar, so each is refused like a
# corrupt file rather than read as "no key here", which would answer github.
# Both value orders run, so a check that only looks at the first value, or
# only the last, fails one of them. A lookup that reads the file once for
# every key must keep them all.
for shape in empty keys-not-array keys-is-string-holding-key keys-is-string-without-key keys-is-false key-value-first key-value-last; do
    case "$shape" in
        empty) : > "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json" ;;
        keys-not-array) printf '{"schema": 2, "keys": 7}\n' > "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json" ;;
        keys-is-string-holding-key) printf '{"schema": 2, "keys": "remote:github.com/acme/corrupt and more"}\n' > "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json" ;;
        keys-is-string-without-key) printf '{"schema": 2, "keys": "something-else"}\n' > "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json" ;;
        keys-is-false) printf '{"schema": 2, "keys": false}\n' > "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json" ;;
        key-value-first) { cat "$tmp/corrupt-good.json"; echo '{}'; } > "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json" ;;
        key-value-last) { echo '{}'; cat "$tmp/corrupt-good.json"; } > "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json" ;;
    esac
    runo "$P" backend stamp
    check "$shape sidecar.json: backend stamp exits 1" 1 "$rc"
    check "$shape sidecar.json: backend stamp prints nothing on stdout (not github)" "" "$out"
    case "$err" in *"cannot read $SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json (jq exited"*) ok "$shape sidecar.json: backend stamp names the file on stderr" ;; *) bad "$shape sidecar.json: backend stamp names the file on stderr" "got [$err]" ;; esac
    cp "$tmp/corrupt-good.json" "$SKILL_KIT_SIDECAR_ROOT/corrupt/sidecar.json"
done

# One JSON value split across two files: jq reads files named on its command
# line as a single stream, so a lookup that hands it every sidecar.json at once
# counts the value once, under the second file's name, and answers from files
# neither of which parses. Each file must be parsed on its own, so both are
# refused like any corrupt file.
split_root="$tmp/split-sidecars"
mkdir -p "$split_root/a" "$split_root/b"
printf '{"keys":[]} {"keys":["remote:github.com/acme/div"]' > "$split_root/a/sidecar.json"
printf '}' > "$split_root/b/sidecar.json"
mkproj https://github.com/acme/div.git
SKILL_KIT_SIDECAR_ROOT="$split_root" runo "$P" resolve
check "value split across two sidecar.json files: resolve exits 1" 1 "$rc"
check "value split across two sidecar.json files: resolve prints nothing on stdout" "" "$out"
case "$err" in *"cannot read $split_root/a/sidecar.json (jq exited"*"cannot read $split_root/b/sidecar.json (jq exited"*) ok "value split across two sidecar.json files: resolve names both files on stderr" ;; *) bad "value split across two sidecar.json files: resolve names both files on stderr" "got [$err]" ;; esac

# -----------------------------------------------------------------------------
section "backend: a corrupt sidecar refuses only the keys no readable sidecar claims"

# #530's scope decision. A corrupt sidecar.json cannot be ruled out as a key's
# owner without parsing it, so a repo that no readable sidecar claims is still
# refused: it might be the corrupt one's, and `github` there could be a guest's
# PR. A key a readable sidecar does claim resolves to it, and the corrupt file
# is named on stderr; before #530 one corrupt file refused every repo. The
# narrowing is per key, in resolution order (#543, below).
# Own root, so the stray cannot leak into the sections below.
scope_root="$tmp/scope-sidecars"
mkproj https://github.com/acme/claimed.git
claimed="$P"
SKILL_KIT_SIDECAR_ROOT="$scope_root" runo "$claimed" init --name claimed --mode guest --write sidecar --in-tree-path none --no-migrate-archive
[ "$rc" -eq 0 ] || bad "init guest for the scope arms" "$err"
mkproj https://github.com/acme/unclaimed.git
unclaimed="$P"
mkdir -p "$scope_root/stray"
printf '{"keys": [' > "$scope_root/stray/sidecar.json"
SKILL_KIT_SIDECAR_ROOT="$scope_root" runo "$claimed" backend stamp
check "claimed repo beside a corrupt sidecar: backend stamp answers sidecar" sidecar "$out"
check "claimed repo beside a corrupt sidecar: backend stamp exits 0" 0 "$rc"
case "$err" in *stray/sidecar.json*) ok "claimed repo beside a corrupt sidecar: the corrupt file is named on stderr" ;; *) bad "claimed repo beside a corrupt sidecar: the corrupt file is named on stderr" "got [$err]" ;; esac
SKILL_KIT_SIDECAR_ROOT="$scope_root" runo "$claimed" resolve
check "claimed repo beside a corrupt sidecar: resolve prints its own sidecar" "$scope_root/claimed" "$out"
# A new remote is an alias resolve would add; the corrupt file might claim it,
# so it is skipped, not refused, and the resolve keeps its hit.
git -C "$claimed" remote add mirror https://github.com/acme/claimed-mirror.git
SKILL_KIT_SIDECAR_ROOT="$scope_root" runo "$claimed" resolve
check "new alias beside a corrupt sidecar: resolve still exits 0" 0 "$rc"
check "new alias beside a corrupt sidecar: the alias is not added" "" \
    "$(jq -r '.keys[] | select(. == "remote:github.com/acme/claimed-mirror")' "$scope_root/claimed/sidecar.json")"
SKILL_KIT_SIDECAR_ROOT="$scope_root" runo "$unclaimed" backend stamp
check "unclaimed repo beside a corrupt sidecar: backend stamp exits 1" 1 "$rc"
check "unclaimed repo beside a corrupt sidecar: backend stamp prints nothing (not github)" "" "$out"
case "$err" in *stray/sidecar.json*) ok "unclaimed repo beside a corrupt sidecar: the corrupt file is named on stderr" ;; *) bad "unclaimed repo beside a corrupt sidecar: the corrupt file is named on stderr" "got [$err]" ;; esac
SKILL_KIT_SIDECAR_ROOT="$scope_root" runo "$unclaimed" init --name unclaimed --mode owned --write sidecar --in-tree-path none --no-migrate-archive
check "unclaimed repo beside a corrupt sidecar: init refuses rather than risk a second owner" 1 "$rc"
# #543: the narrowing is per key, in resolution order (root:, then remotes,
# then path:), and a key no readable sidecar claims is refused before a later
# key is tried. A sidecar that lacks the root: key (one made in a shallow
# clone, or before the first commit) claims this repo only by its remote, so
# beside a corrupt stray the repo is refused, not resolved: the stray might own
# root:.
order_root="$tmp/order-sidecars"
mkproj https://github.com/acme/laterkey.git
laterkey="$P"
SKILL_KIT_SIDECAR_ROOT="$order_root" runo "$laterkey" init --name later --mode guest --write sidecar --in-tree-path none --no-migrate-archive
[ "$rc" -eq 0 ] || bad "init guest for the key-order arm" "$err"
jq '.keys |= map(select(startswith("root:") | not))' "$order_root/later/sidecar.json" > "$tmp/later.json" && mv "$tmp/later.json" "$order_root/later/sidecar.json"
check "key-order fixture: the sidecar claims the remote but not the root key" "0 1" \
    "$(jq '[.keys[] | select(startswith("root:"))] | length' "$order_root/later/sidecar.json") $(jq '[.keys[] | select(. == "remote:github.com/acme/laterkey")] | length' "$order_root/later/sidecar.json")"
mkdir -p "$order_root/stray"
printf '{"keys": [' > "$order_root/stray/sidecar.json"
SKILL_KIT_SIDECAR_ROOT="$order_root" runo "$laterkey" backend stamp
check "claimed only by a later key beside a corrupt sidecar: backend stamp exits 1" 1 "$rc"
check "claimed only by a later key beside a corrupt sidecar: backend stamp prints nothing (not github)" "" "$out"
case "$err" in *order-sidecars/stray/sidecar.json*) ok "claimed only by a later key beside a corrupt sidecar: the corrupt file is named on stderr" ;; *) bad "claimed only by a later key beside a corrupt sidecar: the corrupt file is named on stderr" "got [$err]" ;; esac
rm -r "$order_root/stray"
SKILL_KIT_SIDECAR_ROOT="$order_root" runo "$laterkey" backend stamp
check "stray removed: the later key resolves the repo again" "0:sidecar" "$rc:$out"
clean "key-order arm leaves the project clean" "$laterkey"
clean "scope arms leave the claimed project clean" "$claimed"
clean "scope arms leave the unclaimed project clean" "$unclaimed"

# -----------------------------------------------------------------------------
section "backend: a sidecar directory the scan cannot enter is a refusal, never the github default"

# #542. The scan used to glob "$SIDECAR_ROOT"/*/sidecar.json, and a glob never
# matches a path under a directory it cannot search: a guest sidecar at mode
# 000, or 444 (readable, not searchable), vanished from the scan, the lookup
# read as SIDECAR MISS, and backend answered github on the guest repo. Same
# precedence as #530: refused only when no readable sidecar claims the key.
# uid 0 searches mode-000 directories, so root skips.
if [ "$(id -u)" -eq 0 ]; then
    skipped "unenterable sidecar directory: root searches mode-000 directories, so the arms cannot run"
else
    dir_root="$tmp/dir-sidecars"
    mkproj https://github.com/acme/dirguest.git
    dirguest="$P"
    SKILL_KIT_SIDECAR_ROOT="$dir_root" runo "$dirguest" init --name g --mode guest --write sidecar --in-tree-path none --no-migrate-archive
    [ "$rc" -eq 0 ] || bad "init guest for the unenterable-directory arms" "$err"
    for m in 000 444; do
        chmod "$m" "$dir_root/g"
        for a in prds slices stamp; do
            SKILL_KIT_SIDECAR_ROOT="$dir_root" runo "$dirguest" backend "$a"
            check "sidecar dir at mode $m: backend $a exits 1" 1 "$rc"
            check "sidecar dir at mode $m: backend $a prints nothing on stdout (not github)" "" "$out"
            case "$err" in *"$dir_root/g"*) ok "sidecar dir at mode $m: backend $a names the directory on stderr" ;; *) bad "sidecar dir at mode $m: backend $a names the directory on stderr" "got [$err]" ;; esac
        done
        chmod 755 "$dir_root/g"
    done
    SKILL_KIT_SIDECAR_ROOT="$dir_root" runo "$dirguest" backend stamp
    check "sidecar dir restored: backend stamp answers sidecar again" sidecar "$out"

    # A readable claimant still resolves beside a stray it cannot enter.
    mkproj https://github.com/acme/dirclaimed.git
    dirclaimed="$P"
    SKILL_KIT_SIDECAR_ROOT="$dir_root" runo "$dirclaimed" init --name claimed --mode guest --write sidecar --in-tree-path none --no-migrate-archive
    [ "$rc" -eq 0 ] || bad "init the readable claimant" "$err"
    # #556: at 444 as well as 000, so the precedence is not pinned beside one
    # mode only.
    for m in 000 444; do
        chmod "$m" "$dir_root/g"
        SKILL_KIT_SIDECAR_ROOT="$dir_root" runo "$dirclaimed" backend stamp
        check "claimed repo beside a sidecar dir at mode $m: backend stamp answers sidecar" sidecar "$out"
        case "$err" in *"$dir_root/g"*) ok "claimed repo beside a sidecar dir at mode $m: the directory is named on stderr" ;; *) bad "claimed repo beside a sidecar dir at mode $m: the directory is named on stderr" "got [$err]" ;; esac
        chmod 755 "$dir_root/g"
    done
    clean "unenterable-directory arms leave the guest project clean" "$dirguest"
    clean "unenterable-directory arms leave the claimed project clean" "$dirclaimed"

    # The root itself. At mode 000 the */ glob returns its own pattern, and at
    # 111 (searchable, not listable) it cannot list a single entry; either way
    # the scan used to find nothing and read as a miss. At 444 (listable, not
    # searchable) the -x term alone refuses it (#556). A root that does not
    # exist is still the honest miss, whose answer is github.
    for m in 000 111 444; do
        chmod "$m" "$dir_root"
        for a in prds slices stamp; do
            SKILL_KIT_SIDECAR_ROOT="$dir_root" runo "$dirguest" backend "$a"
            check "sidecar root at mode $m: backend $a exits 1" 1 "$rc"
            check "sidecar root at mode $m: backend $a prints nothing on stdout (not github)" "" "$out"
            case "$err" in *"$dir_root"*) ok "sidecar root at mode $m: backend $a names the root on stderr" ;; *) bad "sidecar root at mode $m: backend $a names the root on stderr" "got [$err]" ;; esac
        done
        chmod 755 "$dir_root"
    done
    SKILL_KIT_SIDECAR_ROOT="$dir_root" runo "$dirguest" backend stamp
    check "sidecar root restored: backend stamp answers sidecar again" sidecar "$out"
    SKILL_KIT_SIDECAR_ROOT="$tmp/no-such-root" runo "$dirguest" backend stamp
    check "absent sidecar root: backend stamp is still the github miss" "0:github" "$rc:$out"
fi

# #556: the root guard's -d term. An executable regular file at the root path
# passes -e, -r, and -x, and its */ glob matches nothing, so without -d it read
# as a miss and answered github. No chmod of a directory, so this runs under
# root too.
file_root="$tmp/file-root"
mkproj https://github.com/acme/fileroot.git
fileproj="$P"
touch "$file_root"
chmod 755 "$file_root"
for a in prds slices stamp; do
    SKILL_KIT_SIDECAR_ROOT="$file_root" runo "$fileproj" backend "$a"
    check "sidecar root is an executable regular file: backend $a exits 1" 1 "$rc"
    check "sidecar root is an executable regular file: backend $a prints nothing on stdout (not github)" "" "$out"
    case "$err" in *"$file_root"*) ok "sidecar root is an executable regular file: backend $a names the root on stderr" ;; *) bad "sidecar root is an executable regular file: backend $a names the root on stderr" "got [$err]" ;; esac
done

# A sidecar.json symlink whose target is gone fails `[ -f ]`, so the scan used
# to skip it as "no sidecar here". It is the same class as an unreadable file:
# present, and unparseable. No chmod, so this arm runs under root too.
link_root="$tmp/link-sidecars"
mkproj https://github.com/acme/linkguest.git
linkguest="$P"
SKILL_KIT_SIDECAR_ROOT="$link_root" runo "$linkguest" init --name g --mode guest --write sidecar --in-tree-path none --no-migrate-archive
[ "$rc" -eq 0 ] || bad "init guest for the dangling-symlink arms" "$err"
# A readable claimant beside it, made first: init refuses beside an unreadable
# sidecar rather than risk a second owner.
mkproj https://github.com/acme/linkclaimed.git
linkclaimed="$P"
SKILL_KIT_SIDECAR_ROOT="$link_root" runo "$linkclaimed" init --name claimed --mode guest --write sidecar --in-tree-path none --no-migrate-archive
[ "$rc" -eq 0 ] || bad "init the readable claimant beside the dangling symlink" "$err"
mv "$link_root/g/sidecar.json" "$tmp/link-good.json"
ln -s "$tmp/link-gone.json" "$link_root/g/sidecar.json"
for a in prds slices stamp; do
    SKILL_KIT_SIDECAR_ROOT="$link_root" runo "$linkguest" backend "$a"
    check "dangling sidecar.json symlink: backend $a exits 1" 1 "$rc"
    check "dangling sidecar.json symlink: backend $a prints nothing on stdout (not github)" "" "$out"
    case "$err" in *"$link_root/g/sidecar.json"*) ok "dangling sidecar.json symlink: backend $a names the file on stderr" ;; *) bad "dangling sidecar.json symlink: backend $a names the file on stderr" "got [$err]" ;; esac
done
# #556: a readable claimant still resolves beside the dangling link.
SKILL_KIT_SIDECAR_ROOT="$link_root" runo "$linkclaimed" backend stamp
check "claimed repo beside a dangling sidecar.json symlink: backend stamp answers sidecar" "0:sidecar" "$rc:$out"
case "$err" in *"$link_root/g/sidecar.json"*) ok "claimed repo beside a dangling sidecar.json symlink: the link is named on stderr" ;; *) bad "claimed repo beside a dangling sidecar.json symlink: the link is named on stderr" "got [$err]" ;; esac
clean "dangling-symlink arms leave the claimed project clean" "$linkclaimed"
rm "$link_root/g/sidecar.json"
mv "$tmp/link-good.json" "$link_root/g/sidecar.json"
SKILL_KIT_SIDECAR_ROOT="$link_root" runo "$linkguest" backend stamp
check "dangling symlink replaced: backend stamp answers sidecar again" sidecar "$out"

# #555: the same class one level up. A sidecar directory that is a symlink to
# nothing never matched the */ glob, and a root that is a symlink to nothing
# failed [ -e ], so each read as a miss and answered github on a guest repo.
# Both are present and unreadable, so both are refused; a live symlink at
# either level still resolves, so the fix cannot refuse a valid repo. No
# chmod, so these arms run under root too.
dl_root="$tmp/dl-sidecars"
mkproj https://github.com/acme/dlguest.git
dlguest="$P"
SKILL_KIT_SIDECAR_ROOT="$dl_root" runo "$dlguest" init --name g --mode guest --write sidecar --in-tree-path none --no-migrate-archive
[ "$rc" -eq 0 ] || bad "init guest for the dangling-directory arms" "$err"
mkproj https://github.com/acme/dlclaimed.git
dlclaimed="$P"
SKILL_KIT_SIDECAR_ROOT="$dl_root" runo "$dlclaimed" init --name claimed --mode guest --write sidecar --in-tree-path none --no-migrate-archive
[ "$rc" -eq 0 ] || bad "init the readable claimant for the dangling-directory arms" "$err"
mv "$dl_root/g" "$tmp/dl-g-real"
ln -s "$tmp/dl-g-real" "$dl_root/g"
SKILL_KIT_SIDECAR_ROOT="$dl_root" runo "$dlguest" backend stamp
check "sidecar dir is a live symlink: backend stamp answers sidecar" "0:sidecar" "$rc:$out"
rm "$dl_root/g"
ln -s "$tmp/dl-g-gone" "$dl_root/g"
for a in prds slices stamp; do
    SKILL_KIT_SIDECAR_ROOT="$dl_root" runo "$dlguest" backend "$a"
    check "dangling sidecar dir symlink: backend $a exits 1" 1 "$rc"
    check "dangling sidecar dir symlink: backend $a prints nothing on stdout (not github)" "" "$out"
    case "$err" in *"$dl_root/g"*) ok "dangling sidecar dir symlink: backend $a names the link on stderr" ;; *) bad "dangling sidecar dir symlink: backend $a names the link on stderr" "got [$err]" ;; esac
done
SKILL_KIT_SIDECAR_ROOT="$dl_root" runo "$dlguest" resolve
case "$rc:$err" in 1:*"SIDECAR MISS"*|0:*) bad "dangling sidecar dir symlink: resolve refuses rather than reporting a SIDECAR MISS" "got [$rc] [$err]" ;; *) ok "dangling sidecar dir symlink: resolve refuses rather than reporting a SIDECAR MISS" ;; esac
SKILL_KIT_SIDECAR_ROOT="$dl_root" runo "$dlclaimed" backend stamp
check "claimed repo beside a dangling sidecar dir symlink: backend stamp answers sidecar" "0:sidecar" "$rc:$out"
case "$err" in *"$dl_root/g"*) ok "claimed repo beside a dangling sidecar dir symlink: the link is named on stderr" ;; *) bad "claimed repo beside a dangling sidecar dir symlink: the link is named on stderr" "got [$err]" ;; esac
rm "$dl_root/g"
mv "$tmp/dl-g-real" "$dl_root/g"
SKILL_KIT_SIDECAR_ROOT="$dl_root" runo "$dlguest" backend stamp
check "dangling sidecar dir link replaced: backend stamp answers sidecar again" "0:sidecar" "$rc:$out"

ln -s "$dl_root" "$tmp/dl-root-link"
SKILL_KIT_SIDECAR_ROOT="$tmp/dl-root-link" runo "$dlguest" backend stamp
check "sidecar root is a live symlink: backend stamp answers sidecar" "0:sidecar" "$rc:$out"
ln -s "$tmp/dl-root-gone" "$tmp/dl-root-dangling"
for a in prds slices stamp; do
    SKILL_KIT_SIDECAR_ROOT="$tmp/dl-root-dangling" runo "$dlguest" backend "$a"
    check "dangling sidecar root symlink: backend $a exits 1" 1 "$rc"
    check "dangling sidecar root symlink: backend $a prints nothing on stdout (not github)" "" "$out"
    case "$err" in *"$tmp/dl-root-dangling"*) ok "dangling sidecar root symlink: backend $a names the root on stderr" ;; *) bad "dangling sidecar root symlink: backend $a names the root on stderr" "got [$err]" ;; esac
done
clean "dangling-link arms leave the guest project clean" "$dlguest"
clean "dangling-link arms leave the claimed project clean" "$dlclaimed"

# -----------------------------------------------------------------------------
section "backend: every fenced call site handles the refusal"

# docs/state-backend.md § "A caller branches on all three outcomes" points here
# for the shapes a fenced block that asks `backend` may take: a `case` on the
# answer, or an assignment whose `||` catches the nonzero exit by emptying a
# variable (`|| VAR=`) or leaving (`|| { ...; exit N; }`). `|| true` and `|| :`
# are refused: the next `if` reads the failure as github. An
# `if [ "$(backend)" = sidecar ]` reads a refusal as github (#530). This reads
# every line of every tracked SKILL.md that runs `bash "$SC" backend`, skipping
# prose (a line holding a backtick), so a new call site is checked the day it
# lands (#544). It pins the shape, not what each `*)` arm does.
# shellcheck disable=SC2016  # $SC and $( are literal text in the pattern
call_re='^[[:space:]]*(case "\$\(bash "\$SC" backend [a-z]+\)" in|[A-Za-z_]+="\$\(bash "\$SC" backend [a-z]+\)" \|\| ([A-Za-z_]+=|\{ .*exit [0-9]+; \}))$'
sites=0 offenders=""
# shellcheck disable=SC2016  # the grep pattern's $SC is literal text
while IFS= read -r hit; do
    [ -n "$hit" ] || continue
    sites=$((sites + 1))
    line="${hit#*:*:}"
    grep -Eq "$call_re" <<<"$line" || offenders="${offenders:+$offenders; }${hit%"$line"}$line"
done <<EOF_SITES
$(cd "$repo_root" && git ls-files '*/SKILL.md' | xargs grep -n 'bash "\$SC" backend ' | grep -v '`')
EOF_SITES
check "fenced backend call sites found (zero would mean the scan matched nothing)" yes "$([ "$sites" -gt 0 ] && echo yes || echo no)"
check "every fenced backend call site is a case on the answer or an assignment with ||" "" "$offenders"

# -----------------------------------------------------------------------------
section "backend: truth table across mode × forge kind"

# expect <mode> <remote> <prds> <slices> <stamp>
expect() {
    local mode="$1" remote="$2" label
    local p; mkproj "$remote"; p="$P"
    runo "$p" init --name "t$n" --mode "$mode" --write sidecar --in-tree-path none --no-migrate-archive
    [ "$rc" -eq 0 ] || { bad "init $mode $remote" "$err"; return; }
    label="$mode on $( [ "$remote" = none ] && echo 'no remote' || echo "$remote")"
    runo "$p" backend prds;   check "$label: prds → $3"   "$3" "$out"
    runo "$p" backend slices; check "$label: slices → $4" "$4" "$out"
    runo "$p" backend stamp;  check "$label: stamp → $5"  "$5" "$out"
    clean "$label: backend leaves the project clean" "$p"
}
expect owned https://github.com/acme/a.git      github  github  github
expect guest https://github.com/acme/b.git      sidecar sidecar sidecar
expect owned none                               sidecar sidecar sidecar
expect guest none                               sidecar sidecar sidecar
# forge.write is derived from mode alone, so an owned GitLab or Bitbucket repo
# carries the full write list; `github` must still not be the answer there,
# because the consumers of `github` run `gh`.
expect owned https://gitlab.com/acme/c.git      sidecar sidecar sidecar
expect guest https://gitlab.com/acme/d.git      sidecar sidecar sidecar
expect owned https://bitbucket.org/acme/e.git   sidecar sidecar sidecar

# The two write lists route independently: an owned GitHub repo whose
# forge.write lost `prs` keeps its issues on GitHub and its stamp in the sidecar.
mkproj https://github.com/acme/split.git
runo "$P" init --name split --mode owned --write sidecar --in-tree-path none --no-migrate-archive
S="$out"
jq '.forge.write = ["issues"]' "$S/sidecar.json" > "$tmp/j" && mv "$tmp/j" "$S/sidecar.json"
runo "$P" backend prds;  check "forge.write [issues]: prds → github" github "$out"
runo "$P" backend stamp; check "forge.write [issues]: stamp → sidecar" sidecar "$out"
jq '.forge.write = ["prs"]' "$S/sidecar.json" > "$tmp/j" && mv "$tmp/j" "$S/sidecar.json"
runo "$P" backend slices; check "forge.write [prs]: slices → sidecar" sidecar "$out"
runo "$P" backend stamp;  check "forge.write [prs]: stamp → github" github "$out"
jq '.forge.write = "prs"' "$S/sidecar.json" > "$tmp/j" && mv "$tmp/j" "$S/sidecar.json"
runo "$P" backend stamp
check "a forge.write that is not an array fails loudly rather than routing" 1 "$rc"

# -----------------------------------------------------------------------------
section "stamp: write, read, clear"

mkproj none
runo "$P" init --name stamps --mode guest --write sidecar --in-tree-path none --no-migrate-archive
S="$out"
sha_a="0123456789abcdef0123456789abcdef01234567"
sha_b="fedcba9876543210fedcba9876543210fedcba98"

runo "$P" stamp read feature
check "no stamp yet: read prints nothing" "" "$out"
check "no stamp yet: read exits 0" 0 "$rc"

runo "$P" stamp write feature "$sha_a" --base-ref origin/main
check "write exits 0" 0 "$rc"
clean "write leaves the project clean" "$P"
check "write commits the stamp in the sidecar" "" "$(git -C "$S" status --porcelain)"
runo "$P" stamp read feature
check "read returns exactly the SHA written" "$sha_a" "$out"
check "the SHA read is a full 40-character OID" 40 "${#out}"
clean "read leaves the project clean" "$P"
runo "$P" stamp read other
check "read for a different branch prints nothing" "" "$out"
check "read for a different branch exits 0" 0 "$rc"

f="$(find "$S/reviews" -name '*.json' 2>/dev/null | head -1)"
check "the stamp file records the branch" feature "$(jq -r .branch "$f")"
check "the stamp file records schema 1" 1 "$(jq -r .schema "$f")"
check "the stamp file records the base ref" origin/main "$(jq -r .base_ref "$f")"
check "the stamp file records an ISO-8601 UTC time" 1 \
    "$(jq -r .at "$f" | grep -cE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$')"

runo "$P" stamp write feature "$sha_b"
runo "$P" stamp read feature
check "a re-stamp replaces the SHA rather than adding a second" "$sha_b" "$out"
check "one branch, one stamp file" 1 "$(find "$S/reviews" -name '*.json' | wc -l | tr -d ' ')"

for bad_sha in "${sha_a:0:7}" "${sha_a}f" "not-a-sha" "$(printf '%s' "$sha_a" | tr 'a-f' 'A-F')"; do
    runo "$P" stamp write feature "$bad_sha"
    check "write refuses a SHA that is not 40 lowercase hex: [$bad_sha]" 1 "$rc"
done
runo "$P" stamp read feature
check "a refused write leaves the previous stamp standing" "$sha_b" "$out"

runo "$P" stamp clear feature
check "clear exits 0" 0 "$rc"
runo "$P" stamp read feature
check "after clear, read prints nothing" "" "$out"
check "clear commits the removal" "" "$(git -C "$S" status --porcelain)"
clean "clear leaves the project clean" "$P"
runo "$P" stamp clear feature
check "clearing a branch with no stamp is a no-op that exits 0" 0 "$rc"

# A stamp whose JSON names another branch is not this branch's stamp, whatever
# its filename says; one that does not parse is no stamp at all.
runo "$P" stamp write feature "$sha_a"
f="$(find "$S/reviews" -name '*.json' | head -1)"
jq '.branch = "someone-else"' "$f" > "$tmp/j" && mv "$tmp/j" "$f"
runo "$P" stamp read feature
check "read matches on the JSON branch field, not the filename" "" "$out"
printf '{ not json' > "$f"
runo "$P" stamp read feature
check "a malformed stamp reads as no stamp" "" "$out"
check "a malformed stamp read still exits 0" 0 "$rc"
jq -n --arg b feature '{schema:1, branch:$b, reviewed_sha:"abc1234"}' > "$f"
runo "$P" stamp read feature
check "a stored short SHA is not returned" "" "$out"

runo "$P" stamp write "" "$sha_a"
check "write refuses an empty branch" 2 "$rc"

# -----------------------------------------------------------------------------
section "stamp: branch slugs"

for b in "feat/x" "feat-x" "Feat/X" "user/émile/ünïcode" "a%2Fb" "a/b/c" "dots.in.name"; do
    runo "$P" stamp write "$b" "$sha_a"
    [ "$rc" -eq 0 ] || { bad "write [$b]" "$err"; continue; }
    runo "$P" stamp read "$b"
    check "round trip for [$b]" "$sha_a" "$out"
done
# Distinct branches that a lossy slug would merge must stay distinct.
runo "$P" stamp write "feat/x" "$sha_b"
runo "$P" stamp read "feat-x"
check "feat/x and feat-x do not share a stamp" "$sha_a" "$out"
runo "$P" stamp read "a%2Fb"
check "a/b's encoding and a literal a%2Fb do not share a stamp" "$sha_a" "$out"
runo "$P" stamp read "Feat/X"
check "Feat/X and feat/x do not share a stamp on a case-insensitive filesystem" "$sha_a" "$out"
check "every slug is one path component of [a-z0-9._-] and %XX escapes" "" \
    "$(find "$S/reviews" -name '*.json' -exec basename {} \; | grep -vE '^([a-z0-9._-]|%[0-9A-F]{2})+\.json$' || true)"
clean "slug writes leave the project clean" "$P"

# The slug rule is the doc's, so its decoding must recover the branch: decode
# each filename by the rule and compare with the JSON body it names.
mismatch=""
for f in "$S"/reviews/*.json; do
    slug="$(basename "$f" .json)"
    decoded="$(printf '%b' "$(printf '%s' "$slug" | sed 's/%\([0-9A-F][0-9A-F]\)/\\x\1/g')")"
    body="$(jq -r .branch "$f" 2>/dev/null || true)"
    [ -z "$body" ] || [ "$body" = "someone-else" ] || [ "$decoded" = "$body" ] || mismatch="$mismatch $slug→$decoded≠$body"
done
check "every slug decodes back to the branch its JSON names" "" "$mismatch"

# -----------------------------------------------------------------------------
section "stamp: no sidecar"

mkproj none
runo "$P" stamp read feature
check "read with no sidecar exits nonzero (a caller asks backend first)" 1 "$rc"
runo "$P" stamp write feature "$sha_a"
check "write with no sidecar exits nonzero" 1 "$rc"
clean "a refused write leaves the project clean" "$P"

# -----------------------------------------------------------------------------
section "work: the id regex is the doc's"

# The regex is a single line in a fenced block of its own under "## Work
# items". It is extracted, never restated, so a doc edit and a script edit
# cannot disagree about what an id looks like.
ID_RE="$(awk '/^## Work items/{w=1} w && /^```$/{if (f) exit; f=1; next} w && f' "$DOC")"
check "the doc carries one id-regex line in a fenced block under ## Work items" 1 "$(printf '%s\n' "$ID_RE" | grep -c .)"
check "the script's WORK_ID_RE is the doc's regex" "WORK_ID_RE='$ID_RE'" "$(grep -E "^WORK_ID_RE=" "$SC")"
is_id() { grep -qxE "$ID_RE" <<<"$1"; }

# -----------------------------------------------------------------------------
section "work: create, view, edit, set, comment, close, list"

mkproj https://github.com/acme/guestwork.git
runo "$P" init --name work --mode guest --write sidecar --in-tree-path none --no-migrate-archive
S="$out"
W="$S/work"
printf '## Problem\n\nA contractor ships.\n\n## Acceptance Criteria\n\n- [ ] one\n- [ ] two\n' > "$tmp/prd.md"

runo "$P" work create --kind prd --milestone 'Sidecar: guest-mode Skill Kit' --body-file "$tmp/prd.md"
check "create exits 0" 0 "$rc"
prd="$out"
if is_id "$prd"; then ok "create prints an id matching the doc's regex [$prd]"; else bad "create prints an id matching the doc's regex" "got [$prd]"; fi
check "create commits exactly one file under work/" "work/$prd.md" "$(git -C "$S" show --name-only --format= HEAD)"
check "create leaves the sidecar clean" "" "$(git -C "$S" status --porcelain)"
clean "create leaves the project clean" "$P"

runo "$P" work view "$prd" --json
check "view --json: id" "$prd" "$(printf '%s' "$out" | jq -r .id)"
check "view --json: kind" prd "$(printf '%s' "$out" | jq -r .kind)"
check "view --json: state starts open" open "$(printf '%s' "$out" | jq -r .state)"
check "view --json: a prd's maturity defaults to prd" prd "$(printf '%s' "$out" | jq -r .maturity)"
check "view --json: milestone is a free string" "Sidecar: guest-mode Skill Kit" "$(printf '%s' "$out" | jq -r .milestone)"
check "view --json: body is the body file, trailing newline trimmed" "$(cat "$tmp/prd.md")" "$(printf '%s' "$out" | jq -r .body)"
check "view --json: comments starts empty" 0 "$(printf '%s' "$out" | jq '.comments | length')"
check "view --json: created is a date" 1 "$(printf '%s' "$out" | jq -r .created | grep -cE '^[0-9]{4}-[0-9]{2}-[0-9]{2}$')"
runo "$P" work view "$prd"
check "view prints the file as stored" "$(cat "$W/$prd.md")" "$out"
check "the file opens with a frontmatter fence" "---" "$(head -n 1 "$W/$prd.md")"

# Slices and their edges.
runo "$P" work create --kind slice --parent "$prd" --body-file "$tmp/prd.md"; s1="$out"
runo "$P" work create --kind slice --parent "$prd" --blocked-by "$s1" --body-file "$tmp/prd.md"; s2="$out"
runo "$P" work view "$s2" --json
check "a slice records its parent" "$prd" "$(printf '%s' "$out" | jq -r .parent)"
check "a slice records blocked_by as a list" "[\"$s1\"]" "$(printf '%s' "$out" | jq -c .blocked_by)"
check "a slice carries no maturity" null "$(printf '%s' "$out" | jq -r .maturity)"
runo "$P" work create --kind slice --parent W-999 --body-file "$tmp/prd.md"
check "create refuses a parent that does not exist" 1 "$rc"
runo "$P" work create --kind slice --blocked-by "#12" --body-file "$tmp/prd.md"
check "create refuses a bare #N blocker" 2 "$rc"
runo "$P" work create --kind prd --body-file "$tmp/no-such-file"
check "create refuses a missing body file" 1 "$rc"
: > "$tmp/empty.md"
runo "$P" work create --kind prd --body-file "$tmp/empty.md"
check "create refuses an empty body" 1 "$rc"
printf 'x\n## Comment 2026-01-01T00:00:00Z\n' > "$tmp/forged.md"
runo "$P" work create --kind prd --body-file "$tmp/forged.md"
check "create refuses a body carrying a comment heading" 1 "$rc"
check "refused creates leave no file behind" 3 "$(find "$W" -name 'W-*.md' | wc -l | tr -d ' ')"
check "refused creates leave no temp file behind" "" "$(find "$W" -name '.work.*')"

# edit: a ticked box keeps the length; a dropped line is refused.
sed 's/- \[ \] one/- [x] one/' "$tmp/prd.md" > "$tmp/ticked.md"
runo "$P" work edit "$prd" --body-file "$tmp/ticked.md"
check "edit accepts a same-length body" 0 "$rc"
runo "$P" work view "$prd" --json
check "edit replaced the body" "$(cat "$tmp/ticked.md")" "$(printf '%s' "$out" | jq -r .body)"
before="$(cat "$W/$prd.md")"
head_before="$(git -C "$S" rev-parse HEAD)"
grep -v 'two' "$tmp/ticked.md" > "$tmp/shorter.md"
runo "$P" work edit "$prd" --body-file "$tmp/shorter.md"
check "edit refuses a body shorter than the one it read" 1 "$rc"
check "a refused edit leaves the file unchanged" "$before" "$(cat "$W/$prd.md")"
check "a refused edit makes no sidecar commit" "$head_before" "$(git -C "$S" rev-parse HEAD)"

# comment: appended as dated sections, survive later edits and sets.
printf 'first note\n' > "$tmp/c1.md"
printf 'second note\nwith two lines\n' > "$tmp/c2.md"
runo "$P" work comment "$prd" --body-file "$tmp/c1.md"
runo "$P" work comment "$prd" --body-file "$tmp/c2.md"
runo "$P" work view "$prd" --json
check "two comments read back" 2 "$(printf '%s' "$out" | jq '.comments | length')"
check "comments keep their order and text" "first note|second note
with two lines" "$(printf '%s' "$out" | jq -r '.comments | map(.body) | join("|")')"
check "a comment's at is ISO-8601 UTC" 1 "$(printf '%s' "$out" | jq -r '.comments[0].at' | grep -cE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$')"
check "comments do not leak into the body" "$(cat "$tmp/ticked.md")" "$(printf '%s' "$out" | jq -r .body)"
check "each comment is a '## Comment <ISO-8601>' section" 2 "$(grep -cE '^## Comment [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$W/$prd.md")"
comments_before="$(printf '%s' "$out" | jq -c .comments)"
cp "$tmp/ticked.md" "$tmp/longer.md"; printf -- '- [ ] three\n' >> "$tmp/longer.md"
runo "$P" work edit "$prd" --body-file "$tmp/longer.md"
runo "$P" work view "$prd" --json
check "edit keeps the comments" "$comments_before" "$(printf '%s' "$out" | jq -c .comments)"

# set: decomposed_into is replaced, never appended to.
runo "$P" work set "$prd" decomposed_into "$s1,$s2"
runo "$P" work view "$prd" --json
check "set decomposed_into records the list" "[\"$s1\",\"$s2\"]" "$(printf '%s' "$out" | jq -c .decomposed_into)"
runo "$P" work set "$prd" decomposed_into "$s2"
runo "$P" work view "$prd" --json
check "a second set decomposed_into replaces the first" "[\"$s2\"]" "$(printf '%s' "$out" | jq -c .decomposed_into)"
check "the file holds one decomposed_into line" 1 "$(grep -c '^decomposed_into:' "$W/$prd.md")"
check "set keeps the comments" "$comments_before" "$(printf '%s' "$out" | jq -c .comments)"
runo "$P" work set "$s1" decomposed_into "$s2"
check "decomposed_into is refused on a slice" 1 "$rc"
runo "$P" work set "$prd" maturity research-ready
runo "$P" work view "$prd" --json
check "set maturity" research-ready "$(printf '%s' "$out" | jq -r .maturity)"
runo "$P" work set "$prd" maturity "roadmap bet"
runo "$P" work view "$prd" --json
check "a maturity with a space round-trips" "roadmap bet" "$(printf '%s' "$out" | jq -r .maturity)"
runo "$P" work set "$prd" pr "https://github.com/acme/guestwork/pull/7"
runo "$P" work view "$prd" --json
check "set pr" "https://github.com/acme/guestwork/pull/7" "$(printf '%s' "$out" | jq -r .pr)"
runo "$P" work set "$prd" reviewed_sha "$sha_a"
runo "$P" work view "$prd" --json
check "set reviewed_sha" "$sha_a" "$(printf '%s' "$out" | jq -r .reviewed_sha)"
runo "$P" work set "$prd" reviewed_sha abc1234
check "set refuses a reviewed_sha that is not 40 hex" 1 "$rc"
head_before="$(git -C "$S" rev-parse HEAD)"
runo "$P" work set "$prd" branch feat/x-1
check "set branch exits 0" 0 "$rc"
runo "$P" work view "$prd" --json
check "set branch" feat/x-1 "$(printf '%s' "$out" | jq -r .branch)"
check "the branch line is a JSON string" 1 "$(grep -cxF 'branch: "feat/x-1"' "$W/$prd.md")"
check "the branch line sits directly after the pr line" 1 \
    "$(grep -A1 '^pr:' "$W/$prd.md" | grep -cxF 'branch: "feat/x-1"')"
check "set branch commits in the sidecar" "sidecar: work set $prd branch" "$(git -C "$S" log -1 --format=%s)"
check "set branch moves the sidecar head" 1 "$([ "$head_before" != "$(git -C "$S" rev-parse HEAD)" ] && echo 1 || echo 0)"
before="$(cat "$W/$prd.md")"
runo "$P" work set "$prd" branch ""
check "set branch refuses an empty value as a usage error" 2 "$rc"
check "a refused branch set leaves the file byte-identical" "$before" "$(cat "$W/$prd.md")"
head_before="$(git -C "$S" rev-parse HEAD)"
runo "$P" work set "$prd" branch feat/x-1
check "setting the same branch again exits 0" 0 "$rc"
check "setting the same branch again makes no commit" "$head_before" "$(git -C "$S" rev-parse HEAD)"
runo "$P" work set "$prd" state finished
check "set refuses an unknown state" 2 "$rc"
runo "$P" work set "$prd" milestone other
check "set refuses a field outside its list" 2 "$rc"

# set blocked_by (#564): rewrites the edge in place, validated as create's
# --blocked-by is, and refused rather than guessed whenever a read fails.
runo "$P" work set "$s2" blocked_by ""
check "set blocked_by to empty exits 0" 0 "$rc"
runo "$P" work view "$s2" --json
check "set blocked_by to empty clears the list" "[]" "$(printf '%s' "$out" | jq -c '.blocked_by // []')"
runo "$P" work list --unblocked --kind slice
check "a cleared blocked_by unblocks the slice" "$s1
$s2" "$out"
runo "$P" work set "$s2" blocked_by " $s1 , "
check "set blocked_by exits 0" 0 "$rc"
check "set blocked_by commits in the sidecar" "sidecar: work set $s2 blocked_by" "$(git -C "$S" log -1 --format=%s)"
runo "$P" work view "$s2" --json
check "set blocked_by normalizes and records the list" "[\"$s1\"]" "$(printf '%s' "$out" | jq -c .blocked_by)"
check "the file holds one blocked_by line, written as a list" "blocked_by: [$s1]" "$(grep '^blocked_by:' "$W/$s2.md")"
before="$(cat "$W/$s2.md")"
head_before="$(git -C "$S" rev-parse HEAD)"
runo "$P" work set "$s2" blocked_by "$s1,W-999"
check "set blocked_by refuses an id that does not exist" 1 "$rc"
case "$err" in *"W-999, which does not exist"*) named=1 ;; *) named=0 ;; esac
check "the refusal names the missing id" 1 "$named"
runo "$P" work set "$s2" blocked_by "#12"
check "set blocked_by refuses a bare #N as a usage error" 2 "$rc"
runo "$P" work set "$s2" blocked_by "$s2"
check "set blocked_by refuses an item blocking itself (a cycle of one)" 1 "$rc"
runo "$P" work set "$s1" blocked_by "$s2"
check "set blocked_by refuses a cycle" 1 "$rc"
case "$err" in *cycle*) named=1 ;; *) named=0 ;; esac
check "the cycle refusal says so" 1 "$named"
printf 'not frontmatter at all\n' > "$W/W-97.md"
runo "$P" work set "$s2" blocked_by "$prd"
check "set blocked_by refuses when another work file does not parse" 1 "$rc"
case "$err" in *"$W/W-97.md does not parse"*) named=1 ;; *) named=0 ;; esac
check "the read refusal names the unparseable file" 1 "$named"
# An empty list is not checked (docs/state-backend.md): it names no blocker, so
# the unreadable file does not matter. $s1 holds no blockers, so this changes
# nothing the later arms read.
runo "$P" work set "$s1" blocked_by ""
check "set blocked_by to empty exits 0 even when another work file does not parse" 0 "$rc"
rm -f "$W/W-97.md"
# A cycle check that cannot run is a refusal, never "no cycle": a jq that fails
# only on the cycle filter stands in for one that breaks.
mkdir -p "$tmp/cyclejq"
real_jq="$(command -v jq)"
printf '#!/bin/sh\ncase "$*" in *"reach("*) exit 5 ;; esac\nexec "%s" "$@"\n' "$real_jq" > "$tmp/cyclejq/jq"
chmod +x "$tmp/cyclejq/jq"
out="$(cd "$P" && PATH="$tmp/cyclejq:$PATH" bash "$SC" work set "$s2" blocked_by "$prd" 2>"$tmp/stderr")"; rc=$?
err="$(cat "$tmp/stderr")"
check "set blocked_by refuses when the cycle check fails" 1 "$rc"
case "$err" in *"could not check blocked_by"*) named=1 ;; *) named=0 ;; esac
check "the failed cycle check is named on stderr" 1 "$named"
check "refused blocked_by sets leave the file byte-identical" "$before" "$(cat "$W/$s2.md")"
check "refused blocked_by sets make no sidecar commit" "$head_before" "$(git -C "$S" rev-parse HEAD)"
check "refused blocked_by sets leave no temp file behind" "" "$(find "$W" -name '.work.*')"
runo "$P" work view "#1"
check "a bare #N is not an id" 2 "$rc"

# list and close.
runo "$P" work list
check "list prints open items in id order" "$prd
$s1
$s2" "$out"
runo "$P" work list --kind slice --parent "$prd"
check "list --kind slice --parent" "$s1
$s2" "$out"
runo "$P" work list --unblocked --kind slice
check "list --unblocked holds back a slice with an open blocker" "$s1" "$out"
runo "$P" work set "$s2" branch feat/x-1
runo "$P" work set "$s1" branch feat/other
runo "$P" work list --branch feat/x-1
check "list --branch lists every item on the branch, in id order" "$prd
$s2" "$out"
runo "$P" work list --branch feat/none
check "list --branch prints nothing for a branch no item holds" "" "$out"
check "list --branch exits 0 for a branch no item holds" 0 "$rc"
runo "$P" work list --branch feat/x
check "list --branch matches the name exactly" "" "$out"
runo "$P" work list --branch feat/x-1 --kind slice
check "list --branch composes with --kind" "$s2" "$out"
runo "$P" work list --branch feat/x-1 --parent "$prd"
check "list --branch composes with --parent" "$s2" "$out"
runo "$P" work list --branch feat/other
check "list --branch finds an open item on another branch" "$s1" "$out"
runo "$P" work close "$s1"
check "close exits 0" 0 "$rc"
runo "$P" work list --branch feat/other
check "list --branch hides a closed item by default" "" "$out"
runo "$P" work list --branch feat/other --state all
check "list --branch --state all shows a closed item" "$s1" "$out"
runo "$P" work list --branch
check "list --branch with no value is a usage error" 2 "$rc"
runo "$P" work list --branch ""
check "list --branch with an empty value is a usage error" 2 "$rc"
runo "$P" work list --unblocked --kind slice
check "closing the blocker unblocks the slice" "$s2" "$out"
runo "$P" work list --state closed
check "list --state closed" "$s1" "$out"
runo "$P" work create --kind prd --body-file "$tmp/prd.md"; prd2="$out"
runo "$P" work close "$prd" --superseded-by "$prd2"
runo "$P" work view "$prd" --json
check "close --superseded-by records state" closed "$(printf '%s' "$out" | jq -r .state)"
check "close --superseded-by records the successor" "$prd2" "$(printf '%s' "$out" | jq -r .superseded_by)"
runo "$P" work close "$prd2" --superseded-by W-999
check "close refuses a successor that does not exist" 1 "$rc"
runo "$P" work list --state all
check "list --state all" "$prd
$s1
$s2
$prd2" "$out"

# The word FAIL inside an item's own frontmatter is data, not a parse failure;
# a file that genuinely does not parse still fails the list and names itself.
runo "$P" work create --kind prd --milestone 'FAIL-safe rollout' --body-file "$tmp/prd.md"; failid="$out"
runo "$P" work set "$failid" pr "https://github.com/acme/FAIL/pull/9"
runo "$P" work list --state all
check "list still lists when a milestone and pr contain FAIL" "$prd
$s1
$s2
$prd2
$failid" "$out"
check "list exits 0 when a milestone and pr contain FAIL" 0 "$rc"
printf 'not frontmatter at all\n' > "$W/W-98.md"
runo "$P" work list --state all
check "list exits nonzero on a work file that does not parse" 1 "$rc"
case "$err" in *"work list: $W/W-98.md does not parse"*) named=1 ;; *) named=0 ;; esac
check "list names the unparseable file on stderr" 1 "$named"
rm -f "$W/W-98.md"

check "work verbs leave the sidecar clean" "" "$(git -C "$S" status --porcelain)"
clean "work verbs leave the project clean" "$P"

# -----------------------------------------------------------------------------
section "fixrun: a record may name the work item it fixes"

# $P, $S and $W are the work section's sidecar, so $prd (W-1) exists in it.
FR="$S/fix-runs/feat-x.jsonl"
run1="20260101T000000Z"; run2="20260102T000000Z"; run3="20260103T000000Z"
runo "$P" fixrun record feat-x "$run1" "$sha_a" --work "$prd"
check "record --work exits 0" 0 "$rc"
check "record --work stores the work id" "$prd" "$(tail -n 1 "$FR" | jq -r .work)"
runo "$P" fixrun record feat-x "$run2" "$sha_a"
check "a record without --work has no work key" true "$(tail -n 1 "$FR" | jq 'has("work") | not')"
runo "$P" fixrun record feat-x "$run3" "$sha_a" --thread "https://example.com/t/1" --work "$prd"
check "--thread then --work: both are stored" "$prd https://example.com/t/1" "$(tail -n 1 "$FR" | jq -r '"\(.work) \(.thread)"')"
runo "$P" fixrun record feat-x "$run3" "$sha_a" --work "$prd" --thread "https://example.com/t/2"
check "--work then --thread: both are stored" "$prd https://example.com/t/2" "$(tail -n 1 "$FR" | jq -r '"\(.work) \(.thread)"')"
runo "$P" fixrun list feat-x
check "list prints three fields for a record that carries work" "$sha_a $run3 https://example.com/t/2" "$(printf '%s\n' "$out" | tail -n 1)"
check "list prints three fields for a record that carries work and no thread" "$sha_a $run1 -" "$(printf '%s\n' "$out" | head -n 1)"
lines_before="$(wc -l < "$FR" | tr -d ' ')"
head_before="$(git -C "$S" rev-parse HEAD)"
runo "$P" fixrun record feat-x "$run1" "$sha_a" --work 3
check "--work 3 is a usage error" 2 "$rc"
runo "$P" fixrun record feat-x "$run1" "$sha_a" --work W-
check "--work W- is a usage error" 2 "$rc"
runo "$P" fixrun record feat-x "$run1" "$sha_a" --work
check "--work with no value is a usage error" 2 "$rc"
runo "$P" fixrun record feat-x "$run1" "$sha_a" --work W-99
check "--work naming a missing item is a refusal" 1 "$rc"
case "$err" in *"fixrun record refused: --work names W-99, which does not exist"*) named=1 ;; *) named=0 ;; esac
check "the refusal names the item" 1 "$named"
check "refused records write no line" "$lines_before" "$(wc -l < "$FR" | tr -d ' ')"
check "refused records make no commit" "$head_before" "$(git -C "$S" rev-parse HEAD)"

# -----------------------------------------------------------------------------
section "work: built and pr_mode, for several slices on one branch (#812)"

# A slice whose commits are on the branch but whose PR has not merged is
# `built`: not open (nothing offers it again), not closed (no merge closed it).
# A built blocker is met only where its commits are: its recorded branch is the
# one checked out, or that branch's tip is an ancestor of HEAD. Resolved as
# refs/heads/<branch>, then refs/remotes/origin/<branch>.
mkproj https://github.com/acme/stack.git
SP="$P"
runo "$SP" init --name stack --mode guest --write sidecar --in-tree-path none --no-migrate-archive
SS="$out"
printf '## Problem\n\nx\n' > "$tmp/sbody.md"
runo "$SP" work create --kind slice --body-file "$tmp/sbody.md"; a1="$out"
runo "$SP" work create --kind slice --blocked-by "$a1" --body-file "$tmp/sbody.md"; a2="$out"

runo "$SP" work set "$a1" state built
check "set state built exits 0" 0 "$rc"
runo "$SP" work view "$a1" --json
check "set state built records it" built "$(printf '%s' "$out" | jq -r .state)"
before="$(cat "$SS/work/$a1.md")"
runo "$SP" work set "$a1" state finished
check "set refuses a state other than open, built, closed" 2 "$rc"
case "$err" in *"open, built, or closed"*) named=1 ;; *) named=0 ;; esac
check "the state refusal names the three states" 1 "$named"
check "a refused state set leaves the file byte-identical" "$before" "$(cat "$SS/work/$a1.md")"

runo "$SP" work set "$a1" pr_mode none
check "set pr_mode none exits 0" 0 "$rc"
runo "$SP" work view "$a1" --json
check "set pr_mode none records it" none "$(printf '%s' "$out" | jq -r .pr_mode)"
check "pr_mode leaves pr unset" null "$(printf '%s' "$out" | jq -r .pr)"
runo "$SP" work set "$a1" pr_mode pr
check "set pr_mode pr exits 0" 0 "$rc"
runo "$SP" work set "$a1" pr_mode stacked
check "set refuses a pr_mode other than pr or none" 2 "$rc"
case "$err" in *"pr_mode must be pr or none"*) named=1 ;; *) named=0 ;; esac
check "the pr_mode refusal names the values" 1 "$named"
runo "$SP" work set "$a1" pr_mode none

runo "$SP" work list --state built
check "list --state built lists the built item" "$a1" "$out"
runo "$SP" work list
check "list (open by default) lists every item not closed, built among them" "$a1
$a2" "$out"
runo "$SP" work list --state open
check "list --state open lists a built item too" "$a1
$a2" "$out"
runo "$SP" work list --state finished
check "list refuses an unknown --state" 2 "$rc"

# The branches: main -> stack-a (one commit) -> stack-b (one more); other is
# off main and does not contain stack-a.
git -C "$SP" checkout -q -b stack-a
git -C "$SP" commit -q --allow-empty -m "slice a"
git -C "$SP" checkout -q -b stack-b
git -C "$SP" commit -q --allow-empty -m "slice b"
git -C "$SP" checkout -q -b other main

ub() { runo "$1" work list --unblocked --kind slice; }
ub "$SP"
check "a built blocker with no recorded branch still blocks" "" "$out"
runo "$SP" work set "$a1" branch stack-a
git -C "$SP" checkout -q stack-a
ub "$SP"
check "a built blocker on the current branch is met" "$a2" "$out"
git -C "$SP" checkout -q stack-b
ub "$SP"
check "a built blocker on a branch HEAD contains is met" "$a2" "$out"
git -C "$SP" checkout -q other
ub "$SP"
check "a built blocker on a branch HEAD does not contain still blocks" "" "$out"
git -C "$SP" checkout -q main
ub "$SP"
check "a built blocker ahead of HEAD still blocks" "" "$out"
git -C "$SP" checkout -q --detach stack-b
ub "$SP"
check "a detached HEAD that contains the branch meets it" "$a2" "$out"
git -C "$SP" checkout -q stack-b
# The local branch is gone after a push and a worktree removal: its
# remote-tracking ref stands in for it.
git -C "$SP" update-ref refs/remotes/origin/stack-a "$(git -C "$SP" rev-parse stack-a)"
git -C "$SP" update-ref -d refs/heads/stack-a
ub "$SP"
check "with no local branch, the remote-tracking ref is read" "$a2" "$out"
git -C "$SP" update-ref -d refs/remotes/origin/stack-a
ub "$SP"
check "a recorded branch that resolves to no ref still blocks" "" "$out"
runo "$SP" work set "$a1" branch stack-b
ub "$SP"
check "the built item itself is never offered as unblocked" "$a2" "$out"
runo "$SP" work close "$a1"
ub "$SP"
check "a closed blocker is met on any branch" "$a2" "$out"
git -C "$SP" checkout -q main
ub "$SP"
check "a closed blocker is met even where its branch is not" "$a2" "$out"

runo "$SP" trace "$a1"
case "$out" in "$a1  slice  closed"*) ok "trace prints the item after the built state" ;; *) bad "trace prints the item after the built state" "$out" ;; esac
case "$out" in *"  pr mode  none"*) ok "trace prints pr_mode" ;; *) bad "trace prints pr_mode" "$out" ;; esac
runo "$SP" work view "$a1"
check "work view of an item with pr_mode exits 0" 0 "$rc"
check "built and pr_mode leave the sidecar clean" "" "$(git -C "$SS" status --porcelain)"
clean "built and pr_mode leave the project clean" "$SP"

# -----------------------------------------------------------------------------
section "work: a slice closed as not planned (close_reason)"

# A slice the team decides not to build is closed, so it stops holding its PRD
# open, but it was never built: a dependent that waits on it stays blocked, and
# the reason is on the item, as gh issue close --reason records it on an issue.
runo "$SP" work create --kind slice --body-file "$tmp/sbody.md"; n1="$out"
runo "$SP" work create --kind slice --blocked-by "$n1" --body-file "$tmp/sbody.md"; n2="$out"
runo "$SP" work close "$n1" --not-planned
check "close --not-planned exits 0" 0 "$rc"
runo "$SP" work view "$n1" --json
check "close --not-planned records state closed" closed "$(printf '%s' "$out" | jq -r .state)"
check "close --not-planned records close_reason" not-planned "$(printf '%s' "$out" | jq -r .close_reason)"
check "the commit subject names the close" "sidecar: work close $n1" "$(git -C "$SS" log -1 --format=%s)"
ub "$SP"
case $'\n'"$out"$'\n' in *$'\n'"$n2"$'\n'*) bad "a blocker closed as not planned is not met" "$out" ;; *) ok "a blocker closed as not planned is not met" ;; esac
runo "$SP" trace "$n1"
case "$out" in "$n1  slice  closed (not planned)"*) ok "trace prints the reason beside the state" ;; *) bad "trace prints the reason beside the state" "$out" ;; esac
runo "$SP" trace "$n2"
case "$out" in *"  blocked by  $n1 (closed, not planned)"*) ok "a dependent's trace shows its blocker as not planned" ;; *) bad "a dependent's trace shows its blocker as not planned" "$out" ;; esac
runo "$SP" work close "$n1" --not-planned --superseded-by "$n2"
check "close refuses --not-planned with --superseded-by" 2 "$rc"
runo "$SP" work set "$n1" state open
runo "$SP" work view "$n1" --json
check "a reopen clears close_reason" null "$(printf '%s' "$out" | jq -r .close_reason)"
runo "$SP" work close "$n1" --not-planned
runo "$SP" work close "$n1"
runo "$SP" work view "$n1" --json
check "a plain close replaces the reason" null "$(printf '%s' "$out" | jq -r .close_reason)"
runo "$SP" work create --kind slice --body-file "$tmp/sbody.md"; n3="$out"
runo "$SP" work close "$n3" --superseded-by "$n2"
runo "$SP" work close "$n3" --not-planned
runo "$SP" work view "$n3" --json
check "a later --not-planned close replaces an earlier --superseded-by" "null not-planned" "$(printf '%s' "$out" | jq -r '"\(.superseded_by) \(.close_reason)"')"
runo "$SP" work close "$n3" --superseded-by "$n2"
runo "$SP" work view "$n3" --json
check "a later --superseded-by close replaces an earlier --not-planned" "$n2 null" "$(printf '%s' "$out" | jq -r '"\(.superseded_by) \(.close_reason)"')"
ub "$SP"
case $'\n'"$out"$'\n' in *$'\n'"$n2"$'\n'*) ok "a blocker closed plainly is met" ;; *) bad "a blocker closed plainly is met" "$out" ;; esac
check "close_reason leaves the sidecar clean" "" "$(git -C "$SS" status --porcelain)"

# -----------------------------------------------------------------------------
section "work: concurrent creates claim distinct ids"

mkproj none
runo "$P" init --name race --mode guest --write sidecar --in-tree-path none --no-migrate-archive
S="$out"
for i in 1 2 3 4 5 6; do
    (cd "$P" && bash "$SC" work create --kind slice --body-file "$tmp/prd.md" > "$tmp/race.$i" 2>"$tmp/race.$i.err"; echo $? > "$tmp/race.$i.rc") &
done
wait
ids="$(cat "$tmp"/race.[0-9] | LC_ALL=C sort)"
check "every racing create exits 0" "000000" "$(cat "$tmp"/race.[0-9].rc | tr -d '\n')"
check "six racing creates print six ids" 6 "$(printf '%s\n' "$ids" | grep -c .)"
check "six racing creates print six distinct ids" 6 "$(printf '%s\n' "$ids" | sort -u | grep -c .)"
check "six racing creates leave six files" 6 "$(find "$S/work" -name 'W-*.md' | wc -l | tr -d ' ')"
check "every raced file is committed" "" "$(git -C "$S" status --porcelain)"
check "every raced file's id field matches its name" "" \
    "$(for f in "$S"/work/W-*.md; do [ "$(sed -n 's/^id: //p' "$f")" = "$(basename "$f" .md)" ] || echo "$f"; done)"
clean "racing creates leave the project clean" "$P"

# -----------------------------------------------------------------------------
section "work: a work directory that cannot be listed is a refusal, never an empty store"

# uid 0 lists mode-311 directories, so root skips.
if [ "$(id -u)" -eq 0 ]; then
    skipped "unlistable work directory: root lists mode-311 directories, so the arms cannot run"
else
    mkproj none
    runo "$P" init --name unlist --mode guest --write sidecar --in-tree-path none --no-migrate-archive
    S="$out"
    runo "$P" work create --kind slice --body-file "$tmp/prd.md"; u1="$out"
    runo "$P" work create --kind slice --blocked-by "$u1" --body-file "$tmp/prd.md"; u2="$out"
    runo "$P" work create --kind prd --body-file "$tmp/prd.md"; u3="$out"
    chmod 311 "$S/work"
    runo "$P" work list
    check "work list on an unlistable work directory exits 1" 1 "$rc"
    check "work list on an unlistable work directory prints nothing on stdout" "" "$out"
    case "$err" in *"$S/work"*) ok "work list names the unlistable directory on stderr" ;; *) bad "work list names the unlistable directory on stderr" "got [$err]" ;; esac
    runo "$P" work list --unblocked
    check "work list --unblocked on an unlistable work directory exits 1" 1 "$rc"
    runo "$P" work set "$u1" blocked_by "$u2"
    check "work set blocked_by on an unlistable work directory exits 1 (no cycle written)" 1 "$rc"
    runo "$P" trace "$u1"
    check "trace on an unlistable work directory exits 1" 1 "$rc"
    case "$err" in *"cannot list"*) ok "trace on an unlistable work directory says cannot list on stderr" ;; *) bad "trace on an unlistable work directory says cannot list on stderr" "got [$err]" ;; esac
    runo "$P" work create --kind slice --body-file "$tmp/prd.md"
    check "work create on an unlistable work directory exits 1" 1 "$rc"
    case "$err" in *"cannot list"*) ok "work create on an unlistable work directory says cannot list on stderr" ;; *) bad "work create on an unlistable work directory says cannot list on stderr" "got [$err]" ;; esac
    # A direct read of a named item is not a listing: mode 311 can enter the
    # directory, so an existing item opens; only a miss is double-checked (a miss
    # in a directory that cannot be listed is refused, not read as absent).
    runo "$P" work view "$u1"
    check "work view of an existing item on a searchable-not-readable work directory exits 0" 0 "$rc"
    runo "$P" work set "$u3" decomposed_into "$u1"
    check "work set decomposed_into an existing item on a searchable-not-readable work directory exits 0" 0 "$rc"
    runo "$P" fixrun record feat-x "$run1" "$sha_a" --work "$u1"
    check "fixrun record --work an existing item on a searchable-not-readable work directory exits 0" 0 "$rc"
    runo "$P" work view W-99
    check "work view of a missing item on a searchable-not-readable work directory exits 1" 1 "$rc"
    case "$err" in *"cannot list"*) ok "work view of a missing item on a searchable-not-readable work directory says cannot list on stderr" ;; *) bad "work view of a missing item on a searchable-not-readable work directory says cannot list on stderr" "got [$err]" ;; esac
    chmod 755 "$S/work"
    check "the unlistable arms left the blockers as they were" "[]" "$(jq -c .blocked_by < <(cd "$P" && bash "$SC" work view "$u1" --json))"
    # Read but not entered (mode 644): the glob still expands to the names, but
    # every stat fails, so a scan that tests only -r skips each item and reads
    # the store as empty.
    chmod 644 "$S/work"
    runo "$P" work list
    check "work list on a read-only-listing work directory exits 1" 1 "$rc"
    check "work list on a read-only-listing work directory prints nothing on stdout" "" "$out"
    runo "$P" work list --unblocked
    check "work list --unblocked on a read-only-listing work directory exits 1" 1 "$rc"
    runo "$P" work create --kind slice --body-file "$tmp/prd.md"
    check "work create on a read-only-listing work directory exits 1" 1 "$rc"
    case "$err" in *"cannot list"*) ok "work create on a read-only-listing work directory says cannot list on stderr" ;; *) bad "work create on a read-only-listing work directory says cannot list on stderr" "got [$err]" ;; esac
    runo "$P" trace "$u1"
    check "trace on a read-only-listing work directory exits 1" 1 "$rc"
    case "$err" in *"cannot list"*) ok "trace on a read-only-listing work directory says cannot list on stderr" ;; *) bad "trace on a read-only-listing work directory says cannot list on stderr" "got [$err]" ;; esac
    runo "$P" work set "$u1" blocked_by "$u2"
    check "work set on a read-only-listing work directory exits 1" 1 "$rc"
    case "$err" in *"cannot list"*) ok "work set on a read-only-listing work directory says cannot list on stderr" ;; *) bad "work set on a read-only-listing work directory says cannot list on stderr" "got [$err]" ;; esac
    runo "$P" work create --kind slice --parent "$u1" --body-file "$tmp/prd.md"
    check "work create --parent on a read-only-listing work directory exits 1" 1 "$rc"
    case "$err" in *"cannot list"*) ok "work create --parent on a read-only-listing work directory says cannot list on stderr" ;; *) bad "work create --parent on a read-only-listing work directory says cannot list on stderr" "got [$err]" ;; esac
    runo "$P" work create --kind slice --blocked-by "$u1" --body-file "$tmp/prd.md"
    check "work create --blocked-by on a read-only-listing work directory exits 1" 1 "$rc"
    case "$err" in *"cannot list"*) ok "work create --blocked-by on a read-only-listing work directory says cannot list on stderr" ;; *) bad "work create --blocked-by on a read-only-listing work directory says cannot list on stderr" "got [$err]" ;; esac
    runo "$P" fixrun record feat-x "$run1" "$sha_a" --work "$u1"
    check "fixrun record --work on a read-only-listing work directory exits 1" 1 "$rc"
    case "$err" in *"cannot list"*) ok "fixrun record --work on a read-only-listing work directory says cannot list on stderr" ;; *) bad "fixrun record --work on a read-only-listing work directory says cannot list on stderr" "got [$err]" ;; esac
    chmod 755 "$S/work"
fi

# -----------------------------------------------------------------------------
section "work: a sidecar with no work directory refuses a named item as absent"

# The per-item guards skip the listability check when work/ does not exist;
# a miss there is a plain "no such work item", not a "cannot list".
mkproj none
runo "$P" init --name nowork --mode guest --write sidecar --in-tree-path none --no-migrate-archive
S="$out"
rm -rf "$S/work"
runo "$P" work view W-1
check "work view on a sidecar with no work directory exits 1" 1 "$rc"
case "$err" in *"no such work item"*) ok "work view on a sidecar with no work directory says no such work item" ;; *) bad "work view on a sidecar with no work directory says no such work item" "got [$err]" ;; esac
runo "$P" trace W-1
check "trace on a sidecar with no work directory exits 1" 1 "$rc"
case "$err" in *"no such work item"*) ok "trace on a sidecar with no work directory says no such work item" ;; *) bad "trace on a sidecar with no work directory says no such work item" "got [$err]" ;; esac
runo "$P" fixrun record feat-x "$run1" "$sha_a" --work W-1
check "fixrun record --work on a sidecar with no work directory exits 1" 1 "$rc"
case "$err" in *"which does not exist"*) ok "fixrun record --work on a sidecar with no work directory says the item does not exist" ;; *) bad "fixrun record --work on a sidecar with no work directory says the item does not exist" "got [$err]" ;; esac

# -----------------------------------------------------------------------------
section "work: no sidecar"

mkproj none
runo "$P" work list
check "work with no sidecar exits nonzero (a caller asks backend first)" 1 "$rc"
runo "$P" work create --kind prd --body-file "$tmp/prd.md"
check "work create with no sidecar exits nonzero" 1 "$rc"
clean "a refused work create leaves the project clean" "$P"

# -----------------------------------------------------------------------------
section "docs/state-backend.md states the rule the script runs"

# shellcheck disable=SC2016  # the backticks are the doc's literal markdown
# The routing rule's two write-list items are the doc's, extracted from its
# rule table, so a doc edit that renames one fails here rather than drifting.
check "the doc routes prds and slices on 'issues'" 1 \
    "$(grep -cE '^\| *`prds`, `slices` *\| *`issues` *\|' "$DOC")"
# shellcheck disable=SC2016
check "the doc routes the stamp on 'prs'" 1 \
    "$(grep -cE '^\| *`stamp` *\| *`prs` *\|' "$DOC")"
check "the doc points at PRD #407 for the stamp shape rather than restating it" 1 \
    "$(grep -c 'chrislacey89/skills#407' "$DOC" | awk '{print ($1 > 0)}')"

# -----------------------------------------------------------------------------
section "/execute on a work item: the Step 0 gate's verdicts (#525)"

# /execute W-<n> must refuse the same work on the sidecar that it refuses on
# GitHub: an undecomposed PRD, a slice with an open blocker. The gate is a
# fenced block a downstream agent runs unsupervised, so it is extracted from
# execute/SKILL.md and RUN here, in bash and in zsh (agents use both), never
# restated. The decomposed-PRD fixture is written by /prd-to-issues §8's own
# sidecar block, so the writer and the reader of `decomposed_into` meet in a run.
EXEC="$repo_root/execute/SKILL.md"
PTI="$repo_root/prd-to-issues/SKILL.md"
# skill_block <file> <literal> — the fenced bash block that sets SC from the
# bundled resolver and contains <literal>, with the real script substituted.
skill_block() {
    awk -v want="$2" '
        /^```bash$/ { buf = ""; on = 1; next }
        on && /^```$/ {
            on = 0
            if (buf ~ /<this skill.s directory>\/references\/sidecar\.sh/ && index(buf, want)) { printf "%s", buf; exit }
            next
        }
        on { buf = buf $0 "\n" }
    ' "$1" | sed "s|<this skill's directory>/references/sidecar.sh|$SC|g"
}
# shellcheck disable=SC2016  # the needles are the skills' literal text
{
gate_block="$(skill_block "$EXEC" 'SIDECAR_VERDICT_JQ=')"
writeback_block="$(skill_block "$EXEC" 'work edit "$W"')"
decomp_block="$(skill_block "$PTI" 'decomposed_into "$SLICES"')"
}
[ -n "$gate_block" ] || { bad "execute/SKILL.md carries the sidecar gate block" "not found"; }
[ -n "$writeback_block" ] || { bad "execute/SKILL.md carries the sidecar writeback block" "not found"; }
[ -n "$decomp_block" ] || { bad "prd-to-issues/SKILL.md §8 carries the decomposed_into block" "not found"; }
case "$gate_block$writeback_block" in *'gh '*) bad "no execute sidecar block calls gh" "found gh" ;; *) ok "no execute sidecar block calls gh" ;; esac

# The writer↔reader pair: the field §8 sets is the field Step 0 reads, and both
# skills state the replace semantics the gate relies on.
# shellcheck disable=SC2016  # the pattern is the skill's literal text
w_field="$(sed -n 's/.*work set "\$PRD" \([a-z_]*\) "\$SLICES".*/\1/p' <<<"$decomp_block")"
# shellcheck disable=SC2016
r_field="$(grep -o '(\$i\.[a-z_]* // \[\])' <<<"$gate_block" | sed 's/(\$i\.\([a-z_]*\) .*/\1/')"
check "/prd-to-issues §8 writes decomposed_into" decomposed_into "$w_field"
check "/execute Step 0 reads the field /prd-to-issues §8 writes" "$w_field" "$r_field"
check "/prd-to-issues states work set replaces decomposed_into" 1 \
    "$(grep -c 'replaces the field rather than appending' "$PTI" | awk '{print ($1 > 0)}')"
# shellcheck disable=SC2016
check "/execute states work set replaces decomposed_into" 1 \
    "$(grep -c '`work set` replaces it on every write' "$EXEC" | awk '{print ($1 > 0)}')"

# The GitHub path's pair (#520): /prd-to-issues §8 writes a `Decomposed into:`
# comment and /execute Step 0's issue-shape gate matches it. Both texts are
# extracted from the real files, and the writer's line is run through the
# reader's own regex with jq, the reader's engine. §8 says what the reader
# does (any matching comment among the last N passes, not the newest), so the
# regex and N it quotes are tied to the reader's too.
# shellcheck disable=SC2016  # the needles are the skills' literal text
{
d_re="$(grep -o 'select(test("^Decomposed into[^"]*"))' "$EXEC" | head -n 1 | sed 's/^select(test("//; s/"))$//')"
d_last="$(grep -o 'comments(last: [0-9]*)' "$EXEC" | head -n 1 | grep -o '[0-9][0-9]*')"
}
pti8="$(awk '/^### 8\. /{on=1} /^### 9\. /{on=0} on' "$PTI")"
d_tpl="$(printf '%s\n' "$pti8" | awk '/^```$/{if (on) exit; on=1; next} on' | grep '^Decomposed into:')"
check "/execute's issue-shape gate carries the Decomposed into matcher" '^Decomposed into: #[0-9]+' "$d_re"
check "/prd-to-issues §8 carries one Decomposed into template line" 1 "$(printf '%s\n' "$d_tpl" | grep -c .)"
d_line="$(printf '%s' "$d_tpl" | sed 's/#<slice-\([0-9]*\)>/#4\1/g')"
check "the template, filled in, has no placeholder left" 0 "$(printf '%s' "$d_line" | grep -c '<')"
check "the reader's regex matches the line /prd-to-issues §8 writes" true \
    "$(jq -n --arg l "$d_line" --arg re "$d_re" '$l | test($re)' 2>&1)"
check "§8 quotes the reader's regex" 1 "$(printf '%s\n' "$pti8" | grep -cF "\`$d_re\`" | awk '{print ($1 > 0)}')"
check "§8 states the reader's comment window" 1 "$(printf '%s\n' "$pti8" | grep -cF "last $d_last comments" | awk '{print ($1 > 0)}')"
check "§8: the words 'consume the most recent' are absent (wording only)" 0 "$(printf '%s\n' "$pti8" | grep -ci 'consume the most recent')"

gate_shells="bash"
if command -v zsh >/dev/null 2>&1; then gate_shells="bash zsh"
elif [ -n "${CI:-}" ]; then bad "zsh is on PATH for the gate's zsh arm" "zsh missing and CI is set"
else printf '  SKIP zsh arm: zsh is not on PATH\n'; fi

mkproj https://github.com/acme/exec-guest.git
(cd "$P" && bash "$SC" init --name exec-guest --mode guest --write sidecar --in-tree-path none --no-migrate-archive >/dev/null 2>&1) \
    || bad "init the /execute gate fixture" "init failed"
printf '## Problem\n\nx\n\n## Appetite\n\n2 weeks\n' > "$tmp/xprd.md"
printf '## Parent PRD\n\nW-1\n\n## Acceptance Criteria\n\n- [ ] one\n- [ ] two\n' > "$tmp/xslice.md"
(cd "$P" && bash "$SC" work create --kind prd --body-file "$tmp/xprd.md" >/dev/null)                           # W-1
(cd "$P" && bash "$SC" work create --kind slice --parent W-1 --body-file "$tmp/xslice.md" >/dev/null)          # W-2
(cd "$P" && bash "$SC" work create --kind slice --parent W-1 --blocked-by W-2 --body-file "$tmp/xslice.md" >/dev/null) # W-3

# gate <label> <W-id> <expected> — run the extracted gate in every shell.
gate() {
    local sh b="${gate_block//W=\"W-<n>\"/W=\"$2\"}"
    for sh in $gate_shells; do
        out="$(cd "$P" && "$sh" -c "$b" 2>"$tmp/stderr")"
        check "$1 ($sh)" "$3" "$out"
    done
}
gate "an undecomposed sidecar PRD is undecomposed-prd" W-1 "undecomposed-prd"
gate "a slice with an open blocker is blocked, naming it" W-3 'blocked [{"id":"W-2","state":"open"}]'
gate "a slice with no blockers is takeable" W-2 "takeable ever_wired=0 comments=0"
gate "a work item that does not exist is unknown" W-99 "unknown"

d="${decomp_block//PRD=\"W-<prd>\"/PRD=\"W-1\"}"
d="${d//SLICES=\"W-<a>,W-<b>\"/SLICES=\"W-2,W-3\"}"
(cd "$P" && bash -c "$d" >/dev/null 2>&1) || bad "/prd-to-issues §8's block runs" "exit nonzero"
gate "a PRD /prd-to-issues §8 decomposed falls through to takeable" W-1 "takeable ever_wired=0 comments=0"

(cd "$P" && bash "$SC" work close W-2 >/dev/null)
gate "a slice whose blockers are all closed is takeable" W-3 "takeable ever_wired=1 comments=0"
gate "a closed work item is closed, not takeable (#703)" W-2 "closed []"
printf 'handoff note\n' > "$tmp/xnote.md"
(cd "$P" && bash "$SC" work comment W-3 --body-file "$tmp/xnote.md" >/dev/null)
gate "the takeable line counts the comment thread" W-3 "takeable ever_wired=1 comments=1"
(cd "$P" && bash "$SC" work set W-3 pr "https://github.com/acme/exec-guest/pull/9" >/dev/null)
gate "a slice with a recorded pr is in-flight" W-3 'in-flight [{"pr":"https://github.com/acme/exec-guest/pull/9"}]'
(cd "$P" && bash "$SC" work close W-3 >/dev/null)
gate "a closed work item names its recorded pr" W-3 'closed [{"pr":"https://github.com/acme/exec-guest/pull/9"}]'
# The kind field decides, not the body: a prd without the shaped-pitch headings
# is still undecomposed, and a slice that carries one is never a PRD.
printf '## Problem\n\nx\n' > "$tmp/xplain.md"
printf '## Parent PRD\n\nW-1\n\n## Implementation Decisions\n\nx\n' > "$tmp/xheadslice.md"
(cd "$P" && bash "$SC" work create --kind prd --body-file "$tmp/xplain.md" >/dev/null)                              # W-4
(cd "$P" && bash "$SC" work create --kind slice --parent W-1 --body-file "$tmp/xheadslice.md" >/dev/null)          # W-5
gate "a prd without the shaped-pitch headings is undecomposed-prd" W-4 "undecomposed-prd"
gate "a slice whose body has a shaped-pitch heading is takeable" W-5 "takeable ever_wired=0 comments=0"
# An unreadable blocker counts as open, and a blocker outranks a recorded pr.
# `work create --blocked-by` refuses an id that does not exist, so the dangling
# id is written into the item's frontmatter by hand (and committed, so the
# sidecar stays clean) the way a deleted or mistyped blocker would arrive.
xs="$SKILL_KIT_SIDECAR_ROOT/exec-guest"
(cd "$P" && bash "$SC" work create --kind slice --parent W-1 --body-file "$tmp/xslice.md" >/dev/null)          # W-6
(cd "$P" && bash "$SC" work create --kind slice --parent W-1 --body-file "$tmp/xslice.md" >/dev/null)          # W-7
sed 's/^blocked_by:.*/blocked_by: [W-99]/' "$xs/work/W-6.md" > "$tmp/w6.md" && cp "$tmp/w6.md" "$xs/work/W-6.md"
sed 's/^blocked_by:.*/blocked_by: [W-2, W-99]/' "$xs/work/W-7.md" > "$tmp/w7.md" && cp "$tmp/w7.md" "$xs/work/W-7.md"
git -C "$xs" add work/W-6.md work/W-7.md
git -C "$xs" commit -q -m "test: hand-written dangling blockers" || bad "commit the dangling-blocker fixtures" "commit failed"
(cd "$P" && bash "$SC" work set W-7 pr "https://github.com/acme/exec-guest/pull/10" >/dev/null)
gate "a blocker id that does not exist is blocked as unreadable" W-6 'blocked [{"id":"W-99","state":"unreadable"}]'
gate "a blocked item with a recorded pr is blocked, not in-flight" W-7 'blocked [{"id":"W-99","state":"unreadable"}]'
clean "the gate leaves the project clean" "$P"

# A built blocker (#812) is met where `work list --unblocked` meets it: its
# recorded branch is checked out, or that branch's tip is an ancestor of HEAD.
# Anywhere else the verdict names it as built.
gate_p="$P"
mkproj https://github.com/acme/exec-stack.git
(cd "$P" && bash "$SC" init --name exec-stack --mode guest --write sidecar --in-tree-path none --no-migrate-archive >/dev/null 2>&1) \
    || bad "init the built-blocker gate fixture" "init failed"
(cd "$P" && bash "$SC" work create --kind slice --body-file "$tmp/xslice.md" >/dev/null)                    # W-1
(cd "$P" && bash "$SC" work create --kind slice --blocked-by W-1 --body-file "$tmp/xslice.md" >/dev/null)   # W-2
git -C "$P" checkout -q -b slice-1
git -C "$P" commit -q --allow-empty -m "slice 1"
git -C "$P" checkout -q -b slice-2
git -C "$P" checkout -q -b elsewhere main
(cd "$P" && bash "$SC" work set W-1 state built >/dev/null && bash "$SC" work set W-1 branch slice-1 >/dev/null)
gate "a built blocker on a branch HEAD does not contain is blocked, naming it built" W-2 'blocked [{"id":"W-1","state":"built"}]'
git -C "$P" checkout -q slice-1
gate "a built blocker on the current branch is met" W-2 "takeable ever_wired=1 comments=0"
git -C "$P" checkout -q slice-2
gate "a built blocker on a branch this one contains is met" W-2 "takeable ever_wired=1 comments=0"
check "the gate and work list --unblocked agree here" W-2 "$(cd "$P" && bash "$SC" work list --unblocked)"
git -C "$P" update-ref refs/remotes/origin/slice-1 "$(git -C "$P" rev-parse slice-1)"
git -C "$P" update-ref -d refs/heads/slice-1
gate "with no local branch, the gate reads the remote-tracking ref" W-2 "takeable ever_wired=1 comments=0"
git -C "$P" update-ref -d refs/remotes/origin/slice-1
gate "a built blocker whose branch resolves to no ref is blocked" W-2 'blocked [{"id":"W-1","state":"built"}]'
check "the gate and work list --unblocked agree there" "" "$(cd "$P" && bash "$SC" work list --unblocked)"
# A blocker closed --not-planned was never built: --unblocked does not count it
# met, and the gate must not either, or /execute builds on work that does not exist.
(cd "$P" && bash "$SC" work create --kind slice --body-file "$tmp/xslice.md" >/dev/null)                    # W-3
(cd "$P" && bash "$SC" work create --kind slice --blocked-by W-3 --body-file "$tmp/xslice.md" >/dev/null)   # W-4
(cd "$P" && bash "$SC" work close W-3 --not-planned >/dev/null)
gate "a blocker closed as not planned is blocked, naming it not-planned" W-4 'blocked [{"id":"W-3","state":"not-planned"}]'
check "the gate and work list --unblocked agree on it" "" "$(cd "$P" && bash "$SC" work list --unblocked)"
(cd "$P" && bash "$SC" work close W-3 >/dev/null)
gate "the same blocker closed plainly is met" W-4 "takeable ever_wired=1 comments=0"
clean "the built-blocker gate leaves the project clean" "$P"
P="$gate_p"

# -----------------------------------------------------------------------------
section "/execute on a work item: acceptance-criteria writeback (#525)"

S="$SKILL_KIT_SIDECAR_ROOT/exec-guest"
# shellcheck disable=SC2016  # the injected edit is literal sh for the block
flip='awk '\''!d && /^- \[ \]/{sub(/- \[ \]/,"- [x]"); d=1} 1'\'' "$BODY_FILE" > "$BODY_FILE.n" && mv "$BODY_FILE.n" "$BODY_FILE"'
# wb <W-id> <edit> — run the writeback block with <edit> in place of the
# "Leave every other line untouched." comment line.
wb() {
    local b="${writeback_block//W=\"W-<n>\"/W=\"$1\"}"
    # A literal match: in a ${b//pat/} pattern, the comment's "[ ]" is a bracket expression.
    b="$(E="$2" awk 'index($0, "Leave every other line untouched.") { print ENVIRON["E"]; n++; next } 1; END { exit n != 1 }' <<<"$b")" \
        || bad "the writeback block carries exactly one edit placeholder" "awk found none or several"
    out="$(cd "$P" && bash -c "$b" 2>"$tmp/stderr")"; rc=$?; err="$(cat "$tmp/stderr")"
}
before_body="$(cd "$P" && bash "$SC" work view W-2 --json | jq -r .body)"
commits_before="$(git -C "$S" rev-list --count HEAD)"
wb W-2 "$flip"
check "writeback exits 0" 0 "$rc"
after_body="$(cd "$P" && bash "$SC" work view W-2 --json | jq -r .body)"
check "writeback ticks exactly the verified box" "$(awk '!d && /^- \[ \]/{sub(/- \[ \]/,"- [x]"); d=1} 1' <<<"$before_body")" "$after_body"
check "writeback leaves the second box alone" 1 "$(grep -c '^- \[ \] two$' <<<"$after_body")"
check "writeback commits once in the sidecar" "$((commits_before + 1))" "$(git -C "$S" rev-list --count HEAD)"
check "writeback leaves the sidecar clean" "" "$(git -C "$S" status --porcelain)"
wb W-2 "$flip"
check "a second tick does not grow the body by a newline" 0 \
    "$(( $(cd "$P" && bash "$SC" work view W-2 --json | jq -r .body | wc -c) - $(printf '%s\n' "$after_body" | wc -c) ))"

commits_before="$(git -C "$S" rev-list --count HEAD)"
wb W-99 "$flip"
check "a failed read aborts the writeback" 1 "$rc"
check "a failed read commits nothing" "$commits_before" "$(git -C "$S" rev-list --count HEAD)"
# shellcheck disable=SC2016
wb W-2 'sed -i.bak "/two/d" "$BODY_FILE"'
check "a shorter body is refused and named" 1 "$(grep -c 'writeback refused' <<<"$err")"
check "a refused writeback commits nothing" "$commits_before" "$(git -C "$S" rev-list --count HEAD)"
clean "the writeback leaves the project clean" "$P"

# -----------------------------------------------------------------------------
section "/execute on a work item: the start block records the branch on every takeable run"

# start_sha is written once and kept. The branch is written on every run, so
# an item whose start is already recorded still gets it.
# shellcheck disable=SC2016  # the needle is the skill's literal text
start_block="$(skill_block "$EXEC" 'work set "$W" start_sha')"
[ -n "$start_block" ] || bad "execute/SKILL.md carries the start block" "not found"
# start <shell> <W-id> [<stacked-on>]: run the extracted block in <shell>, its
# STACKED_ON placeholder filled with <stacked-on> (empty by default). Agents use
# bash and zsh, so each shell gets its own slices and its own branches.
stacked_ph='STACKED_ON="<the sibling slice branch this slice was branched from, else empty>"'
case "$start_block" in *"$stacked_ph"*) ;; *) bad "the start block carries the STACKED_ON placeholder" "not found" ;; esac
start() {
    local b="${start_block//W=\"W-<n>\"/W=\"$2\"}"
    b="${b//"$stacked_ph"/STACKED_ON=\"${3:-}\"}"
    (cd "$P" && "$1" -c "$b" >/dev/null 2>"$tmp/stderr"); rc=$?
}
field() { (cd "$P" && bash "$SC" work view "$1" --json | jq -r ".$2 // empty"); }

for sh in $gate_shells; do
    sw="$(cd "$P" && bash "$SC" work create --kind slice --parent W-1 --body-file "$tmp/xslice.md")"
    git -C "$P" checkout -q -b "slice-one-$sh"
    start "$sh" "$sw"
    check "the start block exits 0 ($sh)" 0 "$rc"
    first_start="$(field "$sw" start_sha)"
    check "the first run records start_sha ($sh)" "$(git -C "$P" rev-parse HEAD)" "$first_start"
    check "the first run records the branch ($sh)" "slice-one-$sh" "$(field "$sw" branch)"
    check "a slice branched from the base records no base ($sh)" "" "$(field "$sw" base)"
    git -C "$P" commit -q --allow-empty -m "slice work"
    git -C "$P" checkout -q -b "slice-one-moved-$sh"
    start "$sh" "$sw"
    check "a later run keeps the recorded start_sha ($sh)" "$first_start" "$(field "$sw" start_sha)"
    check "a later run records the branch for an item whose start is already recorded ($sh)" "slice-one-moved-$sh" "$(field "$sw" branch)"
    git -C "$P" checkout -q --detach
    start "$sh" "$sw"
    check "on a detached HEAD the start block exits 0 ($sh)" 0 "$rc"
    check "on a detached HEAD the recorded branch is kept ($sh)" "slice-one-moved-$sh" "$(field "$sw" branch)"
    # An unborn HEAD: rev-parse prints the word HEAD and work set refuses it, while
    # the branch name still resolves. The block's status must be the start_sha
    # write's, not the later branch write's: `range` depends on the start.
    sw="$(cd "$P" && bash "$SC" work create --kind slice --parent W-1 --body-file "$tmp/xslice.md")"
    git -C "$P" checkout -q --orphan "unborn-slice-$sh"
    start "$sh" "$sw"
    check "an unborn HEAD fails the start block rather than recording nothing ($sh)" 1 "$rc"
    check "an unborn HEAD records no start_sha ($sh)" "" "$(field "$sw" start_sha)"
    git -C "$P" checkout -q -f "slice-one-moved-$sh"
    # A slice stacked on a sibling's branch records that branch as its base,
    # which base-ref reads; a later run with the placeholder empty keeps it.
    sw="$(cd "$P" && bash "$SC" work create --kind slice --parent W-1 --body-file "$tmp/xslice.md")"
    git -C "$P" checkout -q -b "slice-two-$sh"
    start "$sh" "$sw" "slice-one-moved-$sh"
    check "a stacked slice's start block exits 0 ($sh)" 0 "$rc"
    check "a stacked slice records its sibling's branch as base ($sh)" "slice-one-moved-$sh" "$(field "$sw" base)"
    start "$sh" "$sw"
    check "a later run with STACKED_ON empty keeps the base ($sh)" "slice-one-moved-$sh" "$(field "$sw" base)"
    start "$sh" "$sw" "no-such-branch-$sh"
    check "a base that resolves to no branch fails the start block ($sh)" 1 "$rc"
    git -C "$P" checkout -q "slice-one-moved-$sh"
done
clean "the start block leaves the project clean" "$P"

# -----------------------------------------------------------------------------
section "work lesson: record a lesson path on a work item"

# The list parser splits on commas, so a path that could not round-trip is
# refused. A path in the project's tree is stored from its top level, which is
# what survives a worktree's removal; one outside it is stored absolute.
mkproj https://github.com/acme/lessons.git
runo "$P" init --name lessons --mode guest --write sidecar --in-tree-path none --no-migrate-archive
LS="$out"
LP="$P"
printf '## Problem\n\nA thing.\n' > "$tmp/lbody.md"
runo "$LP" work create --kind slice --body-file "$tmp/lbody.md"; lw="$out"
mkdir -p "$LP/docs/solutions/testing" "$LP/docs/solutions/patterns" "$tmp/outside"
printf '# Lesson\n' > "$LP/docs/solutions/testing/x-2026-01-01.md"
printf '# Out\n' > "$tmp/outside/out-2026-01-01.md"
printf '# Sp\n' > "$LP/docs/solutions/testing/has space.md"
printf '# Cm\n' > "$LP/docs/solutions/testing/a,b.md"
printf '# Br\n' > "$LP/docs/solutions/testing/a[1].md"
printf '# Y\n' > "$LP/docs/solutions/patterns/y-2026-01-02.md"
git -C "$LP" add -A && git -C "$LP" commit -q -m "fixture lessons"

runo "$LP" work lesson
check "usage: no arguments exits 2" 2 "$rc"
runo "$LP" work lesson "$lw"
check "usage: one argument exits 2" 2 "$rc"
runo "$LP" work lesson "$lw" a b
check "usage: three arguments exits 2" 2 "$rc"
check "usage: the message names the verb" 1 "$(grep -c 'usage: sidecar.sh work lesson <W-n> <lesson-path>' <<<"$err")"
runo "$LP" work lesson notanid docs/solutions/testing/x-2026-01-01.md
check "a bad id exits 2" 2 "$rc"
runo "$LP" work lesson W-9999 docs/solutions/testing/x-2026-01-01.md
check "an item that does not exist is refused" 1 "$rc"

lcommits="$(git -C "$LS" rev-list --count HEAD)"
for bad_path in "docs/solutions/testing/a,b.md" "docs/solutions/testing/has space.md" "docs/solutions/testing/a[1].md" "docs/solutions/testing/missing.md" "docs/solutions/testing"; do
    runo "$LP" work lesson "$lw" "$bad_path"
    check "refused: $bad_path (exit 1)" 1 "$rc"
    check "refused: $bad_path (names the verb)" 1 "$(grep -c '^sidecar.sh: work lesson refused:' <<<"$err")"
done
# The file exists, so the refusal comes from the stored-form check, not "not a file".
printf '# Nl\n' > "$LP/docs/solutions/testing/n
l.md"
runo "$LP" work lesson "$lw" "$(printf 'docs/solutions/testing/n\nl.md')"
check "refused: a newline in the path (exit 1)" 1 "$rc"
check "refused: a newline in the path (by the stored-form check)" 1 "$(grep -c '^sidecar.sh: work lesson refused: the path may not contain' <<<"$err")"
rm -f "$LP/docs/solutions/testing/n
l.md"
check "refusals commit nothing" "$lcommits" "$(git -C "$LS" rev-list --count HEAD)"
check "refusals leave no lessons field" "" "$(cd "$LP" && bash "$SC" work view "$lw" --json | jq -r '.lessons // empty')"

# The refusal tests the stored form, so each fixture's argument and stored form differ.
mkdir -p "$tmp/com,ma" && ln -s "$tmp/com,ma" "$tmp/nocomma"
printf '# Sym\n' > "$tmp/com,ma/sym-2026-01-01.md"
runo "$LP" work lesson "$lw" "$tmp/nocomma/sym-2026-01-01.md"
check "refused: a clean path whose stored physical form has a comma (exit 1)" 1 "$rc"
check "that refusal commits nothing" "$lcommits" "$(git -C "$LS" rev-list --count HEAD)"
check "that refusal leaves no lessons field" "" "$(cd "$LP" && bash "$SC" work view "$lw" --json | jq -r '.lessons // empty')"
runo "$LP" work create --kind slice --body-file "$tmp/lbody.md"; ls_item="$out"
ln -s "$LP" "$tmp/has space"
runo "$LP" work lesson "$ls_item" "$tmp/has space/docs/solutions/patterns/y-2026-01-02.md"
check "an in-tree path reached through a spaced symlink exits 0" 0 "$rc"
check "that path is stored top-level relative" '["docs/solutions/patterns/y-2026-01-02.md"]' "$(cd "$LP" && bash "$SC" work view "$ls_item" --json | jq -c .lessons)"
lcommits="$(git -C "$LS" rev-list --count HEAD)"

runo "$LP" work lesson "$lw" docs/solutions/testing/x-2026-01-01.md
check "first add exits 0" 0 "$rc"
check "first add commits one sidecar commit" "$((lcommits + 1))" "$(git -C "$LS" rev-list --count HEAD)"
check "first add's commit subject" "sidecar: work lesson $lw" "$(git -C "$LS" log -1 --format=%s)"
check "first add commits only the item's file" "work/$lw.md" "$(git -C "$LS" show --name-only --format= HEAD)"
check "work view --json shows the lessons array" '["docs/solutions/testing/x-2026-01-01.md"]' "$(cd "$LP" && bash "$SC" work view "$lw" --json | jq -c .lessons)"
check "the frontmatter line is a bracketed list" 1 "$(grep -c '^lessons: \[docs/solutions/testing/x-2026-01-01.md\]$' "$LS/work/$lw.md")"
check "the field sits after start_sha and before created in the order list" "ok" \
    "$(awk '/^lessons:/{l=NR} /^created:/{c=NR} END{print (l && c && l < c) ? "ok" : "no"}' "$LS/work/$lw.md")"

lcommits="$(git -C "$LS" rev-list --count HEAD)"
runo "$LP" work lesson "$lw" docs/solutions/testing/x-2026-01-01.md
check "a repeat add exits 0" 0 "$rc"
check "a repeat add says it already lists the path" "work lesson: $lw already lists docs/solutions/testing/x-2026-01-01.md" "$out"
check "a repeat add makes no commit" "$lcommits" "$(git -C "$LS" rev-list --count HEAD)"

# From a subdirectory with a relative path, the stored form is top-level relative.
runo "$LP/docs/solutions/patterns" work lesson "$lw" y-2026-01-02.md
check "a relative path from a subdirectory exits 0" 0 "$rc"
runo "$LP/docs/solutions/patterns" work lesson "$lw" ../testing/x-2026-01-01.md
check "the same lesson by another relative spelling is a repeat" "work lesson: $lw already lists docs/solutions/testing/x-2026-01-01.md" "$out"
check "the subdirectory add stored the top-level relative path" \
    '["docs/solutions/testing/x-2026-01-01.md","docs/solutions/patterns/y-2026-01-02.md"]' \
    "$(cd "$LP" && bash "$SC" work view "$lw" --json | jq -c .lessons)"

runo "$LP" work lesson "$lw" "$tmp/outside/out-2026-01-01.md"
check "an out-of-tree absolute path exits 0" 0 "$rc"
check "an out-of-tree path is stored absolute" "$tmp/outside/out-2026-01-01.md" "$(cd "$LP" && bash "$SC" work view "$lw" --json | jq -r '.lessons[2]')"
clean "work lesson leaves the project clean" "$LP"
check "work lesson leaves the sidecar clean" "" "$(git -C "$LS" status --porcelain)"

# A closed item still takes a lesson (compound can run after /closeout) and a
# branch; neither reopens it.
runo "$LP" work create --kind slice --body-file "$tmp/lbody.md"; lc="$out"
runo "$LP" work close "$lc"
check "the fixture item is closed" closed "$(cd "$LP" && bash "$SC" work view "$lc" --json | jq -r .state)"
runo "$LP" work lesson "$lc" docs/solutions/testing/x-2026-01-01.md
check "work lesson on a closed item exits 0" 0 "$rc"
runo "$LP" work set "$lc" branch some-branch
check "work set branch on a closed item exits 0" 0 "$rc"
check "the closed item stays closed" closed "$(cd "$LP" && bash "$SC" work view "$lc" --json | jq -r .state)"
check "the closed item holds the lesson" '["docs/solutions/testing/x-2026-01-01.md"]' "$(cd "$LP" && bash "$SC" work view "$lc" --json | jq -c .lessons)"
runo "$LP" work set "$lc" lessons x
check "work set does not take the lessons field" 2 "$rc"

# -----------------------------------------------------------------------------
section "the loop-mode disposition ledger's first-line marker (#583)"

# On the sidecar backend the ledger is a work-item comment, found by its first
# line. Three files carry that line: /pre-merge's ledger template (the writer),
# this doc's records table (where /fix-findings is sent to read it), and
# sidecar.sh trace's note() (the reader that dates it). They are extracted, not
# restated, and the writer's real block is then written and read back.
PM="$repo_root/pre-merge/SKILL.md"
ledger_tpl="$(awk '/^```markdown$/{on=1; buf=""; next} on && /^```$/{on=0; if (buf ~ /^## Review Disposition Ledger\n/) {printf "%s", buf; exit}; next} on {buf = buf $0 "\n"}' "$PM")"
w_marker="$(printf '%s\n' "$ledger_tpl" | head -n 1)"
# shellcheck disable=SC2016  # the patterns are the files' literal text
{
d_marker="$(grep '^| Loop-mode `## Review Disposition Ledger`' "$DOC" | sed -n 's/.*whose first line is `\([^`]*\)`.*/\1/p')"
r_marker="$(grep -o 'disposition_ledger: (\$it | note("[^"]*"))' "$SC" | sed 's/.*note("\([^"]*\)").*/\1/')"
}
check "/pre-merge's ledger template opens with the marker" "## Review Disposition Ledger" "$w_marker"
check "the doc names the writer's first line as the ledger's marker" "$w_marker" "$d_marker"
check "trace's note() reads the writer's first line" "$w_marker" "$r_marker"
printf '%s\n' "$ledger_tpl" > "$tmp/ledger.md"
runo "$LP" work create --kind slice --body-file "$tmp/lbody.md"; lw="$out"
runo "$LP" trace "$lw" --json
check "no ledger is dated before one is written" null "$(printf '%s' "$out" | jq -r '.disposition_ledger')"
runo "$LP" work comment "$lw" --body-file "$tmp/ledger.md"
check "the writer's block is stored as a comment" 0 "$rc"
runo "$LP" work view "$lw" --json
check "the stored comment's first line is the marker" "$w_marker" "$(printf '%s' "$out" | jq -r '.comments[-1].body | split("\n")[0]')"
runo "$LP" trace "$lw" --json
check "trace dates the ledger the writer's block left" 1 "$(printf '%s' "$out" | jq -r '.disposition_ledger // ""' | grep -cE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T')"

printf '\n---\n%d passed, %d failed, %d skipped\n' "$pass" "$fail" "$skip"
[ "$fail" -eq 0 ]
