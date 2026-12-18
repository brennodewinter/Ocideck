#!/usr/bin/env bash
# The workflow pins the image digest. Reject a wrong target or package drift
# before running the build or desktop probes. No package downloads at job time.
set -euo pipefail

profile=${1:-}
case "$profile" in
  build|session) ;;
  diagnostics) profile=build ;;
  *) echo 'Usage: verify_linux_ci_image.sh build|session|diagnostics' >&2; exit 2 ;;
esac
metadata=/usr/share/ocideck-linux-ci
test "$(dpkg --print-architecture)" = amd64
test "$(cat "$metadata/profile")" = "$profile"
LC_ALL=C dpkg-query -W | cmp "$metadata/packages.tsv" -
for tool in xvfb-run xauth openbox xdotool xwininfo sway grim wtype Xwayland \
    dbus-run-session gnome-keyring-daemon tesseract node; do
  command -v "$tool" >/dev/null
done
python3 -c 'from PIL import Image'
pkg-config --print-errors --exists gtk+-3.0 x11 wayland-client
if [[ $profile == build ]]; then
  pkg-config --print-errors --exists liblzma libsecret-1 webkit2gtk-4.1 mpv \
      gstreamer-1.0 libpulse libpulse-simple ayatana-appindicator3-0.1
fi
echo "Verified Linux CI $profile image"
