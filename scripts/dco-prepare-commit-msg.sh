#!/bin/sh
# Opt-in via ocideck.dcoSigner in de lokale Git-configuratie.
set -eu

signer=$(git config --local --get ocideck.dcoSigner) || exit 0
[ -n "$signer" ] || exit 0

author=$(git var GIT_AUTHOR_IDENT)
committer=$(git var GIT_COMMITTER_IDENT)
[ "${author%>*}>" = "$signer" ] && [ "${committer%>*}>" = "$signer" ] || exit 0

git interpret-trailers --in-place --if-exists addIfDifferent --if-missing add \
  --trailer "Signed-off-by: $signer" "$1"
