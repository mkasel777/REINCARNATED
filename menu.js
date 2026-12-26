// "Options" menu, top right. Works during the story and while walking around the map.
// The Skip to page lists every scene and line in story.js by itself: scenes come from the
// chapter names there, so new scenes appear without touching this file.
(() => {
  "use strict";
  const root = document.getElementById("menu"), GAME = window.GAME, SET = window.SETTINGS, WALK = window.WALK;
  if (!root || !GAME?.moments || !SET || !WALK) return;

  const make = (tag, props = {}, ...kids) => {
    const e = Object.assign(document.createElement(tag), props);
    e.append(...kids);
    return e;
  };

  const open = make("button", { className: "open", textContent: "Options" });
  open.setAttribute("aria-expanded", "false");
  const tabs = make("div", { className: "tabs" });
  const panel = make("section", { className: "panel", hidden: true }, tabs);
  panel.setAttribute("aria-label", "Options");
  root.append(open, panel);

  // ---------- pieces ----------
  const pages = {};
  function page(name) {
    const body = make("div", { className: "page", hidden: true });
    const tab = make("button", { textContent: name, onclick: () => turnTo(name) });
    tabs.append(tab);
    panel.append(body);
    pages[name] = { tab, body };
    return body;
  }
  function turnTo(name) {
    for (const [k, p] of Object.entries(pages)) {
      p.body.hidden = k !== name;
      p.tab.setAttribute("aria-pressed", k === name);
    }
    if (name === "Skip to") findHere();
  }
  const refresh = [];
  const heading = (text) => make("h2", { textContent: text });
  const button = (text, onclick) => make("button", { className: "item", textContent: text, onclick });
  // A row of buttons where one is chosen.
  function pick(label, options, get, set) {
    const row = make("div", { className: "pick" });
    row.setAttribute("role", "group");
    row.setAttribute("aria-label", label);
    for (const [value, text] of options) {
      const b = make("button", { textContent: text, onclick: () => { set(value); show(); } });
      b.dataset.value = value;
      row.append(b);
    }
    const show = () => { for (const b of row.children) b.setAttribute("aria-pressed", b.dataset.value === get()); };
    refresh.push(show);
    return make("div", { className: "row" }, make("span", { textContent: label }), row);
  }
  function tick(label, key) {
    const box = make("input", { type: "checkbox", onchange: () => SET.set(key, box.checked) });
    refresh.push(() => { box.checked = SET[key]; });
    return make("label", { className: "row" }, make("span", { textContent: label }), box);
  }
  function slide(label, key, min, max, unit, times = 1) {
    const out = make("output"), bar = make("input", { type: "range", min, max });
    const say = () => { out.textContent = bar.value + unit; };
    bar.oninput = () => { SET.set(key, bar.value / times); say(); };
    refresh.push(() => { bar.value = Math.round(SET[key] * times); say(); });
    return make("label", { className: "row" }, make("span", { textContent: label }), bar, out);
  }

  // ---------- Play ----------
  const play = page("Play");
  // The two ways to play. The one you are in is lit; choosing it again just closes the menu.
  const way = (title, about, onclick) => {
    const b = make("button", { className: "item way", onclick }, make("strong", { textContent: title }), make("span", { textContent: about }));
    ways.append(b);
    return b;
  };
  const ways = make("div", { className: "grid ways" });
  const tale = way("Storyline", "Play the story from where you left off", () => leave());
  const roam = way("Walk around the map", "No story. Explore the island and test things", () => (WALK.on ? show(false) : roamTo(null)));
  const full = button("", () => {
    if (document.fullscreenElement) document.exitFullscreen();
    else document.documentElement.requestFullscreen().catch(() => {});
  });
  const sayFull = () => { full.textContent = document.fullscreenElement ? "Leave full screen" : "Full screen"; };
  document.addEventListener("fullscreenchange", sayFull);
  refresh.push(sayFull, () => { tale.setAttribute("aria-pressed", !WALK.on); roam.setAttribute("aria-pressed", WALK.on); });

  const spots = make("div", { className: "grid" });
  for (const name of WALK.PLACES) spots.append(button(name, () => roamTo(name)));
  const shoes = make("select", { onchange: () => SET.set("shoes", shoes.value) });
  for (const who of Object.keys(STEPS.WALKS)) shoes.append(make("option", { value: who, textContent: who[0] + who.slice(1).toLowerCase() }));
  refresh.push(() => { shoes.value = SET.shoes; });
  const keys = make("dl");
  for (const [k, what] of [["W A S D", "Move"], ["Mouse", "Look (or arrow keys)"], ["E", "Doors, hide, sit, lie down"], ["Shift", "Run"],
    ["Space", "Jump, also into the pool"], ["C", "Crouch"], ["T", "Change time of day"], ["Esc", "Options"]])
    keys.append(make("dt", { textContent: k }), make("dd", { textContent: what }));

  play.append(heading("How do you want to play?"), ways);
  if (WALK.possible) {
    play.append(
      heading("Walk straight to"), spots,
      heading("While walking"),
      pick("Time", [["day", "Day"], ["dusk", "Sunset"], ["night", "Night"]], () => WALK.hour, (k) => { WALK.hour = k; }),
      make("label", { className: "row" }, make("span", { textContent: "Footsteps of" }), shoes),
      tick("Glow on hiding places", "marks"),
      keys);
  } else {
    roam.disabled = true;
    play.append(make("p", { textContent: "Walking needs a keyboard, so it works on a computer only." }));
  }
  play.append(heading("Game"), full, button("Start the story over", () => { leave(); GAME.restart(); }));

  // ---------- Skip to ----------
  const list = page("Skip to"), rows = [];
  list.classList.add("moments");
  const line = (text, i, kind) => {
    const b = make("button", { textContent: text, className: kind, onclick: () => { leave(); GAME.jump(i); } });
    list.append(b);
    return b;
  };
  GAME.moments.forEach((m, i) => {
    if (m.chapter) line(m.chapter, i, "chapter");
    rows.push(line(m.label, i, m.branch ? "moment branch" : "moment"));
  });
  function findHere() {
    const here = GAME.here();
    rows.forEach((b, i) => { if (i === here) b.setAttribute("aria-current", "true"); else b.removeAttribute("aria-current"); });
    const b = rows[here];
    list.scrollTop = b ? b.offsetTop - list.clientHeight / 2 : 0;
  }

  // ---------- Sound, Text, Camera ----------
  page("Sound").append(slide("Volume", "volume", 0, 100, "%", 100), slide("Character voices", "voices", 0, 100, "%", 100));
  page("Text").append(
    pick("Speed", [["slow", "Slow"], ["normal", "Normal"], ["fast", "Fast"], ["instant", "Instant"]], () => SET.speed, (v) => SET.set("speed", v)),
    pick("Size", [["small", "Small"], ["normal", "Normal"], ["large", "Large"]], () => SET.size, (v) => SET.set("size", v)),
    tick("Lines move on by themselves", "auto"));
  page("Camera").append(
    heading("Story"), tick("Screen shake", "shake"), tick("View follows the mouse", "sway"),
    heading("Walking"), slide("View width", "fov", 60, 100, "°"), slide("Look speed", "look", 3, 30, ""), tick("Head bob", "bob"));

  // ---------- opening, closing ----------
  function show(on) {
    if (on === !panel.hidden) return;
    panel.hidden = !on;
    GAME.hold = on;
    open.setAttribute("aria-expanded", on);
    open.textContent = on ? "Close" : "Options";
    if (on) {
      refresh.forEach((fn) => fn());
      WALK.rest();
      turnTo("Play");
      open.focus({ preventScroll: true });
    } else {
      document.activeElement?.blur();
      WALK.carryOn();
    }
  }
  function roamTo(place) { show(false); WALK.start(place); }
  function leave() { WALK.stop(); show(false); }
  WALK.onRest = () => show(true);  // Esc while walking
  open.onclick = () => show(panel.hidden);

  // Keys and clicks used in the menu must not also move the story on.
  addEventListener("keydown", (e) => {
    if (e.key === "Escape" && !e.repeat) { e.stopPropagation(); show(panel.hidden); return; }
    if (panel.hidden && !root.contains(e.target)) return;
    e.stopPropagation();
    const step = { ArrowDown: 1, ArrowUp: -1 }[e.key];
    if (!step || panel.hidden || /^(range|select-one)$/.test(e.target.type)) return;
    e.preventDefault();
    const all = [...panel.querySelectorAll("button, input, select")].filter((b) => b.offsetParent && !b.disabled);
    const at = all.indexOf(document.activeElement), here = all.indexOf(rows[GAME.here()]);
    all[at < 0 ? Math.max(0, here) : (at + step + all.length) % all.length].focus();
  }, true);
  addEventListener("click", (e) => {
    if (panel.hidden || root.contains(e.target)) return;
    e.stopPropagation();
    e.preventDefault();
    show(false);
  }, true);
})();
