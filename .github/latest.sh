#!/bin/bash
# Makes the release of tag $1 the one behind the README's download link:
# https://github.com/<owner>/<repo>/releases/latest/download/PlayerJournal.zip
# GitHub's "latest" skips prereleases, so a beta loses that mark here. Its name still says beta.
set -euo pipefail
tag=$1; export GH_REPO=$GITHUB_REPOSITORY
assets=$(gh release view "$tag" --json assets --jq '.assets[].name' 2>/dev/null) || { echo "$tag has no release yet"; exit 0; }
zip=$(grep -E "^PlayerJournal-$tag.*\.zip$" <<< "$assets" | grep -v nolib | head -1 || true)
[ -n "$zip" ] || { echo "$tag has no zip yet"; exit 0; }
if ! grep -qx "PlayerJournal.zip" <<< "$assets"; then
  dir=$(mktemp -d)
  gh release download "$tag" --pattern "$zip" --output "$dir/PlayerJournal.zip"
  gh release upload "$tag" "$dir/PlayerJournal.zip"
fi
gh release edit "$tag" --prerelease=false --latest
