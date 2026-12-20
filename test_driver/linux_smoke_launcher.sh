#!/bin/sh
# Keep the Flutter launch flags and output while collecting the child's status.
set -eu
: "${DESKTOP_SMOKE_LINUX_APP:?}" "${DESKTOP_SMOKE_LINUX_EXIT:?}"

# The Flutter driver can disconnect before GTK emits its last messages.
# Keep the original child PID and wait status, even on a fatal signal.
native_log="${DESKTOP_SMOKE_RESULT:-$DESKTOP_SMOKE_LINUX_EXIT}.native.log"
"$DESKTOP_SMOKE_LINUX_APP" "$@" 2>"$native_log" &
child=$!
trap 'kill -TERM "$child" 2>/dev/null || true' TERM INT HUP
status=0
wait "$child" || status=$?
cat "$native_log" >&2 || true
printf '%s %s\n' "$child" "$status" > "$DESKTOP_SMOKE_LINUX_EXIT.tmp"
mv -- "$DESKTOP_SMOKE_LINUX_EXIT.tmp" "$DESKTOP_SMOKE_LINUX_EXIT"
exit "$status"
