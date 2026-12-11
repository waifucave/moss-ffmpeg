// Checks the shape MOSS's archive reader accepts: no link entries, at most 32 path levels, and the
// six expected files, the two programs with mode 0755.
// Usage: node scripts/archive-shape.mjs <platform> <archive.tar.gz>
// Prints "links: N" and "deepest path: D" for the archive listing; exits 1 on any problem.
import { execFileSync } from 'node:child_process';

const MAX_DEPTH = 32;
const [platform, archive] = process.argv.slice(2);
const exe = platform.startsWith('win32') ? '.exe' : '';
const out = (args) => execFileSync('tar', args, { encoding: 'utf8', maxBuffer: 1 << 26 }).split('\n').filter(Boolean);

const names = out(['-tzf', archive]).map((n) => n.replace(/^\.\//, ''));
const verbose = out(['-tvzf', archive]);
const links = verbose.filter((l) => l[0] === 'l' || l[0] === 'h').length;
let deepest = 0;
for (const n of names) deepest = Math.max(deepest, n.split('/').filter(Boolean).length);
console.log(`archive entries: ${names.join(', ')}`);
console.log(`links: ${links}`);
console.log(`deepest path: ${deepest}`);

const want = [`ffmpeg${exe}`, `ffprobe${exe}`, 'LICENSE.LGPL-2.1', 'THIRD-PARTY.txt', 'CONFIGURE.txt', 'SOURCE.txt'].sort();
const got = [...names].sort();
let bad = false;
if (JSON.stringify(want) !== JSON.stringify(got)) { console.error(`archive files differ: expected ${want}, got ${got}`); bad = true; }
for (const l of verbose) {
  const prog = /(^|\s)(\.\/)?ffmpeg(\.exe)?$|(^|\s)(\.\/)?ffprobe(\.exe)?$/.test(l);
  if (prog && !l.startsWith('-rwxr-xr-x')) { console.error(`mode is not 0755: ${l}`); bad = true; }
}
if (links > 0 || deepest > MAX_DEPTH) { console.error(`archive shape refused: links ${links}, deepest path ${deepest} (limit ${MAX_DEPTH})`); bad = true; }
process.exit(bad ? 1 : 0);
