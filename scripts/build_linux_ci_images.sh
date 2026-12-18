#!/usr/bin/env bash
# Manual refresh, separate from a release. Use Docker's credential store for
# Pawprint. Review the receipt and pin both workflow references together.
set -euo pipefail

revision=${1:?Usage: build_linux_ci_images.sh FULL_GIT_SHA NEW_RECEIPT.json}
receipt=${2:?New receipt path required}
[[ $revision =~ ^[0-9a-f]{40}$ && ! -e $receipt && ! -L $receipt ]] || exit 2
root=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
context="$work/context"
mkdir "$context"
recipe=.forgejo/ci-image/linux-desktop.Dockerfile
git -C "$root" archive "$revision" .tool-versions "$recipe" \
  scripts/prepare_linux_probe.sh scripts/verify_linux_ci_image.sh | tar -xf - -C "$context"
[[ -z $(find "$context" -type l -print -quit) ]] || exit 1
flutter=$(sed -n 's/^flutter \([0-9.]*\)-stable$/\1/p' "$context/.tool-versions")
registry=pawprint.vigilis.online/librekat
[[ -n $flutter && $(sed -n '/^FROM /{p;q;}' "$context/$recipe") == "FROM $registry/ocideck-ci:flutter-$flutter@sha256:"* ]] || exit 1
tag="flutter-$flutter-$revision"
profiles=(session build)

# Verify both targets locally before the first publication.
for profile in "${profiles[@]}"; do
  image="$registry/ocideck-linux-$profile:$tag"
  docker buildx build --platform linux/amd64 --load --provenance=false \
    --metadata-file "$work/$profile-build.json" --target "$profile" --build-arg "SOURCE_REVISION=$revision" \
    -t "$image" -f "$context/$recipe" "$context"
  docker run --rm --platform linux/amd64 --network=none --pull=never -i \
    "$image" bash -s -- "$profile" < "$context/scripts/verify_linux_ci_image.sh"
done

for profile in "${profiles[@]}"; do
  repo="$registry/ocideck-linux-$profile"
  image="$repo:$tag"
  # An interrupted publication may have pushed one target already. Only
  # push a missing tag. An existing tag must match the local digest below.
  if ! docker manifest inspect "$image" >/dev/null 2>"$work/error"; then
    grep -Eq '^manifest unknown$|^no such manifest: ' "$work/error" || {
      cat "$work/error" >&2
      exit 1
    }
    docker push "$image"
  fi
  docker buildx imagetools inspect --raw "$image" > "$work/$profile.manifest"
  digest=$(python3 - "$work/$profile-build.json" "$work/$profile.manifest" <<'PY'
import hashlib, json, pathlib, sys
built = json.loads(pathlib.Path(sys.argv[1]).read_bytes())
manifest = pathlib.Path(sys.argv[2]).read_bytes()
digest = hashlib.sha256(manifest).hexdigest()
if 'sha256:' + digest != built['containerimage.digest']:
    raise SystemExit('Registry image does not match the local build')
print(digest)
PY
  )
  ref="$repo@sha256:$digest"
  docker pull --platform linux/amd64 "$ref"
  [[ $(docker image inspect --format '{{ index .Config.Labels "org.opencontainers.image.revision" }}' "$ref") == "$revision" ]] || exit 1
  docker run --rm --platform linux/amd64 --network=none --pull=never -i \
    "$ref" bash -s -- "$profile" < "$context/scripts/verify_linux_ci_image.sh"
  echo "$ref" > "$context/$profile.ref"
done

python3 - "$context" "$revision" "$receipt" "$recipe" <<'PY'
import hashlib, json, pathlib, sys
context, source, output, recipe = sys.argv[1:]
work = pathlib.Path(context)
files = (recipe, 'scripts/prepare_linux_probe.sh', 'scripts/verify_linux_ci_image.sh')
images = {key: (work / (key + '.ref')).read_text().strip() for key in ('session', 'build')}
hashes = {path: hashlib.sha256((work / path).read_bytes()).hexdigest() for path in files}
with open(output, 'x') as out:
    json.dump(dict(schema=1, source=source, images=images, sha256=hashes), out, sort_keys=True, indent=2)
    out.write('\n')
PY
