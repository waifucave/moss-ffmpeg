#!/usr/bin/env bash
# Usage: fixtures.sh <outdir>   Makes the small input files with a full ffmpeg (FIXTURE_FFMPEG, default ffmpeg).
set -euo pipefail
d=$1; mkdir -p "$d"; f=${FIXTURE_FFMPEG:-ffmpeg}
q="-hide_banner -loglevel error -y"
v="-f lavfi -i testsrc=size=320x240:rate=25 -t 2"
a="-f lavfi -i sine=frequency=440:sample_rate=44100 -t 2"
# shellcheck disable=SC2086
{
$f $q $v -c:v libx264 -pix_fmt yuv420p -an "$d/v_h264.mp4"
$f $q $a -c:a aac -vn "$d/a_aac.m4a"
$f $q $v -c:v libvpx-vp9 -b:v 200k -an "$d/v_vp9.webm"
$f $q $a -c:a libopus -vn "$d/a_opus.webm"
$f $q $v $a -c:v libx264 -pix_fmt yuv420p -c:a aac -f mpegts "$d/av.ts"
}
ls -l "$d"
