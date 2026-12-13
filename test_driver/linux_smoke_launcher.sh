#!/bin/sh
# Keep the Flutter launch flags and output while collecting the child's status.
set -eu
: "${DESKTOP_SMOKE_LINUX_APP:?}" "${DESKTOP_SMOKE_LINUX_EXIT:?}"

"$DESKTOP_SMOKE_LINUX_APP" "$@" &
child=$!
trap 'kill -TERM "$child" 2>/dev/null || true' TERM INT HUP
status=0
wait "$child" || status=$?
printf '%s %s\n' "$child" "$status" > "$DESKTOP_SMOKE_LINUX_EXIT.tmp"
mv -- "$DESKTOP_SMOKE_LINUX_EXIT.tmp" "$DESKTOP_SMOKE_LINUX_EXIT"
exit "$status"
