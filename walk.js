// Walking around the map with no story. walk.html is the environment design's own island,
// opened on top of the paused story; this file opens and closes it and passes the options on.
(() => {
  "use strict";
  const GAME = window.GAME, SET = window.SETTINGS;
  if (!GAME || !SET) return;
  const PLACES = ["Pier", "Town hall", "Fountain court", "Garden", "Garden shack", "Park", "Hedge maze", "Pool",
    "Dorms", "Bedroom 1", "Theatre", "Food court", "Dining room"];
  let frame = null, world = null, left = null;  // left: where you were standing last time

  const pass = {
    volume: (v) => { world.SOUND.volume = v; },
    shoes: (v) => { world.SOUND.who = v; },
    fov: (v) => { world.GAME.opt.fov = v; },
    look: (v) => { world.GAME.opt.sens = v / 10000; },
    bob: (v) => { world.GAME.opt.bob = v; },
    marks: (v) => { world.GAME.opt.marks = v; },
  };
  SET.onChange((k, v) => { if (world) pass[k]?.(v); });

  const goTo = (place) => [...world.document.querySelectorAll("#jump button")].find((b) => b.textContent === place)?.click();

  function start(place) {
    if (frame) { if (world && place) goTo(place); return; }
    GAME.pause(true);
    const mine = (frame = document.createElement("iframe"));
    frame.id = "walk";
    frame.title = "The island";
    frame.allow = "fullscreen; autoplay";
    frame.onload = () => {
      if (frame !== mine) return;
      const w = frame.contentWindow;
      w.focus();
      if (!w.GAME) return;  // walk.html explains why it could not start
      world = w;
      for (const k in pass) pass[k](SET[k]);
      // The island opens its own menu whenever walking stops; ours takes its place.
      const old = w.document.getElementById("menu");
      new w.MutationObserver(() => { if (!old.className && world) api.onRest(); }).observe(old, { attributes: true, attributeFilter: ["class"] });
      if (place) goTo(place);
      else { if (left) w.GAME.jump(left); w.document.getElementById("go").click(); }
    };
    frame.src = "walk.html?v=27";
    document.body.append(frame);
  }

  function stop() {
    if (!frame) return;
    if (world) { const { zone, x, y, h, yaw } = world.GAME.me; left = { zone, x, y, h, yaw }; }
    frame.remove();  // hands its memory back
    frame = world = null;
    GAME.pause(false);
  }

  const api = (window.WALK = {
    PLACES, start, stop, onRest() {},
    possible: matchMedia("(any-pointer: fine)").matches,
    rest() { if (frame) frame.style.pointerEvents = "none"; if (world) world.GAME.menu(); },
    carryOn() {
      if (!frame) return;
      frame.style.pointerEvents = "";
      frame.contentWindow.focus();
      if (world) world.GAME.play();
    },
    get on() { return !!frame; },
    get world() { return world; },
    get hour() { let k; try { k = localStorage.getItem("hour"); } catch { /* daylight */ } return world?.HOUR.now || k || "day"; },
    set hour(k) { if (world) world.GAME.hour(k); else try { localStorage.setItem("hour", k); } catch { /* daylight */ } },
  });
})();
