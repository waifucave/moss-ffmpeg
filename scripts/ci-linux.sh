#!/bin/sh
# Runs inside the Alpine (musl) container: build, test and report one Linux platform, fully static.
# Usage: ci-linux.sh <platform>   (the repo is the current folder; src/ and fixtures/ are already there)
set -eu
platform=$1
apk add --no-cache bash build-base zlib-dev zlib-static nasm xz tar jq file curl >/dev/null
version=$(jq -r .ffmpeg release.json)
bash scripts/build.sh "$platform" "src/ffmpeg-$version.tar.xz" out
mkdir -p "out/test-$platform"
tar -xzf "out/ffmpeg-$platform.tar.gz" -C "out/test-$platform"
bash scripts/linkcheck.sh "$platform" "out/test-$platform"
bash scripts/rows.sh "out/test-$platform" fixtures "out/rows-$platform"
