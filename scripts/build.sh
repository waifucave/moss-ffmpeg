#!/usr/bin/env bash
# Usage: build.sh <platform> <source tarball> <outdir>
# platform: darwin-arm64 | linux-x64 | linux-arm64 | win32-x64
# Configures with flags/configure-flags.txt plus the platform's toolchain flags, builds ffmpeg and
# ffprobe, and writes <outdir>/ffmpeg-<platform>.tar.gz (flat: the two programs and four text files).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib.sh"
root=$(cd "$here/.." && pwd)
platform=$1; tarball=$(cd "$(dirname "$2")" && pwd)/$(basename "$2"); out=$3
mkdir -p "$out"; out=$(cd "$out" && pwd)
version=$(jq -r .ffmpeg "$root/release.json")
work=$(mktemp -d)
tar -xJf "$tarball" -C "$work"
src=$work/ffmpeg-$version

read -r -a flags <<< "$(grep -v '^[[:space:]]*#' "$root/flags/configure-flags.txt" | tr '\n' ' ')"
exe=""; strip=strip
case "$platform" in
  linux-x64|linux-arm64) extra=(--extra-ldflags=-static --pkg-config-flags=--static) ;;
  darwin-arm64)
    export MACOSX_DEPLOYMENT_TARGET=14.0
    extra=(--arch=arm64 --extra-cflags=-mmacosx-version-min=14.0 --extra-ldflags=-mmacosx-version-min=14.0)
    strip="strip -x" ;;
  win32-x64)
    exe=.exe; strip=x86_64-w64-mingw32-strip
    extra=(--arch=x86_64 --target-os=mingw32 --cross-prefix=x86_64-w64-mingw32- --extra-ldflags=-static) ;;
  *) echo "unknown platform $platform"; exit 2 ;;
esac

mkdir "$work/build"; cd "$work/build"
echo "== configure"
"$src/configure" "${flags[@]}" "${extra[@]}" || { tail -60 ffbuild/config.log; exit 1; }
echo "== make"
make -j"$(nproc_)"
$strip "ffmpeg$exe" "ffprobe$exe"
if [ "$platform" = darwin-arm64 ]; then codesign --force -s - ffmpeg ffprobe; fi

stage=$out/stage-$platform
rm -rf "$stage"; mkdir -p "$stage"
cp "ffmpeg$exe" "ffprobe$exe" "$stage/"
chmod 0755 "$stage/ffmpeg$exe" "$stage/ffprobe$exe"
cp "$src/COPYING.LGPLv2.1" "$stage/LICENSE.LGPL-2.1"
printf 'FFmpeg %s\n./configure %s\n' "$version" "${flags[*]} ${extra[*]}" > "$stage/CONFIGURE.txt"
sum=$(sha256 "$tarball")
cat > "$stage/SOURCE.txt" <<EOT
FFmpeg $version, built unmodified from its official source tarball:
  https://ffmpeg.org/releases/ffmpeg-$version.tar.xz
SHA-256 of ffmpeg-$version.tar.xz: $sum
The exact source tarball (and its signature, ffmpeg-$version.tar.xz.asc) is attached to the same
release of https://github.com/waifucave/moss-ffmpeg as this archive, together with the build scripts.
FFmpeg is licensed under the LGPL version 2.1 or later (see LICENSE.LGPL-2.1).
EOT
bash "$root/scripts/third-party.sh" "$platform" > "$stage/THIRD-PARTY.txt"
files=("ffmpeg$exe" "ffprobe$exe" LICENSE.LGPL-2.1 THIRD-PARTY.txt CONFIGURE.txt SOURCE.txt)
COPYFILE_DISABLE=1 tar -czf "$out/ffmpeg-$platform.tar.gz" -C "$stage" "${files[@]}"
echo "== sizes"
ls -l "$stage" "$out/ffmpeg-$platform.tar.gz"
