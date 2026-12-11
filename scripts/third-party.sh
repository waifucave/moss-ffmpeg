#!/usr/bin/env bash
# Usage: third-party.sh <platform>   Prints THIRD-PARTY.txt for that platform on stdout, from what the
# build machine has installed (the packages the build already uses). Fails if a source file is missing.
set -euo pipefail
platform=$1
root=$(cd "$(dirname "$0")/.." && pwd)
zlib_notice() { # the licence notice at the top of zlib.h
  awk 'NR>1 && /\*\//{exit} NR>1{print}' "$1" | sed 's/^ *//'
}
gcc_notice() {
  cat <<'EOT'
libgcc (the GCC runtime support library) is linked statically. It is licensed under the GNU GPL version 3
with the GCC Runtime Library Exception version 3.1, which permits linking it into programs under other
licences: https://www.gnu.org/licenses/gcc-exception-3.1.html . Its source is part of GCC:
https://gcc.gnu.org
EOT
}
echo "THIRD-PARTY NOTICES for the $platform programs"
echo "FFmpeg itself is LGPL-2.1-or-later (see LICENSE.LGPL-2.1). Besides FFmpeg, these programs statically link:"
echo
case "$platform" in
  linux-*)
    cat "$root/licenses/musl-COPYRIGHT.txt"; echo
    echo "----- zlib (https://zlib.net), notice from zlib.h as installed by Alpine's zlib-dev"
    zlib_notice /usr/include/zlib.h; echo
    gcc_notice ;;
  win32-x64)
    echo "----- mingw-w64 runtime (https://www.mingw-w64.org), copyright file of Ubuntu's mingw-w64-common package"
    cat /usr/share/doc/mingw-w64-common/copyright; echo
    echo "----- zlib (https://zlib.net), notice from zlib.h as installed by Ubuntu's libz-mingw-w64-dev"
    zlib_notice /usr/x86_64-w64-mingw32/include/zlib.h; echo
    gcc_notice ;;
  darwin-arm64)
    echo "None. These programs link no third-party library statically: they use only the macOS system"
    echo "libraries (libSystem and the system libz, both from the operating system) and bundle nothing else." ;;
  *) echo "unknown platform" >&2; exit 2 ;;
esac
