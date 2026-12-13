#!/usr/bin/env bash
# Merge the four single-ABI AARs into one and lay it out as a Maven repository.
# Usage: scripts/package-android.sh <dir with aar-<abi>/ folders> <output dir>
set -euo pipefail
in=$1
out=$2
. ./versions.env
version="${ANDROID_VERSION}-rtl${BUILD}"
artifact=android-sdk-opengl
aar=MapLibreAndroid-opengl-release.aar
abis=(arm64-v8a armeabi-v7a x86 x86_64)
dir="$out/org/maplibre/gl/$artifact/$version"
work=$(mktemp -d)
mkdir -p "$dir" "$work/base"
dir=$(realpath "$dir")

unzip -q "$in/aar-${abis[0]}/$aar" -d "$work/base"
for abi in "${abis[@]:1}"; do
  mkdir -p "$work/$abi"
  unzip -q "$in/aar-$abi/$aar" 'jni/*' -d "$work/$abi"
  cp -r "$work/$abi/jni/$abi" "$work/base/jni/"
done
for abi in "${abis[@]}"; do
  test -s "$work/base/jni/$abi/libmaplibre.so" || { echo "missing libmaplibre.so for $abi" >&2; exit 1; }
done
(cd "$work/base" && zip -q -r -X "$dir/$artifact-$version.aar" .)

# The POM of the upstream release, with our version. The dependencies are the same.
curl -fsSL "https://repo1.maven.org/maven2/org/maplibre/gl/$artifact/$ANDROID_VERSION/$artifact-$ANDROID_VERSION.pom" -o "$work/upstream.pom"
sed -e "0,/<version>$ANDROID_VERSION<\/version>/s//<version>$version<\/version>/" \
    -e '/published-with-gradle-metadata/d' "$work/upstream.pom" > "$dir/$artifact-$version.pom"
grep -q "<version>$version</version>" "$dir/$artifact-$version.pom"

(cd "$dir" && sha256sum "$artifact-$version.aar" "$artifact-$version.pom" > SHA256SUMS)
echo "version=$version"
unzip -l "$dir/$artifact-$version.aar" | grep 'jni/'
cat "$dir/SHA256SUMS"
