// Day, sunset, night. The scenes are lit for daytime; this says how that light is recoloured, so every time of day shares the same files.
globalThis.HOUR = (() => {
"use strict";
// amb: light in the shade   sun: light in sunny patches   keep: how much of the shade's own colour stays
// dye: how strongly coloured patches turn towards cool / warm   glass, gdye: the same for the windows themselves   beam: sunbeams   leak: glow at the edges of the picture
// lamp: lanterns and candles   sky: horizon to top   low: how far the sun has sunk   air: colour of the haze
const flat = a => a.flat(), one = [1, 1, 1];
const day = { amb: one, sun: one, keep: 1, dye: 0, cool: one, warm: one, glass: one, gdye: 0, open: one, beam: 1, leak: 1, expo: 0, lamp: 0, fly: 1, air: one, low: 1, star: 0, moon: 0, cloud: one, disc: [1, .75, .45],
  sky: flat([[.94, .89, .83], [.77, .85, .93], [.55, .71, .88], [.36, .56, .82], [.24, .44, .72]]), leaks: flat([[1, .66, .31], [1, .47, .6], [.42, .5, 1], [1, .6, .38], [.66, .47, 1]]) };
const dusk = { ...day, amb: [.74, .60, .66], sun: [.80, .38, .13], keep: .75, dye: .5, cool: [.66, .27, .36], warm: [1.05, .42, .10], glass: [1.45, 1.02, .72], gdye: .12, open: [1.0, .70, .56], beam: 3.4, leak: 1.55, lamp: .45, fly: 1.1, air: [1.02, .67, .49], low: .3, cloud: [1, .66, .52], disc: [1.35, .36, .07],
  sky: flat([[1, .62, .33], [.98, .57, .42], [.80, .52, .58], [.52, .46, .66], [.33, .36, .60]]), leaks: flat([[1, .56, .20], [1, .42, .36], [.95, .46, .50], [1, .52, .24], [.80, .42, .70]]) };
const night = { ...day, amb: [.23, .26, .50], sun: [.15, .20, .46], keep: .4, dye: .9, cool: [.035, .15, .66], warm: [.34, .07, .62], glass: [.62, .62, 1.05], gdye: .62, open: [.16, .22, .46], beam: 3.2, leak: 1.25, expo: .25, lamp: 1, fly: .9, air: [.16, .18, .38], low: 1, star: 1, moon: 1, cloud: [.24, .25, .44], disc: [.34, .42, .75],
  sky: flat([[.33, .30, .52], [.22, .23, .46], [.14, .17, .38], [.09, .12, .30], [.06, .08, .23]]), leaks: flat([[.42, .36, 1], [.72, .30, 1], [.20, .46, 1], [.55, .34, 1], [.36, .30, 1]]) };
// outside, windows are lit from within, and moonlight or evening sun falls on everything
const outside = { day: {}, dusk: { glass: [1.25, .92, .62], gdye: 0, dye: .1, beam: 2, amb: [.78, .60, .68], sun: [1.10, .57, .33] }, night: { glass: [.80, .58, .40], gdye: 0, dye: 0, beam: 2.4, amb: [.25, .27, .54], sun: [.19, .22, .47], expo: .4 } };
const T = { day, dusk, night }, NAMES = { day: "Day", dusk: "Sunset", night: "Night" }, ORDER = ["day", "dusk", "night"];
const lerp = (a, b, t) => (Array.isArray(a) ? a.map((v, i) => v + (b[i] - v) * t) : a + (b - a) * t);
let from = "day", now = "day", t = 1;
const at = (k, out) => (out ? { ...T[k], ...outside[k] } : T[k]);
// what the picture needs right now; null in full daylight, which leaves everything exactly as it was made
function mood(out) { if (now === "day" && t >= 1) return null; const b = at(now, out); if (t >= 1) return b; const a = at(from, out), k = t * t * (3 - 2 * t), m = {}; for (const q in a) m[q] = lerp(a[q], b[q], k); return m; }
function set(k, quick) { if (!T[k] || k === now) return; if (t < 1 && !quick) from = t > .5 ? now : from; else from = now; now = k; t = quick ? 1 : 0; }
return { DAY: day, mood, set, step: dt => { t = Math.min(1, t + dt / 2.5); }, next: () => ORDER[(ORDER.indexOf(now) + 1) % 3], NAMES, ORDER, get now() { return now; } };
})();
