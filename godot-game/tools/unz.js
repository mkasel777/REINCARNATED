// Opens the web game's packed data files (reincarnated/data/*.js), including the two that come in halves.
const fs = require("fs"), z = require("zlib"), path = require("path");
const text = (f) => { const s = fs.readFileSync(f, "utf8"), i = s.search(/["'`](H4sI|[A-Za-z0-9+/]{200})/); return s.slice(i + 1, s.lastIndexOf(s[i])); };
exports.unpack = (dir, n) => {
  const half = path.join(dir, n + ".1.js");
  const b = fs.existsSync(half) ? text(half) + text(path.join(dir, n + ".2.js")) : text(path.join(dir, n + ".js"));
  const buf = z.gunzipSync(Buffer.from(b, "base64")), k = buf.readUInt32LE(0), j = JSON.parse(buf.slice(4, 4 + k)), at = 4 + k + (-k & 3);
  return { j, get: ([o, l]) => Buffer.from(buf.slice(at + o, at + o + l)) };
};
