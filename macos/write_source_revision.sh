#!/bin/sh
set -eu

[ "$CONFIGURATION" = Debug ] || exit 0

# Look up HEAD on every build, including when the source tree is unchanged.
# Worktrees have a .git file where the primary checkout has a directory.
checkout="$PROJECT_DIR/.."
revision=
if [ -e "$checkout/.git" ]; then
  revision=$(git -C "$checkout" rev-parse --short=10 --verify HEAD 2>/dev/null) || revision=
fi

output="$SCRIPT_OUTPUT_FILE_0"
if [ -f "$output" ] && [ "$(cat "$output")" = "$revision" ]; then
  exit 0
fi
mkdir -p "$(dirname "$output")"
printf '%s\n' "$revision" > "$output"
