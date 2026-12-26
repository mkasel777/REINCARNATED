// The island in plain blocks. 1 unit = 1 metre, x = east, y = north, z = up.
// Layout only: engine.js draws it, test.js walks it. Sizes come from the approved scenes in env/.
(() => {
"use strict";
const PI = Math.PI, cos = Math.cos, sin = Math.sin, E = 0, N = PI / 2, W = PI, S = -PI / 2;
const C = { stone: "c9bfae", wall: "d6ccbb", trim: "ece5d6", dark: "6d5a4a", wood: "a98660", roof: "c98a68", path: "e2d8c2", hedge: "7f9c6c", leaf: "93ad7c", lav: "b3a2d2", iris: "8f8fcf",
  water: "8fc6d6", glass: "9db8e0", sun: "f0b878", red: "b8695c", blue: "7d95bd", track: "c98468", door: "7a4f34", secret: "7a62a8", hide: "c4505a", grass: "b7c79c", sand: "e4d6b4", linen: "f2eee6", floor: "d8d0c2" };
for (const k in C) C[k] = [0, 2, 4].map(i => parseInt(C[k].substr(i, 2), 16) / 255);

const zones = {}, doors = [], hides = [], seats = [], areas = [], places = [], woods = [];
function zone(id, name, o = {}) { return zones[id] = { id, name, boxes: [], prisms: [], quads: [], signs: [], cols: [], indoor: true, ...o }; }

// ---------- building blocks ----------
function box(Z, x, y, z, sx, sy, sz, col, yaw = 0, o = {}) {
  Z.boxes.push({ x, y, z, sx, sy, sz, yaw, col, a: o.a || 1 });
  if (o.solid !== false) Z.cols.push({ x, y, hx: sx / 2, hy: sy / 2, c: cos(yaw), s: sin(yaw), z0: z, z1: z + sz, water: !!o.water });
}
function prism(Z, x, y, z, r, h, col, o = {}) {
  Z.prisms.push({ x, y, z, r, r2: o.r2 ?? r, ry: o.ry || r, h, col, n: o.n || 8, a: o.a || 1 });
  if (o.solid !== false) Z.cols.push({ x, y, r: o.cr || r, ry: o.ry || o.cr || r, z0: z, z1: z + h, water: !!o.water });
}
const quad = (Z, p, col, a = 1) => Z.quads.push({ p, col, a });
const sign = (Z, text, x, y, z, yaw, h = .5) => Z.signs.push({ text, x, y, z, yaw, h });
// Wall along p0 -> p1. Openings: { at, w, lo, hi, fill, col }, `at` measured from p0.
function wall(Z, p0, p1, z0, z1, th, col, ops = []) {
  const L = Math.hypot(p1[0] - p0[0], p1[1] - p0[1]), yaw = Math.atan2(p1[1] - p0[1], p1[0] - p0[0]);
  const put = (a, b, lo, hi, c, t, o) => { if (b - a > .01 && hi - lo > .01) { const m = (a + b) / 2; box(Z, p0[0] + cos(yaw) * m, p0[1] + sin(yaw) * m, lo, b - a, t, hi - lo, c, yaw, o); } };
  let at = 0;
  for (const o of [...ops].sort((a, b) => a.at - b.at)) {
    const a = o.at - o.w / 2, b = o.at + o.w / 2;
    put(at, a, z0, z1, col, th); put(a, b, z0, o.lo, col, th); put(a, b, o.hi, z1, col, th);
    if (o.fill) put(a, b, Math.max(o.lo, z0), o.hi, o.col || C.glass, th * .3, { a: o.fill === "glass" ? .75 : 1 });
    at = b;
  }
  put(at, L, z0, z1, col, th);
}
function vault(Z, x0, x1, y0, y1, z, rise, col, a = 1, n = 10) {
  const P = i => [(x0 + x1) / 2 - cos(i / n * PI) * (x1 - x0) / 2, z + sin(i / n * PI) * rise];
  for (let i = 0; i < n; i++) { const [a0, b0] = P(i), [a1, b1] = P(i + 1); quad(Z, [[a0, y0, b0], [a1, y0, b1], [a1, y1, b1], [a0, y1, b0]], col, a); }
}
function gable(Z, x, y, w, d, z, rise, col, alongX = false) {
  const T = (a, b, h) => alongX ? [x + b, y + a, h] : [x + a, y + b, h], h = w / 2, e = d / 2;
  for (const s of [-1, 1]) {
    quad(Z, [T(s * h, -e, z), T(s * h, e, z), T(0, e, z + rise), T(0, -e, z + rise)], col);
    quad(Z, [T(-h, s * e, z), T(h, s * e, z), T(0, s * e, z + rise), T(0, s * e, z + rise)], C.trim);
  }
}
const statue = (Z, x, y, z, h) => { box(Z, x, y, z, h * .24, h * .2, h * .62, C.trim); box(Z, x, y, z + h * .62, h * .34, h * .18, h * .2, C.trim); box(Z, x, y, z + h * .84, h * .12, h * .12, h * .16, C.trim); };
const tree = (Z, x, y, h = 6, R = 2.2, col = C.leaf) => { prism(Z, x, y, 0, .3, h * .5, C.wood, { n: 6 }); prism(Z, x, y, h * .4, R, h * .6, col, { n: 7, r2: R * .55, solid: false }); };
const cypress = (Z, x, y, h = 8, r = .9) => prism(Z, x, y, 0, r, h, C.hedge, { n: 7, r2: .1, cr: r * .8 });
const pot = (Z, x, y, k = 1) => { prism(Z, x, y, 0, .34 * k, .5 * k, C.trim); prism(Z, x, y, .5 * k, .55 * k, 1.1 * k, C.leaf, { solid: false }); };
function chair(Z, x, y, yaw, col = C.sun) { box(Z, x, y, 0, .46, .46, .46, col, yaw); box(Z, x - cos(yaw) * .2, y - sin(yaw) * .2, .46, .06, .46, .55, col, yaw); }
function table(Z, x, y, r, n, rot = 0) { prism(Z, x, y, 0, r, .76, C.linen, { n: 10 }); for (let i = 0; i < n; i++) { const a = rot + i * 2 * PI / n; chair(Z, x + cos(a) * (r + .3), y + sin(a) * (r + .3), a + PI); } }
const hedge = (Z, a, b, h = 3, w = 1) => { const L = Math.hypot(b[0] - a[0], b[1] - a[1]); box(Z, (a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0, L + w, w, h, C.hedge, Math.atan2(b[1] - a[1], b[0] - a[0])); };
// A plain room centred on x, from y0 to y1, for places that have no approved picture yet.
function room(Z, X, y0, y1, h, col) {
  box(Z, 0, (y0 + y1) / 2, -.1, 2 * X, y1 - y0, .1, C.floor); box(Z, 0, (y0 + y1) / 2, h, 2 * X, y1 - y0, .1, C.dark, 0, { solid: false });
  wall(Z, [-X, y0 - .15], [X, y0 - .15], 0, h, .3, col); wall(Z, [-X, y1 + .15], [X, y1 + .15], 0, h, .3, col);
  for (const s of [-1, 1]) wall(Z, [s * (X + .15), y0], [s * (X + .15), y1], 0, h, .3, col);
}

let swim = null;      // the pool: the one stretch of water you can get into
// ---------- doors, hiding spots ----------
// `out` is the way you face when you come out of that side of the door.
function link(a, b, o = {}) {
  const id = doors.length / 2;
  [[a, b], [b, a]].forEach(([d, t]) => {
    doors.push({ id, zone: d.z, x: d.x, y: d.y, h: d.h || 0, out: d.out, label: d.say, to: { zone: t.z, x: t.x + cos(t.out) * (t.near || 1), y: t.y + sin(t.out) * (t.near || 1), h: t.h || 0, yaw: t.out }, secret: !!o.secret });
    if (!d.open) box(zones[d.z], d.x + cos(d.out) * .06, d.y + sin(d.out) * .06, d.h || 0, .14, d.w || 1.5, d.t || 2.3, o.secret ? C.secret : C.door, d.out, { solid: false });
  });
}
// (x, y) is where you stand to use it; the camera then moves to `cam`.
// places to use: stand at, sit on, lie on. cam = where your eyes end up, yaw = the way you face, reach = how close you must be
function seat(zone, x, y, cam, yaw, label, kind = "sit", h = 0, reach = 1.5) { seats.push({ zone, x, y, h, cam, yaw, label, kind, reach }); }
// chairs where the scenery really has them (its tables are turned at random, so these are copied from it)
function chairs(Z, id, list) { for (const [x, y, yaw] of list) { chair(Z, x, y, yaw); seat(id, x, y, [x + cos(yaw) * .04, y + sin(yaw) * .04, 1.18], yaw, "Sit down"); } }
function hide(area, name, z, x, y, cam, yaw, view, h = 0) {
  hides.push({ area, name, zone: z, x, y, h, cam, yaw, view }); prism(zones[z], x, y, h, .28, .04, C.hide, { solid: false, n: 12 });
}
const area = (name, z, x0, y0, x1, y1) => areas.push({ name, zone: z, x0, y0, x1, y1 });
const place = (name, z, x, y, yaw, h = 0) => places.push({ name, zone: z, x, y, yaw, h });

// ================================================================= ISLAND
const I = zone("island", "Island", { indoor: false });
function rim(t) {
  const off = (((t + 3 * PI / 2) % (2 * PI)) + 2 * PI) % (2 * PI) - PI, bay = 1 - .36 * Math.exp(-((off / .36) ** 2)), w = 1 + .05 * sin(3 * t + 1) + .035 * sin(7 * t);
  return [172 * bay * w * cos(t), (sin(t) > 0 ? 122 : 108) * bay * w * sin(t)];
}
const RN = 180, shore = Array.from({ length: RN }, (_, i) => rim(i * 2 * PI / RN));
function insidePoly(P, x, y) { let c = false; for (let i = 0, j = P.length - 1; i < P.length; j = i++) if ((P[i][1] > y) !== (P[j][1] > y) && x < (P[j][0] - P[i][0]) * (y - P[i][1]) / (P[j][1] - P[i][1]) + P[i][0]) c = !c; return c; }
const safe = shore.map(([x, y]) => { const r = Math.hypot(x, y); return [x * (1 - 1.5 / r), y * (1 - 1.5 / r)]; });
I.inside = (x, y) => insidePoly(safe, x, y) || (Math.abs(x) < 5.1 && y > -106.6 && y < -60);
for (let i = 0; i < RN; i++) {
  const [a, b] = [shore[i], shore[(i + 1) % RN]], k = .955, K = p => [p[0] * k, p[1] * k, 0];
  quad(I, [[0, 0, 0], K(a), K(b), [0, 0, 0]], C.grass); quad(I, [K(a), [...a, 0], [...b, 0], K(b)], C.sand); quad(I, [[...a, 0], [a[0] * 1.03, a[1] * 1.03, -3.2], [b[0] * 1.03, b[1] * 1.03, -3.2], [...b, 0]], C.stone);
}
quad(I, [[-1400, -1400, -3], [1400, -1400, -3], [1400, 1400, -3], [-1400, 1400, -3]], C.water);

// Paths. The first group is on the approved map; `loop` is the new outer route from the plan.
const roads = {
  old: [[[-20, 0], [-54, 0]], [[-74, 0], [-116, 0]], [[20, 0], [88, 0], [110, 0]], [[88, 0], [92, -9], [92, -15.5]], [[0, 20], [0, 36]], [[0, -20], [0, -30]], [[0, -66], [0, -72]],
    [[0, 32], [-17, 33], [-23, 47], [-44, 66], [-78, 64], [-88, 64], [-88, 67]], [[0, 32], [17, 33], [23, 47], [40, 66], [63, 67], [80, 66], [80, 70]], [[-10, 55], [-20, 54.5], [-30, 54]], [[10, 55], [20, 54.5], [28, 53]]],
  loop: [[[-123, 19], [-126, 31], [-118, 52], [-88, 63]], [[80, 66], [104, 60], [128, 26]], [[97, 80], [106, 72], [104, 60]], [[110, 0], [109, 14], [116, 24], [128, 26]], [[110, 0], [109, -18], [122, -35]],
    [[88, -2], [81, -12], [80, -38], [60, -52]], [[122, -35], [96, -52], [60, -52], [30, -64], [0, -68.5], [-26, -62], [-50, -50], [-64, -32], [-79, -27], [-79, 0]]],
};
for (const [k, list] of Object.entries(roads)) for (const R of list) {
  const w = k === "old" ? 4.4 : 3, z = k === "old" ? .02 : .015, col = k === "old" ? C.path : [.9, .78, .62];
  for (let i = 0; i + 1 < R.length; i++) {
    const [a, b] = [R[i], R[i + 1]], L = Math.hypot(b[0] - a[0], b[1] - a[1]), n = [-(b[1] - a[1]) / L * w / 2, (b[0] - a[0]) / L * w / 2];
    quad(I, [[a[0] - n[0], a[1] - n[1], z], [b[0] - n[0], b[1] - n[1], z], [b[0] + n[0], b[1] + n[1], z], [a[0] + n[0], a[1] + n[1], z]], col);
    if (i) prism(I, a[0], a[1], 0, w / 2, z, col, { solid: false, n: 12 });
  }
}
const segs = [...roads.old, ...roads.loop].flatMap(R => R.slice(1).map((b, i) => [R[i], b]));
const roadGap = (x, y) => Math.min(...segs.map(([a, b]) => { const dx = b[0] - a[0], dy = b[1] - a[1], t = Math.max(0, Math.min(1, ((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy))); return Math.hypot(x - a[0] - dx * t, y - a[1] - dy * t); }));

// Town hall outside: eight walls, ring of columns, dome
prism(I, 0, 0, 0, 28, .03, C.path, { solid: false, n: 32 });
for (let i = 0; i < 8; i++) {
  const a = i * PI / 4, u = [-sin(a), cos(a)], h = 20 * Math.tan(PI / 8), c = [cos(a) * 19.5, sin(a) * 19.5];
  wall(I, [c[0] - u[0] * h, c[1] - u[1] * h], [c[0] + u[0] * h, c[1] + u[1] * h], 0, 22, 1, C.stone, [{ at: h, w: 6, lo: 7, hi: 16, fill: "solid", col: i % 2 ? C.glass : C.sun }]);
  for (let q = 0; q < 3; q++) { const b = PI / 8 + a + q * PI / 12; prism(I, cos(b) * 24, sin(b) * 24, 0, .9, 17, C.trim); }
  const D = [[1, 0], [.8, 7], [.62, 10], [.41, 12.2], [0, 13.6]], V = (j, k) => [cos(PI / 8 + j * PI / 4) * 21.6 * D[k][0], sin(PI / 8 + j * PI / 4) * 21.6 * D[k][0], 22 + D[k][1]];
  for (let k = 0; k < 4; k++) quad(I, [V(i, k), V(i + 1, k), V(i + 1, k + 1), V(i, k + 1)], i % 2 ? C.glass : C.lav);
  const o = r => [cos(PI / 8 + a) * r, sin(PI / 8 + a) * r], o2 = r => [cos(PI / 8 + a + PI / 4) * r, sin(PI / 8 + a + PI / 4) * r];
  quad(I, [[...o(27.5), 17], [...o2(27.5), 17], [...o2(20), 20.5], [...o(20), 20.5]], C.roof);
}
// Dorms, theatre, food court, shack: closed shells, you load in through the door
const shell = (x, y, w, d, h, rise, col = C.stone, alongX = false) => { box(I, x, y, 0, w, d, h, col); gable(I, x, y, (alongX ? d : w) + 1.6, (alongX ? w : d) + 1.6, h, rise, C.roof, alongX); };
shell(-64, 0, 20, 54, 12, 5); shell(-88, 84, 30, 34, 15, 6); shell(93, -20, 10, 9, 5, 3.4, C.wood);
for (let i = 0; i < 5; i++) for (const s of [-1, 1]) box(I, -64 + s * 10, -20 + i * 10, 6.5, .2, 3, 4, (i + s) % 2 ? C.sun : C.glass, 0, { solid: false });
for (let i = 0; i < 6; i++) if (i !== 2 && i !== 3) prism(I, -101 + i * 5.2, 65.6, 0, .8, 15, C.trim);
box(I, 0, -48, 0, 24, 36, 7, C.stone); for (const s of [-1, 1]) for (let k = 0; k < 4; k++) { box(I, s * 12, -61.5 + k * 9, 1, .2, 5, 4, C.glass, 0, { solid: false }); box(I, s * 13.2, -61.5 + k * 9, 4.6, 2.6, 6.4, .15, k % 2 ? C.sun : C.blue, 0, { solid: false }); }
vault(I, -12, 12, -66, -30, 7, 5.4, C.glass);
box(I, 0, -86, -.6, 11, 42, .8, C.wood); for (const s of [-1, 1]) { box(I, s * 5.3, -89, .2, .15, 35, .9, C.dark); for (let y = -105; y < -72; y += 11) box(I, s * 5.2, y, .2, .25, .25, 3, C.dark); } box(I, 0, -106.8, .2, 10.6, .15, .9, C.dark);

// Pool: approved size, inside the wider terrace of the map
{
  const X = -128, Y = -11, at = (x, y) => [X + x, Y + y], HC = 5.4;
  quad(I, [[-151, -29, .01], [-105, -29, .01], [-105, 29, .01], [-151, 29, .01]], C.path);
  box(I, X, Y + 12, 0, 9.2, 19, .08, C.water, 0, { water: true }); I.cols[I.cols.length - 1].swim = true; swim = { x: X, y: Y + 12, hx: 4.6, hy: 9.5 };
  for (const s of [-1, 1]) { box(I, X, Y + 12 + s * 9.85, 0, 10.6, .7, .2, C.trim); box(I, X + s * 4.95, Y + 12, 0, .7, 19, .2, C.trim); }
  for (const s of [-1, 1]) {
    for (let i = 0; i < 10; i++) prism(I, X + s * 7.4, Y - 4 + 3.4 * i, 0, .36, HC, C.trim);
    box(I, X + s * 7.4, Y + 11, HC, 1.1, 36, .9, C.trim); quad(I, [[X + s * 6.6, Y - 7, HC + .95], [X + s * 6.6, Y + 29, HC + .95], [X + s * 12.2, Y + 29, HC + 2.4], [X + s * 12.2, Y - 7, HC + 2.4]], C.roof);
    const ops = []; for (let i = 0; i < 9; i++) ops.push(s > 0 && i === 4 ? { at: 1.7 + 3.4 * i, w: 3, lo: 0, hi: 3.6 } : { at: 1.7 + 3.4 * i, w: 1.9, lo: 1, hi: 4, fill: "glass", col: i % 2 ? C.sun : C.glass });
    wall(I, [X + s * 11.9, Y - 4], [X + s * 11.9, Y + 26.6], 0, HC + 2.4, .6, C.stone, ops);
  }
  for (const i of [2, 3, 5, 6]) { const y = Y - 4 + 3.4 * i, L = i === 3 ? 1.2 : 1.5; box(I, X + 9.6, y, 0, 3.6, .2, 3.3, C.stone); box(I, X + 7.9, y + .3 + L / 2, 0, .12, L, 3.2, i % 2 ? C.linen : C.blue); }
  for (const i of [0, 2, 4, 6, 8]) pot(I, X - 7.4, Y - 2.3 + 3.4 * i, 1.4);
  for (let i = 0; i < 5; i++) prism(I, X - 5 + i * 2.5, Y + 26.6, 0, .36, HC, C.trim); box(I, X, Y + 26.6, HC, 13.7, 1.1, .75, C.trim); gable(I, X, Y + 27.4, 15.4, 3, HC + .75, 2.4, C.roof);
  wall(I, at(-11.9, 29.6), at(11.9, 29.6), 0, HC + 1, .6, C.stone, [{ at: 16.9, w: 2.4, lo: 0, hi: 3.4 }]); wall(I, at(-11.9, -9.7), at(11.9, -9.7), 0, 3, .6, C.stone);
  box(I, X, Y + 23.7, 0, 2.4, 1.7, 1, C.trim); statue(I, X, Y + 23.7, 1, 4.6);
  [3.6, 6.4, 9.2, 14.2, 17].forEach((y, i) => box(I, X - 5.95, Y + y, 0, .75, 1.9, .42, i % 2 ? C.linen : C.sun));
  [2, 5, 6].forEach((i, k) => { const y = Y - 4 + 3.4 * i; hide("Pool", "Changing cabin " + (k + 1), "island", X + 9.2, y + 2.7, [X + 7.65, y + 1.7, 1.55], W, "curtain"); });
  sign(I, "POOL", X + 12.35, Y + 11.3, 4.2, E, .7); sign(I, "POOL", X + 5, Y + 30, 4, N, .6);
  area("Pool", "island", X - 12, Y - 10, X + 12, Y + 30); place("Pool", "island", X + 9.5, Y + 11.3, W);
}
// Fountain court
{
  const Y = 36, cy = 44; prism(I, 0, cy, 0, 17, .025, C.path, { solid: false, n: 32 });
  prism(I, 0, cy, 0, 7.8, .8, C.trim, { n: 24 }); prism(I, 0, cy, .8, 7, .02, C.water, { solid: false, n: 24 }); prism(I, 0, cy, .8, 1.1, 2.3, C.trim); prism(I, 0, cy, 2.9, 3.2, .25, C.water, { n: 16 }); prism(I, 0, cy, 3.1, .5, 1.6, C.trim); prism(I, 0, cy, 4.6, 1.8, .2, C.water, { n: 12 }); statue(I, 0, cy, 4.8, 3.4);
  for (let k = 0; k < 6; k++) { const y = Y + 25 + k * 3.2, w = 8.6 - k * .75; box(I, 0, y, k ? k * 2 : 0, 60, 6, 2, C.stone); box(I, 0, y - 3.05, k * 2, 2 * w, .1, 2, C.water, 0, { solid: false, a: .8 }); for (const s of [-1, 1]) for (let j = 0; j < 6; j++) box(I, s * (w + 1.5 + j * 3), y - 2.4, k * 2 + 2, 2.4, .8, .7, [C.leaf, C.lav, C.sun][j % 3], 0, { solid: false }); }
  for (const s of [-1, 1]) {
    for (let i = 0; i < 4; i++) { const a = N - s * (1 + i * .36), p = [cos(a) * 14.9, cy + sin(a) * 14.9], u = [-sin(a), cos(a)]; wall(I, [p[0] - u[0] * 2.6, p[1] - u[1] * 2.6], [p[0] + u[0] * 2.6, p[1] + u[1] * 2.6], 0, 8.4, .8, C.stone, [{ at: 2.6, w: 3.6, lo: 1, hi: 6, fill: "glass", col: i % 2 ? C.sun : C.glass }]); }
    for (let q = 1; q < 6; q++) cypress(I, s * (9.6 + q * 2.3), Y + 21 + (q % 2) * 1.2, 9, .7);
    for (let i = 0; i < 9; i++) { const a = N - s * (.7 + i * .2); box(I, cos(a) * 12.9, cy + sin(a) * 12.9, 0, 1.1, 2.4, .7, i % 2 ? C.lav : C.iris, a, { solid: false }); }
  }
  box(I, 0, 86, 11.2, 61, 12.6, .8, C.trim); for (const y of [85.5, 91]) for (let k = 0; k < 9; k++) prism(I, -27 + k * 6.75, y, 0, .7, 11.2, C.trim);
  for (const s of [-1, 1]) for (const x of [3.4, 16.9]) pot(I, s * x, 92.2, 1.6);
  hide("Fountain court", "West terrace pillar", "island", -13.5, 87.2, [-13.5, 86.8, 1.55], N, "stone"); hide("Fountain court", "East terrace pillar", "island", 13.5, 87.2, [13.5, 86.8, 1.55], N, "stone");
  hide("Fountain court", "Behind the waterfall", "island", -5, Y + 21.2, [-5, Y + 21.75, 1.4], S, "water"); hide("Fountain court", "Flower bed", "island", 11.6, cy - 4.6, [12.6, cy - 5, .8], 2.7, "leaves");
  sign(I, "FOUNTAIN COURT", 0, 30, 3.2, S, .6); for (const s of [-1, 1]) box(I, s * 2.6, 30, 0, .2, .2, 3.8, C.dark);
  area("Fountain court", "island", -15, 30, 15, 58); place("Fountain court", "island", 0, 31.5, N);
}
// Garden: the approved view looks east along the path, temple at x = 60
{
  const at = (lx, ly) => [33 + ly, -lx];
  for (const s of [-1, 1]) for (let row = 0; row < 11; row += 1) {
    const lx = s * (3 + row * 1.45), clear = Math.abs(lx) < 8.5 ? Math.sqrt(8.5 ** 2 - lx * lx) : 0, bed = (a, b) => { const [x, y] = at(lx, (a + b) / 2); if (b > a) box(I, x, y, 0, b - a, .8, .95, row % 4 ? C.lav : C.iris, 0, { solid: false }); };
    if (Math.abs(lx) > 6.9 && Math.abs(lx) < 8.3) continue; bed(-5, 27 - clear); if (clear) bed(27 + clear, 40);
  }
  for (const s of [-1, 1]) box(I, 42, s * 1.95, 0, 22, .6, .9, C.iris, 0, { solid: false });
  for (const [s, y, c] of [[1, 5.5, C.glass], [1, 12.5, C.sun], [1, 19, C.glass], [-1, 9, C.sun], [-1, 16.5, C.glass]]) { const [x0, y0] = at(s * 7.95, y - 2.6), [x1, y1] = at(s * 7.95, y + 2.6); wall(I, [x0, y0], [x1, y1], 0, 8.6, .7, C.stone, [{ at: 2.6, w: 3.3, lo: .8, hi: 5.6, fill: "glass", col: c }]); gable(I, (x0 + x1) / 2, (y0 + y1) / 2, 5.8, 1.7, 8.6, 1.5, C.roof); }
  prism(I, 60, 0, 0, 6.2, .3, C.trim, { n: 24 }); for (let i = 0; i < 8; i++) { const a = PI / 8 + i * PI / 4; prism(I, 60 + cos(a) * 4.6, sin(a) * 4.6, .3, .36, 5.3, C.trim); } prism(I, 60, 0, 5.6, 5.3, .7, C.trim, { n: 16 }); prism(I, 60, 0, 6.3, 5, 2.8, C.sun, { n: 12, r2: .6, solid: false }); box(I, 60, 0, .3, 1.3, 1.3, 1.1, C.trim); statue(I, 60, 0, 1.4, 3.9);
  for (const [lx, ly] of [[-14.5, 22], [15.5, 25], [-19, 10], [21, 13], [-11, 40], [12, 41]]) tree(I, ...at(lx, ly), 6.5, 2.6, lx === 21 || lx === -19 ? C.lav : C.leaf);
  for (const s of [-1, 1]) { for (let k = 0; k < 4; k++) { const [x, y] = at(s * (3.2 + k * 1.1), k % 2 * 1.4); box(I, x, y, 1.3, .3, 1.1, 2.9, C.leaf, 0, { solid: false }); } prism(I, ...at(s * 7, 0), 0, .35, 4.4, C.wood); prism(I, ...at(s * 6, .5), 4.2, 3.8, 1.6, C.leaf, { solid: false, r2: 1.6 }); }
  hide("Garden", "Willow curtain", "island", 34, 4.6, [35.1, 4.3, 1.5], -.9, "leaves"); hide("Garden", "Behind the temple", "island", 65.6, 2.6, [64.8, 3.2, 1.5], W + .5, "stone");
  sign(I, "GARDEN", 29, 4.4, 2.4, W, .6); box(I, 29.1, 4.4, 0, .15, .15, 2.2, C.dark);
  area("Garden", "island", 28, -19, 74, 19); place("Garden", "island", 29.5, 0, E);
}
// Hedge maze
{
  const X = 80, Y = 82, T = ([a, b]) => [X + a, Y + b];
  for (const [a, b] of [[[-17, -13], [-3.2, -13]], [[3.2, -13], [17, -13]], [[-17, 13], [17, 13]], [[-17, -13], [-17, 13]], [[17, -13], [17, -4]], [[17, 0], [17, 13]], [[-12, -8], [8, -8]], [[-12, -8], [-12, 4]], [[-12, 8], [12, 8]], [[12, -13], [12, 3]], [[-7, -3], [-7, 8]], [[-2, -3], [7, -3]], [[7, -3], [7, 3]], [[-2, -3], [-2, 3]]]) hedge(I, T(a), T(b));
  for (const s of [-1, 1]) box(I, X + s * 2.05, Y - 13, 0, 1.3, .9, 5.4, C.stone); box(I, X, Y - 13, 3.6, 2.8, .7, 1.8, C.sun); gable(I, X, Y - 13, 6.2, 1.8, 5.4, 1.4, C.roof);
  box(I, X + 2, Y + 2, 0, 1.4, 1.4, .9, C.trim); statue(I, X + 2, Y + 2, .9, 3.6);
  hide("Hedge maze", "West dead end", "island", X - 10.6, Y + 6.6, [X - 11, Y + 6.8, 1.5], -1, "leaves"); hide("Hedge maze", "Behind the inner hedge", "island", X + 5.8, Y - 1.6, [X + 6.1, Y - 2, 1.5], 2.4, "leaves"); hide("Hedge maze", "Southeast dead end", "island", X + 10.7, Y - 11.4, [X + 11, Y - 11.7, 1.5], 2.6, "leaves");
  sign(I, "HEDGE MAZE", X, Y - 13.6, 4.5, S, .55); sign(I, "HEDGE MAZE", X + 17.7, Y - 2, 3.4, E, .5);
  area("Hedge maze", "island", X - 17.6, Y - 13.6, X + 17.6, Y + 13.6); place("Hedge maze", "island", X, Y - 15.5, N);
}
// Park: running track, pond, footbridge
{
  const X = 130, Y = -4, n = 56, P = (t, k, z) => { const a = 2 * PI * t / n, d = 1 + .05 * sin(3 * a); return [X + cos(a) * (20 + k) * d, Y + sin(a) * (28 + k) * d, z]; };
  for (let t = 0; t < n; t++) { quad(I, [P(t, -1.7, .03), P(t + 1, -1.7, .03), P(t + 1, 1.7, .03), P(t, 1.7, .03)], C.track); quad(I, [P(t, -.06, .04), P(t + 1, -.06, .04), P(t + 1, .06, .04), P(t, .06, .04)], C.linen); }
  prism(I, X, Y + 2, 0, 9, .06, C.water, { ry: 5.6, n: 28, water: true });
  for (let i = 0; i < 24; i++) { const x = X - 9.6 + (i + .5) * .8, h = .1 + 1.9 * sin(PI * (i + .5) / 24); box(I, x, Y + 2, Math.max(0, h - .45), .82, 2.6, Math.min(h, .45), C.trim); for (const s of [-1, 1]) box(I, x, Y + 2 + s * 1.3, h, .82, .15, .85, C.trim); }
  for (const t of [4, 18, 32, 46]) { const [x, y] = P(t, 0), a = 2 * PI * t / n; for (const s of [-1, 1]) box(I, x + cos(a) * s * 2.75, y + sin(a) * s * 2.75, 0, 1.1, .8, 6.6, C.stone, a); box(I, x, y, 4.2, 4.4, .4, 2.4, t % 4 ? C.sun : C.glass, a); gable(I, x, y, 1.6, 1.6, 6.6, 1, C.roof); }
  for (const [t0, k] of [[34, 4.6], [44, 4.6], [22, 4.6], [10, 4.6]]) hedge(I, P(t0, k), P(t0 + 3, k), 1.9, 1.1);
  hedge(I, [X - 9, Y - 12], [X - 4, Y - 12], 1.6, 1.1); hedge(I, [X + 3, Y + 14], [X + 9, Y + 15], 1.6, 1.1);
  for (const [x, y] of [[-10, -16], [9, -17], [-9, 19], [10, 18], [0, -20]]) tree(I, X + x, Y + y, 6.5, 2.8);
  hide("Park", "Under the bridge", "island", X - 1, Y - 4.4, [X - 1, Y + .9, .75], S, "stone"); hide("Park", "South hedge", "island", X - 6.5, Y - 10.7, [X - 6.5, Y - 11.1, 1], .3, "leaves"); hide("Park", "North hedge", "island", X + 6, Y + 15.9, [X + 6, Y + 15.6, 1.72], S, "leaves");
  sign(I, "PARK", 107, 4, 2.6, W, .6); box(I, 107.1, 4, 0, .15, .15, 2.4, C.dark);
  area("Park", "island", 108, -36, 154, 28); place("Park", "island", 108.8, 0, E);
}
// Columns, benches, lamps and urns that came with the real scenery
{
  const post = (x, y, r, h) => prism(I, x, y, 0, r, h, C.trim, { n: 8 });
  for (const s of [-1, 1]) { for (let k = 0; k < 5; k++) for (const q of [-1, 1]) post(-64 + s * 10.35, q * (2.5 + k * 5), .62, 11.4); for (let k = 0; k < 5; k++) post(s * 12.3, -66 + k * 9, .5, 6.6); }
  for (const y of [-29.7, -66.3]) for (const x of [-9.5, -5.5, 5.5, 9.5]) post(x, y, .5, 6.6);
  for (let t = 2; t < 56; t += 7) { const P = k => { const a = 2 * PI * t / 56, d = 1 + .05 * sin(3 * a); return [130 + cos(a) * (20 + k) * d, -4 + sin(a) * (28 + k) * d, a]; }, [x, y, a] = P(3.1); box(I, x, y, 0, 2, .55, .9, C.wood, a - PI / 2); }
  for (const s of [-1, 1]) { for (const x of [-9, -4.5, 4.5, 9]) post(-64 + x, s * 27.35, .5, 11); for (const x of [2.25, 3.2]) post(-88 + s * x, 66.2, .4, 5); for (const [y, d] of [[-30, .5], [-66, -.5]]) { post(s * 2.25, y + d * .84, .3, 5); post(s * 3.6, y + d * 1.8, .5, 1.8); } box(I, s * 3.4, 31, 0, .8, .8, .9, C.trim); for (let q = 0; q < 6; q++) post(33 + 31.5 + q * 1.2, s * (5.6 + 1.7 * q), .3, 8); }
  for (let i = 0; i < 8; i++) for (const s of [-1, 1]) { const a = i * PI / 4, x = cos(a) * 20.9 - sin(a) * s * 5.4, y = sin(a) * 20.9 + cos(a) * s * 5.4; post(x, y, .5, 1.8); }
  post(95.6, -14.9, .45, 1.1);
  hide("Pool", "Dark end of the colonnade", "island", -138, 16.6, [-138.2, 16.9, 1.5], -1.2, "stone");
  hide("Town hall, outside", "Behind a great column", "island", 24.3, 13.2, [24.0, 12.9, 1.55], .6, "stone");
  hide("Pier", "Behind the barrels", "island", -4.4, -81.2, [-4.5, -80.9, .75], 1.1, "slats", .2);
  hide("Park", "Behind the arch pillar", "island", 152.4, 10.3, [152.4, 8.9, 1.5], 3.45, "stone");
  for (const y of [1.2, 6.8]) for (const s of [-1, 1]) box(I, 33 + y, s * 1.95, 0, .62, .62, 1.4, C.trim);
}
// Woods: same picture every time, kept off paths and buildings
{
  let seed = 7; const r = (a, b) => { seed = (seed * 16807) % 2147483647; return a + (b - a) * seed / 2147483647; };
  const keep = [[-128, 0, 25, 31], [-88, 84, 20, 24], [80, 82, 21, 17], [130, -4, 26, 34], [93, -20, 9, 9], [-64, 0, 14, 31], [0, 0, 30, 30], [0, 58, 33, 30], [51, 0, 25, 20], [0, -48, 16, 20], [0, -80, 14, 20]];
  for (let k = 0, made = 0; k < 4000 && made < 230; k++) {
    const x = r(-168, 168), y = r(-112, 120);
    if (!insidePoly(safe, x * 1.05, y * 1.05) || keep.some(([u, v, w, h]) => Math.abs(x - u) < w && Math.abs(y - v) < h) || roadGap(x, y) < 3.6) continue;
    const big = made % 3, h = big ? r(6, 8) : r(8, 11), R = big ? r(2.2, 3.4) : 1; if (Math.abs(x) < 33 && y > 79 && y < 97) { made++; continue; } woods.push([x, y, h, R, big ? (made % 7 ? 0 : 1) : 2]); big ? tree(I, x, y, h, R, made % 7 ? C.leaf : C.lav) : cypress(I, x, y, h, 1); made++;
  }
}
// Far temples. The approved pictures show them north, east and south.
for (const [x, y] of [[0, 620], [640, 40], [-60, -640]]) for (let i = -2; i <= 2; i++) { const u = Math.abs(y) > 300 ? [1, 0] : [0, 1], a = x + u[0] * i * 62, b = y + u[1] * i * 62, k = 1.7 - Math.abs(i) * .32; for (let t = 0; t < 3; t++) prism(I, a, b, -3 + t * 34 * k, (17 - t * 3.5) * k, 32 * k, C.trim, { n: 10, solid: false }); prism(I, a, b, -3 + 102 * k, 11 * k, 11 * k, C.roof, { n: 10, r2: 1, solid: false }); }
place("Pier", "island", 0, -103, N, .2); area("Pier", "island", -6, -107, 6, -72); sign(I, "PIER", 0, -71.3, 3, N, .6); for (const s of [-1, 1]) box(I, s * 1.6, -71.4, 0, .2, .2, 3.4, C.dark);

// ================================================================= TOWN HALL
{
  const Z = zone("hall", "Town hall"), Ra = 20, side = 2 * Ra * Math.tan(PI / 8), hs = side / 2, Rc = Ra / cos(PI / 8);
  prism(Z, 0, 0, -.1, 23, .1, C.floor, { n: 8 }); prism(Z, 0, 0, 0, 8.6, .012, C.sun, { solid: false, n: 32 });
  for (let i = 0; i < 8; i++) {
    const a = N + i * PI / 4, n = [cos(a), sin(a)], u = [-n[1], n[0]], f = (q, d) => [n[0] * (Ra + d) + u[0] * q, n[1] * (Ra + d) + u[1] * q], yu = a + N;
    wall(Z, f(-hs - .6, .8), f(hs + .6, .8), 0, 6.6, 1.6, C.wall, [{ at: hs + .6, w: 3.4, lo: 0, hi: 5.1, fill: i % 2 ? "glass" : "solid", col: i % 2 ? C.glass : C.dark }]);
    wall(Z, f(-hs - .6, .7), f(hs + .6, .7), 6.6, 22, 1.4, C.wall, [{ at: hs + .6, w: 9.4, lo: 8, hi: 19.4, fill: "glass", col: i % 2 ? C.sun : C.glass }]);
    box(Z, ...f(0, -.75), 6.3, side - 1.2, 1.5, .4, C.trim, yu); box(Z, ...f(0, -1.35), 6.7, side - 1.6, .2, .8, C.trim, yu);
    for (const s of [-1, 1]) { pot(Z, ...f(s * 3.2, -1.1), 1.5); cypress(Z, ...f(s * 5.6, -1.4), 5, .6); box(Z, ...f(s * (hs - 1.75), -.12), 7.4 + (i === 7 && s < 0 ? 1.7 : 0), 1.2, .06, 5, i % 2 ? C.blue : C.red, yu, { solid: false }); }
    prism(Z, cos(a + PI / 8) * (Rc - .7), sin(a + PI / 8) * (Rc - .7), 0, .75, 21.6, C.trim); prism(Z, cos(a + PI / 8) * 14.5, sin(a + PI / 8) * 14.5, 0, .2, 2.4, C.sun);
    const D = [[1, 0], [.8, 6.2], [.62, 8.8], [.41, 10.7], [.02, 11.9]], V = (j, k) => [cos(PI / 8 + j * PI / 4) * 22 * D[k][0], sin(PI / 8 + j * PI / 4) * 22 * D[k][0], 21.8 + D[k][1]]; for (let k = 0; k < 4; k++) quad(Z, [V(i, k), V(i + 1, k), V(i + 1, k + 1), V(i, k + 1)], i % 2 ? C.lav : C.glass);
  }
  for (let k = 0; k < 3; k++) prism(Z, 0, 14.6, k * .28, 4.4 - k * .6, .28, C.trim, { n: 24 }); box(Z, 0, 14.8, .84, 2.8, 2.4, 1.1, C.trim); statue(Z, 0, 14.8, 1.94, 8.2);
  for (let i = 0; i < 10; i++) { const a = N + (i + .5) * PI / 5; box(Z, cos(a) * 6.6, sin(a) * 6.6, 0, .55, .9, 1.1, C.dark, a); seat("hall", cos(a) * 7.1, sin(a) * 7.1, [cos(a) * 7.42, sin(a) * 7.42, 1.62], a + PI, "Take debate stand " + (i + 1), "stand", 0, 1.6); }
  // gallery wall used by tunnel B (north-east), closed at both ends
  { const a = PI / 4, n = [cos(a), sin(a)], u = [-n[1], n[0]]; for (const s of [-1, 1]) box(Z, n[0] * 19.2 + u[0] * s * 7.6, n[1] * 19.2 + u[1] * s * 7.6, 6.7, .2, 1.5, 1, C.trim, a + N);
    const g = q => [n[0] * 19.3 + u[0] * q, n[1] * 19.3 + u[1] * q]; hide("Town hall", "Upper gallery", "hall", ...g(0), [...g(0), 7.75], a + PI, "stone", 6.7); }
  hide("Town hall", "Behind the statue", "hall", 1.9, 18.2, [1.75, 17.1, 1.75], S, "stone");
  for (const [a, x, y] of [[N, 0, 20], [W, -20, 0], [S, 0, -20], [E, 20, 0]]) link({ z: "hall", x, y, out: a + PI, w: 3.2, t: 3.4, say: "Go outside" }, { z: "island", x, y, out: a, w: 2.6, t: 3.6, say: "Enter town hall" });
  sign(I, "TOWN HALL", 20.1, 0, 4.4, E, .8); sign(I, "TOWN HALL", -20.1, 0, 4.4, W, .8); sign(I, "TOWN HALL", 0, -20.1, 4.4, S, .8); sign(I, "TOWN HALL", 0, 20.1, 4.4, N, .8);
  place("Town hall", "hall", 0, -17.5, N); area("Town hall", "hall", -99, -99, 99, 99);
}
// ================================================================= DORMS + TEN BEDROOMS
{
  const Z = zone("dorm", "Dorms"), X = 7.4, L = 34, B = 6.2;
  box(Z, 0, 15, -.1, 2 * X + 1, 39, .1, C.floor); box(Z, 0, 15, 0, 2.4, 37, .03, C.blue, 0, { solid: false });
  wall(Z, [-X, -4.35], [X, -4.35], 0, 11, .7, C.wall); wall(Z, [-X, L + .45], [X, L + .45], 0, 17, .9, C.wall, [{ at: X - 3, w: 4.2, lo: 1.4, hi: 10, fill: "glass" }, { at: X + 3, w: 4.2, lo: 1.4, hi: 10, fill: "glass", col: C.sun }]);
  vault(Z, -X, X, -4.4, L + .1, 10.9, 5.6, C.stone);
  for (const s of [-1, 1]) {
    const lo = [], hi = []; for (let i = -1; i < 5; i++) { lo.push({ at: 9.4 + i * B, w: 1.9, lo: 0, hi: 4.1, fill: "solid", col: C.dark }); hi.push({ at: 9.4 + i * B, w: 4.4, lo: 6, hi: 10, fill: "glass", col: i % 2 ? C.glass : C.sun }); }
    wall(Z, [s * (X + .35), -4.4], [s * (X + .35), L], 0, 5.2, .7, C.wall, lo); wall(Z, [s * (X + .35), -4.4], [s * (X + .35), L], 5.2, 11, .7, C.wall, hi);
    for (let i = -1; i < 5; i++) { prism(Z, s * (X - .1), 5 + i * B + B / 2, 0, .32, 9, C.trim); if (i >= 0) pot(Z, s * (X - .6), 5 + i * B - 2.5, 1.2); }
  }
  for (const [x, y, a] of [[-3.3, 10.6, 2.3], [-3.5, 8.3, .8], [3.2, 14.6, -2.3], [3.3, 17, -.9], [-3.2, 21, 2.2], [3.2, 24, -2.2]]) { box(Z, x, y, 0, .95, .9, .5, x < 0 ? C.blue : C.sun, a); box(Z, x - sin(a) * .38, y + cos(a) * .38, .5, .95, .2, .6, x < 0 ? C.blue : C.sun, a); }
  for (const [x, y, a] of [[-3.3, 10.6, .729], [-3.5, 8.3, -.771], [3.2, 14.6, 2.412], [3.3, 17, -2.471], [-3.2, 21, .629], [3.2, 24, 2.512], [-2.6, -3.2, N], [2.6, -3.2, N]]) seat("dorm", x, y, [x + cos(a) * .08, y + sin(a) * .08, 1.12], a, "Sit down", "sit", 0, 1.7);
  hide("Dorms", "Potted tree by the door", "dorm", -5.9, 1.4, [-6.7, 1.3, 1.5], .4, "leaves"); hide("Dorms", "Behind the lounge chairs", "dorm", 4.6, 15.8, [4.3, 15.8, .75], W, "stone");
  for (const [s, wx, o] of [[1, -54, E], [-1, -74, W]]) link({ z: "dorm", x: s * X, y: -1.2, out: o + PI, w: 1.8, t: 3, say: "Go outside" }, { z: "island", x: wx, y: 0, out: o, w: 2.4, t: 3.2, say: "Enter dorms" });
  sign(I, "DORMS", -53.8, 0, 4, E, .8); sign(I, "DORMS", -74.2, 0, 4, W, .8);
  for (let k = 0; k < 10; k++) {
    const s = k < 5 ? -1 : 1, y = 5 + (k % 5) * B, R = zone("bed" + k, "Bedroom " + (k + 1)), H = 7.6;
    box(R, 0, .1, -.1, 11, 11, .1, C.wood); box(R, 0, .6, 0, 6.4, 4.6, .03, C.sun, 0, { solid: false });
    wall(R, [-5, -5.15], [5, -5.15], 0, 10.6, .3, C.wall); wall(R, [-5.15, -5.3], [-5.15, 5.2], 0, H, .3, C.wall); wall(R, [-5, 5.65], [5, 5.65], 0, 10.6, .9, C.wall, [{ at: 5, w: 6, lo: .9, hi: 6.6, fill: "glass", col: k % 2 ? C.sun : C.glass }]);
    wall(R, [5.35, -5.3], [5.35, 5.2], 0, H, .7, C.wall, [{ at: 6.3, w: 2, lo: .9, hi: 4.6, fill: "glass", col: C.sun }]); gable(R, 0, .1, 10.4, 10.8, H, 3, C.dark);
    box(R, -.3, 2.7, 0, 4, 3.4, .32, C.dark); box(R, -.3, 2.8, .32, 3.3, 2.7, .5, C.linen); box(R, 4.3, -1.2, 0, 1.1, 2.2, .78, C.dark); chairs(R, "bed" + k, [[3.4, -1.2, E]]); for (const px of [-1.2, .55]) seat("bed" + k, px, 2.9, [px, 3.62, 1.12], S, "Lie down", "lie", 0, 2.6); box(R, -4.6, .3, 0, .7, 2.6, 2.6, C.dark); pot(R, 4, 4, 1.5); pot(R, 4.2, -3.3, 1.2);
    box(R, -2.9, 4.72, 0, 1.6, .1, 6, C.linen, 0, { a: .8, solid: false }); box(R, 2.9, 4.72, 0, 1.6, .1, 6, C.linen, 0, { a: .8, solid: false });
    hide("Bedroom " + (k + 1), "Window curtain", "bed" + k, -3.2, 4.2, [-3.2, 4.6, 1.55], S, "curtain");
    link({ z: "dorm", x: s * X, y, out: s > 0 ? W : E, w: 1.8, t: 3, say: "Enter bedroom " + (k + 1) }, { z: "bed" + k, x: -1.6, y: -5, out: N, w: 1.4, say: "Back to the dorm hall" });
    sign(Z, String(k + 1), s * (X - .05), y, 3.7, s > 0 ? W : E, .6); area("Bedroom " + (k + 1), "bed" + k, -99, -99, 99, 99);
  }
  place("Dorms", "dorm", 0, -2.6, N); place("Bedroom 1", "bed0", -1.6, -3.9, N); area("Dorms", "dorm", -99, -99, 99, 99);
}
// ================================================================= THEATRE
{
  const Z = zone("theatre", "Theatre"), X = 10.5;
  box(Z, 0, 11, -.1, 2 * X, 28.4, .1, C.dark); box(Z, 0, -.8, 0, 2 * X, 4.4, 2.74, C.dark);
  wall(Z, [-X, -3.3], [X, -3.3], 0, 17, .6, C.wall); wall(Z, [-X, 25.3], [X, 25.3], 0, 17, .6, C.wall); vault(Z, -X, X, -3.2, 25.2, 11.4, 5.2, C.stone);
  for (const s of [-1, 1]) {
    const ops = []; for (let i = 0; i < 5; i++) ops.push({ at: 4.6 + i * 4.3, w: 1.9, lo: 7.2, hi: 10.3, fill: "glass", col: i % 2 ? C.sun : C.glass }); wall(Z, [s * (X + .3), -3.4], [s * (X + .3), 25.4], 0, 11.6, .6, C.wall, ops);
    for (const i of [2, 3]) { const y = 1.2 + i * 4.3; box(Z, s * (X - .6), y, 3.9, 1.2, 3.1, .3, C.trim); box(Z, s * (X - 1.1), y, 4.2, .15, 3, .75, C.trim); box(Z, s * (X - .02), y, 4.2, .06, 2.7, 2.3, C.dark, 0, { solid: false }); }
    for (const x of [7, 9.3]) prism(Z, s * x, 20.9, 0, .55, 9.4, C.trim); box(Z, s * 7.2, 22.2, 1.1, 3, .25, 8.4, C.red);
    for (let q = 0; q < 2; q++) { box(Z, s * 9, 23.6, 0, .9 - q * .45, 1.4, .37 * (q + 1), C.wood); box(Z, s * 5, 19.6 + q * .3, 0, 1.6, .9 - q * .45, .37 * (q + 1), C.wood); }
  }
  box(Z, 0, 22.6, 0, 17, 4.8, 1.1, C.wood); box(Z, 0, 24.75, 1.9, 12, .2, 6.9, C.dark); box(Z, 0, 24.62, 2.1, 11.4, .06, 6.4, C.glass, 0, { solid: false }); sign(Z, "MEMORY REEL", 0, 24.55, 5, S, 1.4);
  box(Z, 0, 20.9, 9.4, 2 * X, 1.8, 1.2, C.trim); gable(Z, 0, 20.9, 19.6, 1.6, 10.6, 3, C.trim);
  for (let k = 0; k < 9; k++) { const y = 16.4 - k * 1.75, z = k * .34; if (k) box(Z, 0, y - .1, 0, 2 * X, 1.76, z + .02, C.dark); for (const s of [-1, 1]) { box(Z, s * 4.2, y + .1, z, 6.3, .55, .48, C.blue); box(Z, s * 4.2, y - .24, z, 6.3, .14, 1.1, C.blue); for (let i = 0; i < 7; i++) { const x = s * (1.45 + i * .92); seat("theatre", x, y + .1, [x, y + .08, z + 1.2], N, "Sit down", "sit", k ? z + .02 : 0); } } }
  for (const [n, s] of [["Left balcony box", -1], ["Right balcony box", 1]]) hide("Theatre", n, "theatre", s * 9.2, 12, [s * 10, 14.1, 5.4], 1.45 - s * -.25, "curtain", Math.max(0, .34 * 2 + .02));
  hide("Theatre", "Behind the stage curtain", "theatre", 7.2, 23.4, [5.95, 22.0, 2.6], S, "curtain", 1.1);
  link({ z: "theatre", x: 0, y: -3, h: 2.74, out: N, w: 2.4, t: 2.8, say: "Go outside" }, { z: "island", x: -88, y: 67, out: S, w: 3, t: 4, say: "Enter theatre" });
  link({ z: "theatre", x: X, y: 24.3, out: W, w: 1.1, say: "Stage door: go outside" }, { z: "island", x: -73, y: 92, out: E, w: 1.2, say: "Enter by the stage door" });
  sign(I, "THEATRE", -88, 66.8, 5, S, .9); sign(I, "STAGE DOOR", -72.8, 92, 2.8, E, .4); place("Theatre", "theatre", 0, -1.2, N, 2.74); area("Theatre", "theatre", -99, -99, 99, 99);
}
// ================================================================= SHACK
{
  const Z = zone("shack", "Garden shack"), X = 2.9, Y = 4.6, H = 2.5;
  box(Z, 0, .8, -.1, 6, 8, .1, C.wood); wall(Z, [-X, Y + .07], [X, Y + .07], 0, 4, .14, C.wood, [{ at: X, w: 1.25, lo: 1.25, hi: 2.35, fill: "glass", col: C.sun }]); wall(Z, [-X, -3.07], [X, -3.07], 0, 4, .14, C.wood); wall(Z, [-X - .07, -3.1], [-X - .07, Y + .1], 0, H, .14, C.wood); wall(Z, [X + .07, -3.1], [X + .07, Y + .1], 0, H, .14, C.wood, [{ at: 4.45, w: 1.25, lo: 0, hi: 2.15, fill: "solid", col: C.dark }]);
  gable(Z, 0, .8, 5.9, 7.8, H, 1.5, C.dark); box(Z, 0, Y - .42, 0, 3.7, .84, .92, C.dark); box(Z, X - .15, 3.45, .9, .3, 1.9, 1.1, C.lav); box(Z, 2.4, 3, 0, .7, 1.3, .6, C.linen); prism(Z, -2.35, 4.05, 0, .32, .82, C.dark); prism(Z, -1.35, 2.9, 0, .18, .34, C.hedge);
  box(Z, -1.8, Y - .03, 1.14, 1.95, .03, 1.24, C.trim, 0, { solid: false }); box(Z, 1.7, Y - .03, 1.14, 1.85, .03, 1.24, C.trim, 0, { solid: false }); for (let i = 0; i < 4; i++) box(Z, -2.55 + i * .45, Y - .08, 1.35, .09, .05, .6, C.dark, 0, { solid: false }); box(Z, 2.28, Y - .08, 1.33, .1, .05, .4, C.hide, 0, { solid: false });
  box(Z, -2.6, .72, 0, .6, 1.16, 2.1, C.dark); box(Z, .15, 1.65, 0, 1.15, 1, .035, C.secret, 0, { solid: false });
  hide("Garden shack", "Tall cupboard", "shack", -1.95, .5, [-2.25, .72, 1.5], E, "slats");
  link({ z: "shack", x: X, y: 1.35, out: W, w: 1.1, t: 2.1, say: "Go outside" }, { z: "island", x: 92, y: -15.5, out: N, w: 1.5, t: 2.4, say: "Enter garden shack" });
  sign(I, "GARDEN SHACK", 92, -15.3, 3, N, .5); place("Garden shack", "shack", 1.6, 1.0, 2.1); area("Garden shack", "shack", -99, -99, 99, 99);
}
// ================================================================= FOOD COURT, DINING ROOM, KITCHEN, CELLAR
{
  const Z = zone("row", "Food court"), X = 7, L = 46, B = 9.2;
  box(Z, 0, 21, -.1, 16, 51, .1, C.floor); quad(Z, [[-500, L + .6, -3], [500, L + .6, -3], [500, 900, -3], [-500, 900, -3]], C.water); wall(Z, [-X, -4.3], [X, -4.3], 0, 12, .6, C.wall); vault(Z, -X, X, -4.4, L, 6.6, 5.4, C.glass);
  for (const s of [-1, 1]) {
    const ops = []; for (let i = 0; i < 4; i++) ops.push({ at: 4.5 + 4.6 + i * B - .9, w: 5.2, lo: .7, hi: 5.2, fill: "glass", col: (i + (s > 0 ? 1 : 0)) % 2 ? C.sun : C.glass }); ops.push({ at: 4.5 + 4.6 + 4 * B, w: 6.6, lo: 1, hi: 5.6 });
    wall(Z, [s * (X + .25), -4.5], [s * (X + .25), L], 0, 6.6, .5, C.wall, ops);
    for (let i = 0; i < 4; i++) { const y = 4.6 + i * B; box(Z, s * (X - .85), y - .9, 4.2, 1.7, 5.6, .12, i % 2 ? C.sun : C.blue, 0, { solid: false }); box(Z, s * X, y + 3.2, 0, .14, 1.4, 3.2, C.door); prism(Z, s * (X - .3), y + B / 2, 0, .34, 6.4, C.trim); for (const a of [-2.7, .6]) table(Z, s * (X - 2), y + a, .5, 0); pot(Z, s * (X - .6), y + 2.1, .7); }
    wall(Z, [s * 7, L + .25], [s * 1.5, L + .25], 0, 12, .5, C.wall);
  }
  Z.cols.push({ x: 0, y: L + .2, hx: 8, hy: .2, c: 1, s: 0, z0: 0, z1: 9 }); // unseen stop: the pier door is just before it
  chairs(Z, "row", [[-4.132, 2.045, -2.976], [-5.868, 1.755, 0.165], [-4.215, 5.597, -2.673], [-5.785, 4.803, 0.468], [-4.64, 11.903, -1.993], [-5.36, 10.297, 1.149], [-4.199, 14.763, -2.716], [-5.801, 14.037, 0.426], [-4.12, 20.313, -3.127], [-5.88, 20.287, 0.015], [-4.12, 23.606, -3.135], [-5.88, 23.594, 0.006], [-4.17, 29.792, -2.803], [-5.83, 29.208, 0.339], [-4.537, 33.548, -2.125], [-5.463, 32.052, 1.016], [5.748, 2.364, -2.586], [4.252, 1.436, 0.555], [5.329, 6.016, -1.954], [4.671, 4.384, 1.187], [5.428, 11.869, -2.078], [4.572, 10.331, 1.063], [5.844, 14.65, -2.854], [4.156, 14.15, 0.288], [5.371, 21.098, -2.006], [4.629, 19.502, 1.136], [5.837, 23.873, -2.826], [4.163, 23.327, 0.315], [5.507, 30.22, -2.184], [4.493, 28.78, 0.957], [5.757, 33.249, -2.606], [4.243, 32.351, 0.536]]);
  for (let i = -1; i <= 1; i++) { prism(Z, i * 60 + 10, 420, -3, 20, 90 - Math.abs(i) * 25, C.trim, { solid: false }); }
  link({ z: "row", x: 0, y: -4, out: N, w: 2.6, t: 3, say: "Go to the town hall side" }, { z: "island", x: 0, y: -30, out: N, w: 3, t: 4, say: "Enter food court" });
  link({ z: "row", x: 0, y: L, out: S, w: 3, t: 3.3, say: "Go out to the pier" }, { z: "island", x: 0, y: -66, out: S, w: 3, t: 4, say: "Enter food court" });
  sign(I, "FOOD COURT", 0, -29.8, 5, N, .8); sign(I, "FOOD COURT", 0, -66.2, 5, S, .8); place("Food court", "row", 0, -2.4, N); area("Food court", "row", -99, -99, 99, 99);

  const D = zone("dining", "Dining room"), DX = 8.5; box(D, 0, 4, -.1, 18, 19, .1, C.floor); wall(D, [-DX, 13.4], [DX, 13.4], 0, 12, .8, C.wall, [{ at: DX, w: 9.4, lo: .9, hi: 8.5, fill: "glass" }]); wall(D, [-DX, -5.25], [DX, -5.25], 0, 12, .5, C.wall); vault(D, -DX, DX, -5.3, 13.1, 7.2, 4.6, C.glass);
  for (const s of [-1, 1]) { wall(D, [s * (DX + .35), -5], [s * (DX + .35), 13], 0, 7.2, .7, C.wall, [0, 1, 2].map(i => ({ at: 3 + i * 6, w: 4.2, lo: .9, hi: 6.2, fill: "glass", col: i % 2 ? C.sun : C.glass }))); for (let i = 0; i < 3; i++) { box(D, s * (DX - .55), -2 + i * 6, 0, .7, 3.6, .48, i % 2 ? C.blue : C.sun); prism(D, s * (DX - 1.75), -2 + i * 6, 0, .62, .76, C.linen); } pot(D, s * 6.2, 12, 1.8); }
  [[-2.9, .4], [2.9, 1.4], [-2.7, 5.2], [2.8, 6.2], [0, 3.4], [0, 8.4], [-3.2, 9.6], [3.2, 10.2]].forEach(([x, y], i) => table(D, x, y, .72, 0));
  chairs(D, "dining", [[-5.75,-2,-3.142],[-5.75,4,-3.142],[-5.75,10,-3.142],[5.75,-2,0],[5.75,4,0],[5.75,10,0],[-2.027,1.069,-2.488],[-3.569,1.273,-.917],[-3.773,-.269,.654],[-2.231,-.473,2.225],[3.88,1.9,-2.67],[2.4,2.38,-1.099],[1.92,.9,.471],[3.4,.42,2.042],[-2.221,6.19,-2.022],[-3.69,5.679,-.451],[-3.179,4.21,1.12],[-1.71,4.721,2.691],[3.898,6.266,-3.082],[2.734,7.298,-1.511],[1.702,6.134,.06],[2.866,5.102,1.631],[1.094,3.511,-3.04],[-.111,4.494,-1.47],[-1.094,3.289,.101],[.111,2.306,1.672],[.904,9.027,-2.536],[-.627,9.304,-.965],[-.904,7.773,.606],[.627,7.496,2.177],[-2.174,9.995,-2.774],[-3.595,10.626,-1.203],[-4.226,9.205,.368],[-2.805,8.574,1.938],[3.528,11.25,-1.874],[2.15,10.528,-.303],[2.872,9.15,1.268],[4.25,9.872,2.839]]); for (const s of [-1, 1]) for (let i = 0; i < 3; i++) for (const q of [-1, 1]) seat("dining", s * 7.8, -2 + i * 6 + q * 1.1, [s * 7.78, -2 + i * 6 + q * 1.1, 1.18], s > 0 ? W : E, "Sit down", "sit", 0, 1.7);
  hide("Food court", "Potted tree by the back door", "row", 3.4, -3.2, [3.5, -2.5, 1.5], 1.4, "leaves"); hide("Food court", "Potted tree by the pier door", "row", -3.4, 45.1, [-3.7, 44.3, 1.5], -1.4, "leaves");
  hide("Food court", "Under the long tablecloth", "dining", 4.3, 9.3, [2.66, 9.46, .45], -2.2, "cloth");
  link({ z: "row", x: -6.9, y: 7.8, out: E, w: 1.4, t: 3, say: "Enter the dining room" }, { z: "dining", x: -4, y: -5, out: N, w: 1.6, say: "Back to the food court" });
  sign(Z, "DINING ROOM", -6.85, 7.8, 3.5, E, .4); place("Dining room", "dining", -4, -3.6, N); area("Dining room", "dining", -99, -99, 99, 99);

  const K = zone("kitchen", "Kitchen (rough)"); room(K, 4.5, -3.5, 3.5, 3.2, C.wall); box(K, 0, -.2, 0, 3.6, 1.1, .92, C.trim); box(K, -4.1, 0, 0, .8, 5, .92, C.trim); box(K, 4, 1, 0, 1, 3, 2.2, C.dark); for (const x of [-1.2, -.4, .4, 1.2]) { prism(K, x, .72, 0, .19, .64, C.wood); seat("kitchen", x, .72, [x, .68, 1.38], S, "Sit down"); } box(K, .2, -.2, .92, .5, .08, .04, C.hide, 0, { solid: false });
  hide("Food court", "Kitchen pantry", "kitchen", 3, 1, [3.42, 1, 1.5], W, "slats");
  link({ z: "dining", x: 5.6, y: -5, out: N, w: 1.4, say: "Enter the kitchen" }, { z: "kitchen", x: 0, y: 3.5, out: S, w: 1.4, say: "Back to the dining room" }); sign(D, "KITCHEN", 5.6, -4.95, 2.7, N, .35);
  const Q = zone("cellar", "Cellar (rough)"); room(Q, 3.5, -3, 3, 2.6, C.stone); for (const y of [-1.8, 0, 1.8]) prism(Q, -2.9, y, 0, .5, 1.1, C.dark); box(Q, 2.9, 0, 0, .8, 3, 1.8, C.wood);
  link({ z: "kitchen", x: -2.4, y: -3.5, out: N, w: 1.2, say: "Go down to the cellar" }, { z: "cellar", x: 0, y: 3, out: S, w: 1.2, say: "Up to the kitchen" }); area("Kitchen", "kitchen", -99, -99, 99, 99); area("Cellar", "cellar", -99, -99, 99, 99);
}
// ================================================================= SECRET TUNNELS (rough)
function tunnel(id, name, pts) {
  const Z = zone(id, name), on = new Set(), key = (i, j) => i + "," + j;
  for (let k = 0; k + 1 < pts.length; k++) { let [x, y] = pts[k]; const [u, v] = pts[k + 1], dx = Math.sign(u - x) * 2, dy = Math.sign(v - y) * 2; for (;;) { on.add(key(x / 2, y / 2)); if (x === u && y === v) break; x += dx; y += dy; } }
  for (const c of on) { const [i, j] = c.split(",").map(Number); box(Z, i * 2, j * 2, -.1, 2, 2, .1, C.stone); box(Z, i * 2, j * 2, 2.3, 2, 2, .1, C.dark, 0, { solid: false }); for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (!on.has(key(i + a, j + b))) box(Z, i * 2 + a * 1.1, j * 2 + b * 1.1, 0, a ? .2 : 2.4, a ? 2.4 : .2, 2.3, (i + j) % 6 ? C.stone : C.sun); }
  area(name, id, -999, -999, 999, 999); return Z;
}
tunnel("tunnelA", "Tunnel A", [[0, 0], [-74, 0], [-74, -32]]); tunnel("tunnelB", "Tunnel B", [[0, 0], [0, -36], [-6, -36]]);
link({ z: "shack", x: .15, y: 1.65, out: S, open: true, say: "Climb down the hatch" }, { z: "tunnelA", x: 1, y: 0, out: W, w: .8, say: "Climb up to the shack" }, { secret: true });
link({ z: "cellar", x: 0, y: -3, out: N, w: 1.1, t: 1.9, say: "Open the old door" }, { z: "tunnelA", x: -74, y: -33, out: N, w: 1, say: "Into the cellar" }, { secret: true });
hide("Garden shack", "Under the hatch", "tunnelA", -1.6, .5, [.3, .6, 1.4], W + .15, "slats");
link({ z: "island", x: 5, y: 57.9, out: S, w: 1.2, t: 1.8, say: "Slip behind the waterfall" }, { z: "tunnelB", x: 0, y: 1, out: S, w: 1, say: "Out behind the waterfall" }, { secret: true });
{ const a = PI / 4, q = -6.1, x = cos(a) * 20 - sin(a) * q, y = sin(a) * 20 + cos(a) * q; link({ z: "hall", x, y, h: 6.7, out: a + PI, w: 1, t: 2, near: .65, say: "Back into the tunnel" }, { z: "tunnelB", x: -7, y: -36, out: E, w: 1, say: "Climb to the town hall gallery" }, { secret: true }); }

// ================================================================= WALKING RULES (shared by the game and the test)
const R = .3, STEP = .55, TALL = 1.7;
for (const Z of Object.values(zones)) {
  Z.grid = new Map();
  for (const c of Z.cols) { const e = c.r ? [Math.max(c.r, c.ry), Math.max(c.r, c.ry)] : [Math.abs(c.hx * c.c) + Math.abs(c.hy * c.s), Math.abs(c.hx * c.s) + Math.abs(c.hy * c.c)]; for (let i = Math.floor((c.x - e[0] - R) / 4); i <= Math.floor((c.x + e[0] + R) / 4); i++) for (let j = Math.floor((c.y - e[1] - R) / 4); j <= Math.floor((c.y + e[1] + R) / 4); j++) { const k = i * 4096 + j; Z.grid.has(k) ? Z.grid.get(k).push(c) : Z.grid.set(k, [c]); } }
}
const none = [], near = (Z, x, y) => Z.grid.get(Math.floor(x / 4) * 4096 + Math.floor(y / 4)) || none;
function touches(c, x, y, r) {
  const dx = x - c.x, dy = y - c.y;
  if (c.r) return (dx / (c.r + r)) ** 2 + (dy / (c.ry + r)) ** 2 < 1;
  const a = Math.max(0, Math.abs(dx * c.c + dy * c.s) - c.hx), b = Math.max(0, Math.abs(dy * c.c - dx * c.s) - c.hy); return a * a + b * b < r * r || (a === 0 && b === 0);
}
function ground(Z, x, y, feet) { let g = 0; for (const c of near(Z, x, y)) if (!c.water && c.z1 > g && c.z1 <= feet + STEP && touches(c, x, y, .05)) g = c.z1; return g; }
function blocked(Z, x, y, feet, tall = TALL) {
  if (Z.inside && !Z.inside(x, y)) return true;
  for (const c of near(Z, x, y)) if (!c.swim && (c.water ? feet < c.z1 + .02 : c.z1 > feet + STEP && c.z0 < feet + tall) && touches(c, x, y, R)) return true;
  return false;
}
globalThis.MAP = { swim, woods, zones, doors, hides, seats, areas, places, roads, shore, C, ground, blocked, R, start: { zone: "island", x: 0, y: -103, h: .2, yaw: N } };
})();
