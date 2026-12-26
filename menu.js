// "Skip to" menu, top right. It lists every scene and line in story.js by itself:
// scenes come from the chapter names there, so new scenes appear without touching this file.
(() => {
  "use strict";
  const root = document.getElementById("menu"), GAME = window.GAME;
  if (!root || !GAME?.moments) return;

  const open = document.createElement("button");
  open.className = "open";
  open.textContent = "Skip to";
  open.setAttribute("aria-expanded", "false");
  const list = document.createElement("nav");
  list.setAttribute("aria-label", "Skip to any moment");
  list.hidden = true;
  root.append(open, list);

  const rows = [];
  const row = (text, i, kind) => {
    const b = document.createElement("button");
    b.textContent = text;
    b.className = kind;
    b.onclick = () => { show(false); GAME.jump(i); };
    list.append(b);
    return b;
  };
  GAME.moments.forEach((m, i) => {
    if (m.chapter) row(m.chapter, i, "chapter");
    rows.push(row(m.label, i, m.branch ? "moment branch" : "moment"));
  });

  function show(on) {
    list.hidden = !on;
    open.setAttribute("aria-expanded", on);
    open.textContent = on ? "Close" : "Skip to";
    if (!on) { document.activeElement?.blur(); return; }
    const here = GAME.here();
    rows.forEach((b, i) => {
      if (i === here) b.setAttribute("aria-current", "true"); else b.removeAttribute("aria-current");
    });
    const b = rows[here];
    list.scrollTop = b ? b.offsetTop - list.clientHeight / 2 : 0;
  }

  open.onclick = () => show(list.hidden);
  // Keys and clicks used in the menu must not also move the story on.
  root.addEventListener("keydown", (e) => {
    if (e.key === "Escape") show(false);
    const all = [...list.children], step = { ArrowDown: 1, ArrowUp: -1 }[e.key];
    if (step && !list.hidden) {
      e.preventDefault();
      const at = all.indexOf(document.activeElement);
      const to = at < 0 ? Math.max(0, all.indexOf(rows[GAME.here()])) : (at + step + all.length) % all.length;
      all[to].focus();
    }
    e.stopPropagation();
  });
  addEventListener("click", (e) => {
    if (list.hidden || root.contains(e.target)) return;
    e.stopPropagation();
    e.preventDefault();
    show(false);
  }, true);
})();
