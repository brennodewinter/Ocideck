#!/bin/sh
set -eu
git config --global --add safe.directory "$GITHUB_WORKSPACE"
test "$(git rev-parse HEAD)" = "$GITHUB_SHA"
echo "Bron $GITHUB_SHA"
start=$(date +%s)
if make check-release-channels && python3 -m unittest discover -s test/python; then
  echo 'resultaat=groen' >> "$GITHUB_OUTPUT"
  echo "Testduur $(( $(date +%s) - start )) s"
else
  echo 'resultaat=rood' >> "$GITHUB_OUTPUT"
  exit 1
fi
