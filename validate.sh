#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
check() {
    local name=$1
    shift
    timeout 150 godot --headless --path . "$@" 2>&1 | tee "$tmp/$name.log"
    if grep -E 'ERROR:|Parse Error' "$tmp/$name.log"; then exit 1; fi
}
check import --editor --import
check game --script res://game.gd --check-only
check scene --quit-after 5
export SV_TEST=1 XDG_DATA_HOME="$tmp/test-data"
check chapter --script tests/chapter.gd
grep -q '^PASS:' "$tmp/chapter.log"
check route --fixed-fps 60 --script tests/route.gd
grep -q '^ROUTE 11 .*talk' "$tmp/route.log"
export XDG_DATA_HOME="$tmp/test-slots"
check slots --script tests/slots.gd
grep -q '^PASS:' "$tmp/slots.log"
