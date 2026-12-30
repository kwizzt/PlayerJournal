#!/bin/bash
# Prints the tag for the version in the files, such as v0.6.0 or v0.6.0-beta. Fails if the files disagree.
# Publishing uses this, so it also fails for a test build such as 0.6.0-test1. "version.sh --test" checks those.
cd "$(dirname "$0")/.." || exit 1
field() { sed -n "s/^## $1: *//p" PlayerJournal.toc | tr -d '\r'; }
version=$(field Version) type=$(field X-Release-Type)
fail() { echo "::error::$1" >&2; exit 1; }
[[ $version =~ ^[0-9]+(\.[0-9]+)+(-test[0-9]+)?$ ]] || fail "The version in PlayerJournal.toc is not a number like 1.2.3: $version"
next=${version%-test*} # the version this will be published as, which the changelog names
grep -qF "ns.VERSION = \"$version\"" Core.lua || fail "Core.lua does not have version $version"
grep -qF "PLAYER JOURNAL $version," README.txt || fail "README.txt does not have version $version"
grep -qE "^## ${next//./\\.}[[:space:]]*$" CHANGELOG.md || fail "CHANGELOG.md has no section for $next"
if [[ $version != "$next" ]]; then
  [[ $1 == --test ]] || fail "$version is a test build and is never published"
  echo "$version"
  exit
fi
case $type in
  release) echo "v$version" ;;
  beta) echo "v$version-beta" ;;
  *) fail "X-Release-Type in PlayerJournal.toc must be beta or release, not: $type" ;;
esac
