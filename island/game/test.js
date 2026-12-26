// Walks the whole map with the game's own collision rules. Run: node greybox/test.js
require("./map.js");
const { zones, doors, hides, seats, places, ground, blocked, start } = MAP, G = .4, zid = Object.keys(zones), t0 = Date.now();
let bad = 0; const fail = m => { bad++; console.log("PROBLEM:", m); };
const lim = {}; for (const z of zid) { let m = 0; for (const c of zones[z].cols) m = Math.max(m, Math.abs(c.x) + (c.r || c.hx), Math.abs(c.y) + (c.r ? c.ry : c.hy)); lim[z] = zones[z].inside ? 999 : m + 3; }

// Every spot the player can stand on, once; then all routes are measured on that.
const ids = new Map(), node = [], from = [], to = [], cost = [], escaped = new Set();
const key = (z, i, j, h) => ((z * 1024 + i + 512) * 1024 + j + 512) * 16 + Math.max(0, Math.min(15, Math.round(h / .8)));
function add(z, i, j, h) { const k = key(z, i, j, h); let n = ids.get(k); if (n === undefined) { n = node.length; ids.set(k, n); node.push([z, i, j, h]); } return n; }
function land(p) { const z = zid.indexOf(p.zone), Z = zones[p.zone], i = Math.round(p.x / G), j = Math.round(p.y / G); for (let r = 0; r < 4; r++) for (let a = -r; a <= r; a++) for (let b = -r; b <= r; b++) { const x = (i + a) * G, y = (j + b) * G, h = ground(Z, x, y, (p.h || 0) + .1); if (Math.abs(h - (p.h || 0)) < .6 && !blocked(Z, x, y, h)) return [z, i + a, j + b, h]; } return null; }
const s0 = add(...land(start)), used = new Set();
for (let n = 0; n < node.length; n++) {
  const [z, i, j, h] = node[n], name = zid[z], Z = zones[name], edge = (m, d) => { from.push(n); to.push(m); cost.push(d); };
  if (Math.max(Math.abs(i), Math.abs(j)) * G > lim[name]) { if (!escaped.has(z)) { escaped.add(z); fail("walked out of " + Z.name); } continue; }
  for (const D of doors) if (D.zone === name && Math.hypot(D.x - i * G, D.y - j * G) < 1.4 && Math.abs(D.h - h) < .8) { const l = land(D.to); if (!l) { if (!used.has(D)) fail("door lands in a wall: " + D.label + " -> " + D.to.zone); } else edge(add(...l), D.secret ? 1e4 : 0); used.add(D); }
  for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) if (a || b) { const x = (i + a) * G, y = (j + b) * G, f = ground(Z, x, y, h); if (h - f > 1.2 || blocked(Z, x, y, f)) continue; if (a && b && (blocked(Z, x, j * G, h) || blocked(Z, i * G, y, h))) continue; edge(add(z, i + a, j + b, f), a && b ? G * Math.SQRT2 : G); }
}
function csr(A, B) { const n = node.length, st = new Uint32Array(n + 1), ix = new Uint32Array(A.length); for (const a of A) st[a + 1]++; for (let i = 0; i < n; i++) st[i + 1] += st[i]; const at = st.slice(); for (let e = 0; e < A.length; e++) ix[at[A[e]]++] = e; return { st, ix, B }; }
const fwd = csr(from, to), rev = csr(to, from);
function walk(g, s, secret) { const d = new Float64Array(node.length).fill(Infinity), B = [[s]]; d[s] = 0; const put = (n, v) => { d[n] = v; const q = Math.floor(v * 4); (B[q] ||= []).push(n); }; for (let q = 0; q < B.length; q++) for (let k = 0; B[q] && k < B[q].length; k++) { const n = B[q][k]; if (Math.floor(d[n] * 4) !== q) continue; for (let e = g.st[n]; e < g.st[n + 1]; e++) { const w = cost[g.ix[e]], m = g.B[g.ix[e]]; if (w === 1e4 && !secret) continue; const v = d[n] + (w === 1e4 ? 0 : w); if (v < d[m] - 1e-9) put(m, v); } } return d; }
function get(d, p, r = 1.2) { const z = zid.indexOf(p.zone), i = Math.round(p.x / G), j = Math.round(p.y / G), n = Math.ceil(r / G); let m = Infinity; for (let a = -n; a <= n; a++) for (let b = -n; b <= n; b++) for (const dh of [-.6, 0, .6]) { const k = ids.get(key(z, i + a, j + b, Math.max(0, (p.h || 0) + dh))); if (k !== undefined) m = Math.min(m, d[k]); } return m; }

const all = walk(fwd, s0, true), open = walk(fwd, s0, false), back = walk(rev, s0, true);
for (const d of doors) if (!used.has(d)) fail("cannot reach door: " + d.zone + ", " + d.label);
for (const h of hides) if (get(all, h) === Infinity) fail("cannot reach hiding spot: " + h.area + ", " + h.name);
for (const p of places) if (get(all, p) === Infinity) fail("cannot reach " + p.name);
for (const q of seats) if (get(all, q, q.reach) === Infinity) fail("cannot reach seat: " + q.zone + ", " + q.label + " " + [q.x, q.y]); console.log(seats.length, "places to sit, lie or stand at");
const traps = {}; back.forEach((v, n) => { if (v === Infinity) (traps[zid[node[n][0]]] ||= []).push([+(node[n][1] * G).toFixed(1), +(node[n][2] * G).toFixed(1), node[n][3]]); });
for (const z in traps) fail(`${traps[z].length} spots in ${z} you cannot get back from, e.g. ${JSON.stringify(traps[z].slice(0, 3))}`);
const rooms = hides.filter(h => /^Bedroom/.test(h.area)).length;
console.log(node.length, "standing spots;", hides.length - rooms, "hiding spots +", rooms, "in bedrooms; only reachable by tunnel:", hides.filter(h => get(open, h) === Infinity).map(h => h.name).join(", ") || "none");
const P = Object.fromEntries(places.map(p => [p.name, p])), K = ["Town hall", "Dorms", "Pool", "Theatre", "Fountain court", "Hedge maze", "Garden", "Garden shack", "Park", "Food court", "Pier"], rows = [];
const D = Object.fromEntries(K.map(k => { const l = land(P[k]); return [k, walk(fwd, add(...l), false)]; }));
K.forEach((a, i) => K.slice(i + 1).forEach(b => rows.push([a, b, get(D[a], P[b], .8)]))); rows.sort((a, b) => a[2] - b[2]);
for (const [a, b, d] of rows) console.log(a.padEnd(15), b.padEnd(15), d.toFixed(0).padStart(4) + " m", (d / 4).toFixed(0).padStart(3) + " s");
const sh = walk(fwd, add(...land(P["Garden shack"])), true), fo = walk(fwd, add(...land(P["Fountain court"])), true);
console.log("Tunnel A, shack to kitchen", get(sh, { zone: "kitchen", x: 0, y: 2.4 }).toFixed(0), "m; Tunnel B, fountain to gallery", get(fo, hides.find(q => q.name === "Upper gallery")).toFixed(0), "m");
console.log(bad ? bad + " PROBLEMS" : "ALL REACHABLE", ((Date.now() - t0) / 1000).toFixed(1) + " s"); process.exit(bad ? 1 : 0);
