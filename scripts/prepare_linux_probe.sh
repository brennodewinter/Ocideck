#!/usr/bin/env bash
# Install probe tooling separately from the packaged application's dependencies.
set -euo pipefail
mode=${1:?Use appimage, debian13, elf, desktop, or native-sbom}
if command -v apt-get >/dev/null; then
  export DEBIAN_FRONTEND=noninteractive
  install=(apt-get install -y --no-install-recommends)
  desktop=(xvfb xauth fonts-dejavu-core dbus-daemon libglib2.0-bin gnome-keyring procps)
else
  install=(dnf install -y --setopt=install_weak_deps=False)
  desktop=(xorg-x11-server-Xvfb xorg-x11-xauth dejavu-sans-fonts dbus-daemon glib2 gnome-keyring procps-ng)
fi

case "$mode" in
  elf) "${install[@]}" binutils ;;
  native-sbom) command -v python3 >/dev/null || "${install[@]}" python3 ;;
  desktop) "${install[@]}" "${desktop[@]}" ;;
  debian13)
    if ! (
      # The probe container provides its own release metadata.
      # shellcheck source=/dev/null
      source /etc/os-release &&
        [[ "${ID:-}" == debian && "${VERSION_ID:-}" == 13 ]]
    ); then
      echo 'The Debian 13 probe requires a Debian 13 container' >&2
      exit 1
    fi
    "${install[@]}" libgtk-3-0t64 libsecret-1-0 liblzma5 libxmu6 libgomp1 libayatana-appindicator3-1 \
      libgles2 libegl1 libgl1-mesa-dri libegl-mesa0 libpulse0 libwebkit2gtk-4.1-0 libmpv2 \
      gstreamer1.0-plugins-base gstreamer1.0-plugins-good gstreamer1.0-libav
    ;;
  appimage)
    script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
    runtime=()
    while read -r package _; do
      [[ -n "$package" && "$package" != \#* ]] || continue
      runtime+=("$package")
    done < "$script_dir/release_consumers/appimage-runtime.txt"
    (( ${#runtime[@]} > 0 ))
    "${install[@]}" "${runtime[@]}"
    cache=$(ldconfig -p)
    if grep -Ei 'lib(ayatana|dbusmenu)' <<< "$cache"; then
      echo 'The AppImage consumer host supplies libraries that must come from AppDir' >&2
      exit 1
    fi
    ;;
  *) exit 2 ;;
esac
