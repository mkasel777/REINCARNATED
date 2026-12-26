// Sound. Everything you hear goes in at SOUND.out, so everything gets the echo of the place you are in.
// To change how a place echoes, edit PLACES. To change what a level means, edit LEVELS.
globalThis.SOUND = (() => {
"use strict";
// seconds: how long the echo rings, wet: how loud it is next to the sound itself, delay: gap before it starts (bigger room, bigger gap), tone: brightness in Hz
const LEVELS = {
  none:   { wet: 0 },
  small:  { wet: .30, seconds: .6, delay: .008, tone: 4200 },
  medium: { wet: .55, seconds: 1.5, delay: .018, tone: 4800 },
  high:   { wet: .85, seconds: 3.6, delay: .035, tone: 5200 },
};
const PLACES = {
  hall: "high",
  island: "small",                                                        // everywhere outside
  shack: "none",
  row: "medium", dining: "medium", kitchen: "medium", cellar: "medium",   // the restaurant and its back rooms
  theatre: "medium",
  dorm: "small", bed: "small",                                            // the dorm hall and all ten bedrooms
  tunnelA: "medium", tunnelB: "medium",
};
const level = zone => PLACES[zone] || PLACES[zone.replace(/\d+$/, "")] || "small", rnd = (a, b) => a + Math.random() * (b - a);

// ---------- making the sounds (nothing to download) ----------
function make(ctx, seconds, fn, channels = 1) { const n = Math.ceil(ctx.sampleRate * seconds), b = ctx.createBuffer(channels, n, ctx.sampleRate); for (let c = 0; c < channels; c++) fn(b.getChannelData(c), ctx.sampleRate, n); return b; }
// adds filtered noise that dies away; lo and hi bound the pitch
function hiss(d, sr, at, len, gain, lo, hi) { let a = 0, b = 0; const ka = 1 - Math.exp(-6.283 * hi / sr), kb = 1 - Math.exp(-6.283 * lo / sr), i0 = Math.floor(at * sr); for (let i = i0; i < d.length; i++) { const t = (i - i0) / sr; if (t > len * 7) break; a += ka * (Math.random() * 2 - 1 - a); b += kb * (a - b); d[i] += (a - b) * gain * Math.min(1, t / .002) * Math.exp(-t / len); } }
function knock(d, sr, at, len, gain, f) { const i0 = Math.floor(at * sr); for (let i = i0; i < d.length; i++) { const t = (i - i0) / sr; if (t > len * 7) break; d[i] += Math.sin(6.283 * f * t * (1 - t * .8)) * gain * Math.min(1, t / .0015) * Math.exp(-t / len); } }
const crumbs = (d, sr, n, span, len, gain, lo, hi) => { for (let i = 0; i < n; i++) hiss(d, sr, rnd(0, span), len * rnd(.5, 1.4), gain * rnd(.4, 1), lo, hi); };
// how the ground changes the shoe: top cuts the high part, low cuts the boom that makes a step sound like wood, shoe and add are how loud the shoe and the ground are, dull softens the ground's own sound
const GROUND = {
  grass:  { top: 520, shoe: .55, add: .42, dull: 1900 },
  carpet: { top: 1300 },
  sand:   { top: 3200, add: .14 },
  wood:   { top: 7000 },
  stone:  { low: 330, shoe: 1.0, add: .26, toe: .45, dull: 5200 },
};
const RECIPES = {
  // laid softly under a character's own step where the ground is not hard
  grass:  [.42, (d, sr) => { hiss(d, sr, .004, .038, .55, 500, 2600); hiss(d, sr, .085, .045, .42, 700, 3200); crumbs(d, sr, 14, .17, .012, .34, 1400, 4200); }],   // blades pressed down, then brushed as the foot rolls
  stone:  [.16, (d, sr) => { hiss(d, sr, 0, .0028, 1.5, 1800, 9000); knock(d, sr, 0, .0045, .34, rnd(2300, 2700)); knock(d, sr, 0, .003, .22, rnd(3900, 4500)); hiss(d, sr, .002, .013, .30, 1500, 6000); crumbs(d, sr, 6, .055, .004, .30, 2600, 8500); }],   // a dry click with grit under the sole; stone does not boom
  sand:   [.32, (d, sr) => { crumbs(d, sr, 16, .10, .007, .55, 1800, 7500); }],
  latch:  [.40, (d, sr) => { hiss(d, sr, 0, .005, .7, 1500, 7000); knock(d, sr, 0, .012, .3, 720); hiss(d, sr, .09, .007, .9, 1100, 6000); knock(d, sr, .09, .020, .35, 410); }],
  shut:   [.70, (d, sr) => { knock(d, sr, 0, .075, .8, 74); knock(d, sr, 0, .040, .35, 148); hiss(d, sr, 0, .020, .5, 150, 1600); hiss(d, sr, .055, .006, .5, 1200, 5500); }],
  splash: [1.5, (d, sr) => { hiss(d, sr, 0, .16, 1.3, 250, 3200); hiss(d, sr, .05, .30, .6, 900, 6500); knock(d, sr, 0, .07, .5, 95); crumbs(d, sr, 26, .8, .012, .30, 900, 3500); }],
  paddle: [.60, (d, sr) => { hiss(d, sr, 0, .07, .7, 300, 2200); crumbs(d, sr, 7, .28, .014, .30, 700, 2600); }],
};
// the echo itself: noise that dies away and dulls as it goes, slightly different in each ear
function room(ctx, { seconds, delay, tone }) { return make(ctx, seconds * 1.15 + delay, (d, sr, n) => { let y = 0; const i0 = Math.floor(delay * sr); for (let i = i0; i < n; i++) { const t = (i - i0) / sr, k = 1 - Math.exp(-6.283 * tone * Math.exp(-1.6 * t / seconds) / sr); y += k * (Math.random() * 2 - 1 - y); d[i] = y * Math.pow(10, -3 * t / seconds); } }, 2); }

// ---------- the mixing desk; the test builds its own on a silent context ----------
function desk(ctx) {
  const input = ctx.createGain(), feet = ctx.createBiquadFilter(), shoes = {}, master = ctx.createGain(), guard = ctx.createDynamicsCompressor(), rooms = {}, bank = {}; let now = null;
  feet.type = "peaking"; feet.frequency.value = 430; feet.Q.value = .9; feet.gain.value = -5; feet.connect(input);   // same tuning as the Writing version
  guard.threshold.value = -8; guard.ratio.value = 8; guard.attack.value = .003; input.connect(master); master.connect(guard); guard.connect(ctx.destination);
  for (const [k, L] of Object.entries(LEVELS)) if (L.wet) { const send = ctx.createGain(), conv = ctx.createConvolver(), back = ctx.createGain(); send.gain.value = back.gain.value = 0; conv.buffer = room(ctx, L); input.connect(send); send.connect(conv); conv.connect(back); back.connect(master); rooms[k] = { send, back, wet: L.wet }; }
  for (const [k, [s, fn]] of Object.entries(RECIPES)) bank[k] = Array.from({ length: 4 }, () => make(ctx, s, fn));
  // each character's own shoes come from steps.js; ten different steps for each foot
  const shoe = who => shoes[who] ||= [0, 1].map(foot => Array.from({ length: STEPS.WALKS[who].hum ? 1 : 10 }, () => { const x = STEPS.render(who, foot, ctx.sampleRate), b = ctx.createBuffer(1, x.length, ctx.sampleRate); b.copyToChannel(x, 0); return b; }));
  return { input, master, shoe,
    // who takes a step, on what, how hard; far: metres away, side: -1 left to 1 right
    foot(who, foot, ground, gain = 1, far = 0, side = 0) {
      const set = shoe(who)[foot], s = ctx.createBufferSource(), soft = ctx.createBiquadFilter(), g = ctx.createGain(), pan = ctx.createStereoPanner(), W = STEPS.WALKS[who], hum = W.hum, G = !hum && GROUND[ground] || {}, near = 2.6 / (.7 + Math.max(2, far) * .16);
      s.buffer = set[Math.floor(Math.random() * set.length)]; soft.type = "lowpass"; soft.Q.value = .5; soft.frequency.value = Math.min(17000 / (1 + far / 9), G.top || 17000);
      g.gain.value = gain * near * (G.shoe || 1); pan.pan.value = side; s.connect(soft); if (G.low) { const cut = ctx.createBiquadFilter(); cut.type = "highpass"; cut.Q.value = .5; cut.frequency.value = G.low; soft.connect(cut); cut.connect(g); } else soft.connect(g); g.connect(pan); pan.connect(feet); s.start();
      if (G.add) { const v = gain * near * G.add * (G.low ? .35 + W.hard : 1), rate = Math.pow(W.tone, .35); let to = pan; if (G.dull) { to = ctx.createBiquadFilter(); to.type = "lowpass"; to.Q.value = .5; to.frequency.value = G.dull; to.connect(pan); } this.play(ground, v, 0, to, rate); if (G.toe) this.play(ground, v * G.toe, W.roll / 1000, to, rate * 1.1); } }, get level() { return now; },
    // the old room's echo fades with the screen while the new one opens up
    set(k, quick) { if (k === now) return; now = k; const t = ctx.currentTime; for (const [n, r] of Object.entries(rooms)) for (const [p, v] of [[r.send.gain, n === k ? 1 : 0], [r.back.gain, n === k ? r.wet : 0]]) { if (quick) { p.value = v; continue; } p.cancelScheduledValues(t); p.setTargetAtTime(v, t, v ? .01 : .09); } },
    play(name, gain = 1, at = 0, to = input, rate = 1) { const s = ctx.createBufferSource(), g = ctx.createGain(), set = bank[name]; s.buffer = set[Math.floor(Math.random() * set.length)]; s.playbackRate.value = rnd(.94, 1.06) * rate; g.gain.value = gain; s.connect(g); g.connect(to); s.start(ctx.currentTime + at); } };
}

// ---------- what you are walking on ----------
const near = (list, w, x, y) => list.some(R => R.slice(1).some((b, i) => { const a = R[i], dx = b[0] - a[0], dy = b[1] - a[1], t = Math.max(0, Math.min(1, ((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy))); return Math.hypot(x - a[0] - dx * t, y - a[1] - dy * t) < w; }));
function edge(x, y) { const S = MAP.shore, a = Math.atan2(y, x); let best = S[0], d = 9; for (const p of S) { const q = Math.abs(Math.atan2(Math.sin(Math.atan2(p[1], p[0]) - a), Math.cos(Math.atan2(p[1], p[0]) - a))); if (q < d) { d = q; best = p; } } return Math.hypot(x, y) / Math.hypot(...best); }
function floor(zone, x, y, h = 0) {
  if (zone === "island") {
    if (Math.abs(x) < 5.6 && y < -65.5) return "wood"; if (h > .25) return "stone";
    if (Math.hypot(x, y) < 28 || Math.hypot(x, y - 44) < 17 || (x > -151 && x < -105 && Math.abs(y) < 29) || (x > 63 && x < 97 && y > 69 && y < 95) || (Math.abs(x + 88) < 16 && y > 63.5 && y < 67.2) || (Math.abs(x) < 12 && y < -30 && y > -66) || Math.hypot(x - 60, y) < 6.2) return "stone";
    if (near(MAP.roads.old, 2.2, x, y)) return "stone"; if (near(MAP.roads.loop, 1.5, x, y) || edge(x, y) > .955) return "sand"; return "grass";
  }
  if (zone === "dorm") return Math.abs(x) < 1.2 ? "carpet" : "stone"; if (/^bed/.test(zone)) return Math.abs(x) < 3.2 && Math.abs(y - .6) < 2.3 ? "carpet" : "wood";
  return zone === "theatre" || zone === "shack" ? "wood" : "stone";
}

// ---------- used by the game ----------
let ctx = null, D = null, who = "IRIS", zone = "island", volume = .8, walked = 0, foot = 0; try { volume = +(localStorage.getItem("volume") ?? .8); } catch { /* not remembered */ }
// browsers only allow sound after a click, so this is called when you press Start
function start() { try { if (!ctx) { ctx = new AudioContext(); D = desk(ctx); D.master.gain.value = volume * .7; D.set(level(zone), true); D.shoe(who); } if (ctx.state !== "running") ctx.resume().catch(() => {}); } catch { ctx = D = null; } }
const play = (name, gain, at) => { if (D && ctx.state === "running") D.play(name, gain, at); };
function place(z) { zone = z; walked = 0; D?.set(level(z)); }
function step(gain, x, y, h) { foot = 1 - foot; if (D && ctx.state === "running") D.foot(who, foot, floor(zone, x, y, h), gain); }
// moved: metres since last frame. The first step comes soon after you set off. Slow walkers such as Aero also step more slowly here.
function walk(moved, speed, x, y, h) { if (!moved) { walked = Math.max(walked, .6); return; } walked += moved / ((speed > 5 ? 2.4 : speed < 2 ? .85 : 1.75) * STEPS.WALKS[who].gap / .6); if (walked >= 1) { walked %= 1; step(speed > 5 ? 1.15 : speed < 2 ? .22 : .8, x, y, h); } }
// for the other contestants, once they walk about: one step by name, at a spot in the same place as you
function other(name, leg, x, y, h, ear) { if (!D || ctx.state !== "running") return; const dx = x - ear.x, dy = y - ear.y, d = Math.hypot(dx, dy); D.foot(name, leg & 1, floor(zone, x, y, h), 1, d, d < .3 ? 0 : (dx * Math.sin(ear.yaw) - dy * Math.cos(ear.yaw)) / d * .8); }
return { LEVELS, PLACES, level, floor, desk, start, place, play, walk, step, other, get who() { return who; }, set who(n) { if (!STEPS.WALKS[n]) throw new Error("no footsteps for " + n); who = n; D?.shoe(n); }, get out() { return D?.input; }, get context() { return ctx; }, get zone() { return zone; }, get now() { return D?.level; }, get volume() { return volume; }, set volume(v) { volume = v; if (D) D.master.gain.value = v * .7; try { localStorage.setItem("volume", v); } catch { /* not remembered */ } } };
})();
