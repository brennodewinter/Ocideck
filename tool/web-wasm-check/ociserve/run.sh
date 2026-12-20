#!/usr/bin/env bash
# Run against a clean archive, never the developer's database or mail setup.
set -euo pipefail
umask 077
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../.." && pwd)
source_tree=${1:?Supply the path to the OciServe checkout}
revision=081caf60101d4c22d1880ffcb63151dc912899f0
deck=$(git -C "$root" rev-parse HEAD)
test -s "$root/build/web/index.html"
work=$(mktemp -d)
pg=()
if [[ $(id -u) == 0 ]]; then
  pg=(runuser -u postgres --)
  chown postgres "$work"
fi
pg_bin=$(pg_config --bindir)
export PATH="$pg_bin:$PATH"
# shellcheck disable=SC2329 # Invoked via EXIT trap.
cleanup() {
  if [[ -f $work/db/postmaster.pid ]]; then
    "${pg[@]}" "$pg_bin/pg_ctl" -D "$work/db" -m fast -w stop >/dev/null
  fi
  rm -rf -- "$work"
}
trap 'cleanup' EXIT
mkdir "$work/server"
git -C "$source_tree" archive "$revision" | tar -xf - -C "$work/server"
ln -s "$root/build/web" "$work/ocideck"
export KO_DATA_PATH="$work" JOURNEY_SCRIPT="$here/journey.cjs"
export TEST_POSTGRES_REQUIRED=1 TEST_POSTGRES_DSN="host=$work user=ociserve dbname=postgres sslmode=disable"
cd "$work"
"${pg[@]}" "$pg_bin/initdb" -D db -U ociserve -E UTF8 --locale=C --auth-local=trust --auth-host=reject --no-sync >/dev/null
"${pg[@]}" "$pg_bin/pg_ctl" -D db -l "$work/pg.log" -o "-h '' -k $work -F" -w start >/dev/null
cd server
cp "$here/journey_test.go" internal/api/ocideck_journey_test.go
# Add the assurance methods expected by the Files BFF to the local OIDC fixture.
python3 - <<'PY'
from pathlib import Path
mock = Path("internal/api/bff_mock_test.go")
text = mock.read_text()
needle = '"auth_time": now.Unix(),'
assert text.count(needle) == 1
mock.write_text(text.replace(needle, needle + ' "amr": []string{"pwd","otp","swk"},'))
PY
failed=0
for engine in chromium webkit; do
  echo "$engine OciDeck=$deck OciServe=$revision"
  # Even a failing test must never publish a URL, cookie, message or login code.
  echo "journey fixture"
  if ! ENGINE="$engine" go test -count=1 -timeout=5m -v -run '^TestFilesJourney$' ./internal/api 2>&1 |
      awk '/^journey [a-z-]+$/{print;fflush()} /^journey passed$/{ok=1} END{exit !ok}'; then
    echo "$engine failed"
    failed=1
  fi
done
exit "$failed"
