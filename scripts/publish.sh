#!/usr/bin/env bash
# Publish one build: the Swift package file on main, the Maven files on the
# `maven` branch, and a GitHub release with every file.
# Usage: scripts/publish.sh <maven dir> <xcframework dir>
# Needs GH_TOKEN and GITHUB_REPOSITORY, and a full clone with push rights.
set -euo pipefail
maven=$(realpath "$1")
ios=$(realpath "$2")
. ./versions.env
android_version="${ANDROID_VERSION}-rtl${BUILD}"
tag="android-${ANDROID_VERSION}-ios-${IOS_VERSION}-rtl${BUILD}"
repo_url="https://github.com/${GITHUB_REPOSITORY}"

# The files were built from the commit this workflow run started on. If main has other
# versions or patches by now, the names written below would not match the files.
if [ -n "${GITHUB_SHA:-}" ] && ! git diff --quiet "$GITHUB_SHA" HEAD -- versions.env patches; then
  echo "main changed versions.env or patches since this run started. Run the workflow again." >&2
  exit 1
fi
test -s "$maven/org/maplibre/gl/android-sdk-opengl/$android_version/android-sdk-opengl-$android_version.aar" \
  || { echo "the Maven files are not version $android_version" >&2; exit 1; }
test -s "$ios/checksum.txt" && test -s "$ios/MapLibre.dynamic.xcframework.zip" \
  || { echo "the iOS files are missing" >&2; exit 1; }

if gh release view "$tag" >/dev/null 2>&1; then
  echo "release $tag exists already. Raise BUILD in versions.env." >&2
  exit 1
fi

git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"

checksum=$(cat "$ios/checksum.txt")
cat > Package.swift <<SWIFT
// swift-tools-version:5.3
// Written by scripts/publish.sh for $tag. Do not edit by hand.
import PackageDescription

let package = Package(
    name: "MapLibre Native",
    products: [
        .library(
            name: "MapLibre",
            targets: ["MapLibre"])
    ],
    dependencies: [
    ],
    targets: [
        .binaryTarget(
            name: "MapLibre",
            url: "$repo_url/releases/download/$tag/MapLibre.dynamic.xcframework.zip",
            checksum: "$checksum")
    ]
)
SWIFT
git add Package.swift
git commit -q -m "Swift package for $tag"
git push -q origin HEAD:main
main_sha=$(git rev-parse HEAD)

tree=$(mktemp -d)
if git ls-remote --exit-code --heads origin maven >/dev/null 2>&1; then
  git fetch -q origin maven
  git worktree add -q "$tree" FETCH_HEAD
  git -C "$tree" checkout -q -B maven
else
  git worktree add -q --detach "$tree"
  git -C "$tree" checkout -q --orphan maven
  git -C "$tree" rm -q -rf .
fi
cp -r "$maven"/. "$tree"/
git -C "$tree" add -A
git -C "$tree" commit -q -m "Maven files for $tag"
git -C "$tree" push -q origin maven
maven_sha=$(git -C "$tree" rev-parse HEAD)

aar_dir="$maven/org/maplibre/gl/android-sdk-opengl/$android_version"
notes=$(mktemp)
cat > "$notes" <<NOTES
MapLibre Native Android $ANDROID_VERSION and iOS $IOS_VERSION, built from upstream commit $UPSTREAM_SHA with the patches of this repository.

Android
- Maven repository: https://raw.githubusercontent.com/${GITHUB_REPOSITORY}/$maven_sha
- Dependency: org.maplibre.gl:android-sdk-opengl:$android_version

iOS
- Swift package: $repo_url at revision $main_sha
- Checksum of MapLibre.dynamic.xcframework.zip: $checksum
NOTES
gh release create "$tag" --target "$main_sha" --title "$tag" --notes-file "$notes" \
  "$ios/MapLibre.dynamic.xcframework.zip" \
  "$ios/MapLibre_ios_device.framework.dSYM.zip" \
  "$aar_dir/android-sdk-opengl-$android_version.aar" \
  "$aar_dir/android-sdk-opengl-$android_version.pom" \
  "$aar_dir/SHA256SUMS"

cat "$notes" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
