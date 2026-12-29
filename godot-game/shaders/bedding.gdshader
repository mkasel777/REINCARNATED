// Bedding: threads, quilting stitches, woven figures, embroidered hems, fringe, piping, velvet. The colours are those of the bedroom's glass door.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
#include "window.gdshaderinc"
uniform sampler2D damask : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rng = 12.0;
uniform vec3 pale : source_color = vec3(0.7, 0.55, 1.0);       // the door's light panes
uniform vec3 deep : source_color = vec3(0.41, 0.21, 0.85);     // its flower
uniform vec3 other : source_color = vec3(1.0, 0.82, 0.44);     // its border
varying vec3 wg; varying vec3 wn; varying vec4 x; varying vec3 lc;
void vertex() { wg = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = mat3(MODEL_MATRIX) * NORMAL; x = CUSTOM0; lc = COLOR.rgb; }
void fragment() {
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u; vec3 w = web(wg), eye = web(CAMERA_POSITION_WORLD); if (mirror) { if (w.z < 0.03) discard; eye.z = -eye.z; }
	vec3 V = eye - w; float D = length(V); V /= D; vec3 n = web(normalize(wn + vec3(0.0, 1e-5, 0.0))); bool back = dot(n, V) < 0.0 && x.r < 3.5;
	int kind = int(x.r + 0.5); vec2 m = UV; float hem = x.g, along = x.a, px = length(fwidth(m)), near = 1.0 - smoothstep(0.0008, 0.0022, px);
	vec3 white = vec3(0.86, 0.82, 0.75), rich = mix(deep, vec3(dot(deep, vec3(0.3, 0.59, 0.11))), 0.16) * 0.92, soft = mix(pale, white, 0.30), c = white; float h = 0.0, shine = 0.10, nap = 0.16;
	float warp = texture(nz, vec2(m.x * 7.0, m.y * 0.35)).b - 0.5, weft = texture(nz, vec2(m.x * 0.35 + 0.3, m.y * 7.0)).b - 0.5, fuzz = texture(nz, m * 6.0).b - 0.5;
	vec2 q = m / (kind == 3 ? 0.0052 : 0.0019); float odd = mod(floor(q.x) + floor(q.y), 2.0); vec2 r = sin(fract(q) * 3.14159); float knot = odd > 0.5 ? r.x * (0.55 + 0.45 * r.y) : r.y * (0.55 + 0.45 * r.x), seen = kind == 3 ? 1.0 - smoothstep(0.002, 0.006, px) : near;
	if (kind == 0) c = white;
	else if (kind == 1) {      // the cover: deep colour, figures woven tone on tone, gold-of-the-door stitches along the quilting
		c = rich; float fig = texture(damask, m / 0.42 + 0.1).r; c = mix(c, mix(rich, pale, 0.55), fig * 0.42); shine = 0.16 + 0.40 * fig; nap = 0.24;
		vec2 g = abs(fract(vec2(m.x + m.y, m.x - m.y) / 0.30 + 0.5) - 0.5) * 0.30 * 0.7071; float line = min(g.x, g.y), run = g.x < g.y ? (m.x - m.y) : (m.x + m.y);
		float st_ = smoothstep(0.0016 + px, 0.0007, line) * mix(1.0, smoothstep(0.22, 0.34, abs(fract(run * 95.0) - 0.5)), near); c = mix(c * mix(0.72, 1.0, smoothstep(0.0, 0.018, line)), mix(other, white, 0.25), st_ * 0.75); h -= 0.8 * smoothstep(0.010, 0.0, line);
		float pipe = smoothstep(0.014 + px, 0.012, hem); c = mix(c, mix(other, white, 0.15), pipe); h += pipe * 1.2 * (1.0 - abs(hem - 0.007) / 0.007); }
	else if (kind == 2) {      // turned-back sheet: pale, with an embroidered border and a scalloped edge
		c = mix(white, pale, 0.12); float s = 0.008 * abs(sin(along * 78.54)); if (hem < 0.008 - s) discard;
		vec2 e = vec2(along / 0.16, (hem - 0.026) / 0.070); if (e.y > 0.0 && e.y < 1.0) { vec3 b = texture(damask, e).rgb; c = mix(c, rich * 0.55, smoothstep(0.25, 0.6, b.g) * 0.85); c = mix(c, rich, smoothstep(0.25, 0.6, b.b) * 0.95); h += 1.3 * max(b.g, b.b); }
		float rule = smoothstep(px + 0.0022, 0.0016, abs(hem - 0.020)) + smoothstep(px + 0.0022, 0.0016, abs(hem - 0.104)); c = mix(c, rich, min(rule, 1.0) * 0.85); }
	else if (kind == 3) {      // the throw: knitted, in the door's second colour, striped, fringed
		c = mix(other, white, 0.18) * 0.90; float edge = min(m.x + 2.10, 2.10 - m.x);      // short ends
		float strand = abs(fract(m.y / 0.016) - 0.5); if (edge < 0.055 && (strand > 0.33 || edge < 0.010 * fract(floor(m.y / 0.016) * 0.37))) discard;
		float s = abs(m.y - 0.67) * 1.24; c = mix(c, rich, smoothstep(px, -px, abs(s - 0.20) - 0.022) * 0.85); c = mix(c, soft, smoothstep(px, -px, abs(s - 0.245) - 0.008) * 0.85);
		float rib = 0.5 + 0.5 * cos(m.y / 0.021 * 6.28318), plait = 0.5 + 0.5 * cos(m.x / 0.026 * 6.28318 + 1.6 * cos(m.y / 0.021 * 6.28318)); float wool = 1.0 - smoothstep(0.004, 0.012, px); h += 1.8 * rib * plait * wool; c *= 1.0 + 0.30 * (rib * plait - 0.42) * wool; nap = 0.40; shine = 0.04; }
	else if (kind == 4 || kind == 5) {      // pillows: white ones behind with a woven figure, coloured ones in front with a border
		float fig = texture(damask, m / 0.26 + 0.37).r; c = kind == 4 ? white * 1.04 : soft; c *= 1.0 - 0.10 * fig; shine = 0.10 + 0.35 * fig;
		float rule = smoothstep(px + 0.003, 0.0025, abs(hem - 0.045)) + smoothstep(px + 0.0012, 0.001, abs(hem - 0.056)); c = mix(c, rich, min(rule, 1.0) * 0.85); float pipe = smoothstep(0.008 + px, 0.006, hem); c = mix(c, rich, pipe); h += pipe; }
	else if (kind == 6) {      // small cushion: velvet with a sun worked on it
		c = rich * 0.92; float a = atan(m.y, m.x), l = length(m), ray = 0.105 + 0.035 * abs(fract(a / 6.28318 * 12.0) * 2.0 - 1.0); float sun = max(smoothstep(0.052 + px, 0.052 - px, l), smoothstep(ray + px, ray - px, l) * smoothstep(0.064 - px, 0.064 + px, l)); c = mix(c, mix(other, white, 0.12), sun); h += sun * (1.2 + 0.4 * sin(l * 900.0) * near); shine = 0.25; nap = 0.50; c = mix(c, mix(other, white, 0.1), smoothstep(0.010 + px, 0.007, hem)); }
	else if (kind == 7) { c = rich * 0.80; nap = 0.75; shine = 0.14; vec2 k = vec2(m.x / 0.30 + m.y / 0.24, m.x / 0.30 - m.y / 0.24); vec2 b = abs(fract(k + 0.5) - 0.5); float but = smoothstep(0.075, 0.055, length(b)); c = mix(c, rich * 1.05, but); h += but * 1.5; }
	else if (kind == 8) { float gr = texture(nz, vec2(m.x * 3.0, m.y * 0.16)).b, fine = texture(nz, vec2(m.x * 14.0, m.y * 0.5)).b; c = mix(vec3(0.135, 0.060, 0.028), vec3(0.330, 0.165, 0.080), clamp(gr * 0.9 + 0.35 * (fine - 0.5), 0.0, 1.0)); shine = 0.7; nap = 0.05; }
	else { c = vec3(0.72, 0.46, 0.14); shine = 1.0; nap = 0.1; }
	if (kind < 7) { h += knot * 0.55 * seen + (warp + weft) * 0.8; c *= 1.0 + 0.24 * (warp + weft) + 0.10 * fuzz + 0.26 * seen * (knot - 0.62); }
	if (kind == 0 || kind == 2 || kind == 4) c *= 1.0 - 0.10 * smoothstep(0.013 + px, 0.013, hem);
	vec2 ru = kind > 6 ? vec2(0.0) : vec2(texture(nz, m * 0.9 + 0.13).g - texture(nz, m * 0.9 + vec2(0.143, 0.13)).g, texture(nz, m * 0.9 + 0.13).g - texture(nz, m * 0.9 + vec2(0.13, 0.143)).g) * 0.9;
	vec3 dpx = dFdx(w), dpy = dFdy(w), r1 = cross(dpy, n), r2 = cross(n, dpx); float det = dot(dpx, r1); vec3 gr = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	vec3 b = normalize(n - clamp(gr / max(abs(det), 1e-12), vec3(-60.0), vec3(60.0)) * 0.0011 + vec3(ru, 0.0)); if (back) b = -b;
	vec3 irr = turn(pow(max(lc, vec3(0.0)), vec3(2.2)) * rng); if (win_k > 0.0) irr = stained(irr, b, wg); if (lamp_n > 0) irr += lamp_light(w, b, 0.0);
	if (kind < 8) irr = mix(irr, vec3(dot(irr, vec3(0.30, 0.55, 0.15))) * vec3(1.04, 1.0, 0.95), kind == 7 ? 0.65 : 0.50);      // the door's colour stays readable under the window's
	vec3 key = normalize(sun_l + vec3(0.0, 0.0, 0.35)); irr *= clamp(1.0 + 1.1 * (dot(b, key) - dot(vec3(0.0, 0.0, 1.0), key)) * smoothstep(0.15, 0.55, n.z) + 0.55 * (dot(b, key) - dot(n, key)) * smoothstep(0.55, 0.15, n.z), 0.30, 1.55) * x.b * (back ? 0.45 : 1.0);
	vec3 H = normalize(V + key), o = c * irr; o += irr * shine * (kind > 7 ? 0.8 * pow(max(dot(b, H), 0.0), 40.0) : 0.20 * pow(max(dot(b, H), 0.0), 7.0)) * mix(vec3(1.0), c, kind == 9 ? 1.0 : 0.3) + c * irr * nap * 1.4 * pow(1.0 - clamp(abs(dot(b, V)), 0.0, 1.0), 2.5);
	ALBEDO = min(fog(o, D), vec3(40.0));
}
