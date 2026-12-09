#!/usr/bin/env bash
# Install or extract one trusted build artifact inside its consumer image.
set -euo pipefail
[[ $# -eq 3 ]] || { echo 'Usage: probe_linux_package.sh PROFILE ARTIFACT EVIDENCE_DIR' >&2; exit 2; }
profile=$1
artifact=$(realpath -- "$2")
test -f "$artifact"
mkdir -p -- "$3"
evidence=$(realpath -- "$3")
helpers=$(cd -- "$(dirname -- "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export DEBIAN_FRONTEND=noninteractive

if [[ "$profile" != rpm ]]; then apt-get update; fi
case "$profile" in
  deb)
    apt-get install -y "$artifact"
    root=/usr/lib/ocideck
    launch=(ocideck)
    ;;
  rpm)
    dnf install -y "$artifact"
    root=/usr/lib/ocideck
    launch=(ocideck)
    ;;
  appimage)
    "$helpers/prepare_linux_probe.sh" appimage
    cd -- "$work"
    cp -- "$artifact" ocideck.AppImage
    chmod +x ocideck.AppImage
    ./ocideck.AppImage --appimage-extract >/dev/null
    root="$work/squashfs-root"
    launch=("$root/AppRun")
    ;;
  tar|debian13)
    if [[ "$profile" = debian13 ]]; then "$helpers/prepare_linux_probe.sh" debian13; fi
    tar -xzf "$artifact" -C "$work"
    shopt -s nullglob
    roots=("$work"/ocideck-*/)
    [[ ${#roots[@]} -eq 1 ]] || { echo 'Expected one OciDeck bundle' >&2; exit 1; }
    root=${roots[0]%/}
    launch=("$root/ocideck")
    ;;
  *) exit 2 ;;
esac
test -x "$root/ocideck"

if [[ -n "${NATIVE_SBOM_SOURCE:-}" && -f "$NATIVE_SBOM_SOURCE/sbom/native-release.json" ]]; then
  # Both the inventory and the embedded SBOM must match the frozen source.
  "$helpers/prepare_linux_probe.sh" native-sbom
  installed=()
  case "$profile" in
    deb) dpkg-query -L ocideck > "$work/installed.txt" ;;
    rpm) rpm -ql ocideck > "$work/installed.txt" ;;
  esac
  if [[ -f "$work/installed.txt" ]]; then
    installed=(--installed-files "$work/installed.txt")
  fi
  python3 "$helpers/../tool/check_native_release_sbom.py" \
    --inventory "$NATIVE_SBOM_SOURCE/sbom/native-release.json" "${installed[@]}" linux-x64 "$root"
  cmp "$root/share/doc/ocideck/components.cdx.json" "$NATIVE_SBOM_SOURCE/sbom/ocideck.cdx.json"
fi

"$helpers/prepare_linux_probe.sh" elf
elf_profile=standard
if [[ "$profile" = appimage ]]; then elf_profile=appimage; fi
"$helpers/check_linux_runtime_elf.sh" "$root" "$elf_profile" 2>&1 | tee "$evidence/elf.log"
# libmpv is loaded on demand, so the application's ELF closure omits it.
mpv=$(ldconfig -p | awk '$1 == "libmpv.so.2" && !found { print $NF; found = 1 }')
[[ -n "$mpv" ]] || { echo 'No host libmpv.so.2' >&2; exit 1; }
ldd -r "$mpv" 2>&1 | tee "$evidence/mpv.log"
if grep -E 'undefined symbol:|not found' "$evidence/mpv.log"; then
  echo 'The host libmpv and its dependencies are incompatible' >&2
  exit 1
fi
"$helpers/prepare_linux_probe.sh" desktop
"$helpers/linux_start_probe.sh" "$evidence" "${launch[@]}"
