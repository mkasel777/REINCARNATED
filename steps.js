// Footsteps, made in code. Every character has their own shoes, pitch and walk.
(() => {
  "use strict";

  // A step is two short, separate hits: the heel, near silence, then the softer ball of the foot.
  // tone: pitch of the step; 1 is the middle (Iris), higher is lighter, lower is darker.
  // hard: 0 bare skin, 1 hard leather heel.  weight: how much body lands with it.
  // roll: ms from heel to toe.  toe: how loud the second hit is.  scuff: sole brushing the floor.
  // gap: seconds between steps.  loose: unevenness.  lean: how much quieter the second foot is.
  const person = (shoe, walk, how) => ({
    shoe, walk, tone: 1, hard: 0.6, weight: 1, roll: 115, toe: 0.42, scuff: 0, gap: 0.6, loose: 0.2, lean: 0.05, level: 1, ...how,
  });

  const WALKS = {
    IRIS: person("Flat leather Mary Janes", "Middle tone. Even, poised, grounded.", { tone: 1, hard: 0.66, weight: 0.95, roll: 112, gap: 0.6, loose: 0.08, lean: 0.03 }),
    AERO: person("1700s leather shoes", "Dark and low. Slow and certain.", { tone: 0.62, hard: 0.55, weight: 1.3, roll: 135, toe: 0.46, gap: 0.68, loose: 0.16, lean: 0.06 }),
    ESME: person("1950s pumps under a gown", "Lightest. Small, neat, careful.", { tone: 1.55, hard: 0.8, weight: 0.6, roll: 82, toe: 0.32, gap: 0.55, loose: 0.08, lean: 0.02, level: 0.85 }),
    JUNE: person("Pointed ankle boots, low heel", "Light. Easy, a little uneven.", { tone: 1.34, hard: 0.7, weight: 0.72, roll: 98, toe: 0.4, gap: 0.56, loose: 0.26, lean: 0.06, level: 0.9 }),
    MARCELLA: person("Army boots", "Darkest. Steady and heavy.", { tone: 0.54, hard: 0.62, weight: 1.45, roll: 118, toe: 0.55, gap: 0.58, loose: 0.06, lean: 0.03 }),
    THOMAS: person("Worn canvas slip-ons", "Soft and muffled, a little hesitant.", { tone: 0.88, hard: 0.22, weight: 0.8, roll: 130, toe: 0.55, scuff: 0.12, gap: 0.68, loose: 0.34, lean: 0.12, level: 0.9 }),
    LOVE: person("Barefoot", "Soft pats, bare skin.", { tone: 1.12, hard: 0.05, weight: 0.7, roll: 74, toe: 0.7, gap: 0.54, loose: 0.22, lean: 0.04, level: 0.9 }),
    THEODORE: person("Office loafers", "Light tap, tired. Slight drag.", { tone: 1.2, hard: 0.6, weight: 0.85, roll: 124, toe: 0.48, scuff: 0.2, gap: 0.64, loose: 0.24, lean: 0.1, level: 0.9 }),
    JACK: person("Platform boots", "Low, hollow and slouching.", { tone: 0.76, hard: 0.42, weight: 1.15, roll: 142, toe: 0.5, scuff: 0.15, gap: 0.65, loose: 0.28, lean: 0.08 }),
    DOT: person("Soft orthopaedic shoes", "Short, quick, quiet steps.", { tone: 1.08, hard: 0.26, weight: 0.62, roll: 70, toe: 0.55, scuff: 0.12, gap: 0.46, loose: 0.22, lean: 0.12, level: 0.8 }),
    GOD: { shoe: "Does not walk", walk: "A high, straight, holy tone that swells in and out.", hum: 587.3, swell: 1.5, gap: 1.55, loose: 0, lean: 0 },
  };

  // ---------- one step, sample by sample ----------

  function filter(type, f, q, sr) {
    const w = (2 * Math.PI * Math.min(f, sr * 0.45)) / sr, c = Math.cos(w), al = Math.sin(w) / (2 * q), a0 = 1 + al;
    const b = type === "low" ? [(1 - c) / 2, 1 - c, (1 - c) / 2] : type === "high" ? [(1 + c) / 2, -1 - c, (1 + c) / 2] : [al, 0, -al];
    let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
    return (x) => {
      const y = (b[0] * x + b[1] * x1 + b[2] * x2 + 2 * c * y1 - (1 - al) * y2) / a0;
      x2 = x1; x1 = x; y2 = y1; y1 = y;
      return y;
    };
  }

  // How a shoe and stone floor answer a knock: [Hz, ms to die away, loudness], all very short
  // so they colour the hit without ringing.
  const BODY = [[165, 20, 0.9], [290, 16, 1], [470, 12, 0.85], [760, 9, 0.7], [1180, 6.5, 0.55], [1850, 4.5, 0.4], [2900, 3, 0.26]];

  function render(who, foot = 0, sr = 48000, rnd = Math.random) {
    const p = WALKS[who];
    if (p.hum) return hum(p, sr);
    const out = new Float32Array(Math.ceil(sr * 0.42));
    const vary = (k) => 1 + (rnd() * 2 - 1) * k;           // no two steps are the same
    const add = (at, ms, fn) => {
      const a = Math.max(0, Math.round((at / 1000) * sr)), n = Math.min(out.length - a, Math.ceil((ms / 1000) * sr));
      for (let i = 0; i < n; i++) out[a + i] += fn(i / sr, i / n);
    };

    const hit = (at, power, tone, hard) => {
      const rise = (1.2 + 3.2 * (1 - hard)) / 1000, soften = (t) => (t < rise ? Math.sin((Math.PI / 2) * (t / rise)) ** 2 : 1);
      for (const [f, ms, loud] of BODY) {
        // Softer shoes swallow the high part of the knock.
        const fr = f * tone * vary(0.05), dull = Math.pow(1 / (1 + fr / 900), (1 - hard) * 2.2);
        const l = loud * dull * power * vary(0.25), d = (ms / 1000) * vary(0.15), ph = rnd() * 6.28;
        add(at, ms * 8, (t) => l * 0.3 * Math.sin(6.2832 * fr * t + ph) * Math.exp(-t / d) * soften(t));
      }
      // Contact: a very short puff of noise, so it is a shoe and not a drum.
      const band = filter("band", (700 + 1500 * hard) * tone, 0.55, sr), lid = filter("low", (2200 + 3800 * hard) * Math.sqrt(tone), 0.6, sr);
      add(at, 70, (t) => power * 0.95 * lid(band(rnd() * 2 - 1)) * Math.exp(-t / (0.006 + 0.008 * (1 - hard))) * soften(t));
      // Body weight: one low bump, gone in a moment.
      const low = 92 * Math.pow(tone, 0.45) * vary(0.05);
      add(at, 130, (t) => power * p.weight * 0.34 * Math.sin(6.2832 * low * t * (1 - t)) * Math.exp(-t / 0.026) * Math.min(1, t / 0.004));
    };

    const force = vary(0.06 + p.loose * 0.35) * (foot ? 1 - p.lean : 1), roll = p.roll * vary(0.04 + p.loose * 0.25);
    const tone = p.tone * vary(0.03) * (foot ? 0.97 : 1);
    hit(0, force, tone, p.hard);
    hit(roll, force * p.toe * vary(0.15), tone * 1.12, p.hard * 0.55);
    if (p.scuff) {
      const brush = filter("band", 1900 * tone, 0.7, sr);
      add(roll + 25, 95 * vary(0.2), (t, k) => p.scuff * force * brush(rnd() * 2 - 1) * Math.sin(Math.PI * Math.sqrt(k)) ** 2);
    }

    const n = out.length, tail = Math.round(sr * 0.03);
    for (let i = 0; i < tail; i++) out[n - 1 - i] *= i / tail;
    for (let i = 0; i < n; i++) out[i] = Math.tanh(out[i] * p.level * 0.42);
    return out;
  }

  // God does not walk. One high, perfectly straight tone swells in and out, like an electric
  // car reversing: no wobble, no slide, the same note every time. hum: Hz. swell: seconds.
  function hum(p, sr) {
    const len = Math.round(sr * p.swell), out = new Float32Array(len);
    // Pure tones only. The near-twins shimmer slowly; the fifth and octaves make it holy.
    const tones = [[1, 1], [1.0012, 0.6], [0.5, 0.28], [1.5, 0.2], [2, 0.16], [2.0015, 0.1], [3, 0.04]];
    for (const [ratio, loud] of tones) {
      const w = (6.2832 * p.hum * ratio) / sr;
      for (let i = 0; i < len; i++) out[i] += loud * Math.cos(w * (i - len / 2)); // in step at the peak
    }
    let most = 0;
    for (let i = 0; i < len; i++) {
      out[i] *= Math.sin((Math.PI * i) / len) ** 2;  // crescendo in, then out
      most = Math.max(most, Math.abs(out[i]));
    }
    for (let i = 0; i < len; i++) out[i] *= 0.2 / most;
    return out;
  }

  // ---------- places ----------
  // Steps have no reverb of their own. A place can add some: pass room: "hall" to walk().
  // Nothing does yet; add more places to ROOMS as the environments are decided.

  // Stone walls 20 metres away under a glass dome.

  function hall(sr, rnd = Math.random) {
    const n = Math.round(sr * 3.2), sides = [new Float32Array(n), new Float32Array(n)];
    for (const d of sides) {
      // A few clear first bounces off floor, columns and walls...
      for (let i = 0; i < 14; i++) {
        // Each bounce is smeared over a few ms: rough stone scatters sound, it does not snap.
        const t = 0.012 + 0.11 * Math.pow(rnd(), 1.4), at = Math.round(t * sr), m = Math.round(sr * (0.003 + t * 0.05));
        const l = 0.5 * Math.exp(-t / 0.06) * Math.sqrt(6 / m);
        let soft = 0;
        for (let k = 0; k < m; k++) { soft += ((rnd() * 2 - 1) - soft) * 0.45; d[at + k] += soft * l * 1.8 * Math.sin((Math.PI * k) / m); }
      }
      // ...then a wash where the highs die first, as they do in real stone rooms.
      const cut = filter("high", 170, 0.7, sr);
      let low = 0;
      for (let i = 0; i < n; i++) {
        const t = i / sr, soft = Math.exp((-6.2832 * (700 + 8200 * Math.exp(-t / 0.42))) / sr);
        low = (rnd() * 2 - 1) * (1 - soft) + low * soft;
        const build = Math.min(1, Math.max(0, (t - 0.018) / 0.05));
        d[i] = cut(d[i] + low * 0.5 * build * Math.exp(-t / 0.46));
      }
      for (let i = 0, m = Math.round(sr * 0.2); i < m; i++) d[n - 1 - i] *= i / m;
    }
    return sides;
  }

  const ROOMS = { hall };

  let audio, dry, wet;
  function wake() {
    if (typeof AudioContext === "undefined") return null;
    if (!audio) {
      audio = new AudioContext();
      wet = {};
      const unbox = audio.createBiquadFilter(), limit = audio.createDynamicsCompressor();
      unbox.type = "peaking"; unbox.frequency.value = 430; unbox.Q.value = 0.9; unbox.gain.value = -5; // the "cardboard" range
      limit.threshold.value = -6; limit.ratio.value = 8; limit.attack.value = 0.002; limit.release.value = 0.12;
      dry = audio.createGain();
      dry.gain.value = 1.15 * api.volume; // overall footstep volume
      dry.connect(unbox).connect(limit).connect(audio.destination);
    }
    if (audio.state === "suspended") audio.resume().catch(() => {});
    return audio;
  }

  // The reverb of one place, made the first time it is asked for.
  function reverb(name) {
    if (!wet[name]) {
      const sides = ROOMS[name](audio.sampleRate), echo = audio.createBuffer(2, sides[0].length, audio.sampleRate);
      sides.forEach((d, i) => echo.copyToChannel(d, i));
      wet[name] = audio.createConvolver();
      wet[name].buffer = echo;
      wet[name].connect(dry);
    }
    return wet[name];
  }

  // Someone walks. far: metres away, side: -1 left to 1 right; each as [start, end].
  function walk(who, { count = 8, far = [2, 2], side = [0, 0], gap = WALKS[who].gap, delay = 0, room = null } = {}) {
    const a = wake();
    if (!a) return;
    const p = WALKS[who];
    if (p.hum) count = Math.max(1, Math.round(count / 3)); // one swell covers a few steps' distance
    let t = a.currentTime + 0.06 + delay;
    for (let i = 0; i < count; i++) {
      const k = count > 1 ? i / (count - 1) : 1, d = far[0] + (far[1] - far[0]) * k, s = side[0] + (side[1] - side[0]) * k;
      const x = render(who, i % 2, a.sampleRate), buf = a.createBuffer(1, x.length, a.sampleRate);
      buf.copyToChannel(x, 0);
      const src = a.createBufferSource(), air = a.createBiquadFilter(), near = a.createGain(), pan = a.createStereoPanner();
      src.buffer = buf;
      air.type = "lowpass"; air.frequency.value = 17000 / (1 + d / 9); air.Q.value = 0.5;
      near.gain.value = 1 / (0.7 + d * 0.16); // quieter further away, but still heard
      pan.pan.value = Math.max(-1, Math.min(1, s + (i % 2 ? 0.05 : -0.05)));
      src.connect(air).connect(pan);
      pan.connect(near).connect(dry);
      if (room) {
        const send = a.createGain();
        send.gain.value = 0.62 / Math.pow(1 + d, 0.42);
        pan.connect(send).connect(reverb(room));
      }
      src.start(t);
      t += gap * (1 + (Math.random() * 2 - 1) * p.loose * 0.14) * (i % 2 ? 1 - p.lean * 0.3 : 1 + p.lean * 0.3);
    }
  }
  const hush = () => { audio?.close(); audio = null; };

  const api = { WALKS, render, hall, walk, hush, volume: 1 };
  if (typeof window !== "undefined") window.STEPS = api;
  if (typeof module !== "undefined") module.exports = api;
})();
