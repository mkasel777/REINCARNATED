// Footsteps on the stained glass floors, one set for every character, added after the other sounds and leaving those as they are.
// Run: node tools/make_glass.js <web game folder>      (again after make_sounds.js)
// Under the same shoe: less of stone's low thud, and thick glass answering softly, a few high notes that die in a blink.
const fs = require("fs"), path = require("path"), out = path.join(__dirname, "../sound"), SR = 44100;
const STEPS = require(path.join(path.resolve(process.argv[2]), "steps.js"));
const info = JSON.parse(fs.readFileSync(path.join(out, "sounds.json"))), old = fs.readFileSync(path.join(out, "sounds.bin"));
for (const n of Object.keys(info.index)) if (/^step \w+ glass /.test(n)) delete info.index[n];
let at = Math.max(...Object.values(info.index).map(([a, n]) => a + n));
const bits = [old.subarray(0, at * 2)];
const PANE = [[1320, 30, .5], [2130, 27, .9], [3240, 22, 1], [4560, 15, .75], [6200, 9, .4]];     // Hz, ms to die away, loudness
let seed = 7; const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647), vary = (k) => 1 + (rnd() * 2 - 1) * k;
const high = (d, f) => { const k = Math.exp(-2 * Math.PI * f / SR); let x1 = 0, y = 0; return d.map((x) => { y = k * (y + x - x1); x1 = x; return y; }); };
const loud = (d) => { let best = 0, s = 0; const n = Math.round(SR * .03); for (let i = 0; i < d.length; i++) { s += d[i] ** 2 - (i >= n ? d[i - n] ** 2 : 0); best = Math.max(best, s); } return Math.sqrt(best / n); };
const stone = (who, foot, v) => { const [a, n] = info.index[`step ${who} stone ${foot} ${v}`]; return loud(Array.from({ length: n }, (_, i) => old.readInt16LE((a + i) * 2) / 32767 * 2)); };      // exactly as loud as on stone
const peakAt = (d, a, b) => { let k = a; for (let i = a; i < Math.min(b, d.length); i++) if (Math.abs(d[i]) > Math.abs(d[k])) k = i; return k; };
for (const [who, W] of Object.entries(STEPS.WALKS)) if (!W.hum) for (let foot = 0; foot < 2; foot++) for (let v = 0; v < 5; v++) {
  const shoe = STEPS.render(who, foot, SR, rnd), d = high(high(Float32Array.from(shoe), 420 * W.tone ** .15), 420 * W.tone ** .15);
  const pitch = W.tone ** .22 * vary(.05), heel = Math.max(0, peakAt(shoe, 0, SR * .05) - SR * .002), toe = heel + SR * W.roll / 1000;
  const ring = new Float32Array(d.length);
  for (const [from, much] of [[heel, 1], [toe, W.toe * .8]]) for (const [f, ms, l] of PANE) {
    const w = 2 * Math.PI * f * pitch * vary(.02) / SR, k = l * much * vary(.3) / (1 + f * pitch / 2600 * (1 - W.hard)), die = ms / 1000 * SR * vary(.2), ph = rnd() * 6.28, rise = SR * (.0025 + .003 * (1 - W.hard));
    for (let i = 0, j = Math.round(from); j < ring.length && i < die * 7; i++, j++) ring[j] += k * Math.sin(w * i + ph) * Math.exp(-i / die) * (i < rise ? Math.sin(Math.PI / 2 * i / rise) ** 2 : 1);     // eased in, so it never clicks
  }
  const a = loud(d), b = loud(ring), mix = d.map((x, i) => x / a * .7 + ring[i] / b * .55 * (.55 + .45 * W.hard)), g = stone(who, foot, v) / loud(mix), tail = SR * .03;
  const buf = Buffer.alloc(mix.length * 2); mix.forEach((x, i) => buf.writeInt16LE(Math.round(Math.max(-1, Math.min(1, x * g * Math.min(1, (mix.length - i) / tail) / 2)) * 32767), i * 2));
  info.index[`step ${who} glass ${foot} ${v}`] = [at, mix.length]; at += mix.length; bits.push(buf);
}
fs.writeFileSync(path.join(out, "sounds.bin"), Buffer.concat(bits)); fs.writeFileSync(path.join(out, "sounds.json"), JSON.stringify(info));
console.log(Object.keys(info.index).length, "sounds", (at * 2 / 1e6).toFixed(1) + " MB");
