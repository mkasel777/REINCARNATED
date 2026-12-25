// The town hall, seen through Iris's eyes: camera moves, sunrise light, footsteps.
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
    turnToDoor: [[{ ...standing, yaw: N + Math.PI, pitch: 0.04, expo: -0.2 }, 2600]],
    follow: [[{ ...standing, y: -14, yaw: N + Math.PI, pitch: 0.04, expo: -0.2 }, 8000]],
  };

  let at = { ...lying }, from = at, steps = [], stepAt = 0, walking = false;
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
    if (walking) footsteps(11, 0.68, 0.5, 0.05, 0.3, 0.1);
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
    look = look.map((v, i) => v + (mouse[i] - v) * 0.05);
    const bob = walking ? Math.abs(Math.sin(s * Math.PI / 0.68)) * 0.035 : Math.sin(s * 1.3) * 0.006;
    const cam = [at.x, at.y, at.z + bob * still];
    const yaw = at.yaw - look[0] * 0.13 * still;
    const pitch = at.pitch - look[1] * 0.07 * still + Math.sin(s * 0.9) * 0.004 * still;
    const [w, h] = RENDER.size;
    let fx = 1 / Math.tan((at.fov * Math.PI) / 360), fy = (fx * w) / h;
    const tall = 1 / Math.tan((78 * Math.PI) / 360); // keeps phones held upright from going fish-eyed
    if (fy < tall) { fy = tall; fx = (fy * h) / w; }

    const cp = Math.cos(pitch), sp = Math.sin(pitch), cy = Math.cos(yaw), sy = Math.sin(yaw);
    const F = [cy * cp, sy * cp, sp], R0 = [sy, -cy, 0], U0 = [-cy * sp, -sy * sp, cp];
    const cr = Math.cos(at.roll), sr = Math.sin(at.roll);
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

  // ---------- footsteps, made in code: heel and sole on marble, with a big-room echo ----------
  let audio, room;
  function sound() {
    if (audio) return audio;
    audio = new AudioContext();
    const n = audio.sampleRate * 2.4, echo = audio.createBuffer(2, n, audio.sampleRate);
    for (let c = 0; c < 2; c++) {
      const d = echo.getChannelData(c);
      for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / n, 3.2);
    }
    room = audio.createConvolver();
    room.buffer = echo;
    const wet = audio.createGain();
    wet.gain.value = 0.35;
    room.connect(wet).connect(audio.destination);
    return audio;
  }

  function tap(when, volume, pan, pitch) {
    const a = audio, len = 0.09, b = a.createBuffer(1, a.sampleRate * len, a.sampleRate), d = b.getChannelData(0);
    for (let i = 0; i < d.length; i++) d[i] = (Math.random() * 2 - 1) * Math.exp(-i / (d.length * 0.16));
    const src = a.createBufferSource(), tone = a.createBiquadFilter(), gain = a.createGain(), side = a.createStereoPanner();
    src.buffer = b;
    tone.type = "bandpass"; tone.frequency.value = pitch; tone.Q.value = 1.1;
    gain.gain.value = volume; side.pan.value = pan;
    src.connect(tone).connect(gain).connect(side);
    side.connect(a.destination); side.connect(room);
    src.start(when);
  }

  // count, seconds apart, then volume and left-right position from start to finish
  function footsteps(count, gap, v0, v1, p0, p1) {
    if (typeof AudioContext === "undefined") return;
    sound();
    if (audio.state === "suspended") audio.resume().catch(() => {});
    for (let i = 0; i < count; i++) {
      const k = i / Math.max(1, count - 1), t = audio.currentTime + 0.05 + i * gap;
      const v = v0 + (v1 - v0) * k, p = p0 + (p1 - p0) * k;
      tap(t, v, p, 420 + (i % 2) * 60);
      tap(t + 0.085, v * 0.55, p, 1150 + (i % 2) * 120);
    }
  }
  const hush = () => { audio?.close(); audio = null; };

  addEventListener("pointermove", (e) => {
    if (e.pointerType === "mouse") mouse = [(e.clientX / innerWidth) * 2 - 1, (e.clientY / innerHeight) * 2 - 1];
  });

  window.HALL = {
    load, go, draw, hush,
    approach: () => footsteps(8, 0.62, 0.06, 0.6, -0.7, 0.25),
    show: (on) => { canvas.hidden = !on; },
    get ok() { return ok; },
    get at() { return at; },
  };
})();
