// The player's choices from the Options menu, remembered on this device.
// Anything that cares about one reads SETTINGS.name; menu.js changes them with SETTINGS.set().
(() => {
  "use strict";
  const DEFAULTS = {
    volume: 0.8,      // everything; the map's own sound keeps it under the same name
    voices: 1,        // speaking voices, on top of volume
    speed: "normal",  // how fast words appear
    size: "normal",   // how big words are
    auto: false,      // lines move on by themselves
    shake: true,      // screen shake
    sway: true,       // the view leans towards the mouse
    fov: 75, look: 12, bob: true, marks: true, shoes: "IRIS",  // walking around
  };
  const saved = {}, heard = [];
  for (const [k, plain] of Object.entries(DEFAULTS)) {
    saved[k] = plain;
    try {
      const v = JSON.parse(localStorage.getItem(k === "volume" ? k : "option-" + k));
      if (typeof v === typeof plain) saved[k] = v;
    } catch { /* unreadable: use the plain setting */ }
  }
  const api = {
    set(k, v) {
      saved[k] = v;
      try { localStorage.setItem(k === "volume" ? k : "option-" + k, JSON.stringify(v)); } catch { /* not remembered, still works */ }
      heard.forEach((fn) => fn(k, v));
    },
    onChange: (fn) => heard.push(fn),
    // 1 at the default volume, so the sounds keep the loudness they were tuned at.
    get loudness() { return saved.volume / DEFAULTS.volume; },
    get pace() { return { slow: 1.6, normal: 1, fast: 0.55, instant: 0 }[saved.speed] ?? 1; },
    get scale() { return { small: 0.85, normal: 1, large: 1.3 }[saved.size] ?? 1; },
  };
  for (const k in DEFAULTS) Object.defineProperty(api, k, { get: () => saved[k] });
  window.SETTINGS = api;
})();
