# moss-ffmpeg

A small, remux-only build of [FFmpeg](https://ffmpeg.org) (`ffmpeg` and `ffprobe`) for MOSS. MOSS's web
plugin downloads one archive for the platform and hands the folder to yt-dlp as `--ffmpeg-location`, so
yt-dlp can merge separate video and audio streams, fix up HLS `.ts` streams into mp4, and probe files.
Nothing is encoded, only the AAC stream header is read by the decoder, and nothing touches the network.

Everything is built and tested on GitHub Actions (`.github/workflows/build.yml`) from the official,
signature-checked FFmpeg source tarball.

## Platforms

| Archive | Built on | Linking |
|---|---|---|
| `ffmpeg-darwin-arm64.tar.gz` | macos-15, `MACOSX_DEPLOYMENT_TARGET=14.0` | only system libraries (`otool -L` is printed and checked) |
| `ffmpeg-linux-x64.tar.gz` | Alpine (musl) on ubuntu-24.04 | fully static |
| `ffmpeg-linux-arm64.tar.gz` | Alpine (musl) on ubuntu-24.04-arm | fully static |
| `ffmpeg-win32-x64.tar.gz` | mingw-w64 cross-build on Linux, run on windows-latest | static `.exe`, Windows system DLLs only |

Each archive is flat and holds `ffmpeg[.exe]`, `ffprobe[.exe]` (mode 0755), `LICENSE.LGPL-2.1`,
`THIRD-PARTY.txt` (the notices and licences of what the programs link statically besides FFmpeg: musl, zlib and libgcc on Linux; the mingw-w64 runtime, zlib and libgcc on Windows; nothing beyond the system on macOS),
`CONFIGURE.txt` (FFmpeg version and the exact configure line) and `SOURCE.txt` (source link and SHA-256).

## What it is configured with

One file, [`flags/configure-flags.txt`](flags/configure-flags.txt), is used by every platform; the build
script adds only the toolchain flags a platform needs (static linking, the mingw cross prefix, the macOS
deployment target). In short: `--disable-everything --disable-autodetect --disable-network`, zlib, the
`file` and `pipe` protocols, the demuxers, muxers, parsers and bitstream filters listed in that file. There
are no encoders or filters, and the only decoder is `aac`. `--enable-gpl`, `--enable-nonfree` and `--enable-version3` are never
used, so the build stays LGPL-2.1-or-later.

Three additions to the base list come from reading yt-dlp 2026.12.06's `yt_dlp/postprocessor/ffmpeg.py`:

- `setts` bitstream filter: the timestamp fixup runs `-c copy -bsf setts=ts=TS-STARTPTS` (and checks `-bsfs` for it).
- `aac` decoder: HLS segments carry ADTS aac in mpegts, whose sample rate and channel count ffmpeg only learns by opening the decoder while probing; without it the `-f mp4 -bsf:a aac_adtstoasc` fixup fails with "sample rate not set". It is only used for stream parameters; nothing is re-encoded (there are no encoders).
- `ffmetadata` demuxer: chapters and metadata are written to a `;FFMETADATA1` file that is read as an input (`-map_metadata`).

The other paths (merger, m3u8 fixup with `-f mp4 -bsf:a aac_adtstoasc`, remuxer, duration, stretched, m4a
and duplicate-moov fixups, concat) only need the listed mp4/mov/ipod/matroska/webm/mpegts muxers and
demuxers, `aac_adtstoasc` and the concat demuxer. Not included, because they are not remuxing: subtitle
conversion to `mov_text`, thumbnail conversion and the `setpts` re-encode fallback.

## Checks on every run

On every run, each of the four platforms (the Linux ones inside Alpine, macOS natively, Windows as the `.exe` on windows-latest) runs the built archive's programs against small input files made on the runner with the
distribution's full ffmpeg (never committed). Every row prints `<row>: true|false` and the job fails on any
false: merge h264 mp4 + aac m4a into mp4; vp9 + opus into mkv and webm; mpegts (h264+aac) into mp4 with
`aac_adtstoasc`; `setts` timestamps; a `;FFMETADATA1` chapter file applied with `-map_metadata`/`-map_chapters` (pins the ffmetadata demuxer); the concat demuxer; `ffprobe -of json` streams and duration of each
output; `-version` and a configure line without gpl/nonfree/version3; an `https://` input is refused. The
source tarball's signature is verified against FFmpeg's release key, pinned by full fingerprint in
`release.json`, and its SHA-256 is printed and compared with the pin there. Binary and archive sizes are
printed, and the archive shape (no links, shallow paths, the six files) is checked.

## Rebuilding

`scripts/fetch-source.sh src` fetches and verifies the source. `scripts/build.sh <platform> src/ffmpeg-<v>.tar.xz out`
builds one platform (Alpine with `build-base zlib-static nasm` for Linux, Xcode tools for macOS, `mingw-w64`
and `libz-mingw-w64-dev` for Windows). `scripts/fixtures.sh` and `scripts/rows.sh` make and run the checks.
A release is made by running the workflow by hand on `main` with the release box checked: tag
`v<ffmpeg version>-moss.<n>` from `release.json`, a pre-release with the four archives, `SHA256SUMS`, the
exact FFmpeg source tarball with its `.asc`, and the build scripts.

## Licence

FFmpeg is licensed under the [LGPL version 2.1 or later](https://ffmpeg.org/legal.html); the licence text
is in every archive as `LICENSE.LGPL-2.1`. FFmpeg is a trademark of Fabrice Bellard, originator of the
FFmpeg project. The scripts and workflow in this repository are MIT-licensed ([`LICENSE`](LICENSE)); that
licence does not cover FFmpeg.

## Source offer

The complete corresponding source of every binary is the unmodified FFmpeg release tarball named in the
archive's `SOURCE.txt`; it is attached to the same release as the archive, together with its signature and
the scripts and configure line used to build it. If anything is missing, open an issue in this repository
and it will be supplied.
