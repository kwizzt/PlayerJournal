#!/bin/bash
# Packages the test build in folder $2 with the packager in folder $1 and sends it to CurseForge as an Alpha.
# VERSION is the build that was asked for, such as 0.10.0-test2. Unless UPLOAD is "true" nothing is sent.
set -euo pipefail
packager=$1 build=$2
fail() { echo "::error::$1" >&2; exit 1; }

[[ $VERSION =~ ^[0-9]+(\.[0-9]+)+-test[0-9]+$ ]] || fail "Only a test build such as 0.10.0-test2 can be an Alpha, not: $VERSION"
found=$(bash "$build/tests/version.sh" --test)
[[ $found == "$VERSION" ]] || fail "Asked for $VERSION, but the files there say $found"

# The packager only makes a GitHub release for a tag and with a GitHub token. An Alpha gets neither.
unset GH_API_TOKEN GITHUB_API_TOKEN GITHUB_OAUTH
package() {
  GITHUB_ACTIONS=true GITHUB_OUTPUT=$info bash "$packager/release.sh" -t "$build" -n "{package-name}-$VERSION:$VERSION" "$@"
}

info=$(mktemp)
package -d
# The packager takes the type from the tag, and calls a commit without one an Alpha
type=$(sed -n 's/^release_type=//p' "$info")
[[ $type == alpha ]] || fail "The packager would send $VERSION as \"$type\", not as alpha"
echo "$VERSION is packaged. Its release type on CurseForge: $type"

if [[ ${UPLOAD:-} != true ]]; then
  echo "::notice::Dry run: $VERSION would go to CurseForge as $type. Nothing was uploaded."
  exit
fi
# without a token the packager skips the upload and still succeeds
[[ -n ${CF_API_TOKEN:-} ]] || fail "The CF_API_KEY secret is missing"
package
echo "::notice::$VERSION was sent to CurseForge as $type."
