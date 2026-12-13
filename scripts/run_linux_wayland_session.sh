#!/usr/bin/env bash
set -euo pipefail
: "${1:?A command is required}"

runtime=$(mktemp -d)
compositor=''
trap '
  if [[ -n "$compositor" ]]; then
    kill "$compositor" 2>/dev/null || true
    wait "$compositor" 2>/dev/null || true
  fi
  rm -rf -- "$runtime"
' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

export XDG_RUNTIME_DIR="$runtime" XDG_SESSION_TYPE=wayland
export GDK_BACKEND=wayland LIBGL_ALWAYS_SOFTWARE=1
# The lifecycle journey checks process shutdown. Flutter's OpenGL paths on
# this virtual display can crash in Mesa or the GTK embedder during teardown.
export FLUTTER_LINUX_RENDERER=software
unset DISPLAY WAYLAND_DISPLAY
cat > "$runtime/sway.conf" <<'EOF'
output HEADLESS-1 mode --custom 1600x1000
seat seat0 fallback true
xwayland disable
EOF
WLR_BACKENDS=headless WLR_HEADLESS_OUTPUTS=1 WLR_RENDERER=pixman \
  WLR_LIBINPUT_NO_DEVICES=1 sway -c "$runtime/sway.conf" > "$runtime/sway.log" 2>&1 &
compositor=$!

for (( attempt=0; attempt<100; attempt++ )); do
  for socket in "$runtime"/wayland-*; do
    if [[ -S "$socket" ]]; then
      export WAYLAND_DISPLAY="${socket##*/}"
      "$@"
      exit
    fi
  done
  kill -0 "$compositor" 2>/dev/null || break
  sleep 0.1
done
cat "$runtime/sway.log" >&2
exit 1
