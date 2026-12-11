#!/usr/bin/env bash
# Usage: linkcheck.sh <platform> <dir with the programs>   Prints what each program links; rows true/false.
set -u
platform=$1; d=$2; bad=0
for p in ffmpeg ffprobe; do
  case "$platform" in
    darwin-arm64)
      otool -L "$d/$p"
      if otool -L "$d/$p" | tail -n +2 | awk '{print $1}' | grep -Ev '^(/usr/lib/|/System/)' | grep -q .; then echo "$p links only system libraries: false"; bad=1; else echo "$p links only system libraries: true"; fi
      ;;
    linux-*)
      file "$d/$p"
      if file "$d/$p" | grep -Eq 'statically linked|static-pie linked'; then echo "$p is fully static: true"; else echo "$p is fully static: false"; bad=1; fi
      ;;
    win32-x64)
      x86_64-w64-mingw32-objdump -p "$d/$p.exe" | grep 'DLL Name' | sort -u
      if x86_64-w64-mingw32-objdump -p "$d/$p.exe" | awk '/DLL Name/{print tolower($3)}' | grep -Eqv '^(kernel32|user32|advapi32|shell32|msvcrt|ole32|oleaut32|ws2_32|bcrypt|crypt32|secur32|ntdll|gdi32|shlwapi|comdlg32|winmm|userenv|ucrtbase|api-ms-win-[a-z0-9-]+)\.dll$'; then echo "$p imports only Windows system DLLs: false"; bad=1; else echo "$p imports only Windows system DLLs: true"; fi
      ;;
  esac
done
exit $bad
