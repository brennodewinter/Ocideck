#!/usr/bin/env bash
# Observe the packaged app in a fresh desktop session.
set -euo pipefail

evidence_root=${1:?An evidence directory is required}
shift
[[ $# -gt 0 ]] || { echo 'A launch command is required' >&2; exit 2; }
startup_seconds=${OCIDECK_PROBE_STARTUP_SECONDS:-20}
loader_seconds=${OCIDECK_PROBE_LOADER_SECONDS:-90}
settle_seconds=${OCIDECK_PROBE_SETTLE_SECONDS:-3}
session_seconds=45
flatpak_app=
if [[ "$1" == --flatpak ]]; then
  [[ $# -eq 1 ]] || { echo 'Use --flatpak for the installed system bundle' >&2; exit 2; }
  flatpak_app=com.dewinter.ocideck
  set -- flatpak --system run "$flatpak_app"
fi
[[ "$startup_seconds" =~ ^[1-9][0-9]?$ && "$loader_seconds" =~ ^[1-9][0-9]?$
   && "$settle_seconds" =~ ^[1-9][0-9]?$ ]] || exit 2

mkdir -p -- "$evidence_root"
evidence=$(mktemp -d "$evidence_root/start.XXXXXX")
profile=$(mktemp -d)
profile=$(cd -- "$profile" && pwd -P)
probe_pid=
session_ready="$evidence/session-ready"
log_dirs=("$profile/data/com.dewinter.ocideck/logs")
if [[ -n "$flatpak_app" ]]; then
  flatpak_data="$profile/.var/app/$flatpak_app/data"
  # path_provider uses the executable name when the application ID is unavailable.
  log_dirs=("$flatpak_data/$flatpak_app/logs" "$flatpak_data/ocideck/logs")
fi

snapshot_log() {
  local log_dir log
  for log_dir in "${log_dirs[@]}"; do
    for log in "$log_dir/ocideck.1.log" "$log_dir/ocideck.log"; do
      if [[ -f "$log" ]]; then cat -- "$log"; fi
    done
  done
}

# The EXIT trap calls this function.
# shellcheck disable=SC2329
finish() {
  local result=$?
  trap - EXIT
  if [[ -n "$probe_pid" ]]; then
    kill -TERM "$probe_pid" 2>/dev/null || true
    wait "$probe_pid" 2>/dev/null || true
  fi
  if (( result != 0 )); then
    cat "$evidence/stdout.log" "$evidence/stderr.log" "$evidence/ocideck.log" >&2
  fi
  if [[ -n "$flatpak_app" ]]; then
    # The Documents portal can still be releasing its FUSE mount after D-Bus exits.
    local document_mount="$profile/runtime/doc" cleanup_deadline=$((SECONDS + 5))
    while findmnt --kernel --nocanonicalize --mountpoint "$document_mount" >/dev/null; do
      if (( SECONDS >= cleanup_deadline )); then
        printf 'The Flatpak document portal did not release %s\n' "$document_mount" >&2
        (( result != 0 )) || result=1
        exit "$result"
      fi
      sleep 0.1
    done
  fi
  if ! rm -rf -- "$profile" && (( result == 0 )); then
    result=1
  fi
  exit "$result"
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

export HOME="$profile" XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config"
export XDG_CACHE_HOME="$profile/cache" XDG_STATE_HOME="$profile/state" XDG_RUNTIME_DIR="$profile/runtime"
unset DISPLAY WAYLAND_DISPLAY DBUS_SESSION_BUS_ADDRESS GNOME_KEYRING_CONTROL
export GDK_BACKEND=x11
mkdir -p -- "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_STATE_HOME"
install -d -m 0700 "$XDG_RUNTIME_DIR"

# The app reads Secret Service during startup. D-Bus activates the disposable
# session's provider before we launch, so a real keychain error stays fatal.
# The positional parameters below belong to the shell inside the session.
# shellcheck disable=SC2016
timeout --kill-after=3s "$((session_seconds + loader_seconds + startup_seconds + settle_seconds + 4))s" \
  xvfb-run -a -f "$profile/Xauthority" dbus-run-session -- bash -ec '
    ready=$1
    flatpak_app=$2
    shift 2
    gdbus call --session --timeout 5 --dest org.freedesktop.secrets \
      --object-path /org/freedesktop/secrets \
      --method org.freedesktop.DBus.Peer.Ping >/dev/null
    if [[ -n "$flatpak_app" ]]; then
      "$@" --webkit-smoke-test
    fi
    : > "$ready"
    exec "$@"
  ' linux-start-probe "$session_ready" "$flatpak_app" "$@" >"$evidence/stdout.log" 2>"$evidence/stderr.log" &
probe_pid=$!
session_deadline=$((SECONDS + session_seconds))
loader_deadline=0
start_deadline=0
frame_seen=0
settle_deadline=0
while kill -0 "$probe_pid" 2>/dev/null; do
  snapshot_log > "$evidence/ocideck.log"
  if (( loader_deadline == 0 )); then
    if [[ -f "$session_ready" ]]; then
      loader_deadline=$((SECONDS + loader_seconds))
    elif (( SECONDS >= session_deadline )); then
      echo 'The desktop session did not become ready by the deadline' >&2
      exit 1
    fi
  fi
  # The desktop session is ready before the native loader enters the app.
  if (( loader_deadline && !start_deadline && !frame_seen )) &&
      grep -Eq '^[^[:space:]]+ INFO opstart: main \(\+[0-9]+ ms\)$' "$evidence/ocideck.log"; then
    start_deadline=$((SECONDS + startup_seconds))
  fi
  if grep -Eq '^[^[:space:]]+ (ERROR |WARN opstart: nog geen eerste frame na 10 s($| ))' "$evidence/ocideck.log"; then
    echo 'OciDeck reported a startup error' >&2
    exit 1
  fi
  if (( frame_seen == 0 )) && grep -Eq '^[^[:space:]]+ INFO opstart: eerste frame \(\+[0-9]+ ms\)$' "$evidence/ocideck.log"; then
    frame_seen=1
    settle_deadline=$((SECONDS + settle_seconds))
  fi
  if (( frame_seen && SECONDS >= settle_deadline )); then
    echo "OciDeck rendered its first frame and stayed running. Evidence: $evidence"
    exit 0
  fi
  if (( !frame_seen && loader_deadline && !start_deadline && SECONDS >= loader_deadline )); then
    echo 'OciDeck did not log its application startup by the loader deadline' >&2
    exit 1
  fi
  if (( !frame_seen && start_deadline && SECONDS >= start_deadline )); then
    echo 'OciDeck did not record a first rasterized frame by the deadline' >&2
    exit 1
  fi
  sleep 0.25
done

snapshot_log > "$evidence/ocideck.log"
result=0
wait "$probe_pid" || result=$?
probe_pid=
echo "OciDeck or its desktop session exited early (status $result)" >&2
exit 1
