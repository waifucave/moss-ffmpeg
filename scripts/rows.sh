#!/usr/bin/env bash
# Usage: rows.sh <dir with ffmpeg and ffprobe> <fixtures dir> <work dir> [exe suffix]
# Ordinary rows, each "<row>: true|false"; exits 1 on any false. Uses only the built programs
# (plus jq to read ffprobe's JSON).
set -u
bin=$(cd "$1" && pwd); fx=$(cd "$2" && pwd); mkdir -p "$3"; w=$(cd "$3" && pwd); exe=${4:-}
FF=$bin/ffmpeg$exe; FP=$bin/ffprobe$exe
rows=$w/rows.txt; : > "$rows"
row() { echo "$1: $2" | tee -a "$rows"; }
ok() { if "$@" >/dev/null 2>&1; then echo true; else echo false; fi; }
codecs() { "$FP" -v error -show_streams -of json "file:$1" 2>/dev/null | jq -r '[.streams[].codec_name]|join(",")' | tr -d '\r'; }
probe_ok() { # file, expected codecs
  [ "$(codecs "$1")" = "$2" ] && "$FP" -v error -show_format -show_streams -of json "file:$1" 2>/dev/null | jq -e '(.streams|length)>=1 and ((.format.duration|tonumber)>1.5)' >/dev/null 2>&1 && echo true || echo false
}
run() { echo "+ $*" >&2; "$@" </dev/null >"$w/last.log" 2>&1; local rc=$?; [ $rc -ne 0 ] && tail -20 "$w/last.log" >&2; return $rc; }
cd "$w" || exit 1
cp "$fx"/* . # relative names only: a native Windows program does not read MSYS paths inside file: names
CP="-dn -ignore_unknown"

# yt-dlp's merger: -c copy, one video and one audio stream mapped
run "$FF" -hide_banner -y -loglevel repeat+info -i "file:v_h264.mp4" -i "file:a_aac.m4a" -c copy -map 0:v:0 -map 1:a:0 -movflags +faststart "file:merge.mp4"
row "merges a video-only mp4 (h264) and an audio-only m4a (aac) into mp4 with -c copy" "$(probe_ok merge.mp4 h264,aac)"

run "$FF" -hide_banner -y -i "file:v_vp9.webm" -i "file:a_opus.webm" -c copy -map 0:v:0 -map 1:a:0 "file:merge.mkv"
r1=$(probe_ok merge.mkv vp9,opus)
run "$FF" -hide_banner -y -i "file:v_vp9.webm" -i "file:a_opus.webm" -c copy -map 0:v:0 -map 1:a:0 "file:merge.webm"
r2=$(probe_ok merge.webm vp9,opus)
row "merges vp9 video and opus audio into mkv and webm" "$([ "$r1" = true ] && [ "$r2" = true ] && echo true || echo false)"

# yt-dlp's m3u8 fixup: mpegts in an mp4 name, -f mp4 with aac_adtstoasc
run "$FF" -hide_banner -y -i "file:av.ts" -map 0 $CP -c copy -f mp4 -bsf:a aac_adtstoasc -movflags +faststart "file:fromts.mp4"
row "turns an mpegts (h264+aac) into mp4 with aac_adtstoasc" "$(probe_ok fromts.mp4 h264,aac)"

# yt-dlp's timestamp fixup and the concat demuxer
run "$FF" -hide_banner -y -i "file:v_h264.mp4" -map 0 $CP -c copy -bsf setts=ts=TS-STARTPTS "file:setts.mp4"
row "setts bitstream filter rewrites timestamps with -c copy" "$(probe_ok setts.mp4 h264)"
printf "ffconcat version 1.0\nfile 'a_aac.m4a'\nfile 'a_aac.m4a'\n" > concat.txt
run "$FF" -hide_banner -y -f concat -safe 0 -i concat.txt -map 0 $CP -c copy "file:concat.m4a"
row "concat demuxer joins two m4a files with -c copy" "$("$FP" -v error -show_format -of json "file:concat.m4a" 2>/dev/null | jq -e '(.format.duration|tonumber)>3.5' >/dev/null 2>&1 && echo true || echo false)"

# yt-dlp's chapter embedding: a ;FFMETADATA1 file as an input, -map_metadata and -map_chapters
printf ';FFMETADATA1\ntitle=moss test\n[CHAPTER]\nTIMEBASE=1/1000\nSTART=0\nEND=1000\ntitle=First\n[CHAPTER]\nTIMEBASE=1/1000\nSTART=1000\nEND=2000\ntitle=Second\n' > meta.txt
run "$FF" -hide_banner -y -i "file:v_h264.mp4" -i "file:meta.txt" -map 0 -dn -ignore_unknown -c copy -map_metadata 1 -map_chapters 1 "file:chapters.mp4"
row "ffmetadata: a ;FFMETADATA1 file with a chapter is applied with -map_metadata/-map_chapters and ffprobe shows the chapter" "$("$FP" -v error -show_chapters -show_format -of json "file:chapters.mp4" 2>/dev/null | jq -e '(.chapters|length)==2 and .chapters[0].tags.title=="First" and .chapters[1].tags.title=="Second" and .format.tags.title=="moss test"' >/dev/null 2>&1 && echo true || echo false)"

# every output read by ffprobe -of json: streams and duration
allok=true
for f in merge.mp4 merge.mkv merge.webm fromts.mp4 setts.mp4; do
  if ! "$FP" -v error -show_format -show_streams -of json "file:$f" 2>/dev/null | jq -e '(.streams|length)>=1 and (.streams[0].codec_name|length)>0 and ((.format.duration|tonumber)>1.5)' >/dev/null 2>&1; then allok=false; echo "ffprobe json failed for $f" >&2; fi
done
row "ffprobe -of json reads streams and duration of each output" "$allok"

ver=$("$FF" -version 2>&1 | tr -d '\r'); echo "$ver" | head -3
vok=false
if echo "$ver" | grep -q '^ffmpeg version' && echo "$ver" | grep -q '^configuration:' && ! echo "$ver" | grep -Eq -- '--enable-(gpl|nonfree|version3)'; then vok=true; fi
row "-version runs and the configure line has no --enable-gpl/nonfree/version3" "$vok"

"$FF" -hide_banner -nostdin -y -i "https://example.invalid/x.mp4" -c copy "file:https.mp4" > https.log 2>&1; rc=$?
cat https.log
row "an https:// input is refused (no network protocols)" "$([ $rc -ne 0 ] && grep -qi 'protocol not found' https.log && echo true || echo false)"

echo "== sizes"; ls -l "$FF" "$FP"
if grep -q ': false' "$rows"; then echo "ROWS FAILED"; exit 1; fi
echo "all rows true"
