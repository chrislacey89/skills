#!/bin/bash
INPUT=$(cat)
FILE_PATH=$(echo "$INPUT" | jq -r '.tool_input.file_path // empty')

# Implementation patterns — populated at install time from the user's answer to
# the /init-pipeline trigger-surface question. Over-gating is intended.
IMPL_PATTERNS=("*.ts" "*.tsx" "*.astro" "*.py" "*.go" "*.rb" "*.java" "*.rs" "*.js" "*.jsx" "*.vue" "*.svelte")

MATCHED=0
for pattern in "${IMPL_PATTERNS[@]}"; do
  # The unquoted right-hand side is the point: each entry is a glob.
  # shellcheck disable=SC2053
  if [[ "$FILE_PATH" == $pattern ]]; then MATCHED=1; break; fi
done
if [ $MATCHED -eq 0 ]; then exit 0; fi

# Skip test files and type declarations (extension-agnostic)
if [[ "$FILE_PATH" == *test* || "$FILE_PATH" == *spec* || "$FILE_PATH" == *.d.ts ]]; then
  exit 0
fi
# Skip config files (drizzle.config, vite.config, etc.)
if [[ "$FILE_PATH" == *.config.* ]]; then
  exit 0
fi
# Check for classification markers — on a file inside this project only. A
# Write to /tmp/scratch.ts or a sibling checkout is no business of either clause
# below, and refusing it sends the agent to /tdd, or to releasing the review lock,
# for a file the pipeline does not own. Both sides are resolved through `cd -P`
# first, the file through its nearest existing directory, so neither `..` nor a
# symlink carries a path across the boundary in either direction. A relative
# path is read against the project. The sentinel line below is how /execute
# Step 0 tells this clause apart from a hook that predates it.
# gate: project-scope
if [ -n "$CLAUDE_PROJECT_DIR" ]; then
  root=$(cd -P "$CLAUDE_PROJECT_DIR" 2>/dev/null && pwd -P)
  case "$FILE_PATH" in /*) path=$FILE_PATH ;; *) path="${CLAUDE_PROJECT_DIR%/}/$FILE_PATH" ;; esac
  dir=$(dirname "$path"); rest=$(basename "$path")
  while [ ! -d "$dir" ]; do rest="$(basename "$dir")/$rest"; dir=$(dirname "$dir"); done
  case "$(cd -P "$dir" && pwd -P)/$rest" in "${root%/}"/*) ;; *) exit 0 ;; esac
fi
# A file inside the project that git ignores is no business of either clause
# either: it is never committed or reviewed, so classifying it protects nothing.
# `git check-ignore -q` exits 0 only for an ignored path, and never for a
# tracked one, so a file that will be committed stays gated; exit 1 (not
# ignored) and 128 (an error, or no repository) fall through to the gate. It
# holds only when the file's own enclosing repository, read from its nearest
# existing directory ($dir above), is the project's: a worktree or clone nested
# under an ignored folder has its own index, so a file there stays gated.
# gate: ignored-paths
if [ -n "$CLAUDE_PROJECT_DIR" ] && git -C "$CLAUDE_PROJECT_DIR" check-ignore -q -- "$FILE_PATH" 2>/dev/null; then
  if own=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) && [ -n "$own" ] \
    && top=$(git -C "$CLAUDE_PROJECT_DIR" rev-parse --show-toplevel 2>/dev/null) && [ -n "$top" ] \
    && [ "$(cd -P "$own" && pwd -P)" = "$(cd -P "$top" && pwd -P)" ]; then
    exit 0
  fi
fi
# The skip marker is the one marker the gated session writes by hand, so it
# counts only while its record holds; § 2 of /init-pipeline names the fields
# read here. Each value is read with trailing whitespace and CR cut. A git
# error leaves it not counting. Clause 1 below reads $skip_counts, and the foot
# of the hook appends each write the marker alone let through.
# gate: skip-record
skip="$CLAUDE_PROJECT_DIR/.claude/.tdd-skipped"
skip_counts=0
if [ -f "$skip" ]; then
  skip_field() { sed -n "s/^${1}=//p" "$skip" | sed 's/[[:space:]]*$//'; }
  if branch_now=$(git -C "$CLAUDE_PROJECT_DIR" branch --show-current 2>/dev/null) \
    && [ -n "$(skip_field reason | tr -d '[:space:]')" ] \
    && [ "$(grep -c '^branch=' "$skip")" -eq 1 ] \
    && [ "$(skip_field branch)" = "$branch_now" ]; then
    skip_counts=1
    if skip_field kind | grep -qx trivial \
      && { [ "$(grep -c '^head=' "$skip")" -ne 1 ] \
        || [ "$(skip_field head)" != "$(git -C "$CLAUDE_PROJECT_DIR" rev-parse -q --verify HEAD 2>/dev/null)" ]; }; then
      skip_counts=0
    fi
  fi
fi
# Stand down on a stamped branch, so the
# post-review clause below is the one that decides there. /execute Step 6 removes
# EVERY classification marker before it hands off to /pre-merge, so by the time
# .review-stamped exists there is never a marker left for this test to find.
# Without the .review-stamped term, this clause short-circuits every post-review
# write: the /fix-findings fixer is refused outright, and the authoring session is
# refused by the wrong clause, under a message that names /tdd and never names the
# route the lock was built to offer.
if [ ! -f "$CLAUDE_PROJECT_DIR/.claude/.review-stamped" ] && [ ! -f "$CLAUDE_PROJECT_DIR/.claude/.tdd-active" ] && { [ ! -f "$CLAUDE_PROJECT_DIR/.claude/.tdd-skipped" ] || [ "$skip_counts" -eq 0 ]; } && [ ! -f "$CLAUDE_PROJECT_DIR/.claude/.lfg-active" ] && [ ! -f "$CLAUDE_PROJECT_DIR/.claude/.post-review-edit" ]; then
  echo '{"decision":"block","reason":"BLOCKED: classify work in /execute Step 3 before writing implementation files, or ask the human how to classify it."}' >&2
  [ ! -f "$skip" ] || echo "A skip marker is present but does not count. Classify the work again in /execute Step 3, or ask the human." >&2
  exit 2
fi
# Post-review edit lock. /pre-merge Phase 4 touches .review-stamped beside the
# review-currency stamp; /fix-findings touches .fix-findings-active when it
# loads and removes it when it reports. Between those two, an implementation
# edit is a post-review fix authored by the session the review just went around.
# `sidecar.sh stamp release` is the route for an edit that is not a finding: it
# swaps .review-stamped for .post-review-edit, which the clause above reads.
if [ -f "$CLAUDE_PROJECT_DIR/.claude/.review-stamped" ] && [ ! -f "$CLAUDE_PROJECT_DIR/.claude/.fix-findings-active" ]; then
  echo '{"decision":"block","reason":"BLOCKED: this branch has been reviewed and stamped. For a review finding, ask the human which findings to fix and run /fix-findings with exactly the numbers they name (never numbers you chose). For any other edit the human asked for (a copy change, a merge resolution, new scope), run: sidecar.sh stamp release <branch> --reason \"<why>\" (sidecar.sh is in the references directory of the /pre-merge skill), make the edit, then re-run /pre-merge so the change is reviewed and the branch is stamped again."}' >&2
  exit 2
fi
# Record each write the skip marker alone let through, for the reviewer: not one
# another marker opened the gate for, or one the post-review clause decided.
if [ "$skip_counts" -eq 1 ] && [ ! -f "$CLAUDE_PROJECT_DIR/.claude/.review-stamped" ] && [ ! -f "$CLAUDE_PROJECT_DIR/.claude/.tdd-active" ] && [ ! -f "$CLAUDE_PROJECT_DIR/.claude/.lfg-active" ] && [ ! -f "$CLAUDE_PROJECT_DIR/.claude/.post-review-edit" ]; then echo "wrote=$FILE_PATH" >> "$CLAUDE_PROJECT_DIR/.claude/.tdd-skipped"; fi
exit 0
