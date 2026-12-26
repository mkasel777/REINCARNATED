// Writes the walkable layout for the scenery builder: node env/layout.js
const fs = require("fs"), path = require("path"); require("vm").runInThisContext(fs.readFileSync(path.join(__dirname, "../game/map.js"), "utf8"));
const I = MAP.zones.island, X0 = -180, Y0 = -125, W = 720, H = 500; let bits = ""; for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) bits += MAP.blocked(I, X0 + i / 2, Y0 + j / 2, 0, 1.7) ? 1 : 0;
fs.writeFileSync(path.join(__dirname, "layout.json"), JSON.stringify({ woods: MAP.woods, roads: MAP.roads, shore: MAP.shore, grid: [X0, Y0, W, H], bits }));
