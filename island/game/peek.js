// What is right in front of your face while hiding: cupboard doors, stone, curtains, leaves, painted from the game's own textures.
(() => {
"use strict";
const el = document.getElementById("peek"), W = 768, H = 432, x = el.getContext("2d"), T = {}; el.width = W; el.height = H;
const ready = Promise.all(Object.entries(globalThis.PEEK_TEX || {}).map(([k, src]) => new Promise(done => { const i = new Image(); i.onload = () => { T[k] = i; done(); }; i.onerror = done; i.src = src; })));
let seed = 1; const rnd = (a = 1, b) => { seed = (seed * 16807) % 2147483647; const r = seed / 2147483647; return b === undefined ? r * a : a + r * (b - a); };
// a piece of material: s = size of the texture, turn = grain lies sideways
function piece(m, a, b, w, h, s = 1, turn = false, ox = rnd(256), oy = rnd(256)) {
  x.save(); x.beginPath(); x.rect(a, b, w, h); x.clip();
  if (T[m]) { const p = x.createPattern(T[m], "repeat"), q = new DOMMatrix().translate(a - ox * s, b - oy * s); p.setTransform(turn ? q.rotate(90).scale(s) : q.scale(s)); x.fillStyle = p; } else x.fillStyle = "#5a4632";
  x.fillRect(a, b, w, h); x.restore();
}
const fade = (a, b, c, d, ...stops) => { const g = x.createLinearGradient(a, b, c, d); stops.forEach(([t, col]) => g.addColorStop(t, col)); return g; };
const shade = (a, b, w, h, g) => { x.fillStyle = g; x.fillRect(a, b, w, h); };
const dark = a => `rgba(14,9,5,${a})`, lit = a => `rgba(255,226,176,${a})`;
function board(m, a, b, w, h, s, turn, k = .3) {           // one plank with worn, light-catching edges
  piece(m, a, b, w, h, s, turn); shade(a, b, w, h, dark(k));
  if (turn) { shade(a, b, w, 2, lit(.5)); shade(a, b + h - 3, w, 3, dark(.65)); } else { shade(a, b, 2, h, lit(.28)); shade(a + w - 3, b, 3, h, dark(.6)); }
}
function iron(a, b, w, h) { x.fillStyle = "#1d1b1c"; x.fillRect(a, b, w, h); shade(a, b, w, h, fade(a, b, a, b + h, [0, "rgba(190,180,170,.45)"], [.25, "rgba(90,86,84,.2)"], [1, "rgba(0,0,0,.4)"])); x.fillStyle = "#8d857c"; for (const [i, j] of [[4, 4], [w - 7, 4], [4, h - 7], [w - 7, h - 7]]) x.fillRect(a + i, b + j, 3, 3); }
function louvre(m) {
  const mid = W / 2;
  for (const s of [0, 1]) {
    const a = s ? mid + 3 : 0, w = mid - 3, st = 46;
    for (let y = 40; y < H - 60; y += 35) {
      if (y > 205 && y < 235) continue;
      board(m, a + st, y, w - st * 2, 21, .8, true, .22); shade(a + st, y, w - st * 2, 21, fade(0, y, 0, y + 21, [0, lit(.16)], [.3, "rgba(0,0,0,0)"], [1, dark(.62)]));
      shade(a + st, y + 21, w - st * 2, 5, fade(0, y + 21, 0, y + 26, [0, dark(.7)], [1, dark(0)]));
    }
    for (const [y, h] of [[0, 40], [205, 30], [H - 58, 58]]) board(m, a + st, y, w - st * 2, h, 1, true, .34);
    for (const q of [a, a + w - st]) { board(m, q, 0, st, H, 1, false, .3); shade(q, 0, st, H, q === a ? fade(q, 0, q + st, 0, [0, dark(.5)], [1, dark(0)]) : fade(q, 0, q + st, 0, [0, dark(0)], [1, dark(.4)])); }
    const inner = s ? a : a + w - 4; shade(inner, 0, 4, H, lit(.32));
    for (const y of [70, H - 110]) iron(s ? W - 74 : 0, y, 74, 22);
  }
  iron(mid - 34, 196, 30, 44); iron(mid + 5, 196, 30, 44); x.fillStyle = "#3a3431"; x.fillRect(mid - 24, 213, 48, 9); shade(mid - 24, 213, 48, 2, lit(.5));
}
function hatch() {
  const n = 9, w = W / n; for (let i = 0; i < n; i++) { board("floorw", i * w + 3, 0, w - 6, 168 + rnd(-3, 6), 1, false, .35); }
  board("wood", 0, 52, W, 34, 1, true, .4); shade(0, 86, W, 14, fade(0, 86, 0, 100, [0, dark(.7)], [1, dark(0)])); for (const a of [150, W - 190]) iron(a, 40, 40, 60);
  for (let i = 1; i < n; i++) shade(i * w - 3, 0, 6, 168, fade(0, 0, 0, 168, [0, lit(.75)], [1, lit(.12)])); piece("stone", 0, 160, 92, H, .9); shade(0, 160, 92, H, fade(0, 0, 92, 0, [0, dark(.8)], [1, dark(.35)]));
}
function stone() {
  const w = 214, e = i => w + Math.sin(i * .11) * 4 + Math.sin(i * .037) * 6; x.save(); x.beginPath(); x.moveTo(0, 0); for (let y = 0; y <= H; y += 6) x.lineTo(e(y), y); x.lineTo(0, H); x.clip(); piece("stone", 0, 0, w + 12, H, 1.15, false, 40, 20);
  shade(0, 0, w + 12, H, fade(0, 0, w + 12, 0, [0, dark(.72)], [.7, dark(.3)], [.93, lit(.12)], [1, lit(.42)])); x.restore(); x.strokeStyle = dark(.55); x.lineWidth = 3; x.beginPath(); for (let y = 0; y <= H; y += 6) x.lineTo(e(y) + 1, y); x.stroke();
}
function column() {                                         // fluted marble, very close
  let a = 0; for (const w of [70, 62, 50, 34, 18]) { piece("trim", a, 0, w, H, 1.5); piece("stone", a, 0, 0, 0); shade(a, 0, w, H, fade(a, 0, a + w, 0, [0, "rgba(40,30,22,.62)"], [.16, "rgba(40,30,22,.2)"], [.6, lit(.10)], [.88, lit(.30)], [1, dark(.35)])); a += w; }
  shade(0, 0, a, H, fade(0, 0, a, 0, [0, dark(.55)], [1, dark(.05)])); x.strokeStyle = "rgba(60,46,34,.5)"; x.lineWidth = 1.5; for (let i = 0; i < 9; i++) { let p = rnd(a), q = rnd(H); x.beginPath(); x.moveTo(p, q); for (let k = 0; k < 6; k++) x.lineTo(p = Math.min(a - 2, p + rnd(-11, 11)), q += rnd(6, 20)); x.stroke(); }
}
function drape(m, a, b, inner, thin = 1) {                  // hanging folds from a to b; the loose edge is at `inner`
  const s = inner === b ? 1 : -1; x.save(); x.beginPath(); const e = y => inner + s * (Math.sin(y * .012 + 1) * 13 + Math.sin(y * .031) * 5); x.moveTo(inner === b ? a : b, 0); for (let y = 0; y <= H; y += 6) x.lineTo(e(y), y); x.lineTo(inner === b ? a : b, H); x.clip(); x.globalAlpha = thin; const l = Math.min(a, b) - 24, w = Math.abs(b - a) + 48; piece(m, l, 0, w, H, 1); x.globalAlpha = 1;
  let p = l; while (p < l + w) { const f = rnd(26, 52), lean = rnd(-14, 14); x.save(); x.transform(1, 0, lean / H, 1, 0, 0); shade(p, 0, f, H, fade(p, 0, p + f, 0, [0, dark(.62)], [.28, dark(.18)], [.55, lit(.20)], [.78, dark(.12)], [1, dark(.62)])); x.restore(); p += f; }
  shade(l, 0, w, H, fade(0, 0, 0, H, [0, dark(.4)], [.35, dark(.1)], [1, dark(.35)])); x.strokeStyle = lit(.45); x.lineWidth = 3; x.beginPath(); for (let y = 0; y <= H; y += 6) x.lineTo(e(y) - s * 2, y); x.stroke(); x.restore();
}
function cloth() {
  board("wood", 0, 0, W, 62, 1, true, .5); shade(0, 50, W, 12, dark(.6)); const e = p => 206 + Math.sin(p * .021) * 9 + Math.abs(Math.sin(p * .0135 + .4)) * 20;
  x.save(); x.beginPath(); x.moveTo(0, 58); for (let p = 0; p <= W; p += 6) x.lineTo(p, e(p)); x.lineTo(W, 58); x.clip(); piece("linen", 0, 58, W, 200, 1); let p = 0; while (p < W) { const f = rnd(30, 74); shade(p, 58, f, 200, fade(p, 0, p + f, 0, [0, dark(.42)], [.3, dark(.08)], [.6, lit(.18)], [1, dark(.42)])); p += f; }
  shade(0, 58, W, 200, fade(0, 58, 0, 250, [0, dark(.55)], [.6, dark(.12)], [1, lit(.12)])); x.strokeStyle = "rgba(190,150,96,.8)"; x.lineWidth = 3; x.setLineDash([5, 3]); x.beginPath(); for (let q = 0; q <= W; q += 6) x.lineTo(q, e(q) - 9); x.stroke(); x.setLineDash([]); x.restore();
  for (const s of [0, 1]) { board("wood", s ? W - 58 : 18, 58, 40, H, 1, false, .45); }
}
function chair() {
  const top = p => H - 120 - 62 * Math.sqrt(Math.max(0, 1 - ((p - W / 2) / (W * .56)) ** 2)); x.save(); x.beginPath(); x.moveTo(0, H); for (let p = 0; p <= W; p += 6) x.lineTo(p, top(p)); x.lineTo(W, H); x.clip(); piece("fabric2", 0, 200, W, H, 1); shade(0, 200, W, H, fade(0, 240, 0, H, [0, lit(.10)], [.25, dark(.2)], [1, dark(.75)]));
  for (let i = 0; i < 9; i++) for (let j = 0; j < 3; j++) { const a = 40 + i * 86 + (j % 2) * 43, b = 318 + j * 44; const g = x.createRadialGradient(a, b, 1, a, b, 34); g.addColorStop(0, dark(.75)); g.addColorStop(1, dark(0)); x.fillStyle = g; x.fillRect(a - 34, b - 34, 68, 68); x.fillStyle = "#c79a4c"; x.beginPath(); x.arc(a, b, 3.5, 0, 7); x.fill(); }
  x.restore(); x.lineWidth = 15; x.strokeStyle = "#3c2415"; x.beginPath(); for (let p = 0; p <= W; p += 6) x.lineTo(p, top(p)); x.stroke(); x.lineWidth = 3; x.strokeStyle = "rgba(226,170,104,.6)"; x.beginPath(); for (let p = 0; p <= W; p += 6) x.lineTo(p, top(p) - 5); x.stroke();
}
function leaves() {
  const G = [["#1f3a1c", "#2d5226"], ["#2c5324", "#44752f"], ["#3a6a2c", "#5f9440"], ["#477d34", "#7fae52"]]; x.strokeStyle = "#3a2817"; for (let i = 0; i < 12; i++) { x.lineWidth = rnd(2, 6); const s = i % 2 ? W : 0, y = rnd(H); x.beginPath(); x.moveTo(s, y); x.quadraticCurveTo(s + (s ? -1 : 1) * 110, y + rnd(-40, 40), s + (s ? -1 : 1) * rnd(170, 270), y + rnd(-90, 90)); x.stroke(); }
  for (let k = 0; k < 4; k++) for (let i = 0; i < 105; i++) {
    const a = rnd(6.283), q = 1.0 + rnd(.62) - k * .045, cx = W / 2 + Math.cos(a) * W * .37 * q, cy = H / 2 + Math.sin(a) * H * .37 * q, L = rnd(26, 58), w = L * rnd(.26, .4), [d, l] = G[k]; if (cx < -40 || cx > W + 40 || cy < -40 || cy > H + 40) continue;
    x.save(); x.translate(cx, cy); x.rotate(rnd(6.283)); x.fillStyle = "rgba(8,16,6,.4)"; x.beginPath(); x.ellipse(4, 6, L * .55, w * .6, 0, 0, 7); x.fill();
    for (const s of [-1, 1]) { x.fillStyle = s < 0 ? d : l; x.beginPath(); x.moveTo(-L * .55, 0); x.lineTo(-L * .15, s * w * .55); x.lineTo(L * .2, s * w * .45); x.lineTo(L * .6, 0); x.fill(); } x.strokeStyle = "rgba(214,232,160,.42)"; x.lineWidth = 1.4; x.beginPath(); x.moveTo(-L * .7, 0); x.lineTo(L * .55, 0); for (const t of [-.25, 0, .22]) { x.moveTo(L * t, 0); x.lineTo(L * (t + .16), w * .3); x.moveTo(L * t, 0); x.lineTo(L * (t + .16), -w * .3); } x.stroke(); x.restore();
  }
}
let sheet = null; function water(t) {                       // falling water, slides down for ever
  if (!sheet) { sheet = document.createElement("canvas"); sheet.width = W; sheet.height = H; const c = sheet.getContext("2d"); seed = 5; for (let i = 0; i < 330; i++) { const a = rnd(W), y = rnd(H), w = rnd(2, 15), h = rnd(90, 300), o = rnd(.05, .3); for (const d of [0, -H]) { const g = c.createLinearGradient(0, y + d, 0, y + d + h); g.addColorStop(0, "rgba(255,255,255,0)"); g.addColorStop(.5, rnd() < .6 ? `rgba(222,242,250,${o})` : `rgba(110,176,204,${o})`); g.addColorStop(1, "rgba(255,255,255,0)"); c.fillStyle = g; c.fillRect(a, y + d, w, h); } } }
  x.clearRect(0, 0, W, H); x.fillStyle = "rgba(150,205,224,.30)"; x.fillRect(0, 0, W, H); for (const [v, o] of [[330, 1], [520, .6]]) { const y = (t * v) % H; x.globalAlpha = o; x.drawImage(sheet, 0, y); x.drawImage(sheet, 0, y - H); } x.globalAlpha = 1;
}
function kind(h) {
  if (/barrels/.test(h.name)) return null; if (/hatch/.test(h.name)) return hatch; if (/cupboard/i.test(h.name)) return () => louvre("plank"); if (h.view === "slats") return () => louvre("wood");
  if (/chairs/.test(h.name)) return chair; if (/pillar|column|colonnade/i.test(h.name)) return column; if (h.view === "stone") return stone; if (h.view === "leaves") return leaves; if (h.view === "cloth") return cloth; if (h.view === "water") return () => water(0);
  const m = h.zone === "theatre" ? "velvet" : /^bed/.test(h.zone) || /cabin 2/.test(h.name) ? "linen" : "fabric2"; return () => { drape(m, 0, W * .40, W * .40); drape(m, W * .60, W, W * .60); };
}
let now = null;
async function show(h) { now = h; if (!h) { el.className = "off"; return; } const f = kind(h); x.clearRect(0, 0, W, H); if (!f) { el.className = "off"; return; } await ready; if (now !== h) return; seed = 1 + [...h.area + h.name].reduce((a, c) => (a * 31 + c.charCodeAt(0)) % 100000, 7); x.clearRect(0, 0, W, H); f(); el.className = ""; }
// the cover stays put while you turn your head, so it slides a little the other way
function turn(d, t) { if (!now) return; el.style.transform = `translateX(${(d * 7).toFixed(2)}%)`; if (now.view === "water" && t) water(t); }
globalThis.PEEK = { show, turn, ready };
})();
