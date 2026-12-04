#!/usr/bin/env bash
# Bouw uitsluitend het gekozen kanaal; deze route publiceert niets.
set -euo pipefail
TAG="${1:?tag vereist}"
SHA="${2:?volledige bron-SHA vereist}"
REF="${3:?vaste kandidaatref vereist}"
CHANNEL="${4:?kanaal vereist}"
PHASE="${5:-full}"
python3 - "$TAG" "$SHA" "$CHANNEL" "$PHASE" <<'PY'
import sys
import re
tag, sha, channel, phase = sys.argv[1:]
shared = ('linux-tar', 'linux-deb', 'linux-rpm', 'linux-appimage')
if not re.fullmatch(r'v(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)', tag):
    raise ValueError('invalid tag')
if not re.fullmatch(r'[0-9a-f]{40}', sha) or sha == '0' * 40:
    raise ValueError('source must be a nonzero full lowercase commit SHA')
if channel not in (*shared, 'web', 'linux-debian12', 'linux-flatpak'):
    raise ValueError('unsupported independent channel')
if phase != 'full' and (channel not in shared or phase not in ('bundle', 'package')):
    raise ValueError('unsupported channel build phase')
PY
[[ "$REF" == "codex/release-candidate-${TAG}-${SHA}" ]] || { echo 'Onjuiste vaste kandidaatref' >&2; exit 1; }
[[ "$(git rev-parse HEAD)" == "$SHA" ]] || { echo 'Checkout wijkt af van bron-SHA' >&2; exit 1; }
expected_ref="refs/heads/$REF"
for attempt in 1 2 3; do
  if remote_ref="$(git -c http.lowSpeedLimit=1 -c http.lowSpeedTime=20 ls-remote --exit-code origin "$expected_ref")" &&
      [[ -n "$remote_ref" ]]; then
    [[ "$remote_ref" == "$SHA"$'\t'"$expected_ref" ]] ||
      { echo 'Kandidaatref wijkt af van bron-SHA' >&2; exit 1; }
    break
  fi
  if [[ "$attempt" == 3 ]]; then
    echo 'Kandidaatref op Pawprint bleef onleesbaar' >&2
    exit 1
  fi
  echo 'Kandidaatref tijdelijk onleesbaar, probeer opnieuw' >&2
  sleep "$attempt"
done
[[ "$(sed -n 's/^version: \([^+]*\).*/\1/p' pubspec.yaml)" == "${TAG#v}" ]] || { echo 'Bronversie wijkt af' >&2; exit 1; }
# Nieuwe jobwerkmap vereist: oude bestanden mogen niet als bouwresultaat meetellen.
[[ ! -e dist ]] || { echo 'dist moet afwezig zijn' >&2; exit 1; }
# Twee compilatietaken binnen de containerquota; Debian controleert zijn eigen SDK.
export CMAKE_BUILD_PARALLEL_LEVEL=2
if [[ "$CHANNEL" != linux-debian12 && "$PHASE" != package ]]; then
  make check-toolchain
fi
case "$CHANNEL" in
  web)
    make check-web
    mkdir dist
    tar -C build/web -czf "dist/ocideck-web-${TAG#v}.tar.gz" .
    ;;
  linux-debian12)
    scripts/build_debian12_release.sh "${TAG#v}"
    ;;
  linux-tar|linux-deb|linux-rpm|linux-appimage|linux-flatpak)
    bundle=build/linux/x64/release/bundle
    if [[ "$PHASE" = package ]]; then
      python3 "$(dirname "$0")/linux_source_bundle.py" verify "$bundle" --revision "$SHA" --version "${TAG#v}"
      cmp "$bundle/share/doc/ocideck/components.cdx.json" sbom/ocideck.cdx.json
    else
      # build-linux checks the SBOM before Flutter initializes a clean checkout.
      flutter pub get --enforce-lockfile
      bash "$(dirname "$0")/run_release_linux_build.sh" make build-linux
      # Keep the optional standalone archive outside dist: channels have disjoint asset ownership.
      python3 scripts/linux_source_bundle.py stage "$PWD" "$bundle" build/linux-source-archives "${TAG#v}"
      if [[ "$PHASE" = bundle ]]; then
        exit 0
      fi
    fi
    mkdir dist
    if [[ "$CHANNEL" == linux-tar ]]; then
      tar -C build/linux/x64/release --transform "s,^bundle,ocideck-${TAG#v}," -czf "dist/ocideck-linux-x64-${TAG#v}.tar.gz" bundle
    else
      FORMATS="${CHANNEL#linux-}" scripts/package_linux.sh "${TAG#v}"
    fi
    ;;
  *) echo "Kanaal $CHANNEL heeft nog geen onafhankelijke bouwroute; gebruik de bestaande volledige workflow." >&2; exit 1 ;;
esac
