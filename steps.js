// Footsteps, made in code. Every character has their own shoes and their own walk.
// A step is a heel landing, a roll, then the ball of the foot, plus whatever rubs or rattles.
(() => {
  "use strict";

  // Everyone shares one natural step: weight, sole pressing flat, a quiet roll. People differ
  // only a little, the way they do in life: heavier or lighter, softer or firmer, faster or slower.
  // weight: 1 is average.  soft: 0 leather, 1 bare skin or rubber.  drag: how much the sole brushes.
  // gap: seconds between steps.  loose: unevenness.  lean: how much quieter the second foot is.
  function person(shoe, walk, { weight = 1, soft = 0.3, drag = 0.3, gap = 0.62, loose = 0.2, lean = 0.05, roll = 135, echoOnly = false }) {
    const low = 1 / Math.pow(weight, 0.35), firm = 1 - soft * 0.6, slow = 1 + soft * 0.7;
    return {
      shoe, walk, gap, loose, lean, roll, echoOnly, level: 0.5 * Math.pow(weight, 0.5),
      heel: {
        ring: [], thud: [84 * low, 44, 0.55 * weight], tick: 0, bright: 1200,
        press: [[210 * low, 0.6, 0.95, 6 * slow, 34], [640 * low, 0.5, 0.6 * firm, 5 * slow, 24], [1350, 0.5, 0.24 * firm, 5 * slow, 17]],
      },
      toe: {
        ring: [], thud: [108 * low, 32, 0.16 * weight], tick: 0, bright: 1200,
        press: [[260 * low, 0.6, 0.5, 14 * slow, 44], [820 * low, 0.5, 0.32 * firm, 13 * slow, 36], [1700, 0.5, 0.12 * firm, 12 * slow, 28]],
      },
      rub: [1300, 0.03 + drag * 0.08, 150 + drag * 80],
    };
  }

  const WALKS = {
    IRIS: person("Flat leather Mary Janes", "Even, poised, grounded.", { weight: 0.92, soft: 0.22, drag: 0.1, gap: 0.62, loose: 0.1, lean: 0.03, roll: 128 }),
    AERO: person("1700s leather shoes", "Slow and certain.", { weight: 1.15, soft: 0.25, drag: 0.35, gap: 0.64, loose: 0.2, lean: 0.07, roll: 148 }),
    ESME: person("1950s pumps under a gown", "Light and careful.", { weight: 0.84, soft: 0.1, drag: 0.15, gap: 0.64, loose: 0.1, lean: 0.02, roll: 112 }),
    AUGUST: person("Rubber sneakers", "Easy and soft.", { weight: 0.95, soft: 0.7, drag: 0.3, gap: 0.57, loose: 0.28, lean: 0.05, roll: 122 }),
    MARCELLA: person("Army boots", "Steady and heavy.", { weight: 1.25, soft: 0.3, drag: 0.3, gap: 0.59, loose: 0.08, lean: 0.03, roll: 132 }),
    THOMAS: person("Worn canvas slip-ons", "Quiet, a little hesitant.", { weight: 0.8, soft: 0.75, drag: 0.45, gap: 0.68, loose: 0.36, lean: 0.12, roll: 152 }),
    LOVE: person("Barefoot", "Light, bare skin.", { weight: 0.76, soft: 1, drag: 0.2, gap: 0.55, loose: 0.24, lean: 0.04, roll: 108 }),
    THEODORE: person("Office loafers", "Tired, slightly dragging.", { weight: 1.16, soft: 0.35, drag: 0.8, gap: 0.68, loose: 0.26, lean: 0.1, roll: 140 }),
    JACK: person("Platform boots", "Slouching.", { weight: 1.08, soft: 0.45, drag: 0.65, gap: 0.65, loose: 0.3, lean: 0.09, roll: 144 }),
    DOT: person("Soft orthopaedic shoes", "Short, quick steps.", { weight: 0.74, soft: 0.8, drag: 0.6, gap: 0.47, loose: 0.24, lean: 0.12, roll: 96 }),
    GOD: person("None", "Only the echo of a step.", { weight: 1, soft: 0.6, drag: 0, gap: 0.8, loose: 0, lean: 0, echoOnly: true }),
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

  function render(who, foot = 0, sr = 48000, rnd = Math.random) {
    const p = WALKS[who], out = new Float32Array(Math.ceil(sr * (p.echoOnly ? 1.4 : 0.72)));
    const vary = (k) => 1 + (rnd() * 2 - 1) * k;           // no two steps are the same
    const force = vary(0.05 + p.loose * 0.35) * (foot ? 1 - p.lean : 1);
    const add = (at, ms, fn) => {
      const a = Math.max(0, Math.round((at / 1000) * sr)), n = Math.min(out.length - a, Math.ceil((ms / 1000) * sr));
      for (let i = 0; i < n; i++) out[a + i] += fn(i / sr, i / n);
    };

    const land = (c, at, power) => {
      const tilt = vary(0.035);
      for (const [f, ms, loud] of c.ring) {
        const fr = f * tilt * vary(0.012), l = loud * power * vary(0.18), d = ms / 1000, ph = rnd() * 6.28;
        add(at, ms * 7, (t) => l * 0.95 * Math.sin(6.2832 * fr * t + ph) * Math.exp(-t / d) * Math.min(1, t / 0.0006));
      }
      const [tf, tms, tl] = c.thud, d = tms / 1000, f0 = tf * vary(0.05);
      // Weight arrives slightly after contact and sags in pitch, so it feels like a body, not a drum.
      add(at + 2, tms * 6, (t) => tl * power * 0.36 * Math.sin(6.2832 * f0 * (t + 0.35 * d * (1 - Math.exp(-t / (d * 0.5))))) * Math.exp(-t / d) * Math.min(1, t / 0.004));
      // Leather and weight: noise that swells and fades, with no ringing and no hard edge.
      for (const [f, q, loud, up, down] of c.press || []) {
        const band = filter("band", f * tilt * vary(0.06), q, sr), dull = filter("low", Math.min(f * 2.4, 4200), 0.6, sr), l = loud * power * vary(0.15);
        const fade = (down / 1000) * vary(0.12), rise = up / 1000;
        add(at, up + down * 6, (t) => l * 1.7 * dull(band(rnd() * 2 - 1)) * (t < rise ? Math.sin((Math.PI / 2) * (t / rise)) ** 2 : Math.exp(-(t - rise) / fade)));
      }
      const hp = filter("high", c.bright * 0.6, 0.7, sr), lp = filter("low", c.bright * 2.6, 0.7, sr);
      add(at, 24, (t) => c.tick * power * lp(hp(rnd() * 2 - 1)) * Math.exp(-t / 0.0026) * 3.2);
      // Sole pressing flat: a short soft breath of noise that glues the parts together.
      const bp = filter("band", c.bright * 0.55, 0.6, sr);
      add(at + 1, 60, (t) => (c.tick * 1.1 + 0.08) * power * bp(rnd() * 2 - 1) * Math.exp(-t / 0.012));
    };

    const roll = p.roll * vary(0.04 + p.loose * 0.25);
    land(p.heel, 0, force);
    land(p.toe, roll, force * vary(0.12));

    // Grit under the sole: noise broken into tiny grains.
    const [rf, rl, rms] = p.rub;
    if (rl) {
      const a = filter("band", rf * vary(0.08), 0.8, sr);
      let grain = 0;
      add(roll * 0.35, rms * vary(0.2), (t, k) => {
        if (rnd() < 900 / sr) grain = 0.35 + rnd() * 0.65;
        grain *= 0.9992;
        return rl * force * 2.2 * a(rnd() * 2 - 1) * grain * Math.sin(Math.PI * Math.pow(k, 0.7));
      });
    }
    if (p.cloth) {
      const a = filter("band", p.cloth.freq * vary(0.1), 0.5, sr), wob = rnd() * 6;
      add(p.cloth.at, p.cloth.ms * vary(0.15), (t, k) => p.cloth.loud * a(rnd() * 2 - 1) * Math.sin(Math.PI * k) ** 1.6 * (0.7 + 0.3 * Math.sin(t * 70 + wob)));
    }
    if (p.rattle) {
      const { freq: [lo, hi], count, ms, loud, after } = p.rattle;
      for (let i = 0; i < count; i++) {
        const f = lo + (hi - lo) * rnd(), l = loud * force * (0.4 + rnd() * 0.6);
        add(after + rnd() * (6 + count * 14), ms * 6, (t) => l * Math.sin(6.2832 * f * t) * Math.exp(-t / (ms / 1000)) * Math.min(1, t / 0.0004));
      }
    }
    if (p.squeak && rnd() < p.squeak.chance) {
      const f = p.squeak.freq * vary(0.12);
      let ph = 0;
      add(roll * 0.8, 75, (t, k) => {
        ph += (6.2832 * f * (1 + 0.22 * k + 0.02 * Math.sin(t * 900))) / sr;
        return p.squeak.loud * (Math.sin(ph) + 0.4 * Math.sin(ph * 2)) * Math.sin(Math.PI * k) ** 2;
      });
    }
    const n = out.length, tail = Math.round(sr * 0.03);
    for (let i = 0; i < tail; i++) out[n - 1 - i] *= i / tail;
    for (let i = 0; i < n; i++) out[i] = Math.tanh(out[i] * p.level * 1.1);
    return out;
  }

  // ---------- the hall: stone walls 20 metres away under a glass dome ----------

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

  let audio, dry, wet;
  function wake() {
    if (typeof AudioContext === "undefined") return null;
    if (!audio) {
      audio = new AudioContext();
      const sides = hall(audio.sampleRate), echo = audio.createBuffer(2, sides[0].length, audio.sampleRate);
      sides.forEach((d, i) => echo.copyToChannel(d, i));
      const room = audio.createConvolver(), unbox = audio.createBiquadFilter(), limit = audio.createDynamicsCompressor();
      room.buffer = echo;
      unbox.type = "peaking"; unbox.frequency.value = 430; unbox.Q.value = 0.9; unbox.gain.value = -5; // the "cardboard" range
      limit.threshold.value = -6; limit.ratio.value = 8; limit.attack.value = 0.002; limit.release.value = 0.12;
      dry = audio.createGain(); wet = audio.createGain();
      dry.gain.value = wet.gain.value = 1.15; // overall footstep volume
      dry.connect(unbox); wet.connect(room).connect(unbox);
      unbox.connect(limit).connect(audio.destination);
    }
    if (audio.state === "suspended") audio.resume().catch(() => {});
    return audio;
  }

  // Someone walks. far: metres away, side: -1 left to 1 right; each as [start, end].
  function walk(who, { count = 8, far = [2, 2], side = [0, 0], gap = WALKS[who].gap, delay = 0 } = {}) {
    const a = wake();
    if (!a) return;
    const p = WALKS[who];
    let t = a.currentTime + 0.06 + delay;
    for (let i = 0; i < count; i++) {
      const k = count > 1 ? i / (count - 1) : 1, d = far[0] + (far[1] - far[0]) * k, s = side[0] + (side[1] - side[0]) * k;
      const x = render(who, i % 2, a.sampleRate), buf = a.createBuffer(1, x.length, a.sampleRate);
      buf.copyToChannel(x, 0);
      const src = a.createBufferSource(), air = a.createBiquadFilter(), near = a.createGain(), room = a.createGain(), pan = a.createStereoPanner();
      src.buffer = buf;
      air.type = "lowpass"; air.frequency.value = 17000 / (1 + d / 9); air.Q.value = 0.5;
      near.gain.value = p.echoOnly ? 0 : 1 / (0.55 + d * 0.45);        // far away: less foot...
      room.gain.value = (p.echoOnly ? 1.4 : 0.62) / Math.pow(1 + d, 0.42); // ...but still plenty of hall
      pan.pan.value = Math.max(-1, Math.min(1, s + (i % 2 ? 0.05 : -0.05)));
      src.connect(air).connect(pan);
      pan.connect(near).connect(dry);
      pan.connect(room).connect(wet);
      src.start(t);
      t += gap * (1 + (Math.random() * 2 - 1) * p.loose * 0.14) * (i % 2 ? 1 - p.lean * 0.3 : 1 + p.lean * 0.3);
    }
  }
  const hush = () => { audio?.close(); audio = null; };

  const api = { WALKS, render, hall, walk, hush };
  if (typeof window !== "undefined") window.STEPS = api;
  if (typeof module !== "undefined") module.exports = api;
})();
