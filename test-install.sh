#!/usr/bin/env bash
# Test the committed package from an independent, disposable Blood project.
set -euo pipefail
cd "$(dirname "$0")"
blood=${BLOOD_REAL:-blood}
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export BOILER_REMOTE=never BLOOD_PKG_ALLOW_LOCAL=1
rev=$(git rev-parse HEAD)
cat > "$tmp/package.blood" <<MANIFEST
Package {
    name: "example"
    entry: "example.main"
    deps: [Dep { name: "ulid", caps: [.Clock, .Random], source: .Git {
        url: "file://$PWD", rev: "$rev"
    } }]
}
MANIFEST
cp example/main.blood "$tmp/"
cd "$tmp"
"$blood" pkg lock
"$blood" build --dev example.main -o example
./example | python3 -c '
import re, sys
first, second = sys.stdin.read().splitlines()
for value in (first, second):
    assert re.fullmatch(r"[0-7][0-9A-HJKMNP-TV-Z]{25}", value)
assert first < second
'
