#!/bin/sh
# Beide runners controleren de kopie van de oorspronkelijke run.
set -eu
git config --global --add safe.directory "$GITHUB_WORKSPACE"
if [ "$(git rev-parse HEAD)" != "$GITHUB_SHA" ]; then
  echo 'De werkkopie wijkt af van de vastgelegde bron.' >&2
  exit 1
fi
echo "Bron $GITHUB_SHA"
run_checks() {
  case "${LINUX_EXTRA_SUITE:-source}" in
    source)
      make check-release-channels && python3 -m unittest discover -s test/python
      ;;
    flutter)
      # Dezelfde gebruiker en limieten als in de Linux-poort. Elke job krijgt
      # een nieuwe werkkopie en bouwt zijn eigen native afhankelijkheden.
      export PUB_CACHE=/home/ubuntu/.pub-cache
      install -d -o ubuntu -g ubuntu "$PUB_CACHE" || return 1
      chown -R ubuntu:ubuntu "$GITHUB_WORKSPACE" "$PUB_CACHE" \
        /opt/flutter/packages/flutter_tools/.dart_tool || return 1
      runuser --user ubuntu --preserve-environment -- env \
        HOME=/home/ubuntu CMAKE_BUILD_PARALLEL_LEVEL=2 sh -ec '
          make check-toolchain
          flutter pub get
          make test-unit-suite TEST_JOBS=4 TEST_TIMEOUT=3m
        '
      ;;
    *) echo 'Onbekende Linux-controle.' >&2; return 1 ;;
  esac
}

start=$(date +%s)
if run_checks; then
  echo 'resultaat=groen' >> "$GITHUB_OUTPUT"
  echo "Testduur $(( $(date +%s) - start )) s"
else
  echo 'resultaat=rood' >> "$GITHUB_OUTPUT"
  exit 1
fi
