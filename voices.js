// Speaking voices: tiny chopped-up syllables, crunched down like an old game console,
// played while a character's words type out. Everything is made here; there are no sound files.
//
// pitch:   Hz of the voice.  letter: ms per typed letter.  every: letters per syllable.
// ms:      length of a syllable.  vowels: mouth shapes, as pairs of resonances in Hz.
// tune:    pitch steps (in semitones) the syllables wander through.
// crunch:  sample rate it is crushed to; lower is more pixelated.  soft: 0 buzzy, 1 smooth.
(() => {
  "use strict";
  const VOICES = {
    IRIS: { pitch: 268, letter: 27, every: 2, ms: 52, tune: [0, 2, -1, 3, 1, -2], soft: 0.3, crunch: 11025, bits: 6, loud: 0.2,
      vowels: [[680, 1600], [540, 1950], [640, 1300], [500, 1750]] },
    AERO: { pitch: 112, letter: 48, every: 2, ms: 88, tune: [0, -1, 1, -2, 0, -3], soft: 0.8, crunch: 8000, bits: 5, loud: 0.26,
      vowels: [[400, 820], [330, 700], [450, 920], [300, 980]] },
  };

  // One syllable, sample by sample.
  function render(who, n, sr) {
    const v = VOICES[who], f0 = v.pitch * Math.pow(2, v.tune[n % v.tune.length] / 12);
    const [f1, f2] = v.vowels[n % v.vowels.length], len = Math.round((sr * v.ms) / 1000);
    const out = new Float32Array(len), hold = sr / v.crunch, steps = Math.pow(2, v.bits - 1);
    // Harmonics of the voice, louder near the two mouth resonances.
    const parts = [];
    for (let h = 1; h * f0 < Math.min(3600, v.crunch * 0.45); h++) {
      const f = h * f0, near = (c, w) => 1 / (1 + Math.pow((f - c) / w, 2));
      parts.push([h, (0.16 / h + near(f1, 150) + 0.45 * near(f2, 220)) * Math.pow(h, -0.5 * v.soft)]);
    }
    const total = Math.sqrt(parts.reduce((s, [, a]) => s + a * a, 0)) * 1.9;
    for (let i = 0; i < len; i++) {
      const t = (Math.floor(i / hold) * hold) / sr, k = i / len;
      const glide = t * (1 + 0.03 * (0.5 - k)), env = Math.min(1, k / 0.1) * Math.pow(Math.min(1, (1 - k) / 0.45), 1.3);
      let s = 0;
      for (const [h, a] of parts) s += a * Math.sin(2 * Math.PI * f0 * h * glide + h * h * 0.35);
      out[i] = (Math.round(Math.tanh((s / total) * 1.2) * env * steps) / steps) * v.loud;
    }
    return out;
  }

  let audio = null, last = null;
  const kept = {};
  const wake = () => {
    const Audio = window.AudioContext || window.webkitAudioContext;
    if (!Audio) return;
    audio ||= new Audio();
    if (audio.state === "suspended") audio.resume().catch(() => {});
  };
  // Browsers allow sound only after a click or key press.
  globalThis.addEventListener?.("pointerdown", wake, true);
  globalThis.addEventListener?.("keydown", wake, true);

  const syllable = (who, n) => {
    const v = VOICES[who], id = who + (n % (v.tune.length * v.vowels.length));
    if (!kept[id]) {
      const wave = render(who, n, audio.sampleRate);
      kept[id] = audio.createBuffer(1, wave.length, audio.sampleRate);
      kept[id].copyToChannel(wave, 0);
    }
    return kept[id];
  };

  // Speak a whole line. times: ms from now for each syllable. They are booked on the sound
  // clock up front, so the rhythm stays even when the picture stutters.
  function speak(who, times, how) {
    hush();
    if (!VOICES[who] || !times.length || audio?.state !== "running") return;
    const gain = audio.createGain(), now = audio.currentTime + 0.01;
    gain.gain.value = { thinking: 0.5, hushed: 0.4, "off screen": 0.7 }[how] ?? 1;
    gain.gain.value *= api.volume;
    gain.connect(audio.destination);
    const parts = times.map((ms, n) => {
      const src = audio.createBufferSource();
      src.buffer = syllable(who, n);
      src.connect(gain);
      src.start(now + Math.max(0, ms) / 1000);
      return src;
    });
    last = { gain, parts };
  }

  function hush() {
    if (!last) return;
    const { gain, parts } = last, now = audio.currentTime;
    last = null;
    gain.gain.setTargetAtTime(0, now, 0.003); // quick fade, so no click
    for (const src of parts) src.stop(now + 0.02);
  }

  const api = { VOICES, render, speak, hush, volume: 1 };
  if (typeof module !== "undefined") module.exports = api; else window.VOICE = api;
})();
