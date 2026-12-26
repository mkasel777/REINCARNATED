// This place is too big to upload as one file, so it comes in two halves, joined here.
(() => {
  const name = "isl_ground", halves = [];
  (globalThis.ZONEPART ||= {})[name] = (i, text) => {
    halves[i] = text;
    if (halves[0] && halves[1]) ZONEDATA(name, halves.join(""));
  };
  for (const i of [1, 2]) {
    const s = document.createElement("script");
    s.src = `data/${name}.${i}.js`;
    s.onload = () => s.remove();
    s.onerror = () => ZONEDATA(name, "");  // reported as a place that could not load
    document.head.append(s);
  }
})();
