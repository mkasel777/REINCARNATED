// The far shore: great plain buildings in one ivory stone, copied without a change all the way round, very far off. Columns, arches and windows are drawn here; UV2.x says which.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "heaven.gdshaderinc"
uniform sampler2D text : repeat_disable, filter_linear;
varying float R;
void vertex() { vec3 g = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; R = length(g.xz); wg = beyond(g, CAMERA_POSITION_WORLD); wn = NORMAL; VERTEX = (inverse(MODEL_MATRIX) * vec4(wg, 1.0)).xyz; }
// An arched opening: below 0 inside. x from its middle, y from its foot, half its width, height of its straight part.
float arch(vec2 p, float half_, float tall) { return p.y > tall ? length(p - vec2(0.0, tall)) - half_ : abs(p.x) - half_; }
void fragment() {
	vec3 V = normalize(web(CAMERA_POSITION_WORLD - wg)), n = normalize(web(wn)); int kind = int(UV2.x + 0.5); float dusk = dusky(), night = m_on * (1.0 - dusk), h = UV2.y; vec2 u = UV, px = fwidth(UV) * 0.7 + 1e-4; float w = max(px.x, px.y);
	vec3 mist = horizon(-V.xy); float sunny = clamp(dot(n, normalize(sun_to)) * 0.85 + 0.42, 0.0, 1.0), dark = 0.0, glow = 0.0, air = 0.0;
	if (kind == 1) {      // round columns before a shaded wall, a beam over them
		float P = 8.4, f = (fract(u.x / P) - 0.5) * P, half_ = 1.75, col = 1.0 - smoothstep(half_ - px.x, half_ + px.x, abs(f)), top = smoothstep(h - 4.6 - px.y, h - 4.6 + px.y, u.y), cap = (1.0 - smoothstep(half_ + 0.8 - px.x, half_ + 0.8 + px.x, abs(f))) * max(step(h - 6.4, u.y), step(u.y, 1.6));
		float side = clamp(f / half_ * 0.5 + 0.5, 0.0, 1.0); dark = mix(0.80 - 0.18 * u.y / h, 0.34 * side * side, max(col, cap)) * (1.0 - top) + top * 0.14; glow = (1.0 - max(max(col, cap), top)) * 0.55;
	} else if (kind == 7) {      // arches, a pier between each two, a shadowed inside with one lit edge
		float P = clamp(h * 0.62, 12.0, 26.0), f = (fract(u.x / P) - 0.5) * P, half_ = P * 0.33, tall = max(h * 0.86 - half_, 1.0), a = arch(vec2(f, u.y), half_, tall), in_ = 1.0 - smoothstep(-w, w, a), b = arch(vec2(f - P * 0.07, u.y - P * 0.02), half_, tall), edge = in_ * smoothstep(-w, w, b);
		dark = in_ * (0.80 - 0.25 * u.y / h) * (1.0 - edge * 0.85) + 0.22 * (1.0 - smoothstep(0.0, w * 1.5 + 0.3, abs(a - 1.5))) * (1.0 - in_); glow = in_ * (1.0 - edge) * 0.55; dark += (1.0 - in_) * 0.10 * smoothstep(P * 0.44 - w, P * 0.44 + w, abs(f));
	} else if (kind == 6) {      // the same window, floor upon floor
		vec2 c = vec2(7.0, 11.0), q = (fract(u / c) - vec2(0.5, 0.22)) * c; float a = arch(q, 1.45, 4.4), in_ = (1.0 - smoothstep(-w, w, a)) * smoothstep(-px.y, px.y, q.y) * step(u.y, floor(h / c.y) * c.y), sill = (1.0 - smoothstep(0.35, 0.35 + px.y, abs(q.y + 0.9))) * step(abs(q.x), 2.4);
		dark = in_ * 0.72 + sill * 0.25; glow = in_;
	} else if (kind == 5) { vec2 q = abs(u - vec2(12.0, 19.0)) - vec2(8.0, 14.0); float e = max(q.x, q.y); dark = 0.28 * (1.0 - smoothstep(0.4, 0.4 + w, abs(e))); }
	else if (kind == 9) dark = 0.30 * (1.0 - smoothstep(0.10, 0.16 + px.x, abs(fract(u.x / max(h, 1.0) * 0.9) - 0.5)));
	else if (kind == 10) dark = 0.22;
	else if (kind == 2) {      // DISTRICT and its number, cut shallow into the stone over the gate
		float i = floor(h + 0.5); vec2 q = vec2(64.0 + (u.x - 89.0) / 1.80, 10.0 - (u.y - 19.0) / 2.12), e = fwidth(q);      // in squares
		if (q.x > 0.0 && q.x < 128.0 && q.y > 0.0 && q.y < 20.0) {
			float t = 0.0; vec2 cell_ = vec2(mod(i, 2.0) * 128.0, floor(i / 2.0) * 20.0), far_ = e * smoothstep(0.5, 1.0, max(e.x, e.y));
			for (int j = 0; j < 9; j++) {      // hard squares close by, only their edges softened; far off, the average of all the squares under one dot
				vec2 a = q + (vec2(float(j % 3), float(j / 3)) - 1.0) * far_ / 3.0, k_ = floor(a - 0.5), f = clamp((a - k_ - 1.0) / clamp(e, vec2(1e-3), vec2(1.0)) + 0.5, 0.0, 1.0);
				t += texture(text, (clamp(k_ + 0.5 + f, vec2(0.5), vec2(127.5, 19.5)) + cell_) / vec2(256.0, 120.0)).r / 9.0; }
			float side = smoothstep(0.35, 0.65, sunny); dark = 0.86 * t * mix(1.0, side, night); glow = t * 0.62 * (1.0 - side);      // moonlit stone: carved dark. Stone in shade: a faint glow
		}
	}
	vec3 lit = mist * vec3(1.24, 1.17, 1.03), shade = mist * mix(vec3(0.62, 0.63, 0.71), vec3(0.40, 0.33, 0.50), dusk); if (night > 0.0) { lit = mix(lit, mist * vec3(1.55, 1.52, 1.48) + 0.02, night); shade = mix(shade, mist * 0.50, night); }
	vec3 c = mix(shade, lit, sunny);
	if (kind == 3) {      // the gate itself: a deep arch, and through it only light
		vec2 p = vec2(u.x - 89.0, u.y); float a = arch(p, 43.0, 38.0), in_ = 1.0 - smoothstep(-w, w, a), back = 1.0 - smoothstep(-w, w, arch(p - vec2(5.0, -1.0), 40.0, 36.0)), rib = 1.0 - smoothstep(0.5, 0.5 + w, abs(a - 5.0));
		dark = 0.30 * rib; vec3 reveal = mix(shade, lit, 0.25), beyond_ = mist * (1.10 + 0.55 * exp(-length(p - vec2(5.0, 16.0)) / 26.0)) + vec3(0.12, 0.09, 0.03) * (1.0 - 0.5 * night); c = mix(c * mix(vec3(1.0), vec3(0.58, 0.58, 0.68), dark), mix(reveal, beyond_, back), in_); dark = 0.0; air = -0.10 * in_;
	}
	c *= mix(vec3(1.0), vec3(0.50, 0.50, 0.62), dark); if (kind == 2) c *= 1.0 - 0.42 * dark * dusk; c += glow * m_on * vec3(1.0, 0.80, 0.52) * mix(0.08, 0.26, night);
	float up = web(wg).z - CAMERA_POSITION_WORLD.y * STAY, k = mix(0.24, 0.74, smoothstep(1420.0, 1690.0, R)) + air;
	if (kind == 4) { c = mist * 1.35 + vec3(0.42, 0.32, 0.14) * mix(1.0, 0.6, night); k = 0.05; }      // a halo over each
	ALBEDO = mix(c, mist, clamp(k + 0.30 * exp(-max(up, 0.0) / 16.0), 0.0, 1.0));
}
