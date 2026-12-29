// Every sound in the game, made with the web game's own code and stored once. Run: node tools/make_sounds.js <web game folder>
// Out: sound/sounds.bin and sound/sounds.json (name -> [start, length] in 16-bit samples at half loudness).
const fs = require("fs"), path = require("path"), web = path.resolve(process.argv[2]), out = path.join(__dirname, "../sound"), SR = 44100;
const STEPS = require(path.join(web, "steps.js")), VOICE = require(path.join(web, "voices.js"));
const src = fs.readFileSync(path.join(web, "world/sound.js"), "utf8").replace("return { LEVELS,", "return { RECIPES, GROUND, LEVELS,"); globalThis.STEPS = STEPS; (0, eval)(src); const { RECIPES, GROUND } = globalThis.SOUND;
if (!RECIPES) throw new Error("world/sound.js changed");
const index = {}, bits = []; let at = 0;
const put = (n, d) => { const b = Buffer.alloc(d.length * 2); d.forEach((v, i) => b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, v / 2)) * 32767), i * 2)); index[n] = [at, d.length]; at += d.length; bits.push(b); };
// the same filters a browser uses
function filter(d, type, f, q, gain = 0) { const w = 2 * Math.PI * Math.min(f, SR * .45) / SR, c = Math.cos(w), Q = type === "peak" ? q : 10 ** (q / 20), al = Math.sin(w) / (2 * Q), A = 10 ** (gain / 40); let b, a;
  if (type === "low") { b = [(1 - c) / 2, 1 - c, (1 - c) / 2]; a = [1 + al, -2 * c, 1 - al]; } else if (type === "high") { b = [(1 + c) / 2, -1 - c, (1 + c) / 2]; a = [1 + al, -2 * c, 1 - al]; } else { b = [1 + al * A, -2 * c, 1 - al * A]; a = [1 + al / A, -2 * c, 1 - al / A]; }
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0; return d.map((x) => { const y = (b[0] * x + b[1] * x1 + b[2] * x2 - a[1] * y1 - a[2] * y2) / a[0]; x2 = x1; x1 = x; y2 = y1; y1 = y; return y; }); }
const recipe = (n) => { const [s, fn] = RECIPES[n], d = new Float32Array(Math.ceil(SR * s)); fn(d, SR, d.length); return d; };
const speed = (d, r) => Float32Array.from({ length: Math.floor(d.length / r) }, (_, i) => { const p = i * r, k = Math.floor(p); return d[k] + ((d[k + 1] || 0) - d[k]) * (p - k); });
const lay = (a, b, g, ms) => { const o = Math.round(ms / 1000 * SR), r = new Float32Array(Math.max(a.length, b.length + o)); r.set(a); b.forEach((v, i) => (r[o + i] += v * g)); return r; };
for (const [who, W] of Object.entries(STEPS.WALKS)) for (const g of W.hum ? ["bare"] : ["bare", ...Object.keys(GROUND)]) for (let foot = 0; foot < (W.hum ? 1 : 2); foot++) for (let v = 0; v < (W.hum ? 1 : 5); v++) {
  const G = GROUND[g] || {}; let d = STEPS.render(who, foot, SR); if (G.top) d = filter(d, "low", G.top, .5); if (G.low) d = filter(d, "high", G.low, .5); d = d.map((x) => x * (G.shoe || 1));
  if (G.add) { const k = G.add * (G.low ? .35 + W.hard : 1), rate = W.tone ** .35, soft = (x) => (G.dull ? filter(x, "low", G.dull, .5) : x); d = lay(d, soft(speed(recipe(g), rate * (.94 + Math.random() * .12))), k, 0); if (G.toe) d = lay(d, soft(speed(recipe(g), rate * 1.1)), k * G.toe, W.roll); }
  put(`step ${who} ${g} ${foot} ${v}`, W.hum ? d : filter(d, "peak", 430, .9, -5)); }
for (const n of ["latch", "shut", "splash", "paddle"]) for (let v = 0; v < 4; v++) put(`${n} ${v}`, recipe(n));
for (const [who, V] of Object.entries(VOICE.VOICES)) for (let n = 0; n < V.tune.length * V.vowels.length; n++) put(`voice ${who} ${n}`, VOICE.render(who, n, SR));
fs.writeFileSync(path.join(out, "sounds.bin"), Buffer.concat(bits));
const walks = Object.fromEntries(Object.entries(STEPS.WALKS).map(([k, w]) => [k, { gap: w.gap, loose: w.loose, lean: w.lean, hum: !!w.hum }])), voices = Object.fromEntries(Object.entries(VOICE.VOICES).map(([k, v]) => [k, { letter: v.letter, every: v.every, ms: v.ms, count: v.tune.length * v.vowels.length }]));
fs.writeFileSync(path.join(out, "sounds.json"), JSON.stringify({ rate: SR, index, walks, voices, places: globalThis.SOUND.PLACES }));
console.log(Object.keys(index).length, "sounds", (at * 2 / 1e6).toFixed(1) + " MB");
