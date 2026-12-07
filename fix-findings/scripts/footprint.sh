#!/usr/bin/env bash
# footprint.sh — /fix-findings Step 1's footprint check: did a fix commit stay
# inside the paths its finding named?
#
# Usage: footprint.sh <fix-sha> [<named-path>...]
#   <fix-sha>     the SHA the fixer reported; it must be HEAD.
#   <named-path>  each path the finding's own text names, one argument each.
#
# Run from the repository the fix was committed in. Prints the fix commit's
# `git show --stat`, then `footprint: inside`, or `footprint: blocked: needs
# decision` and one indented line per path outside the finding. Exits 0 with a
# verdict. Prints `footprint check aborted: <reason>` on stderr and exits 1
# with no verdict when it cannot decide.
#
# What counts as inside is stated in fix-findings/SKILL.md Step 1, beside the
# call. scripts/test-prose-fix-disposition.sh § 6 runs that call under bash
# and zsh on planted fixes.
fp_abort() { echo "footprint check aborted: ${1}" >&2; exit 1; }
[ $# -ge 1 ] || fp_abort "usage: footprint.sh <fix-sha> [<named-path>...]"
FIX_SHA=$1
shift
NAMED=
[ $# -eq 0 ] || NAMED=$(printf '%s\n' "$@")
FULL=$(git rev-parse --verify -q "$FIX_SHA^{commit}") || fp_abort "$FIX_SHA is not a commit"
[ "$FULL" = "$(git rev-parse HEAD)" ] || fp_abort "$FIX_SHA is not HEAD"
if ! CHANGES=$(git -c core.quotePath=false show --format= --no-renames --name-status HEAD) || [ -z "$CHANGES" ]; then
  fp_abort "cannot read the paths $FIX_SHA changed"
fi
NUMSTAT=$(git -c core.quotePath=false show --format= --no-renames --numstat HEAD) \
  || fp_abort "cannot read the lines $FIX_SHA removed"
MANIFEST='(^|/)(package\.json|composer\.json|Cargo\.toml|go\.mod|Gemfile|pyproject\.toml|requirements[^/]*\.txt|pom\.xml|build\.gradle(\.kts)?|Package\.swift)$'
LOCKFILE='\.lock(b|file)?$|(^|/)(package-lock\.json|npm-shrinkwrap\.json|pnpm-lock\.yaml|go\.sum)$'
SCHEMA='(^|/)(migrations?|migrate)/|(^|/)(schema|structure)\.[^./]+$|\.(prisma|schema\.json)$'
TEST_NAME='(^|/)test[-_][^/]*$|[._-](test|spec)\.[^/]+$|[a-z]Test\.[A-Za-z]+$'
TEST_FILE="(^|/)(tests?|specs?|__tests__)/|$TEST_NAME"
OUTSIDE=$(printf '%s\n' "$CHANGES" | while IFS="$(printf '\t')" read -r KIND CHANGED; do
  if printf '%s\n' "$CHANGED" | grep -qE "$MANIFEST|$LOCKFILE"; then echo "  dependency manifest or lockfile: $CHANGED"
  elif printf '%s\n' "$CHANGED" | grep -qE "$SCHEMA"; then echo "  schema or migration: $CHANGED"
  elif [ "$KIND" = A ]; then
    printf '%s\n' "$CHANGED" | grep -qE "$TEST_FILE" || echo "  new non-test file: $CHANGED"
  elif printf '%s\n' "$NAMED" | grep -qxF -- "$CHANGED"; then :
  elif [ "$KIND" != D ] && printf '%s\n' "$CHANGED" | grep -qE "$TEST_NAME"; then
    REMOVED=$(printf '%s\n' "$NUMSTAT" | CHANGED="$CHANGED" awk -F '\t' '$(3) == ENVIRON["CHANGED"] { print $(2) }')
    [ "$REMOVED" = 0 ] || echo "  existing test changed, not only added to: $CHANGED"
  else echo "  not named by the finding: $CHANGED"
  fi
done)
git show --stat --format= HEAD
if [ -n "$OUTSIDE" ]; then
  echo "footprint: blocked: needs decision"
  printf '%s\n' "$OUTSIDE"
else
  echo "footprint: inside"
fi
