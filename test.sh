#!/usr/bin/env bash
# Makes a temporary repo with fake dates and checks git-author-log.
set -eo pipefail

here=$(cd "$(dirname "$0")" && pwd)
export PATH="$here:$PATH" TZ=UTC
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com

repo=$(mktemp -d)
trap 'rm -rf "$repo"' EXIT
cd "$repo"
git init -q -b main

# commit <message> <author date> <committer date>
commit() {
  GIT_AUTHOR_DATE="$2 12:00:00 +0000" GIT_COMMITTER_DATE="$3 12:00:00 +0000" \
    git commit -q --allow-empty -m "$1"
}

failed=0
# check <test name> <expected> <real result>
check() {
  if [ "$2" = "$3" ]; then
    echo "PASS: $1"
  else
    echo "FAIL: $1"
    echo "  expected: $2"
    echo "  got:      $3"
    failed=1
  fi
}

# Runs the tool and puts the commit messages on one line.
messages() { git author-log --format=%s "$@" | paste -sd ' ' -; }

#       message   author date  committer date
commit  A         2026-12-01   2026-12-01
commit  B         2026-12-15   2026-12-15
commit  C         2026-12-05   2026-12-20   # old work, committed again later
commit  D         2026-12-21   2026-12-21

check "normal git log uses the committer date" "D C" \
  "$(git log --format=%s --since='2026-12-18 00:00' | paste -sd ' ' -)"
check "--since uses the author date" "D" "$(messages --since='2026-12-18 00:00')"
check "it does not stop at an old commit (C)" "D B" "$(messages --since='2026-12-10 00:00')"
check "--until uses the author date" "C A" "$(messages --until='2026-12-10 00:00')"
check "--after uses the author date" "D" "$(messages --after='2026-12-18 00:00')"
check "--before uses the author date" "C A" "$(messages --before='2026-12-10 00:00')"
check "--since and --until work together" "C B" \
  "$(messages --since='2026-12-03 00:00' --until='2026-12-18 00:00')"
check "no match gives empty output" "" "$(messages --since='2026-12-25 00:00')"
check "no dates shows everything" "D C B A" "$(messages)"

git switch -q -c other HEAD~3
commit  E         2026-12-22   2026-12-22
# HEAD is "other" here (E A), so C can only come from --branches.
check "--branches does not show a branch tip outside the dates" "C A" \
  "$(messages --until='2026-12-10 00:00' --branches)"
git switch -q main
check "a branch name works" "E" "$(messages --since='2026-12-18 00:00' other)"
check "--all looks at every branch" "E D" "$(messages --since='2026-12-18 00:00' --all)"

# The tag is on E, so it can only find E and A.
git tag v1 other
check "--tags does not show a tag outside the dates" "A" \
  "$(messages --until='2026-12-10 00:00' --tags)"

if git author-log --since 2>/dev/null; then code=0; else code=$?; fi
check "--since without a date gives an error" "1" "$code"

# Options with the value in the next argument, like "-n 1".
# F comes after the tests above, so their results do not change.
GIT_AUTHOR_NAME=Scott commit  F  2026-12-23  2026-12-23
check "-n 1 shows only 1 commit" "F" "$(messages -n 1)"
check "-n1 still works" "F" "$(messages -n1)"
check "--author with a separate value works" "F" "$(messages --author Scott)"
check "--format with a separate value works" "F D" \
  "$(git author-log --since='2026-12-18 00:00' --format %s | paste -sd ' ' -)"

if git author-log -n 2>/dev/null; then code=0; else code=$?; fi
check "-n without a value gives an error" "1" "$code"

[ "$failed" -eq 0 ] && echo "All tests passed."
exit "$failed"
