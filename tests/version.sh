#!/bin/bash
# Prints the tag for the version in the files, such as v0.6.0 or v0.6.0-beta. Fails if the files disagree.
cd "$(dirname "$0")/.." || exit 1
field() { sed -n "s/^## $1: *//p" PlayerJournal.toc | tr -d '\r'; }
version=$(field Version) type=$(field X-Release-Type)
fail() { echo "::error::$1" >&2; exit 1; }
[[ $version =~ ^[0-9]+(\.[0-9]+)+$ ]] || fail "The version in PlayerJournal.toc is not a number like 1.2.3: $version"
grep -qF "ns.VERSION = \"$version\"" Core.lua || fail "Core.lua does not have version $version"
grep -qF "PLAYER JOURNAL $version," README.txt || fail "README.txt does not have version $version"
grep -qE "^## ${version//./\\.}[[:space:]]*$" CHANGELOG.md || fail "CHANGELOG.md has no section for $version"
case $type in
  release) echo "v$version" ;;
  beta) echo "v$version-beta" ;;
  *) fail "X-Release-Type in PlayerJournal.toc must be beta or release, not: $type" ;;
esac
