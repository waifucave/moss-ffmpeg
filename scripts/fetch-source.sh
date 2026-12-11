#!/usr/bin/env bash
# Usage: fetch-source.sh <outdir>
# Downloads ffmpeg-<v>.tar.xz and its .asc, verifies the signature against the release key pinned by
# full fingerprint in release.json, prints the SHA-256 and checks it against release.json when pinned.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/lib.sh"
root=$(cd "$here/.." && pwd)
out=$1
mkdir -p "$out"
version=$(jq -r .ffmpeg "$root/release.json")
pin=$(jq -r .sha256 "$root/release.json")
fpr=$(jq -r .keyFingerprint "$root/release.json")
base=https://ffmpeg.org/releases
tb=ffmpeg-$version.tar.xz
curl -fsSL --retry 3 -o "$out/$tb" "$base/$tb"
curl -fsSL --retry 3 -o "$out/$tb.asc" "$base/$tb.asc"
curl -fsSL --retry 3 -o "$out/ffmpeg-devel.asc" https://ffmpeg.org/ffmpeg-devel.asc

export GNUPGHOME
GNUPGHOME=$(mktemp -d)
chmod 700 "$GNUPGHOME"
gpg --batch --import "$out/ffmpeg-devel.asc" 2>&1 | tail -3
if ! gpg --batch --with-colons --fingerprint | awk -F: '$1=="fpr"{print $10}' | grep -qx "$fpr"; then
  echo "the imported key file does not contain the pinned fingerprint $fpr"; exit 1
fi
gpg --batch --status-fd 1 --verify "$out/$tb.asc" "$out/$tb" > "$out/verify.status" 2> "$out/verify.err" || { cat "$out/verify.err"; exit 1; }
cat "$out/verify.err"
if grep -Eq '^\[GNUPG:\] (BADSIG|ERRSIG|EXPKEYSIG|REVKEYSIG)' "$out/verify.status"; then echo "bad signature status"; cat "$out/verify.status"; exit 1; fi
if ! awk '$2=="VALIDSIG"{print $NF}' "$out/verify.status" | grep -qx "$fpr"; then
  echo "no valid signature by the pinned key $fpr"; cat "$out/verify.status"; exit 1
fi
echo "signature: good, made by key $fpr"
sum=$(sha256 "$out/$tb")
echo "SHA256 $tb $sum"
if [ -n "$pin" ]; then
  if [ "$pin" != "$sum" ]; then echo "SHA-256 differs from release.json ($pin)"; exit 1; fi
  echo "SHA-256 matches release.json: true"
else
  echo "release.json has no sha256 yet: pin $sum"
fi
echo "$sum  $tb" > "$out/source.sha256"
