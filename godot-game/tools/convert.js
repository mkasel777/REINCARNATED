// Web game -> raw files for tools/bake.gd. Run: node tools/convert.js <web game folder> <raw folder>
const fs = require("fs"), path = require("path"), { unpack } = require("./unz.js");
const [web, out] = process.argv.slice(2, 4).map((p) => path.resolve(p)), data = path.join(web, "data");
globalThis.MAP = undefined; require(path.join(web, "world/map.js")); const HOURS = (() => { const s = fs.readFileSync(path.join(web, "world/time.js"), "utf8").replace("return { DAY: day,", "return { T, outside, DAY: day,"); (0, eval)(s); return globalThis.HOUR; })();
const src = fs.readFileSync(path.join(web, "render.js"), "utf8"), grab = (a, b) => { const i = src.indexOf(a), j = src.indexOf(b, i); if (i < 0 || j < 0) throw new Error("render.js changed: " + a); return src.slice(i, j); };
// The web game's own rules for butterflies and lanterns, used as they are.
const rules = new Function(grab("const flight = ", "// every lantern") + grab("function lightsOf", "async function loadZone") + "return { flight, roam, settle, lightsOf };")();
const SURF = new Function("return " + /SURF = (\{[^}]*\})/.exec(src)[1])(), KIND = { pbr: 0, flat: 1, glass: 2, glow: 3, glowtex: 3, water: 4, sheer: 5, card: 6 };
const up = (x, y, z) => [x, z, -y], f32 = (a) => Buffer.from(Float32Array.from(a).buffer), lin = (h) => [0, 2, 4].map((i) => (parseInt(h.substr(i, 2), 16) / 255) ** 2.2);

function pack(name, meta, parts) { let at = 0; const bufs = []; const put = (b) => { const r = [at, b.length]; bufs.push(b); at += b.length; return r; }; meta(put); fs.writeFileSync(path.join(out, name + ".bin"), Buffer.concat(bufs)); }

// ---------- plants ----------
const lib = unpack(data, "plants"), fine = unpack(data, "plants_fine"), names = Object.keys(lib.j.kinds), models = {};
{
  const M = { names, rows: lib.j.rows, ramp: [...lib.get(lib.j.ramp)], models: {}, fine: Object.keys(fine.j.kinds), dims: {}, fdims: {} };
  pack("plants", (put) => {
    for (const [tag, P] of [["", lib], ["fine_", fine]]) for (const [k, list] of Object.entries(P.j.kinds)) {
      list.forEach((q, n) => { const st = P.j.stride || 12, v = P.get(q.v), ix = P.get(q.i), N = v.length / st, pos = new Float32Array(N * 3), nor = new Float32Array(N * 3), uv = new Float32Array(N * 2), uv2 = new Float32Array(N * 2), col = new Float32Array(N * 4), idx = new Int32Array(q.n);
        for (let i = 0; i < q.n; i++) idx[i] = q.big ? ix.readUInt32LE(i * 4) : ix.readUInt16LE(i * 2);
        for (let i = 0; i < N; i++) { const o = i * st; pos.set(up(...[0, 2, 4].map((a) => v.readInt16LE(o + a) / 32767 * 2)), i * 3); const m = [8, 9, 10].map((a) => v.readInt8(o + a) / 127), l = Math.hypot(...m) || 1; nor.set(up(...m.map((a) => a / l)), i * 3); uv.set([(v[o + 6] + .5) / lib.j.rows, v[o + 7] / 255], i * 2); if (st > 12) uv2.set([v[o + 12] / 255, v[o + 13] / 255], i * 2); col.set([v[o + 11] / 255, st > 12 ? v[o + 14] / 255 : 0, st > 12 ? v[o + 15] / 255 : 0, 1], i * 4); }
        M.models[tag + k + n] = { n: N, pos: put(Buffer.from(pos.buffer)), nor: put(Buffer.from(nor.buffer)), uv: put(Buffer.from(uv.buffer)), uv2: put(Buffer.from(uv2.buffer)), col: put(Buffer.from(col.buffer)), idx: put(Buffer.from(idx.buffer)) }; });
      const flat = /petal|moss|fly|foam/.test(k), hx = Math.max(...list.map((q) => Math.max(q.hi[0], -q.lo[0], q.hi[1], -q.lo[1]))), z0 = Math.min(...list.map((q) => q.lo[2])), z1 = Math.max(...list.map((q) => q.hi[2]));
      M[tag ? "fdims" : "dims"][k] = [hx, z0, z1, flat ? 1 : 0]; }
  });
  fs.writeFileSync(path.join(out, "plants.json"), JSON.stringify(M));
}

// ---------- places ----------
const ZONES = ["isl_ground", "isl_far", "isl_south", "isl_hall", "isl_garden", "isl_fountain", "isl_west", "isl_pool", "isl_maze", "isl_park", "hall", "dorm", "bed", "row", "inside", "theatre", "kitchen", "cellar", "shack", "tunnelA", "tunnelB"];
let total = 0;
for (const zone of process.argv[4] ? process.argv[4].split(",") : ZONES) {
  const { j, get } = unpack(data, zone), V = get(j.vert), I = get(j.index), Z = { zone, rng: j.rng, expo: j.expo || 0, suns: j.suns, lawn: /^isl_(ground|garden)$/.test(zone) ? 1 : 0, mats: {}, batches: [], chunks: [], flies: [] };
  pack(zone, (put) => {
    for (const [m, d] of Object.entries(j.mats)) { const base = m.replace(/^.*:/, "");
      Z.mats[m] = { kind: d.kind === "flat" ? 0 : KIND[d.kind], surf: SURF[base] || (/wood|dark|plank|floorw|handle|bark/.test(base) ? 4 : 0), tint: d.col ? lin(d.col) : [1, 1, 1], k: d.k || 0, op: d.op ?? 1, gloss: d.metal > .4 ? 1 : Math.max(0, 1 - (d.rough ?? 1) * 1.15), metal: d.metal || 0,
        pane: d.kind === "glass" || (d.kind === "glowtex" && base !== "g_screen") ? 1 : 0, clamp: /glass|glowtex/.test(d.kind) || base === "pw" ? 1 : 0, raw: d.raw || null, tex: d.tex ? put(get(d.tex)) : null }; }
    if (j.lm) Z.lm = put(get(j.lm));
    for (const b of j.batches) {
      const map = new Map(), from = [], idx = new Int32Array(b.n);
      for (let i = 0; i < b.n; i++) { const v = I.readUInt32LE((b.s + i) * 4); let n = map.get(v); if (n === undefined) { map.set(v, n = from.length); from.push(v); } idx[i] = n; }
      const N = from.length, pos = new Float32Array(N * 3), nor = new Float32Array(N * 3), uv = new Float32Array(N * 2), uv2 = new Float32Array(N * 2), col = new Float32Array(N * 4); total += N;
      from.forEach((v, i) => { const o = v * 20; pos.set(up(...[0, 2, 4].map((q, a) => j.lo[a] + V.readUInt16LE(o + q) * j.step)), i * 3); const m = [10, 11, 12].map((k) => V.readInt8(o + k) / 127), l = Math.hypot(...m); nor.set(l > .01 ? up(...m.map((x) => x / l)) : [0, 1, 0], i * 3);
        uv.set([V.readUInt16LE(o + 6) / 65535 * b.us, V.readUInt16LE(o + 8) / 65535 * b.us], i * 2); if (!b.vc) uv2.set([V.readUInt16LE(o + 16) / 65535, V.readUInt16LE(o + 18) / 65535], i * 2); col.set(b.vc === 1 ? [0, 1, 2, 3].map((k) => V[o + 16 + k] / 255) : [1, 1, 1, 1], i * 4); });
      Z.batches.push({ m: b.m, vc: b.vc, n: N, pos: put(Buffer.from(pos.buffer)), nor: put(Buffer.from(nor.buffer)), uv: put(Buffer.from(uv.buffer)), uv2: put(Buffer.from(uv2.buffer)), col: put(Buffer.from(col.buffer)), idx: put(Buffer.from(idx.buffer)) });
    }
    if (j.plants) {
      const D = get(j.plants), C = new Map(), next = { k: 7, at: [] };
      for (let i = 0; i < D.length / 44; i++) { const o = i * 44, f = (q) => D.readFloatLE(o + q * 4), kind = j.kinds[D[o + 36]], v = D[o + 37], x = f(0), y = f(1), rnd = D[o + 39] / 255, li = [D[o + 40], D[o + 41], D[o + 42]].map((q) => q / 255);
        if (kind === "fly") { const at = [x, y, f(2), 0, f(3) * 1.3, f(4) * 1.3, f(5) * 1.3, j.rng, ...li, 0, 0, 0, rnd, 0]; for (const one of zone === "isl_garden" ? rules.settle(at, v, zone, next) : [rules.roam(at, v, zone)]) Z.flies.push({ x: one.x, y: one.y, z: one.z, a: one.a, v: one.v, R: one.R, m: v, s: [one.d[4], one.d[5], one.d[6]], l: li, r: one.d[14], g: Z.flies.length % 4 }); continue; }
        const gd = zone === "isl_garden" || (zone === "isl_ground" && x > 27.2 && x < 74 && Math.abs(y) < 23) ? 1 : 0, key = Math.floor(x / 14) + "," + Math.floor(y / 14) + "," + gd, [sx, sy, sz] = [f(3), f(4), f(5)], [a, b, c] = [f(7), f(8), f(6)];
        const [cx, sX, cy, sY, cz, sZ] = [Math.cos(a), Math.sin(a), Math.cos(b), Math.sin(b), Math.cos(c), Math.sin(c)], R = [[cz * cy, cz * sY * sX - sZ * cx, cz * sY * cx + sZ * sX], [sZ * cy, sZ * sY * sX + cz * cx, sZ * sY * cx - cz * sX], [-sY, cy * sX, cy * cx]], ax = (k, s) => up(R[0][k] * s, R[1][k] * s, R[2][k] * s);
        const X = ax(0, sx), Y = ax(2, sz), Q = ax(1, sy).map((q) => -q), P = up(x, y, f(2)), ki = names.indexOf(kind), s = Math.max(sx, sz), cell = (ki * 3 + v) * 2 + (rnd > .5 ? 1 : 0), dim = (gd && fine.j.kinds[kind] ? null : 0);
        let q = C.get(key); if (!q) C.set(key, q = { gd, near: [], card: [], ids: [], lo: [1e9, 1e9, 1e9], hi: [-1e9, -1e9, -1e9], big: 0 });
        q.near.push(X[0], Y[0], Q[0], P[0], X[1], Y[1], Q[1], P[1], X[2], Y[2], Q[2], P[2], ...li, rnd + gd * 2);
        q.card.push(sx, c, cell, P[0], sz, ki, gd, P[1], s, 0, 1, P[2], ...li, rnd); q.ids.push(ki * 3 + v); q.big = Math.max(q.big, s); const h = Math.max(sx, sy, sz) * 1.5; P.forEach((p, n) => { q.lo[n] = Math.min(q.lo[n], p - h); q.hi[n] = Math.max(q.hi[n], p + h); }); }
      for (const q of C.values()) Z.chunks.push({ gd: q.gd, n: q.ids.length, lo: q.lo, hi: q.hi, big: q.big, near: put(f32(q.near)), card: put(f32(q.card)), ids: put(Buffer.from(Int32Array.from(q.ids).buffer)) });
    }
  });
  const top = j.top || j.lo.map((v) => v + j.step * 65535), mid = [(j.lo[0] + top[0]) / 2, (j.lo[1] + top[1]) / 2]; Z.mid = mid;
  Z.lights = rules.lightsOf(j, (r) => new Uint8Array(get(r)), zone); Z.lamps = j.lamps || []; Z.panes = (j.panes || []).filter((p) => Z.mats[p[0]]);
  fs.writeFileSync(path.join(out, zone + ".json"), JSON.stringify(Z)); console.log(zone, "chunks", Z.chunks.length, "flies", Z.flies.length, "lights", Z.lights.length);
}
console.log("corners", total);

// ---------- walking rules, places, times of day ----------
const M = globalThis.MAP, zones = {};
for (const [k, Z] of Object.entries(M.zones)) zones[k] = { name: Z.name, inside: Z.inside ? String(Z.inside) : null, cols: Z.cols.map((c) => c.r ? [1, c.x, c.y, c.r, c.ry, 0, 0, c.z0, c.z1, c.water ? 1 : 0, c.swim ? 1 : 0] : [0, c.x, c.y, c.hx, c.hy, c.c, c.s, c.z0, c.z1, c.water ? 1 : 0, c.swim ? 1 : 0]).map((a) => a.map((v) => +v.toFixed(5))) };
fs.writeFileSync(path.join(out, "map.json"), JSON.stringify({ zones, doors: M.doors, hides: M.hides, seats: M.seats, areas: M.areas, places: M.places, roads: M.roads, shore: M.shore, safe: M.shore.map(([x, y]) => { const r = Math.hypot(x, y); return [x * (1 - 1.5 / r), y * (1 - 1.5 / r)]; }), swim: M.swim, start: M.start, R: M.R }));
fs.writeFileSync(path.join(out, "hours.json"), JSON.stringify({ T: HOURS.T, outside: HOURS.outside }));
console.log("rooms", Object.keys(zones).length, "inside rules", Object.values(zones).filter((z) => z.inside).map((z) => z.name + " " + z.inside), "hides", M.hides.length, "seats", M.seats.length, "doors", M.doors.length);
