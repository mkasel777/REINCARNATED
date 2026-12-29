// Leaded glass: hand-blown panes set in rounded lead, soldered where the leads meet. The pictures' own colours and drawing are kept.
#include "world.gdshaderinc"
uniform sampler2D panes : source_color, repeat_disable, filter_linear_mipmap_anisotropic;    // colour of each pane, carried on under the lead
uniform sampler2D lead : repeat_disable, filter_linear_mipmap_anisotropic;                   // distance to the lead's edge
uniform sampler2D own : repeat_disable, filter_nearest_mipmap;                               // the pane's two own numbers
uniform sampler2D joint : repeat_disable, filter_linear_mipmap;                             // the same picture: solder in its blue
uniform float fine = 1.0;       // dots in this picture for one dot in the first drawing
vec4 cell(vec2 uv) { return vec4(texture(lead, uv).r, texture(own, uv).rg, texture(joint, uv).b); }
uniform float k = 1.0;          // how bright the light behind it is
uniform float clear = 0.5;      // how much of what is behind shows through
uniform float room = 0.0;       // 1: a window seen from outdoors, with a lit room behind it
varying vec3 wg; varying vec3 wn;
void vertex() { wg = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = mat3(MODEL_MATRIX) * NORMAL; }

// Outdoors as guessed from inside a room: sky, a soft line of trees, moving a little.
vec3 yard(vec3 p, vec3 d, vec3 n) {
	float a = atan(d.y, d.x), h = d.z / max(length(d.xy), 0.05), top = 0.10 + 0.30 * textureLod(nz, vec2(a * 0.42, 0.13), 2.0).r + 0.16 * textureLod(nz, vec2(a * 1.7 + TIME * 0.0015, 0.41), 1.0).g;
	vec3 s = sky(vec3(d.xy, max(d.z, 0.02))); float l = dot(s, vec3(0.3, 0.59, 0.11)) + 1e-3; s = mix(vec3(l), s, 0.8) / l; vec3 t = vec3(0.46, 0.58, 0.36) * (0.55 + 0.6 * textureLod(nz, vec2(a * 2.1, h * 0.9), 1.0).g);
	vec3 far = mix(t, s * 1.42, smoothstep(top - 0.10, top + 0.14, h));
	// trees close outside, out of focus: round crowns with a light and a dark side, swaying, that slide past the panes as you walk
	float m = (1.0 - smoothstep(0.25, 0.55, abs(n.z))) * (1.0 - smoothstep(18.0, 21.5, p.z)); if (m < 0.01) return far * 1.22;      // none over roofs
	vec3 a_ = normalize(cross(n, vec3(0.0, 0.0, 1.0)) + 1e-4), o = p + d * (3.2 / max(-dot(d, n), 0.25)); vec2 u = vec2(dot(o, a_) + 0.10 * sin(TIME * 0.5 + o.z * 0.6), o.z) * 0.62, f = floor(u); float in_ = 0.0, lit = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 c = f + vec2(float(i % 3), float(i / 3)) - 1.0; vec2 h = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5); if (textureLod(nz, c * 0.047 + 0.21, 1.0).r < 0.485) continue;
		vec2 v = u - c - 0.2 - 0.6 * h; float r = length(v) / (0.55 + 0.30 * h.x), e = 1.0 - smoothstep(0.80, 1.0, r); in_ = max(in_, e); lit = mix(lit, 0.5 + 0.5 * smoothstep(-0.30, 0.45, v.y - v.x * 0.5) * (0.7 + 0.6 * h.y), e);
	}
	return mix(far * 1.22, vec3(0.40, 0.58, 0.32) * (0.35 + 0.80 * lit), in_ * m);
}
// A room as guessed from outdoors: dim, warm, with a few lights at different depths.
vec3 inside(vec3 w, vec3 d, vec3 n) {
	vec3 s = normalize(cross(n, vec3(0.0, 0.0, 1.0)) + 1e-4); vec2 u = vec2(dot(w, s), w.z), v = vec2(dot(d, s), d.z) / max(-dot(d, n), 0.2); vec3 o = vec3(0.80, 0.77, 0.78);
	for (int i = 0; i < 3; i++) { vec2 q = (u + v * (1.2 + 1.6 * float(i))) * 0.42 + float(i) * 3.7, f = floor(q), r = fract(q) - 0.5; float h = fract(sin(dot(f, vec2(12.9, 78.2))) * 43758.5); vec2 c = vec2(h - 0.5, fract(h * 7.1) - 0.5) * 0.6; o += vec3(1.05, 0.88, 0.66) * exp(-dot(r - c, r - c) * 26.0) * step(0.45, h) * (1.0 - 0.22 * float(i)); }
	return o + 0.26 * textureLod(nz, (u + v * 2.4) * 0.11, 1.0).r;
}
// What the front of the glass mirrors.
vec3 around(vec3 R, bool open, vec3 w) {
	if (open) { vec3 s = sky(vec3(R.xy, abs(R.z) + 0.02)), low = horizon(R.xy) * vec3(0.42, 0.40, 0.36); return min(mix(low, s, smoothstep(-0.06, 0.05, R.z)), vec3(3.0)); }
	float a = atan(R.y, R.x) * 2.55, c = fract(a) - 0.5, win = (1.0 - smoothstep(0.16, 0.24, abs(c))) * smoothstep(-0.12, 0.0, R.z) * (1.0 - smoothstep(0.50, 0.62, R.z + c * c * 2.0)); vec3 o = haze * (0.35 + 0.5 * smoothstep(-0.4, 0.8, R.z));
	return o + haze * 2.6 * win * (0.55 + 0.9 * textureLod(nz, vec2(a * 0.7, R.z * 1.7), 1.0).r) + lamp_light(w, R, 0.0) * 1.5;
}
// behind: what can be seen through it (rgb) and whether that is real (a). Returns the finished colour; light fades with distance as before.
vec3 bent(vec4 q, vec2 uv, vec2 dots, out vec2 lean) {      // how one pane's own surface leans and ripples
	float a = q.g * 6.283; vec2 d = vec2(cos(a), sin(a)), m = vec2(dot(uv * dots, d), dot(uv * dots, vec2(-d.y, d.x)));
	vec4 r1 = texture(nz, m * vec2(0.0045, 0.0011) + q.gb * 5.0), r2 = texture(nz, uv * dots * 0.012 + q.bg * 3.0); lean = (q.gb - 0.5) * 0.10 + (r1.rg - 0.5) * 0.10 + (r2.rg - 0.5) * 0.07; return vec3(r1.r, r1.g, r2.g);
}
vec3 leaded(vec2 uv, vec3 w, vec3 V, float D, vec3 n, vec4 behind, vec4 q, vec3 rip, vec2 lean, vec3 T, vec3 B, bool open) {
	vec2 dots = vec2(textureSize(lead, 0)) / fine; float d = (q.r - 0.50196) * 31.875 / fine, wide = max(length(fwidth(uv * dots)) * 0.6, 0.35 / fine), on = 1.0 - smoothstep(-wide, wide, d - 0.10 - min(wide * 0.45, 1.1)), far = smoothstep(1.2, 4.0, wide);
	// the glass: thicker here, thinner there, one flat colour to a pane, with a few seeds of air
	vec3 c = texture(panes, uv).rgb; float g = max(max(c.r, c.g), c.b), gray = 1.0 - (g - min(min(c.r, c.g), c.b)) / max(g, 0.02);
	float thick = 0.94 + 0.16 * q.b + 0.05 * (rip.x - 0.45); c = pow(max(c, vec3(0.004)), vec3(1.24 * clamp(thick, 0.55, 1.7)));
	vec2 sp = uv * dots * 0.115, sf = floor(sp); float sr = fract(sin(dot(sf, vec2(41.3, 289.1)) + q.g * 9.0) * 43758.5); vec2 so = fract(sp) - 0.5 - (vec2(sr, fract(sr * 13.0)) - 0.5) * 0.6; float ss = length(so * vec2(1.0, 0.72)) / 0.115, seed = step(0.88, sr) * (1.0 - far); float bub = seed * (smoothstep(0.55, 0.85, ss) - smoothstep(0.95, 1.25, ss));
	float edge = exp(-max(d, 0.0) / 2.6), spill = mix(1.0, 0.90, edge);
	float see = clear * mix(0.62, 1.0, gray) * (0.78 + 0.40 * q.g); float bl = dot(behind.rgb, vec3(0.3, 0.59, 0.11)); vec3 L = mix(vec3(1.0), mix(vec3(bl), behind.rgb, 0.26 + (open ? 0.10 : 0.24) * gray) * min(1.0, 1.35 / max(bl, 0.01)), clamp(see, 0.0, 0.92));      // what is behind changes brightness more than hue, so colours stay clean
	 L *= 0.92 + 0.06 * (rip.z - 0.5) + 0.16 * (q.g - 0.5);
	vec3 o = c * k * L * spill * (1.0 - 0.45 * bub) + c * k * seed * 0.5 * (1.0 - smoothstep(0.2, 0.6, ss)); if (glass_dye >= 0.0) o = mix(o, dye(o), glass_dye) * glass_gain;
	// its shine: each pane sits at its own slight angle, so reflections break from pane to pane
	vec3 b = normalize(n + T * lean.x + B * lean.y); float F = 0.05 + 0.95 * pow(1.0 - clamp(dot(b, V), 0.0, 1.0), 4.0); vec3 R = reflect(-V, b), env = around(R, open, w);
	o += env * F * (open ? 0.75 : 0.85); vec3 sun_ = normalize(sun_to); o += disc * pow(max(dot(R, sun_), 0.0), 260.0) * (open ? 5.0 : 0.0) * (1.0 - 0.7 * moon);
	vec2 st = 1.3 / dots / fine, gr = vec2(texture(lead, uv + vec2(st.x, 0.0)).r - texture(lead, uv - vec2(st.x, 0.0)).r, texture(lead, uv + vec2(0.0, st.y)).r - texture(lead, uv - vec2(0.0, st.y)).r); gr /= max(length(gr), 0.03);
	o += env * 0.35 * exp(-pow((d - 0.9) / 0.6, 2.0)) * (1.0 - far) * smoothstep(0.1, 0.9, 0.5 - 0.5 * gr.y) * 0.35;      // the ground edge of the pane catches a little light
	// the lead: a rounded strip, dull grey, catching light on one shoulder; solder at the joints
	float h = clamp(-d / 1.2, 0.0, 1.0); 
	vec3 ln = normalize(n * (0.35 + h) + (T * gr.x - B * gr.y) * (1.0 - h) * 0.9 + (vec3(rip.y, rip.z, rip.x) - 0.5) * 0.35), up = vec3(0.0, 0.0, 1.0), amb = open ? open_l * bright * 0.34 : haze * 1.1 + lamp_light(w, ln, 0.3);
	vec3 LR = reflect(-V, ln), m = vec3(0.034, 0.033, 0.040) * mix(0.8, 1.6, q.a * 0.8) * (0.8 + 0.5 * rip.z); vec3 met = m * amb * (0.55 + 0.6 * max(dot(ln, normalize(up + V)), 0.0)) + around(LR, open, w) * (0.018 + 0.06 * q.a) * (0.35 + h) + (open && dot(n, sun_) > 0.0 ? m_sun * 0.10 * pow(max(dot(LR, sun_), 0.0), 8.0) : vec3(0.0));
	return mix(o, met, on);
}
