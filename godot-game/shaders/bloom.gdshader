// Flowers near you. The light over each petal is cut into a few painted tones with brushed edges, never a fade; on top: fine branching veins, grain, a ruffled rim.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D ramp : repeat_disable, filter_linear;
uniform bool atlas = false;      // being photographed for the far-away pictures
uniform float hue = 0.4;
varying vec3 w; varying vec3 lit; varying flat vec3 col; varying float t; varying flat vec4 X; varying flat float gd;
void vertex() {
	float rnd = fract(INSTANCE_CUSTOM.a * 0.4999) * 2.0; gd = step(1.0, INSTANCE_CUSTOM.a * 0.4999); if (atlas) { rnd = hue; gd = 0.0; } X = COLOR; if (UV2.x > 0.25 && UV2.x < 0.33) rnd *= 0.62;      // irises stay violet to pale lilac
	col = pow(textureLod(ramp, vec2(0.06 + 0.88 * clamp(rnd * 0.82 + UV2.y * 0.22, 0.0, 1.0), UV2.x), 0.0).rgb, vec3(2.2));
	mat3 M = mat3(MODEL_MATRIX); vec3 s = vec3(length(M[0]), length(M[1]), length(M[2])), p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, n = web(normalize(M * (NORMAL / max(s * s, vec3(0.0025)))));
	if (atlas) { t = X.r + 0.26 * dot(web(NORMAL), normalize(vec3(-0.45, -0.50, 0.75))); lit = vec3(1.0); w = vec3(0.0); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0); }
	else {
		vec3 o = web(MODEL_MATRIX[3].xyz); float up = min(abs(VERTEX.y * s.y), 1.6); w = web(p); vec2 off = breeze(o.xy) * 0.045 * up; if (o.z < 0.6 || airy < 0.01) off += aside(o, 0.25 * min(s.y, 1.0), 8) * 0.30 * up; w.xy += off; w.z -= dot(off, off) / max(2.0 * up, 0.05);
		lit = turn(pow(INSTANCE_CUSTOM.rgb, vec3(2.2))) * (1.0 - 0.8 * airy) + airy * vec3(1.0, 1.04, 1.1) * m_amb; if (lamp_n > 0) lit += lamp_light(w, n, 0.6); lit *= leafy;
		t = X.r + 0.26 * dot(n, sun_l); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(god(w), 1.0);
	}
}
// Tones meet in a crisp edge one screen dot wide.
float cut(float k, float at) { float f = clamp(fwidth(k), 0.004, 0.08); return smoothstep(at - f * 0.6, at + f * 0.6, k); }
// The greens of the hedges, five flat steps.
vec3 greens(float a) { vec3 c = mix(vec3(0.085, 0.160, 0.140), vec3(0.140, 0.240, 0.170), cut(a, 0.2)); c = mix(c, vec3(0.215, 0.325, 0.190), cut(a, 0.4)); c = mix(c, vec3(0.310, 0.415, 0.220), cut(a, 0.6)); return pow(mix(c, vec3(0.435, 0.505, 0.275), cut(a, 0.8)), vec3(2.2)); }
vec3 paint(vec3 a, float k) {      // six flat tones of one petal colour, cool in the deep, warm in the sun
	float g = max(max(a.r, a.g), a.b); vec3 c = mix(a * vec3(0.34, 0.30, 0.50), a * vec3(0.50, 0.45, 0.66), cut(k, 0.26)); c = mix(c, a * vec3(0.70, 0.65, 0.80), cut(k, 0.42)); c = mix(c, a * vec3(0.92, 0.90, 0.94), cut(k, 0.56)); c = mix(c, mix(a * 1.10, vec3(1.0, 0.95, 0.88) * g, 0.18), cut(k, 0.72)); return mix(c, mix(a * 1.14, vec3(1.0, 0.96, 0.88) * g, 0.42), cut(k, 0.88));
}
// Lines running up a petal: x across, how many, how thick. Each has its own strength.
float lines(float x, float n, float thick, float id) { float a = x * n, f = fwidth(a), v = abs(fract(a) - 0.5), s = fract(sin(floor(a) * 12.9 + id * 57.0) * 437.5); return (1.0 - smoothstep(thick * 0.4, thick + f, v)) * (0.35 + 0.65 * s) * (1.0 - smoothstep(0.35, 0.9, f)); }
void fragment() {
	vec3 eye = web(CAMERA_POSITION_WORLD); if (!atlas && (CAMERA_VISIBLE_LAYERS & 2u) == 0u) { if (w.z < 0.03) discard; eye.z = -eye.z; }
	float D = atlas ? 2.0 : distance(eye, w), close = 1.0 - smoothstep(1.5, 7.0, D), id = X.g, x = UV.x - 0.5, off = abs(x), y = UV.y; vec2 q = vec2(UV.x * 0.34, y * 0.20) + vec2(id * 7.3, id * 3.1);
	float blot = texture(nz, q * 0.8).r, grain = texture(nz, q * vec2(5.5, 3.5)).r, rim = texture(nz, vec2(y * 0.55 + id * 5.1, step(0.0, x) * 0.37 + id)).r; vec3 c;
	if (X.b < 0.12) c = (col.r > 0.18 ? paint(col, t + 0.25 * (grain - 0.5)) : greens(t + 0.25 * (grain - 0.5))) * (0.85 + 0.35 * grain) * (1.0 - 0.18 * close * lines(UV.x, 3.0, 0.10, id));      // stem, ribbed
	else if (X.b < 0.37) {      // leaf
		float saw = fract(y * 19.0 - off * 1.5); if (X.a > 0.4 && off > 0.5 - 0.030 * saw * smoothstep(0.02, 0.15, y)) discard; if (off > 0.505 - 0.05 * smoothstep(0.52, 0.72, rim)) discard;
		float v = fract((y - off * 0.85) * 8.0), px = fwidth(y) * 8.0, vein = 1.0 - smoothstep(0.03, 0.11 + px, min(v, 1.0 - v)), puff = v * (1.0 - v) * 4.0;      // the leaf swells a little between its veins
		float k = t + 0.10 * (step(0.75, id) - step(id, 0.25)) + 0.34 * (blot - 0.5) + 0.22 * (grain - 0.5) + 0.05 * close * (step(0.45, v) - 0.5) * smoothstep(0.03, 0.08, off) + 0.06 * sign(x);
		c = col.r > 0.18 ? paint(col, k) : greens(k); c *= 1.0 + 0.40 * (grain - 0.5) + 0.06 * close * puff; float net = close > 0.0 ? lines(off + 0.10 * grain, 13.0, 0.06, floor((y - off * 0.85) * 8.0) + id) : 0.0;
		c *= 1.0 + close * (0.34 * (1.0 - smoothstep(0.012, 0.036, off)) + 0.20 * vein * smoothstep(0.02, 0.06, off) - 0.12 * net * (1.0 - vein));
		c = mix(c, c * vec3(1.40, 1.12, 0.70), smoothstep(0.60, 0.66, blot) * 0.6); c *= 1.0 - 0.20 * close * smoothstep(0.43, 0.48, off + 0.06 * (grain - 0.5));
	} else if (X.b < 0.87) {      // petal
		float tip = smoothstep(0.30, 0.95, y); if (off > 0.505 - 0.11 * tip * smoothstep(0.44, 0.68, rim)) discard;      // a ruffled, slightly nibbled rim
		if (X.a > 0.05 && X.a < 0.15 && y > 0.985 - 0.09 * smoothstep(0.10, 0.02, abs(off - 0.17))) discard;      // a daisy ray ends in three teeth
		float fan = x * (1.30 - 0.50 * y) + 0.030 * (blot - 0.5), brush = texture(nz, vec2(fan * 1.5 + id * 3.7, y * 0.10 + id * 1.9)).r, pale = X.a > 0.45 && X.a < 0.8 ? 1.0 : 0.0;      // brush: long strokes from the throat to the rim
		float k = t + 0.62 * (brush - 0.5) + 0.26 * (blot - 0.5) - 0.24 * smoothstep(0.42, 0.02, y) + 0.12 * smoothstep(0.66, 0.98, y + 0.25 * (grain - 0.5)) - 0.09 * (1.0 - smoothstep(0.0, 0.05, off)) + 0.03 * sign(x);
		c = paint(col, k); float edge = 0.55 * (brush - 0.5) + 0.12 * (grain - 0.5) - 0.9 * x * x;
		if (X.a > 0.8) { float in_ = 1.0 - cut(y - edge, 0.42), gold = 1.0 - cut(y - edge * 0.6, 0.20); vec3 e = mix(vec3(0.93, 0.88, 0.80), pow(vec3(0.96, 0.72, 0.26), vec3(2.2)), gold); e = mix(e, col * 0.45, lines(fan, 15.0, 0.13, id) * smoothstep(0.08, 0.2, y)); c = mix(c, e * (k < 0.45 ? 0.62 : 0.95), in_); }      // the iris's signal, gold then white, crossed by violet veins
		else if (pale > 0.5) { c = mix(c, vec3(0.93, 0.90, 0.80) * (k < 0.45 ? 0.6 : 1.0), 0.55 * (1.0 - cut(y - edge * 0.7, 0.23))); c = mix(c, mix(col * 0.4, vec3(0.62, 0.58, 0.22), 0.5), 1.0 - cut(y, 0.085)); }      // pale eye round a small bead
		else if (X.a > 0.15 && X.a < 0.45) c = mix(c, c * vec3(0.36, 0.26, 0.42), 1.0 - cut(y - edge, 0.24));      // dark throat, feathered
		float n = pale > 0.5 ? 7.0 : 13.0, side = abs(fract(y * 7.0 - off * 6.0) - 0.5), sf = fwidth(y * 7.0 - off * 6.0), near_ = 0.05 + close * (pale > 0.5 ? 0.15 : 0.22), fade = smoothstep(1.0, 0.60, y + 0.3 * (grain - 0.5));
		if (close > 0.0) { c *= 1.0 - near_ * lines(fan, n, 0.055, id) * fade; c *= 1.0 - near_ * 0.55 * lines(fan + 0.02, n * 2.3, 0.09, id + 0.3) * smoothstep(0.15, 0.5, y) * fade; c *= 1.0 - near_ * 0.40 * (1.0 - smoothstep(0.02, 0.07 + sf, side)) * (1.0 - smoothstep(0.3, 0.8, sf)) * smoothstep(0.35, 0.6, y) * smoothstep(0.04, 0.1, off); }      // long veins, finer ones between, short branches near the rim
		c *= 1.0 + 0.26 * (grain - 0.5); c = mix(c, c * vec3(1.14, 0.90, 0.80), smoothstep(0.62, 0.70, blot) * 0.6);      // a faded patch
		c *= 1.0 + 0.20 * close * smoothstep(0.030, 0.012, min(0.5 - off, (1.0 - y) * 0.6)) * smoothstep(0.3, 0.6, y);      // light caught by the rim
		if (X.b > 0.62) { vec2 g = vec2(UV.x * 5.0, y * 6.0), h = fract(g) - 0.5; float r_ = fract(sin(dot(floor(g), vec2(12.9, 78.2)) + id * 9.0) * 4375.5), d = length(h + (r_ - 0.5) * 0.4); c = mix(c, vec3(0.95, 0.86, 0.88) * (k < 0.45 ? 0.6 : 0.95), 0.7 * step(d, 0.27 + 0.12 * r_) * step(0.35, r_) * close); c = mix(c, pow(vec3(0.42, 0.12, 0.28), vec3(2.2)), step(d, 0.14 + 0.12 * r_) * step(0.35, r_) * (0.4 + 0.6 * close)); }      // freckles, each in a pale ring
	} else { vec2 g = UV * 11.0; g.x += 0.5 * step(1.0, mod(g.y, 2.0)); vec2 h = fract(g) - 0.5; float ring = length(UV - 0.5), bead = length(h); c = paint(col, t + 0.35 * (grain - 0.5) - 0.22 * step(ring, 0.17)); c *= mix(1.0, bead < 0.30 ? (h.x + h.y < -0.12 ? 1.18 : 1.0) : 0.58, 0.25 + 0.75 * close); }      // heart: rows of little beads, darker in the middle
	ALBEDO = atlas ? c : fog(calm(c, lit * 0.98, gd), D);
}
