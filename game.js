(() => {
  "use strict";

  const FONT = 'Georgia, "Times New Roman", serif';
  const WHITE = [244, 238, 224];
  const GOLD = [255, 214, 122];
  const LILAC = [214, 190, 255];
  const HUE = { IRIS: "#8d63d2", AERO: "#b9772b" };  // name plate colours
  const WORD_GAP = 95;      // ms between words appearing
  const FADE_IN = 700;
  const FADE_OUT = 650;
  const TALK_GAP = 42;      // in the text box words come faster
  const TALK_IN = 160;

  const canvas = document.getElementById("ink");
  const note = document.getElementById("note");
  if (!canvas || !note || !window.HALL || !window.SETTINGS) {
    // An old saved copy of the page met this newer script: fetch the page again, once.
    if (!sessionStorage.getItem("refetched")) { sessionStorage.setItem("refetched", "1"); location.reload(); }
    return;
  }
  sessionStorage.removeItem("refetched");
  const ctx = canvas.getContext("2d");
  const lineEl = document.getElementById("line");
  const choicesEl = document.getElementById("choices");
  const calm = matchMedia("(prefers-reduced-motion: reduce)");

  const GAME = (window.GAME = { state: {}, morality: 0, phase: "", text: "" });

  let W, H, PX;             // canvas size in chunky pixels; PX = CSS pixels per chunky pixel
  let box = null, boxA = 0, bandA = 0, plate = null;  // text box, its fade, narration shade, name
  let cover = 1, lids = 0, inHall = false, then = 0;  // black over the hall, eyelids (1 = open)
  let resume = null;        // after a skip into the town hall: the camera moves already made
  let syllables = [];       // when each bit of voice plays in this line
  let queue, beat, words, buttons, phase, phaseAt, readyAt, picked, focus;

  // ---------- drawing words ----------

  // Render one word small, then flatten its soft edges to a few steps so it reads as pixels.
  function sprite(text, size, rgb, spacing = 0, italic = false) {
    const cv = document.createElement("canvas");
    const g = cv.getContext("2d", { willReadFrequently: true });
    const style = () => {
      g.font = `${italic ? "italic " : ""}${size}px ${FONT}`;
      if ("letterSpacing" in g) g.letterSpacing = spacing + "px";
      g.textBaseline = "alphabetic";
    };
    style();
    const adv = g.measureText(text).width;
    const ends = [...text].map((_, i, all) => g.measureText(all.slice(0, i + 1).join("")).width);  // where each letter stops
    const pad = 4;
    cv.width = Math.ceil(adv) + pad * 2;
    cv.height = Math.ceil(size * 1.5) + pad * 2;
    style();
    g.fillStyle = "#fff";
    g.fillText(text, pad, Math.round(size * 1.08) + pad);
    const img = g.getImageData(0, 0, cv.width, cv.height);
    const d = img.data;
    for (let i = 0; i < d.length; i += 4) {
      const a = Math.min(1, (d[i + 3] / 255) * 1.25);
      d[i] = rgb[0]; d[i + 1] = rgb[1]; d[i + 2] = rgb[2];
      d[i + 3] = Math.round(a * 3) * 85;
    }
    g.putImageData(img, 0, 0);
    return { cv, adv, pad, ends };
  }

  function makeWord(text, size, rgb, spacing, italic) {
    return {
      ...sprite(text, size, rgb, spacing, italic), text, x: 0, y: 0, delay: 0,
      seed: Math.random() * 6.28, speed: 0.55 + Math.random() * 0.35,
      dx: (Math.random() - 0.5) * 10, dy: 5 + Math.random() * 8,
    };
  }

  const textSize = () =>
    Math.round(Math.max(24, Math.min(50, innerWidth * 0.036, innerHeight * 0.075)) * SETTINGS.scale / PX);

  function layout() {
    PX = innerWidth < 700 ? 1.5 : 2;
    W = canvas.width = Math.ceil(innerWidth / PX);
    H = canvas.height = Math.ceil(innerHeight / PX);
    words = [];
    syllables = [];
    buttons = [];
    if (!beat) return;
    if (beat.who || beat.text) return layoutTalk();

    if (beat.title) {
      let size = Math.min(W * 0.115, H * 0.26);
      const letters = [...beat.title];
      const measure = () => {
        ctx.font = `${size}px ${FONT}`;
        return letters.reduce((s, l) => s + ctx.measureText(l).width + size * 0.12, -size * 0.12);
      };
      while (measure() > W * 0.88) size *= 0.96;
      let x = (W - measure()) / 2;
      letters.forEach((l, i) => {
        const w = makeWord(l, size, GOLD);
        w.x = x; w.y = H / 2 - size * 0.75; w.delay = 300 + i * 130;
        x += w.adv + size * 0.12;
        words.push(w);
      });
      return;
    }
    if (!beat.say) return;

    const size = textSize();
    const space = size * 0.42;
    const lineH = Math.round(size * 1.6);
    const maxW = Math.min(W * 0.84, size * 21);
    const lines = [[]];
    let width = 0, t = 0;
    for (const text of beat.say.split(" ")) {
      const w = makeWord(text, size, WHITE);
      if (width && width + w.adv > maxW) { lines.push([]); width = 0; }
      w.delay = t;
      // Breathe where the sentence breathes.
      t += SETTINGS.pace * (WORD_GAP + (/\.\.\./.test(text) ? 650 : /[.?!]”?$/.test(text) ? 420 : /,”?$/.test(text) ? 180 : 0));
      lines.at(-1).push(w);
      width += w.adv + space;
      words.push(w);
    }

    const extra = beat.choice ? lineH * 2.4 : 0;
    let y = (H - lines.length * lineH - extra) / 2;
    for (const line of lines) {
      let x = (W - line.reduce((s, w) => s + w.adv + space, -space)) / 2;
      for (const w of line) { w.x = x; w.y = y; x += w.adv + space; }
      y += lineH;
    }

    if (beat.choice) {
      const n = beat.choice.options.length;
      const gap = Math.min(W / (n + 1), size * 9);
      const big = Math.round(size * 1.25);
      beat.choice.options.forEach((opt, i) => {
        const w = makeWord(opt.label, big, WHITE);
        w.lit = sprite(opt.label, big, GOLD).cv;
        w.x = W / 2 + (i - (n - 1) / 2) * gap - w.adv / 2;
        w.y = y + lineH * 0.9;
        buttons.push(w);
      });
      placeButtons();
    }
  }

  // Spoken lines sit in the text box; narration floats in the same place with no box.
  function layoutTalk() {
    const say = beat.line || beat.text;
    const think = beat.how === "thinking";
    const base = Math.round(Math.max(21, Math.min(30, innerWidth * 0.023, innerHeight * 0.05)) * SETTINGS.scale / PX);
    const size = beat.how === "hushed" ? Math.round(base * 0.62) : base;
    const lineH = Math.round(base * 1.45), space = size * 0.34, pad = Math.round(base * 1.1);
    const bw = Math.round(Math.min(W * 0.92, 900 / PX)), maxW = bw - pad * 2.4;

    const lines = [[]];
    let width = 0, t = 60, letters = 0;
    const pace = SETTINGS.pace;
    const voice = pace > 0 && window.VOICE?.VOICES[beat.who];
    const letter = voice && voice.letter * pace, every = voice && Math.ceil(voice.every / Math.min(1, pace));
    for (const text of say.split(" ")) {
      const w = makeWord(text, size, think ? LILAC : WHITE, 0, think);
      w.talk = true; w.dx = 0; w.dy = beat.who ? 0 : 4;
      if (width && width + w.adv > maxW) { lines.push([]); width = 0; }
      w.delay = t;
      if (voice) {
        // Typed out letter by letter, with a syllable every few letters.
        w.letter = letter;
        [...text].forEach((c, i) => {
          if (/[\p{L}\p{N}]/u.test(c) && letters++ % every === 0) syllables.push(t + i * letter);
        });
        t += (w.ends.length + 1) * letter;
      }
      const pause = /\.\.\./.test(text) ? 320 : /[.?!]”?$/.test(text) ? 200 : /,”?$/.test(text) ? 90 : 0;
      if (pause) letters = 0;
      t += pace * ((voice ? 0 : TALK_GAP) + pause);
      lines.at(-1).push(w);
      width += w.adv + space;
      words.push(w);
    }

    const bh = Math.max(2, lines.length) * lineH + pad * 1.7;
    const bx = Math.round((W - bw) / 2), by = Math.round(H - bh - Math.max(8, H * 0.045));
    if (beat.who) {
      box = { x: bx, y: by, w: bw, h: Math.round(bh), hue: HUE[beat.who] };
      plate = sprite(window.NAMES[beat.who], Math.round(base * 0.95), WHITE, 0.5);
    }
    let y = beat.who ? by + pad * 0.95 : by + (bh - lines.length * lineH) / 2;
    for (const line of lines) {
      let x = beat.who ? bx + pad * 1.2 : (W - line.reduce((s, w) => s + w.adv + space, -space)) / 2;
      for (const w of line) { w.x = x; w.y = y; x += w.adv + space; }
      y += lineH;
    }
  }

  // ---------- choices ----------

  function placeButtons() {
    choicesEl.replaceChildren();
    if (phase !== "choose") return;
    buttons.forEach((w, i) => {
      const b = document.createElement("button");
      b.textContent = w.text;
      const m = 14;
      b.style.left = w.x * PX - m + "px";
      b.style.top = w.y * PX - m + "px";
      b.style.width = w.adv * PX + m * 2 + "px";
      b.style.height = w.cv.height * PX + m * 2 + "px";
      b.onmouseenter = b.onfocus = () => (focus = i);
      b.onmouseleave = () => { if (focus === i) focus = [...choicesEl.children].indexOf(document.activeElement); };
      b.onblur = () => { if (focus === i) focus = -1; };
      b.onclick = (e) => { e.stopPropagation(); choose(i); };
      choicesEl.append(b);
    });
  }

  function choose(i) {
    if (phase !== "choose") return;
    const { id, options } = beat.choice;
    const opt = options[i];
    picked = i;
    GAME.state[id] = opt.value;
    GAME.morality += opt.morality;
    queue = [...opt.then, ...queue];
    setPhase("leave");
    choicesEl.replaceChildren();
  }

  // ---------- flow ----------

  function setPhase(p) {
    phase = GAME.phase = p;
    phaseAt = performance.now();
  }

  function next() {
    beat = queue.shift();
    const arriving = beat.act === "wake" || resume;
    if (arriving && !HALL.ready) {        // still loading: stay on black
      queue.unshift(beat);
      beat = { silence: 100 };
      note.textContent = "Loading the town hall...";
    } else if (arriving) {
      note.textContent = HALL.ok ? "" : "The 3D town hall could not load here. The story still plays.";
      note.className = HALL.ok ? "" : "top";
    }
    if (resume && HALL.ready) {
      inHall = true; cover = 0; lids = 1;
      HALL.show(true);
      HALL.place(resume);
      resume = null;
    }
    picked = focus = -1;
    GAME.text = beat.say || beat.title || beat.line || beat.text || "";
    lineEl.textContent = beat.who ? `${window.NAMES[beat.who]}: ${GAME.text}` : GAME.text;
    if (beat.act === "wake") { inHall = true; cover = 0; lids = 0; HALL.show(true); }
    if (beat.act === "footsteps") { HALL.approach(); lineEl.textContent = "Footsteps."; }
    if (beat.cam) HALL.go(beat.cam);
    if (beat.shake) HALL.shake();
    setPhase(beat.silence ? "silence" : beat.act ? "act" : "enter");
    layout();
    timeWords();
    if (syllables.length) {
      const late = performance.now() - phaseAt;
      window.VOICE?.speak(beat.who, syllables.map((ms) => ms - late), beat.how);
    }
  }

  // When the last word of this line has finished appearing.
  function timeWords() {
    const end = words.at(-1);
    readyAt = end ? end.delay + (end.letter ? end.letter * end.ends.length : end.talk ? TALK_IN : FADE_IN) : 0;
  }

  function start() {
    GAME.state = {};
    GAME.morality = 0;
    // Add #hall to the address to skip straight to the town hall.
    const hall = window.STORY.findIndex((b) => b.act === "wake");
    clear(location.hash === "#hall" ? window.STORY.slice(hall) : [...window.STORY], 1200);
  }

  GAME.restart = () => { GAME.state = {}; GAME.morality = 0; clear([...window.STORY], 600); };

  // Freeze the story while the player walks around the map, then carry on from the same spot.
  let pausedAt = 0;
  GAME.pause = (on) => {
    if (on === !!pausedAt) return;
    HALL.hush();
    window.VOICE?.hush();
    if (on) { pausedAt = performance.now(); return; }
    const gone = performance.now() - pausedAt;
    pausedAt = 0;
    phaseAt += gone;
    then += gone;
    HALL.later(gone);
    if (phase === "act") { queue.unshift(beat); next(); }  // its sounds were cut off, so play it again
  };

  // Wipe the screen and sound, then carry on from this queue.
  function clear(from, wait) {
    queue = from;
    beat = box = resume = null;
    inHall = false; cover = 1; lids = boxA = bandA = 0;
    HALL.show(false);
    note.textContent = note.className = "";
    choicesEl.replaceChildren();
    HALL.hush();
    window.VOICE?.hush();
    layout();
    setPhase("silence");
    beat = { silence: wait };
  }

  // ---------- skipping around ----------

  const ACTS = { wake: "(Eyes open)", footsteps: "(Footsteps)", fadeOut: "(They walk out)" };
  const labelOf = (b) => (b.who ? `${window.NAMES[b.who]}: ${b.line}` : b.say || b.text || b.title || ACTS[b.act] || b.act);

  // Every moment in the script, in order, including what follows each answer.
  const moments = (GAME.moments = []);
  window.STORY.forEach((b, i) => {
    if (b.silence) return;
    moments.push({ beat: b, top: i, chapter: b.chapter, label: labelOf(b), queue: () => window.STORY.slice(i) });
    b.choice?.options.forEach((opt) => opt.then.forEach((t, j) => moments.push({
      beat: t, top: i, answer: opt, branch: true, label: `${opt.label}: ${labelOf(t)}`,
      queue: () => [...opt.then.slice(j), ...window.STORY.slice(i + 1)],
    })));
  });

  GAME.here = () => moments.findIndex((m) => m.beat === beat);

  GAME.jump = (n) => {
    const m = moments[n];
    // Keep answers given before this moment; forget any that have not happened yet.
    const kept = {};
    let morality = 0;
    window.STORY.slice(0, m.top + 1).forEach((b, i) => {
      if (!b.choice) return;
      const opt = i === m.top ? m.answer : b.choice.options.find((o) => o.value === GAME.state[b.choice.id]);
      if (opt) { kept[b.choice.id] = opt.value; morality += opt.morality; }
    });
    GAME.state = kept;
    GAME.morality = morality;
    clear(m.queue(), 120);
    const woke = window.STORY.findIndex((b) => b.act === "wake");
    if (woke >= 0 && m.top > woke) resume = window.STORY.slice(woke, m.top).filter((b) => b.cam).map((b) => b.cam);
  };

  function advance() {
    if (pausedAt) return;
    if (phase === "enter") {
      phaseAt = performance.now() - readyAt;  // finish revealing the line
      window.VOICE?.hush();
    } else if (phase === "wait") {
      setPhase("leave");
    } else if (phase === "end" && performance.now() - phaseAt > (beat.title ? 1500 : 0)) {
      setPhase("leave");
    }
  }

  function update(now) {
    const t = now - phaseAt;
    if (phase === "silence" && t > beat.silence) next();
    else if (phase === "act") {
      if (beat.act === "wake") lids = eyes(t / beat.ms);
      if (beat.act === "fadeOut") cover = Math.max(0, Math.min(1, (t / beat.ms - 0.45) / 0.5));
      if (t > beat.ms) { if (queue.length) next(); else { cover = 1; setPhase("end"); } }
    } else if (phase === "enter" && t >= readyAt) {
      setPhase(beat.title ? "end" : beat.choice ? "choose" : "wait");
      if (beat.choice) placeButtons();
    } else if (phase === "wait" && SETTINGS.auto && !GAME.hold && t > 900 + GAME.text.length * 45) {
      setPhase("leave");
    } else if (phase === "leave" && t > (inHall ? 170 : FADE_OUT + 250)) {
      if (queue.length) next(); else start();
    }
  }

  // Two heavy blinks, then awake.
  function eyes(k) {
    const key = [[0, 0], [0.12, 0], [0.26, 0.3], [0.36, 0], [0.42, 0], [0.56, 0.55], [0.64, 0.12], [0.86, 1], [1, 1]];
    const i = Math.max(1, key.findIndex(([at]) => at >= k)), [a, u] = key[i - 1], [b, v] = key[i];
    const q = Math.min(1, Math.max(0, (k - a) / (b - a)));
    return k >= 1 ? 1 : u + (v - u) * q * q * (3 - 2 * q);
  }

  const ease = (x) => 1 - Math.pow(1 - Math.min(1, Math.max(0, x)), 3);

  function drawWord(w, now, alpha, ox, oy, img = w.cv, shown) {
    const s = now / 1000;
    const amp = calm.matches || beat.who ? 0 : beat.text ? 0.9 : beat.title ? 2.4 : 2.2;
    const bx = Math.sin(s * w.speed * 0.7 + w.seed * 2) * amp * 0.35;
    const by = Math.sin(s * w.speed + w.seed) * amp;
    ctx.globalAlpha = Math.round(alpha * 8) / 8;
    // Whole-pixel positions keep the letters crisp while they drift.
    const x = Math.round(w.x + bx + ox) - w.pad, y = Math.round(w.y + by + oy) - w.pad;
    if (shown === undefined) return void ctx.drawImage(img, x, y);
    const cut = Math.min(img.width, Math.ceil(w.pad + w.ends[shown - 1] + 1));  // only the letters typed so far
    ctx.drawImage(img, 0, 0, cut, img.height, x, y, cut, img.height);
  }

  function draw(now) {
    ctx.globalAlpha = 1;
    ctx.fillStyle = "#000";
    if (inHall) drawHall(now); else ctx.fillRect(0, 0, W, H);
    if (phase === "silence" || phase === "act") return;
    const t = now - phaseAt;
    const move = calm.matches ? 0 : 1;
    const out = phase === "leave" ? Math.min(1, t / (inHall ? 130 : FADE_OUT)) : 0;

    for (const w of words) {
      if (w.letter) {
        const n = phase === "enter" ? Math.min(w.ends.length, Math.floor((t - w.delay) / w.letter) + 1) : w.ends.length;
        if (n > 0 && out < 1) drawWord(w, now, 1 - out, 0, 0, w.cv, n < w.ends.length ? n : undefined);
        continue;
      }
      const k = phase === "enter" ? ease((t - w.delay) / (w.talk ? TALK_IN : FADE_IN)) : 1;
      const a = k * (1 - out);
      if (a > 0) drawWord(w, now, a, (w.dx * (1 - k) + w.dx * out) * move, (w.dy * (1 - k) - w.dy * 1.6 * out) * move);
    }

    if (phase === "choose" || (phase === "leave" && buttons.length)) {
      const k = phase === "choose" ? ease(t / FADE_IN) : 1;
      buttons.forEach((w, i) => {
        const on = i === focus || i === picked;
        const fade = i === picked ? 1 - out ** 3 : 1 - Math.min(1, out * 2);
        const a = k * fade * (on ? 1 : 0.65);
        if (a > 0) drawWord(w, now, a, 0, 0, on ? w.lit : w.cv);
      });
    }

    // Small drifting diamond: "click to continue".
    if ((phase === "wait" && t > (inHall ? 150 : 500)) || (phase === "end" && !beat.title && t > 1200)) {
      ctx.globalAlpha = 0.35 + 0.25 * Math.sin(now / 420);
      ctx.fillStyle = `rgb(${GOLD})`;
      const x = beat.who ? box.x + box.w - 12 : Math.round(W / 2);
      const y = beat.who ? box.y + box.h - 11 : Math.round(H * (beat.text ? 0.95 : 0.88));
      for (let r = -3; r <= 3; r++) ctx.fillRect(x - (3 - Math.abs(r)), y + r, (3 - Math.abs(r)) * 2 + 1, 1);
    }
    ctx.globalAlpha = 1;
  }

  function drawHall(now) {
    const dt = Math.min(100, now - then);
    then = now;
    if (cover < 1) HALL.draw(now);
    ctx.clearRect(0, 0, W, H);

    // Eyelids: two curved edges closing on the middle of the view.
    if (lids < 1) {
      const gap = lids * H * 0.75, bow = H * 0.22 * Math.min(1, lids * 3);
      for (let x = 0; x < W; x += 2) {
        const u = (x / W) * 2 - 1, open = Math.round(Math.max(0, gap - bow * u * u));
        ctx.fillRect(x, 0, 2, H / 2 - open);
        ctx.fillRect(x, H / 2 + open, 2, H);
      }
    }

    // Shade behind narration, and the text box, each fading as needed.
    const live = phase !== "act" && phase !== "end";
    const step = (v, on) => Math.max(0, Math.min(1, v + (on ? dt : -dt) / 200));
    bandA = step(bandA, live && beat.text);
    boxA = step(boxA, live && beat.who);
    if (bandA) {
      const g = ctx.createLinearGradient(0, H * 0.5, 0, H);
      g.addColorStop(0, "rgba(14,8,20,0)");
      g.addColorStop(0.45, `rgba(14,8,20,${0.72 * bandA})`);
      g.addColorStop(1, `rgba(14,8,20,${0.88 * bandA})`);
      ctx.fillStyle = g;
      ctx.fillRect(0, H * 0.5, W, H * 0.5 + 1);
    }
    if (boxA && box) drawBox();

    if (cover) { ctx.globalAlpha = cover; ctx.fillStyle = "#000"; ctx.fillRect(0, 0, W, H); ctx.globalAlpha = 1; }
  }

  // Dark panel with stepped corners and a gold line, like leaded glass.
  function drawBox() {
    const { x, y, w, h, hue } = box, c = 4;
    ctx.globalAlpha = boxA;
    const cut = (i) => {
      ctx.fillRect(x + c + i, y + i, w - c * 2 - i * 2, h - i * 2);
      ctx.fillRect(x + i, y + c + i, w - i * 2, h - c * 2 - i * 2);
      ctx.fillRect(x + c / 2 + i, y + c / 2 + i, w - c - i * 2, h - c - i * 2);
    };
    ctx.globalAlpha = boxA * 0.9;
    ctx.fillStyle = "#120b1a"; cut(-1);
    ctx.globalAlpha = boxA;
    ctx.fillStyle = "#b8904a";
    ctx.fillRect(x + c, y, w - c * 2, 1); ctx.fillRect(x + c, y + h - 1, w - c * 2, 1);
    ctx.fillRect(x, y + c, 1, h - c * 2); ctx.fillRect(x + w - 1, y + c, 1, h - c * 2);
    for (const [px, py] of [[x + 2, y + 2], [x + w - 4, y + 2], [x + 2, y + h - 4], [x + w - 4, y + h - 4]]) ctx.fillRect(px, py, 2, 2);

    const pw = Math.ceil(plate.adv) + 20, ph = Math.round((plate.cv.height - plate.pad * 2) * 0.98), py = y - Math.round(ph * 0.68);
    ctx.fillStyle = "#120b1a"; ctx.fillRect(x + 9, py - 1, pw + 2, ph + 2);
    ctx.fillStyle = hue; ctx.fillRect(x + 10, py, pw, ph);
    ctx.fillStyle = "rgba(255,255,255,.22)"; ctx.fillRect(x + 10, py, pw, 1);
    ctx.drawImage(plate.cv, x + 20 - plate.pad, py - plate.pad - Math.round(ph * 0.05));
    ctx.globalAlpha = 1;
  }

  function frame(now) {
    now = performance.now();
    if (!pausedAt) { update(now); draw(now); }
    requestAnimationFrame(frame);
  }

  canvas.addEventListener("click", advance);
  addEventListener("keydown", (e) => {
    if (pausedAt || e.repeat || e.metaKey || e.ctrlKey || e.altKey) return;
    if (phase === "choose") {
      const els = [...choicesEl.children];
      const step = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key];
      if (step) {
        e.preventDefault();
        const to = focus < 0 ? (step > 0 ? els.length - 1 : 0) : (focus + step + els.length) % els.length;
        els[to].focus();
        focus = to;
      }
      return;
    }
    if (e.key === " " || e.key === "Enter") { e.preventDefault(); advance(); }
  });
  addEventListener("resize", layout);

  const loudness = () => {
    STEPS.volume = SETTINGS.loudness;
    if (window.VOICE) VOICE.volume = SETTINGS.loudness * SETTINGS.voices;
  };
  loudness();
  SETTINGS.onChange((k) => {
    loudness();
    if ((k === "size" || k === "speed") && words) { layout(); timeWords(); }
  });

  start();
  requestAnimationFrame(frame);
  HALL.load().then(() => { HALL.ready = true; });  // fetched while the intro plays
})();
