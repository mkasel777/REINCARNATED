// Lets you walk around: movement, doors, hiding, menu. map.js says what is solid, render.js draws.
(() => {
"use strict";
const { zones, doors, hides, seats, areas, places, ground, blocked, start, C } = MAP, $ = id => document.getElementById(id), PI = Math.PI;
const canvas = $("c");
if (!RENDER) { $("menu").textContent = "This browser cannot show 3D. Try an up-to-date Chrome, Safari or Firefox."; return; }

// ---------- how each place is lit and hazed ----------
// haze: colour and thickness of the air, bright: light on see-through and metal things, shaft: sunbeams, mirror: height of a polished floor
const LOOKS = {
  island: { leak: 1.7, airy: .2, contrast: 1.25, expo: .25, haze: [.88, .86, .84], hazeK: .0022, bright: 2.0, sky: 1.15, shaft: .22, shaftOut: true, moss: .35, leafy: .7, near: 2.2 },
  shack: { cut2: [.6, 1.6], haze: [.10, .075, .05], hazeK: .012, bright: .30, sky: 3, shaft: .12, flip: true },
  hall: { cut2: [1, 4], expo: .15, leafy: 1.45, haze: [.46, .43, .42], hazeK: .0035, bright: .8, sky: 1, shaft: .38, mirror: 0, flip: true, wb: [1.0, 1.0, 1.0] },
  dorm: { cut2: [.35, 1.2], expo: .3, leafy: 1.45, haze: [.40, .36, .33], hazeK: .003, bright: .6, sky: 1, shaft: .16, mirror: 0, flip: true },
  bed: { cut2: [.35, 2], leafy: 1.45, haze: [.42, .38, .34], hazeK: .006, bright: .7, sky: 1, shaft: .14 },
  row: { cut2: [.9, 3], haze: [.72, .70, .68], hazeK: .003, bright: .8, sky: 2, shaft: 0, mirror: 0 },
  inside: { cut2: [.9, 2.6], leafy: 1.45, haze: [.46, .42, .37], hazeK: .004, bright: .6, sky: 1, shaft: .16, mirror: 0 },
  theatre: { cut2: [.3, .9], expo: .35, leafy: 1.45, haze: [.18, .15, .13], hazeK: .004, bright: .35, sky: 1, shaft: .16 },
  kitchen: { cut2: [.15, 1.2], expo: .3, haze: [.30, .26, .22], hazeK: .012, bright: .4, sky: 1, shaft: .12, mirror: 0 },
  cellar: { haze: [.06, .05, .04], hazeK: .03, bright: .1, leak: .5 },
  tunnelA: { haze: [.035, .03, .026], hazeK: .045, bright: .08, leak: .4 },
  tunnelB: { haze: [.035, .03, .026], hazeK: .045, bright: .08, leak: .4 },
};
const ALIAS = { dining: "inside" }, model = z => ALIAS[z] || (/^bed\d/.test(z) ? "bed" : z), look0 = z => LOOKS[/^isl_/.test(z) ? "island" : model(z)] || { haze: [.3, .28, .25], hazeK: .006, bright: .5 };

// ---------- player ----------
const calm = matchMedia("(prefers-reduced-motion: reduce)").matches, keys = new Set(), clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const me = { ...start, pitch: 0, vz: 0, eye: 1.6, step: 0, hidden: null, back: null, seat: null }, opt = { fov: 70, sens: .0012, bob: false, marks: true };
let playing = false, busy = false, target = null, area = "", tripFrom = "", tripTime = 0, tripDist = 0, last = "";
const EYE = 1.6, LOW = .95, HOP = .55;

function whereAmI() { return areas.find(a => a.zone === me.zone && me.x >= a.x0 && me.x <= a.x1 && me.y >= a.y0 && me.y <= a.y1)?.name || ""; }
function hud() { const n = hides.filter(h => h.zone === me.zone && (me.zone !== "island" || h.area === area)).length; $("where").innerHTML = `${area || "Outside"}<small>${n ? n + (n > 1 ? " hiding places here" : " hiding place here") : ""}</small>${last ? `<small>${last}</small>` : ""}`; }
function track(dt, moved) {
  const a = whereAmI(); if (tripFrom && !a) { tripTime += dt; tripDist += moved; }
  if (a !== area) { if (a) { if (tripFrom && a !== tripFrom && tripTime > .5) last = `${tripFrom} to ${a}: ${tripTime.toFixed(0)} s, ${tripDist.toFixed(0)} m`; tripFrom = a; tripTime = tripDist = 0; } area = a; hud(); }
}
function arrive(t) { Object.assign(me, { zone: t.zone, x: t.x, y: t.y, h: t.h || 0, yaw: t.yaw, pitch: 0, vz: 0, hidden: null, air: null, swim: false, seat: null }); mix = 0; me.h = ground(zones[me.zone], me.x, me.y, me.h + .1); PEEK.show(null); SPLASH.clear(); SOUND.place(t.zone); }
const nextTo = z => doors.filter(d => d.zone === z).map(d => d.to.zone);
async function ready(z) { try { await RENDER.load(model(z)); } catch (e) { $("load").textContent = "Could not load this place. " + e.message; $("load").className = ""; throw e; } $("load").className = "off"; for (const n of nextTo(z)) RENDER.load(model(n)).catch(() => {}); }
function fadeTo(fn) { if (busy) return; busy = true; $("fade").style.opacity = 1; const slow = setTimeout(() => ($("load").className = ""), 700); setTimeout(async () => { try { fn(); await ready(me.zone); $("fade").style.opacity = 0; } finally { clearTimeout(slow); busy = false; } }, 320); }
function jump(p) { tripFrom = ""; last = ""; tripTime = tripDist = 0; arrive(p); area = ""; track(0, 0); hud(); }
function find() {
  if (me.seat) return { rise: true, text: me.seat.kind === "stand" ? "Step away" : "Get up" }; if (me.hidden) return { hide: true, text: "Come out" }; let best = null, score = 9; const f = [Math.cos(me.yaw), Math.sin(me.yaw)];
  const test = (o, r, make, later = 0) => { const dx = o.x - me.x, dy = o.y - me.y, d = Math.hypot(dx, dy); if (d > r || Math.abs((o.h || 0) - me.h) > 1) return; const look = d < .5 ? 1 : (dx * f[0] + dy * f[1]) / d; if (look < .3) return; const s = d + (1 - look) * (later ? 7 : 2) + later; if (s < score) { score = s; best = make(); } };
  for (const d of doors) if (d.zone === me.zone) test(d, 2.2, () => ({ door: d, text: d.label })); for (const h of hides) if (h.zone === me.zone) test(h, 2.1, () => ({ spot: h, text: "Hide: " + h.name.toLowerCase() })); if (!me.swim && me.air == null) for (const q of seats) if (q.zone === me.zone) test(q, q.reach, () => ({ seat: q, text: q.label }), .5); return best;
}
function use() {
  if (!playing || busy || !target) return; const t = target;
  if (t.rise) rise(); else if (t.seat) settle(t.seat); else if (t.hide) fadeTo(() => { Object.assign(me, me.back); me.hidden = null; PEEK.show(null); });
  else if (t.spot) fadeTo(() => { me.back = { x: me.x, y: me.y, h: me.h, yaw: me.yaw }; me.hidden = t.spot; me.yaw = t.spot.yaw; me.pitch = 0; me.air = null; me.vz = 0; PEEK.show(t.spot); });
  else { SOUND.play("latch", .5); fadeTo(() => { arrive(t.door.to); SOUND.play("shut", .55, .05); }); }
}
// ---------- standing at a debate stand, sitting, lying down ----------
// You stay where you were on the map; only your eyes move, so getting up always puts you back on free ground.
const LIMIT = { stand: 1.9, sit: 1.75, lie: 1.5 }; let mix = 0, was = null, aim = 0;
const around = a => Math.atan2(Math.sin(a), Math.cos(a));
function settle(q) { me.seat = was = q; me.vz = 0; aim = 1; mix = calm ? 1 : 0; if (calm) { me.yaw = q.yaw; me.pitch = q.kind === "lie" ? .1 : q.kind === "stand" ? -.26 : -.06; } }
function rise() { me.seat = null; aim = 0; if (calm) mix = 0; if (me.pitch > .45) me.pitch = .2; }
function rest(dt) {                       // eases your eyes over, and turns your head the right way unless you are already looking about
  mix = clamp(mix + (me.seat ? dt : -dt) / .6, 0, 1); if (!me.seat) return;
  if (aim > 0) { aim -= dt / .7; const k = Math.min(1, dt * 7); me.yaw += around(me.seat.yaw - me.yaw) * k; me.pitch += ((me.seat.kind === "lie" ? .1 : me.seat.kind === "stand" ? -.26 : -.06) - me.pitch) * k; }
  else me.yaw = me.seat.yaw + clamp(around(me.yaw - me.seat.yaw), -LIMIT[me.seat.kind], LIMIT[me.seat.kind]);
}
// ---------- jumping and swimming ----------
// A jump never lets you over anything you could not step over, so walls, hedges and rails still count.
const HOPS = { island: 4.6, hall: 4.6, row: 4.6, theatre: 4.2 }, FLOAT = -1.14, inPool = (x, y) => me.zone === "island" && Math.abs(x - MAP.swim.x) < MAP.swim.hx && Math.abs(y - MAP.swim.y) < MAP.swim.hy;
const byPool = () => me.zone === "island" && !me.swim && me.air == null && Math.abs(me.x - MAP.swim.x) < MAP.swim.hx + 1.6 && Math.abs(me.y - MAP.swim.y) < MAP.swim.hy + 1.6;
let paddle = 0;
function hop() { const Z = zones[me.zone]; if (!playing || busy || me.hidden || me.swim || me.seat || me.air != null || me.vz || keys.has("KeyC") || me.eye < 1.3) return; me.air = me.h; me.vz = HOPS[me.zone] || 3.1; if (blocked(Z, me.x, me.y, me.h + .1)) me.vz = 1.5; }
function move(dt) {
  const Z = zones[me.zone], turn = 1.9 * dt; if (keys.has("ArrowLeft")) me.yaw += turn; if (keys.has("ArrowRight")) me.yaw -= turn; if (keys.has("ArrowUp")) me.pitch += turn * .7; if (keys.has("ArrowDown")) me.pitch -= turn * .7;
  me.pitch = clamp(me.pitch, -1.45, 1.45); if (me.hidden) { me.yaw = clamp(me.yaw, me.hidden.yaw - .9, me.hidden.yaw + .9); return 0; } if (busy) return 0; rest(dt); if (me.seat) return 0;
  const on = (...k) => k.some(q => keys.has(q)), f = on("KeyW") - on("KeyS"), s = on("KeyD") - on("KeyA"), low = !me.swim && (on("KeyC") || (me.eye < 1.3 && blocked(Z, me.x, me.y, me.h))), tall = low ? 1.1 : 1.7, speed = me.swim ? on("ShiftLeft", "ShiftRight") ? 3.4 : 2.2 : low ? 1.4 : on("ShiftLeft", "ShiftRight") ? 7.5 : 4, l = Math.hypot(f, s) || 1;
  const vx = (Math.cos(me.yaw) * f + Math.sin(me.yaw) * s) / l * speed, vy = (Math.sin(me.yaw) * f - Math.cos(me.yaw) * s) / l * speed, n = Math.max(1, Math.ceil(speed * dt / .1)), x0 = me.x, y0 = me.y, base = me.swim ? 0 : me.air ?? me.h;
  if (f || s) for (let i = 0; i < n; i++) { const x = me.x + vx * dt / n, y = me.y + vy * dt / n, free = (a, b) => !blocked(Z, a, b, Math.max(base, ground(Z, a, b, base)), tall); if (free(x, y)) { me.x = x; me.y = y; } else if (free(x, me.y)) me.x = x; else if (free(me.x, y)) me.y = y; if (inPool(me.x, me.y)) continue; const g = ground(Z, me.x, me.y, base); if (g > me.h) { me.eye -= g - me.h; me.h = g; if (me.swim) { me.swim = false; me.vz = 0; SPLASH.burst(me.x, me.y, .3); SOUND.play("paddle", .6); } else if (me.vz <= 0) { me.vz = 0; me.air = null; } } }
  if (inPool(me.x, me.y)) {
    if (me.swim) { me.vz += ((FLOAT + (calm ? 0 : .025 * Math.sin(performance.now() / 700)) - me.h) * 26 - me.vz * 4.2) * dt; me.h = Math.max(-1.36, me.h + me.vz * dt); const d = Math.hypot(me.x - x0, me.y - y0); if ((paddle += d) > 1.1) { paddle = 0; SOUND.play("paddle", speed > 3 ? .5 : .3); SPLASH.burst(me.x + Math.cos(me.yaw) * .7, me.y + Math.sin(me.yaw) * .7, speed > 3 ? .22 : .10, vx, vy); } }
    else { me.vz -= 12 * dt; me.h += me.vz * dt; if (me.h < -.35) { me.swim = true; me.air = null; paddle = 0; SOUND.play("splash", clamp(-me.vz / 7, .3, 1)); SPLASH.burst(me.x, me.y, clamp((-me.vz / 6) ** 1.3 * 1.3, .5, 1.5), f || s ? vx : 0, f || s ? vy : 0, true); } }
  } else {
    const g = ground(Z, me.x, me.y, me.air ?? me.h); if (me.h > g + .001 || me.vz > 0) { if (me.h - g < HOP && !me.vz) { me.eye += me.h - g; me.h = g; } else { me.vz -= 12 * dt; me.h = Math.max(g, me.h + me.vz * dt); if (me.air != null) me.air = Math.min(me.air, me.h); if (me.h === g && me.vz <= 0) { if (me.vz < -1) SOUND.step(clamp(-me.vz / 4, .7, 1.4), me.x, me.y, me.h); me.eye -= Math.min(.22, -me.vz * .035); me.vz = 0; me.air = null; } } } else { me.vz = 0; me.air = null; }
  }
  me.eye += ((low ? LOW : EYE) - me.eye) * Math.min(1, dt * 11); const d = Math.hypot(me.x - x0, me.y - y0); me.step += d; if (!me.swim && me.air == null && !me.vz) SOUND.walk(d, speed, me.x, me.y, me.h); return d;
}

// ---------- picture ----------
let shot = null; // fixed camera for comparing with the approved pictures: #at=zone,x,y,z,yaw,pitch,width
function camera() {
  const cam = shot ? shot.p : me.hidden ? me.hidden.cam : [me.x, me.y, me.h + me.eye + (opt.bob && !calm ? Math.sin(me.step * 3.6) * .03 : 0)], yaw = shot ? shot.yaw : me.yaw, pitch = shot ? shot.pitch : me.pitch, [w, h] = RENDER.size, fx = 1 / Math.tan((shot ? shot.fov : opt.fov) * PI / 360), fy = fx * w / h, nr = .06, fr = 1800;
  if (mix > 0 && was && !shot && !me.hidden) { const k = mix * mix * (3 - 2 * mix); for (let i = 0; i < 3; i++) cam[i] += (was.cam[i] - cam[i]) * k; }
  const cp = Math.cos(pitch), sp = Math.sin(pitch), cy = Math.cos(yaw), sy = Math.sin(yaw), F = [cy * cp, sy * cp, sp], R = [sy, -cy, 0], Up = [-cy * sp, -sy * sp, cp], dot = a => a[0] * cam[0] + a[1] * cam[1] + a[2] * cam[2], A = (fr + nr) / (nr - fr), B = 2 * fr * nr / (nr - fr), m = [];
  for (let i = 0; i < 3; i++) m.push(R[i] * fx, Up[i] * fy, -F[i] * A, F[i]); m.push(-dot(R) * fx, -dot(Up) * fy, dot(F) * A + B, -dot(F)); return { m, cam };
}
function draw(now = performance.now()) {
  RENDER.resize(innerWidth, innerHeight, devicePixelRatio || 1); const { m, cam } = camera(), z = shot ? shot.zone : me.zone;
  return RENDER.frame(model(z), m, cam, look0(z), { mood: /^(cellar|tunnel)/.test(z) ? null : HOUR.mood(z === "island" || /^isl_/.test(z)), splash: z === "island" ? SPLASH.data() : null, time: calm ? 0 : now / 1000, marks: opt.marks && !me.hidden && !shot ? hides.filter(h => h.zone === z).map(h => [h.x, h.y, h.h + 1.25]) : [] });
}
let then = performance.now(), shown = "";
function frame(now) {
  const dt = Math.min(.05, Math.max(0, (now - then) / 1000)); then = now; HOUR.step(calm ? 9 : dt); if (playing) { track(dt, move(dt)); SPLASH.step(dt); } if (me.hidden) PEEK.turn(me.yaw - me.hidden.yaw, calm ? 0 : now / 1000); target = playing && !busy ? find() : null;
  const leap = !target && playing && !busy && !me.hidden && byPool(), t = target ? target.text : leap ? "Jump" : ""; if (t !== shown) { shown = t; $("prompt").className = t ? "tag" : "tag off"; $("prompt").innerHTML = leap ? "<b>Space</b>&ensp;" : "<b>E</b>&ensp;"; $("prompt").append(t); } draw(); requestAnimationFrame(frame);
}

// ---------- controls ----------
function play() { playing = true; SOUND.start(); $("menu").className = "off"; document.activeElement?.blur(); try { canvas.requestPointerLock()?.catch?.(() => {}); } catch { /* dragging still works */ } }
function menu() { playing = false; keys.clear(); $("menu").className = ""; $("go").textContent = "Keep walking"; document.exitPointerLock?.(); }
const look = e => { me.yaw -= e.movementX * opt.sens * 1.6; me.pitch = clamp(me.pitch - e.movementY * opt.sens * 1.6, -1.45, 1.45); };
addEventListener("mousemove", e => { if (playing && (document.pointerLockElement === canvas || e.buttons & 1)) look(e); });
canvas.addEventListener("click", () => { if (playing && !document.pointerLockElement) play(); });
document.addEventListener("pointerlockchange", () => { if (!document.pointerLockElement && playing) menu(); });
addEventListener("keydown", e => { if (e.metaKey || e.ctrlKey || e.altKey) return; if (e.code === "Escape" && !e.repeat) { playing ? menu() : me.started && play(); return; } if (!playing) return; if (/^(Arrow|Space)/.test(e.code)) e.preventDefault(); keys.add(e.code); if (me.seat && aim <= 0 && !e.repeat && /^(Key[WASD]|Space)$/.test(e.code)) { rise(); return; } if (e.code === "KeyE" && !e.repeat) use(); if (e.code === "Space" && !e.repeat) hop(); if (e.code === "KeyT" && !e.repeat) hour(HOUR.next()); });
addEventListener("keyup", e => keys.delete(e.code)); addEventListener("blur", () => keys.clear());
$("go").onclick = () => { me.started = true; play(); if ($("fade").style.opacity !== "0") fadeTo(() => {}); }; for (const p of places) { const b = document.createElement("button"); b.textContent = p.name; b.onclick = () => { me.started = true; play(); fadeTo(() => jump(p)); }; $("jump").append(b); }
$("fov").oninput = e => { opt.fov = +e.target.value; $("fovn").textContent = opt.fov; }; $("sens").oninput = e => (opt.sens = e.target.value / 10000); $("vol").value = SOUND.volume * 100; $("vol").oninput = e => (SOUND.volume = e.target.value / 100); $("bob").onchange = e => (opt.bob = e.target.checked); $("marks").onchange = e => (opt.marks = e.target.checked);
// ---------- time of day ----------
function hour(k, quick) { HOUR.set(k, quick); for (const b of $("hours").children) b.setAttribute("aria-pressed", b.value === HOUR.now); document.body.dataset.hour = HOUR.now; try { localStorage.setItem("hour", HOUR.now); } catch { /* not remembered, still works */ } }
for (const k of HOUR.ORDER) { const b = document.createElement("button"); b.value = k; b.textContent = HOUR.NAMES[k]; b.onclick = () => hour(k); $("hours").append(b); }
{ let k = "day"; try { k = localStorage.getItem("hour") || k; } catch { /* starts in daylight */ } hour(location.hash ? "day" : k, true); }
// average time to draw a frame here, in ms (waits for the graphics card)
function bench(n = 12) { const gl = RENDER.gl, px = new Uint8Array(4), end = () => gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px); draw(); end(); const t = performance.now(); for (let i = 0; i < n; i++) { draw(); end(); } return ((performance.now() - t) / n).toFixed(1) + " ms a frame"; }
globalThis.GAME = { hour, bench, hop, me, opt, keys, draw, move, jump, use, play, menu, get target() { return target; }, get last() { return last; } };
me.h = ground(zones.island, me.x, me.y, .2); track(0, 0); hud(); 
const at = /^#at=(.+)/.exec(location.hash);
if (at) { const a = at[1].split(","), n = a.slice(1).map(Number); shot = { zone: a[0], p: n.slice(0, 3), yaw: n[3], pitch: n[4] || 0, fov: n[5] || 70 }; if (a[7]) HOUR.set(a[7], true); for (const i of ["menu", "dot", "where", "fade", "load", "peek", "wet"]) $(i).className = "off"; RENDER.load(model(a[0])).then(() => { draw(0); document.title = "ready"; }); }
else { ready(me.zone).then(() => { if (!busy) $("fade").style.opacity = 0; }); requestAnimationFrame(frame); }
})();
