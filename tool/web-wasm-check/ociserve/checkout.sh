#!/usr/bin/env bash
# Keep the read-only deploy key outside the checkout and all later build steps.
set -euo pipefail
umask 077
: "${OCISERVE_READ_KEY:?OciServe read key is required}"
target=${1:?Supply an empty destination}
revision=081caf60101d4c22d1880ffcb63151dc912899f0
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
printf '%s' "$OCISERVE_READ_KEY" | base64 --decode >"$tmp/key"
unset OCISERVE_READ_KEY SSH_AUTH_SOCK
cat >"$tmp/known_hosts" <<'HOST'
[pawprint.vigilis.online]:2222 ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINlq6vxxxW5NTbj8BixXpxv+7rmjemKHySR81SVKwpEI
HOST
mkdir "$target"
git init -q "$target"
export GIT_SSH_COMMAND="ssh -F /dev/null -i '$tmp/key' -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=yes -o UserKnownHostsFile='$tmp/known_hosts' -o GlobalKnownHostsFile=/dev/null"
git -C "$target" fetch --quiet --depth=1 --no-tags ssh://git@pawprint.vigilis.online:2222/brenno/OciServe.git "$revision"
test "$(git -C "$target" rev-parse FETCH_HEAD)" = "$revision"
git -C "$target" checkout -q --detach FETCH_HEAD
