// The town hall, seen through Iris's eyes: camera moves and sunrise light.
// render.js and data/ are copied unchanged from the environment design.
(() => {
  "use strict";
  const calm = matchMedia("(prefers-reduced-motion: reduce)");
  const canvas = document.getElementById("c");
  const N = Math.PI / 2; // facing the statue

  // The environment's town hall look, warmed up for sunrise.
  const LIGHT = {
    expo: 0.3, leafy: 1.45, haze: [0.52, 0.41, 0.34], hazeK: 0.0045, bright: 1.15,
    sky: 1, shaft: 0.55, mirror: 0, flip: true, wb: [1.07, 0.98, 0.87],
  };

  // Each move is a list of [where, milliseconds]. x, y, z in metres; angles in radians.
  // expo is brightness: eyes adjust between the dim ceiling and the sunlit door wall.
  const lying = { x: 0, y: -2.2, z: 0.28, yaw: N, pitch: 1.5, roll: 0.06, fov: 88, expo: 0.62 };
  const sitting = { x: 0, y: -2.4, z: 0.85, yaw: N, pitch: 0.36, roll: 0, fov: 76, expo: 0.3 };
  const standing = { x: 0, y: -2.6, z: 1.62, yaw: N, pitch: 0.06, roll: 0, fov: 74, expo: 0.3 };
  const MOVES = {
    wake: [[lying, 0]],
    stir: [[{ ...lying, z: 0.34, pitch: 1.2, roll: -0.03 }, 1600]],
    lookForHim: [[{ ...lying, z: 0.5, pitch: 0.72, roll: 0.02 }, 2200]],
    handTaken: [[{ ...sitting, yaw: N - 0.4, pitch: -0.32, roll: -0.05 }, 900]],
    lookUpAtHim: [[sitting, 1100]],
    pulledUp: [
      [{ ...standing, z: 1.45, y: -2.2, pitch: -0.18, roll: 0.09 }, 520],
      [{ ...standing, z: 1.7, pitch: 0.12, roll: -0.03 }, 480],
      [standing, 700],
    ],
    lookHimOver: [[{ ...standing, pitch: -0.5 }, 1100], [{ ...standing, pitch: -0.45 }, 350], [standing, 1300]],
    lookAtHisHand: [[{ ...standing, y: -2.3, yaw: N - 0.1, pitch: -0.1, fov: 60 }, 900]],
    lookAtHim: [[standing, 1200]],
    lookAtWindows: [[{ ...standing, yaw: N + 0.5, pitch: 0.5, expo: 0.2 }, 1500], [{ ...standing, yaw: N - 0.35, pitch: 0.42, expo: 0.2 }, 2200]],
    turnToDoor: [[{ ...standing, yaw: N + Math.PI, pitch: 0.04, expo: -0.2 }, 2600]],
    follow: [[{ ...standing, y: -14, yaw: N + Math.PI, pitch: 0.04, expo: -0.2 }, 8000]],
  };

  let at = { ...lying }, from = at, steps = [], stepAt = 0, walking = false, shakeAt = -1e9;
  let mouse = [0, 0], look = [0, 0], loaded = null, ok = false;

  const smooth = (k) => k * k * (3 - 2 * k);

  function load() {
    return (loaded ||= (globalThis.RENDER ?? (typeof RENDER !== "undefined" ? RENDER : null))
      ? RENDER.load("hall").then(() => { ok = true; })
          .catch((e) => console.warn("Town hall did not load: " + e.message))
      : Promise.resolve());
  }

  function go(name) {
    from = { ...at };
    steps = MOVES[name].map((s) => [...s]);
    stepAt = performance.now();
    walking = name === "follow";
    // He leaves first; she follows close behind, at her own pace.
    if (name === "turnToDoor") STEPS.walk("AERO", { count: 4, far: [2, 5], side: [0.5, 0] });
    if (walking) {
      STEPS.walk("AERO", { count: 13, far: [5, 13], side: [0, 0.05] });
      STEPS.walk("IRIS", { count: 12, far: [1.2, 1.2], delay: 0.35 });
    }
  }

  // Skipping: stand where these camera moves, played one after another, would have ended.
  function place(names) {
    at = { ...lying };
    for (const name of names) for (const [to] of MOVES[name]) Object.assign(at, to);
    from = { ...at }; steps = []; walking = false; shakeAt = -1e9;
  }

  function move(now) {
    while (steps.length) {
      const [to, ms] = steps[0];
      const k = ms ? Math.min(1, (now - stepAt) / ms) : 1;
      for (const p in to) at[p] = from[p] + (to[p] - from[p]) * smooth(k);
      if (k < 1) return;
      from = { ...at };
      stepAt += ms;
      steps.shift();
    }
    walking = false;
  }

  function matrix(now) {
    const s = now / 1000, still = calm.matches ? 0 : 1;
    look = look.map((v, i) => v + ((SETTINGS.sway ? mouse[i] : 0) - v) * 0.05);
    const bob = walking ? Math.abs(Math.sin(s * Math.PI / 0.62)) * 0.035 : Math.sin(s * 1.3) * 0.006;
    const cam = [at.x, at.y, at.z + bob * still];
    // Screen shake: a short rattle that dies away in just over half a second.
    const wobble = (rate) => (now - shakeAt < 650 ? Math.pow(1 - (now - shakeAt) / 650, 2) * 0.022 * still * Math.sin((now - shakeAt) * rate) : 0);
    const yaw = at.yaw - look[0] * 0.13 * still + wobble(0.083);
    const pitch = at.pitch - look[1] * 0.07 * still + Math.sin(s * 0.9) * 0.004 * still + wobble(0.107);
    const roll = at.roll + wobble(0.071);
    const [w, h] = RENDER.size;
    let fx = 1 / Math.tan((at.fov * Math.PI) / 360), fy = (fx * w) / h;
    const tall = 1 / Math.tan((78 * Math.PI) / 360); // keeps phones held upright from going fish-eyed
    if (fy < tall) { fy = tall; fx = (fy * h) / w; }

    const cp = Math.cos(pitch), sp = Math.sin(pitch), cy = Math.cos(yaw), sy = Math.sin(yaw);
    const F = [cy * cp, sy * cp, sp], R0 = [sy, -cy, 0], U0 = [-cy * sp, -sy * sp, cp];
    const cr = Math.cos(roll), sr = Math.sin(roll);
    const R = R0.map((v, i) => v * cr + U0[i] * sr), U = U0.map((v, i) => v * cr - R0[i] * sr);
    const dot = (a) => a[0] * cam[0] + a[1] * cam[1] + a[2] * cam[2];
    const near = 0.06, far = 1800, A = (far + near) / (near - far), B = (2 * far * near) / (near - far);
    const m = [];
    for (let i = 0; i < 3; i++) m.push(R[i] * fx, U[i] * fy, -F[i] * A, F[i]);
    m.push(-dot(R) * fx, -dot(U) * fy, dot(F) * A + B, -dot(F));
    return { m, cam };
  }

  function draw(now) {
    if (!ok) return;
    move(now);
    RENDER.resize(innerWidth, innerHeight, devicePixelRatio || 1);
    LIGHT.expo = at.expo;
    const { m, cam } = matrix(now);
    RENDER.frame("hall", m, cam, LIGHT, { splash: null, time: calm.matches ? 0 : now / 1000, marks: [] });
  }

  addEventListener("pointermove", (e) => {
    if (e.pointerType === "mouse") mouse = [(e.clientX / innerWidth) * 2 - 1, (e.clientY / innerHeight) * 2 - 1];
  });

  window.HALL = {
    load, go, place, draw, shake: () => { if (SETTINGS.shake) shakeAt = performance.now(); }, hush: STEPS.hush,
    approach: () => STEPS.walk("AERO", { count: 8, far: [17, 2], side: [-0.7, 0.25] }),
    later: (ms) => { stepAt += ms; shakeAt += ms; },  // after a pause, carry on from the same spot
    show: (on) => { canvas.hidden = !on; },
    get ok() { return ok; },
    get at() { return at; },
  };
})();
