#!/bin/sh
set -eu

if [ "$#" -ne 2 ]; then
  echo 'Usage: build_validator_release.sh <amd64|arm64> <output-directory>' >&2
  exit 64
fi

case "$1" in
  amd64) dart_arch=x64 ;;
  arm64) dart_arch=arm64 ;;
  *) echo 'Supported architectures are amd64 and arm64.' >&2; exit 64 ;;
esac
architecture=$1
mkdir -p "$2"
output=$(cd "$2" && pwd)
package_dir=$(cd "$(dirname "$0")/.." && pwd)
root=$(git -C "$package_dir" rev-parse --show-toplevel)
package_path=packages/ocideck_form_core
if [ -n "$(git -C "$root" status --porcelain -- "$package_path")" ]; then
  echo 'Commit the form core sources before packaging a release.' >&2
  exit 64
fi
revision=$(git -C "$root" rev-parse HEAD)
short_revision=$(git -C "$root" rev-parse --short=12 HEAD)
build_dir=$(mktemp -d)
trap 'rm -rf "$build_dir"' EXIT HUP INT TERM

name=ocideck-form-validator-v1-linux-${architecture}-${short_revision}
source_name=ocideck-form-validator-v1-source-${short_revision}
mkdir "$build_dir/$name"
(
  cd "$package_dir"
  dart pub get --enforce-lockfile
  dart compile exe --target-os=linux --target-arch="$dart_arch" \
    -o "$build_dir/$name/ocideck-form-validator" bin/ocideck_form_validator.dart
  cp LICENSE README.md "$build_dir/$name/"
)
printf '%s\n' "$revision" > "$build_dir/$name/REVISION"
git -C "$root" archive --format=tar.gz --prefix="$source_name/" \
  -o "$build_dir/$source_name.tar.gz" "$revision" \
  .tool-versions LICENSE.md docs/design/FORM_INTAKE.md "$package_path"
tar -czf "$build_dir/$name.tar.gz" -C "$build_dir" "$name"
(
  cd "$build_dir"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$name.tar.gz" "$source_name.tar.gz"
  else
    shasum -a 256 "$name.tar.gz" "$source_name.tar.gz"
  fi
) > "$build_dir/$name.SHA256SUMS"
mv "$build_dir/$name.tar.gz" "$build_dir/$source_name.tar.gz" \
  "$build_dir/$name.SHA256SUMS" "$output/"
