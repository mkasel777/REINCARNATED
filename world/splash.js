// Pool water: flying drops, rings on the surface, water on your eyes.
(() => {
"use strict";
const el = document.getElementById("wet"), W = 480, H = 270, x = el.getContext("2d"), calm = matchMedia("(prefers-reduced-motion: reduce)").matches, R = (a, b) => a + Math.random() * (b - a); el.width = W; el.height = H;
const MAX = 1400, SURF = .07, drops = [], rings = [], later = [], lens = []; let under = 0, out = new Float32Array(MAX * 8), rip = new Float32Array(32), stepT = 0;
const drop = (p, v, size, life, mist = 0) => { if (drops.length < MAX) drops.push({ p, v, size, life, age: 0, mist }); };
function ring(px, py, s) { rings.push([px, py, 0, s]); if (rings.length > 8) rings.shift(); }
// s: 0.1 a paddle, 0.7 stepping in, 1.3 a running jump
// self: it is you in the water, so your own view gets wet too
function burst(px, py, s, vx = 0, vy = 0, self = false) {
  if (calm) s *= .4; ring(px, py, s); if (s > .5) later.push([.22, () => ring(px, py, s * .7)], [.5, () => ring(px, py, s * .45)]);
  const n = Math.round(560 * s); for (let i = 0; i < n; i++) { const a = R(0, 6.283), r = R(.25, .6) * Math.min(1, .4 + s), o = R(.5, 2.6) * (.5 + s * .6), u = R(1.6, 5.4) * Math.sqrt(s); drop([px + Math.cos(a) * r, py + Math.sin(a) * r, SURF + .02], [Math.cos(a) * o + vx * .35, Math.sin(a) * o + vy * .35, u], R(.005, .017) * R(.6, 1.5), 3); }
  if (s > .5) { later.push([.16, () => { for (let i = 0; i < 200 * s; i++) { const a = R(0, 6.283), o = R(0, .8); drop([px + Math.cos(a) * .3, py + Math.sin(a) * .3, SURF + .02], [Math.cos(a) * o, Math.sin(a) * o, R(3, 6.6) * Math.sqrt(s)], R(.006, .024), 3); } }]);
    for (let i = 0; i < 34 * s; i++) { const a = R(0, 6.283), o = R(.4, 1.8); drop([px + Math.cos(a) * .7, py + Math.sin(a) * .7, SURF + R(.05, .3)], [Math.cos(a) * o, Math.sin(a) * o, R(.5, 2.0)], R(.16, .42), R(.5, 1.0), 1); }
    if (self && !calm) { under = Math.min(.55, .3 + s * .18); for (let i = 0; i < 46 * s; i++) lens.push({ x: R(0, W), y: R(-20, H), r: R(2, 9), v: R(2, 26), a: R(.5, 1), wait: under * .7 + R(0, .3) }); } }
}
function step(dt) {
  for (let i = later.length; i--;) if ((later[i][0] -= dt) <= 0) later.splice(i, 1)[0][1]();
  for (let i = drops.length; i--;) { const d = drops[i]; d.age += dt; d.v[2] -= (d.mist ? 2.2 : 9.8) * dt; const k = d.mist ? 1 - 1.8 * dt : 1 - .25 * dt; d.v[0] *= k; d.v[1] *= k; for (let a = 0; a < 3; a++) d.p[a] += d.v[a] * dt; if (d.mist) d.size += .35 * dt; if (d.age > d.life || d.p[2] < .02) { if (!d.mist && d.size > .02 && rings.length < 6 && Math.random() < .12 && inside(d.p)) ring(d.p[0], d.p[1], .10); drops[i] = drops[drops.length - 1]; drops.pop(); } }
  for (let i = rings.length; i--;) if ((rings[i][2] += dt) > 4.5) rings.splice(i, 1);
  if (under > 0 || lens.length) { under = Math.max(0, under - dt); paint(dt); el.className = ""; } else if (el.className !== "off") el.className = "off";
}
const inside = p => { const s = MAP.swim; return Math.abs(p[0] - s.x) < s.hx && Math.abs(p[1] - s.y) < s.hy; };
function paint(dt) {
  x.clearRect(0, 0, W, H); stepT += dt;
  if (under > 0) { const k = Math.min(1, under * 5); x.fillStyle = `rgba(92,170,200,${.62 * k})`; x.fillRect(0, 0, W, H); for (let i = 0; i < 130; i++) { const a = (i * 97.3) % W, y = H - ((stepT * (160 + (i * 37) % 190) + i * 53) % (H + 20)), r = 1.5 + (i * 7) % 8; x.fillStyle = `rgba(236,250,255,${(.18 + (i % 5) * .1) * k})`; x.beginPath(); x.arc(a + Math.sin(stepT * 9 + i) * 4, y, r, 0, 7); x.fill(); } }
  for (let i = lens.length; i--;) { const l = lens[i]; if ((l.wait -= dt) > 0) continue; l.y += l.v * dt; l.a -= dt * .42; if (l.a <= 0 || l.y > H + 12) { lens.splice(i, 1); continue; }
    const g = x.createRadialGradient(l.x - l.r * .3, l.y - l.r * .4, l.r * .1, l.x, l.y, l.r); g.addColorStop(0, `rgba(255,255,255,${.75 * l.a})`); g.addColorStop(.35, `rgba(200,230,242,${.20 * l.a})`); g.addColorStop(.85, `rgba(160,208,228,${.34 * l.a})`); g.addColorStop(1, "rgba(60,110,140,0)"); x.fillStyle = g; x.beginPath(); x.ellipse(l.x, l.y, l.r * .85, l.r * (1 + l.v * .015), 0, 0, 7); x.fill(); }
}
function data() { let n = 0; for (const d of drops) { const f = d.mist ? .20 * (1 - d.age / d.life) : -1; out.set([...d.p, d.size, ...d.v, f], n++ * 8); } rip.fill(0); rings.forEach((r, i) => rip.set(r, i * 4)); return { drops: out, n, rip }; }
globalThis.SPLASH = { burst, ring, step, data, clear() { drops.length = rings.length = later.length = lens.length = 0; under = 0; }, get count() { return drops.length; } };
})();
