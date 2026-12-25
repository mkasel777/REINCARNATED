(() => {
  "use strict";

  const FONT = 'Georgia, "Times New Roman", serif';
  const WHITE = [244, 238, 224];
  const GOLD = [255, 214, 122];
  const WORD_GAP = 95;      // ms between words appearing
  const FADE_IN = 700;
  const FADE_OUT = 650;

  const canvas = document.getElementById("c");
  const ctx = canvas.getContext("2d");
  const lineEl = document.getElementById("line");
  const choicesEl = document.getElementById("choices");
  const calm = matchMedia("(prefers-reduced-motion: reduce)");

  const GAME = (window.GAME = { state: {}, morality: 0, phase: "", text: "" });

  let W, H, PX;             // canvas size in chunky pixels; PX = CSS pixels per chunky pixel
  let queue, beat, words, buttons, phase, phaseAt, readyAt, picked, focus;

  // ---------- drawing words ----------

  // Render one word small, then flatten its soft edges to a few steps so it reads as pixels.
  function sprite(text, size, rgb, spacing = 0) {
    const cv = document.createElement("canvas");
    const g = cv.getContext("2d", { willReadFrequently: true });
    const style = () => {
      g.font = `${size}px ${FONT}`;
      if ("letterSpacing" in g) g.letterSpacing = spacing + "px";
      g.textBaseline = "alphabetic";
    };
    style();
    const adv = g.measureText(text).width;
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
    return { cv, adv, pad };
  }

  function makeWord(text, size, rgb, spacing) {
    return {
      ...sprite(text, size, rgb, spacing), text, x: 0, y: 0, delay: 0,
      seed: Math.random() * 6.28, speed: 0.55 + Math.random() * 0.35,
      dx: (Math.random() - 0.5) * 10, dy: 5 + Math.random() * 8,
    };
  }

  const textSize = () =>
    Math.round(Math.max(24, Math.min(50, innerWidth * 0.036, innerHeight * 0.075)) / PX);

  function layout() {
    PX = innerWidth < 700 ? 1.5 : 2;
    W = canvas.width = Math.ceil(innerWidth / PX);
    H = canvas.height = Math.ceil(innerHeight / PX);
    words = [];
    buttons = [];
    if (!beat) return;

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
      t += WORD_GAP + (/\.\.\./.test(text) ? 650 : /[.?!]”?$/.test(text) ? 420 : /,”?$/.test(text) ? 180 : 0);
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
    picked = focus = -1;
    GAME.text = beat.say || beat.title || "";
    lineEl.textContent = GAME.text;
    setPhase(beat.silence ? "silence" : "enter");
    layout();
    readyAt = words.length ? words.at(-1).delay + FADE_IN : 0;
  }

  function start() {
    GAME.state = {};
    GAME.morality = 0;
    queue = [...window.STORY];
    beat = null;
    layout();
    setPhase("silence");
    beat = { silence: 1200 };
  }

  function advance() {
    if (phase === "enter") {
      phaseAt = performance.now() - readyAt;  // finish revealing the line
    } else if (phase === "wait") {
      setPhase("leave");
    } else if (phase === "end" && performance.now() - phaseAt > 1500) {
      setPhase("leave");
    }
  }

  function update(now) {
    const t = now - phaseAt;
    if (phase === "silence" && t > beat.silence) next();
    else if (phase === "enter" && t >= readyAt) {
      setPhase(beat.title ? "end" : beat.choice ? "choose" : "wait");
      if (beat.choice) placeButtons();
    } else if (phase === "leave" && t > FADE_OUT + 250) {
      if (queue.length) next(); else start();
    }
  }

  const ease = (x) => 1 - Math.pow(1 - Math.min(1, Math.max(0, x)), 3);

  function drawWord(w, now, alpha, ox, oy, img = w.cv) {
    const s = now / 1000;
    const amp = calm.matches ? 0 : beat.title ? 2.4 : 2.2;
    const bx = Math.sin(s * w.speed * 0.7 + w.seed * 2) * amp * 0.35;
    const by = Math.sin(s * w.speed + w.seed) * amp;
    ctx.globalAlpha = Math.round(alpha * 8) / 8;
    // Whole-pixel positions keep the letters crisp while they drift.
    ctx.drawImage(img, Math.round(w.x + bx + ox) - w.pad, Math.round(w.y + by + oy) - w.pad);
  }

  function draw(now) {
    ctx.globalAlpha = 1;
    ctx.fillStyle = "#000";
    ctx.fillRect(0, 0, W, H);
    if (phase === "silence") return;
    const t = now - phaseAt;
    const move = calm.matches ? 0 : 1;
    const out = phase === "leave" ? Math.min(1, t / FADE_OUT) : 0;

    for (const w of words) {
      const k = phase === "enter" ? ease((t - w.delay) / FADE_IN) : 1;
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
    if (phase === "wait" && t > 500) {
      ctx.globalAlpha = 0.35 + 0.25 * Math.sin(now / 420);
      ctx.fillStyle = `rgb(${GOLD})`;
      const x = Math.round(W / 2), y = Math.round(H * 0.88);
      for (let r = -3; r <= 3; r++) ctx.fillRect(x - (3 - Math.abs(r)), y + r, (3 - Math.abs(r)) * 2 + 1, 1);
    }
    ctx.globalAlpha = 1;
  }

  function frame(now) {
    now = performance.now();
    update(now);
    draw(now);
    requestAnimationFrame(frame);
  }

  canvas.addEventListener("click", advance);
  addEventListener("keydown", (e) => {
    if (e.repeat || e.metaKey || e.ctrlKey || e.altKey) return;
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

  start();
  requestAnimationFrame(frame);
})();
