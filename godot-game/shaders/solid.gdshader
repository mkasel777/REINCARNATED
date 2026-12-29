// Walls, floors, windows, metal and water. Light is baked in. Ported from the web game's render.js.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
#include "window.gdshaderinc"
#include "lawn.gdshaderinc"
#include "inlay.gdshaderinc"
uniform sampler2D turf_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform int ground = 0;      // 1 lawn, 2 paving that grass creeps over
uniform sampler2D map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D map_edge : source_color, repeat_disable, filter_linear_mipmap;   // the same picture, for windows that must not repeat
uniform sampler2D lm : repeat_disable, filter_linear;
uniform sampler2D refl : repeat_disable, filter_linear, hint_default_transparent;
uniform vec3 tint = vec3(1.0);
uniform int mode = 0;     // 0 light from the map, 1 light from the corners, 2 lit by the sky
uniform int kind = 0;     // 0 solid 2 stained glass 3 glowing 4 water 5 sheer cloth 6 falling water
uniform int surf = 0;     // 0 plain 1 stone 2 polished 3 cloth 4 wood
uniform float edge = 0.0;
uniform float pane = 0.0;
uniform float k = 1.0;
uniform float op = 1.0;
uniform float gloss = 0.0;
uniform float metal = 0.0;
uniform float rng = 12.0;
uniform float lawn = 0.0;
uniform float drawn = 0.0;   // 1: hand-painted picture, so fewer stains on top
uniform float rest = 0.0;    // how far a big plain face is left loosely painted, its drawing kept only in places
uniform float worn = 0.0;    // weathering: grain, pits, rain streaks, dirt at the foot of walls, hairline cracks
uniform sampler2D grit : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rock = 0.0;    // carved from solid rock: facets to a metre
varying vec3 wg; varying vec3 wn; varying vec4 vc;
void vertex() { wg = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = mat3(MODEL_MATRIX) * NORMAL; vc = COLOR; }
vec4 pic(vec2 t) { t.y = 1.0 - t.y; return edge > 0.5 ? texture(map_edge, t) : texture(map, t); }

// Chiselled stone worked out in the round, so it never stretches: each facet leans its own way, with a pale worn rim where it meets
// the light, dark cracks along some rims, dry brush strokes and knocked-off flakes.
vec3 h33(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.xxy + p.yxx) * p.zyx); }
vec3 rocky(vec3 w, vec3 n, float D) {
	const vec3 PL = vec3(-0.46, -0.50, 0.73); vec3 st = vec3(1.0, 1.0, 0.74) * rock;
	vec3 wob = textureLod(nz, w.xz * 0.031 + w.y * 0.023, 3.0).rgb + textureLod(nz, w.yz * 0.037 + 0.4 - w.x * 0.017, 3.0).gbr - 1.0, q = w * st + wob * 0.25 + 40.0, f = floor(q), r = q - f, m = vec3(0.0), mc = vec3(0.0); float best = 9.0;
	vec3 lo = step(0.5, r) - 1.0;
	for (int i = 0; i < 8; i++) { vec3 g = lo + vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2)), p = g + 0.1 + 0.8 * h33(f + g) - r; float d = dot(p, p); if (d < best) { best = d; m = p; mc = g; } }
	float rim = 9.0; vec3 to = vec3(0.0), nb = vec3(0.0);
	for (int i = 0; i < 27; i++) { vec3 g = vec3(float(i % 3), float((i / 3) % 3), float(i / 9)) - 1.0; g += mc; vec3 p = g + 0.1 + 0.8 * h33(f + g) - r, e = p - m; float l = length(e); if (l < 0.001) continue; float d = dot(0.5 * (m + p), e / l); if (d < rim) { rim = d; to = e / l; nb = g; } }
	rim /= rock; vec3 id = h33(f + mc + 7.0), lean = id * 2.0 - 1.0; float px = D * 0.0016;
	vec3 A = abs(n); vec2 g = A.z > A.x && A.z > A.y ? w.xy : A.x > A.y ? w.yz : w.xz;
	float a = id.x * 6.283; vec2 gr = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * g; float stroke = smoothstep(0.36, 0.66, texture(nz, gr * vec2(0.42, 1.25)).g) - 0.5, fine = texture(nz, g * 2.1).b - 0.5;
	float face = dot(normalize(n + lean * 0.30), PL) - dot(n, PL), t = 0.53 + 0.40 * face + 0.34 * dot(n, PL) + 0.035 * lean.z - 0.07 * dot(m, lean) + 0.10 * stroke + 0.17 * fine + 0.12 * (texture(nz, g * 0.9).g - 0.5) + 0.10 * (texture(nz, vec2((g.x + g.y * 0.2) * 1.6, g.y * 0.12)).r - 0.5);
	float wide = max(0.011 * (0.6 + 0.9 * id.y + fine), px), lit = dot(to, PL), on = 1.0 - smoothstep(wide * 0.6, wide * 1.7, rim);
	t += on * (0.15 * smoothstep(0.05, 0.7, lit) * smoothstep(0.25, 0.75, id.z + fine) - 0.07 * smoothstep(0.1, 0.7, -lit)) + 0.05 * lit * (1.0 - smoothstep(0.0, 0.11, rim));
	float pair = h33(f + mc + f + nb).x; t -= 0.18 * step(pair, 0.11) * (1.0 - smoothstep(wide * 0.8, wide * 2.4, rim + fine * 0.012));
	float c0 = texture(nz, g * 0.34 + id.xy).r, c1 = texture(nz, g * 0.34 + id.xy + vec2(0.0, 0.009)).r; float fl = smoothstep(0.60, 0.615, c0); t += 0.045 * fl - 0.12 * clamp(smoothstep(0.60, 0.615, c1) - fl, 0.0, 1.0);
	t = clamp(t, 0.0, 1.0); float s = (floor(t * 9.0 + fine * 1.4 + 0.5)) / 9.0; t = clamp(mix(t, s, 0.2), 0.0, 1.0);
	return t < 0.5 ? mix(vec3(0.050, 0.060, 0.082), vec3(0.265, 0.292, 0.325), smoothstep(0.0, 0.5, t)) : mix(vec3(0.265, 0.292, 0.325), vec3(0.80, 0.83, 0.84), smoothstep(0.5, 1.0, t));
}

void fragment() {
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u;      // the camera under the floor that draws the reflection
	vec3 w = web(wg), eye = web(CAMERA_POSITION_WORLD);
	if (mirror) { if (w.z < 0.03) discard; eye.z = -eye.z; }
	vec3 V = eye - w; float D = length(V); V /= D; vec3 n = normalize(web(wn) + 1e-5); if (dot(n, V) < 0.0) n = -n;
	if (ground > 0 && wet_hole(w.xy)) discard;      // the pool and the pond are really hollow
	vec4 tx = pic(UV); vec3 c, o;
	if (rest > 0.0) {
		vec3 A0 = abs(n); vec2 g0 = A0.z > A0.x && A0.z > A0.y ? w.xy : A0.x > A0.y ? w.yz : w.xz; float keep = smoothstep(0.46, 0.60, texture(nz, g0 * 0.055 + 0.17).g * 0.7 + texture(nz, g0 * 0.31).r * 0.3);
		if (ground == 1) keep = drawn_here(w.xy, lawn_edge(w.xy));
		tx.rgb = mix(textureLod(map, vec2(UV.x, 1.0 - UV.y), 5.0).rgb, tx.rgb, mix(1.0 - rest, 1.0, keep) * mix(1.0, 0.55, smoothstep(12.0, 60.0, D)));
	}
	if (kind == 2 || kind == 3) {
		c = (kind == 2 ? pow(tx.rgb, vec3(1.45)) : tx.rgb * tint) * k;
		if (pane > 0.5) c = mix(c, dye(c), glass_dye) * glass_gain;
		o = fog(c, D * 0.6);
	} else if (kind == 4) {
		vec2 a = w.xy * 0.16, s = vec2(TIME * 0.012, TIME * 0.009), r = texture(nz, a + s).rg + texture(nz, a * 2.7 - s * 1.6).gr - 1.0; float foam = 0.0;
		for (int i = 0; i < 8; i++) {
			vec4 p = texelFetch(rip_t, ivec2(i, 0), 0); if (p.w <= 0.0) continue;
			vec2 v = w.xy - p.xy; float d = length(v), q = d - p.z * (1.5 + 0.5 * p.w), e = exp(-q * q * (5.0 / (1.0 + p.z))) * exp(-p.z * 0.95) * p.w * smoothstep(0.0, 0.15, d + p.z);
			float wob = texture(nz, w.xy * 0.9 + p.z * 0.05).g, br = smoothstep(0.40, 0.60, texture(nz, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * w.xy * 0.37 + p.z * 0.02).g * 0.5 + texture(nz, mat2(vec2(0.5, -0.87), vec2(0.87, 0.5)) * w.xy * 0.93 - p.z * 0.03).r * 0.3 + texture(nz, w.yx * 1.7).b * 0.2);
			q += (wob - 0.5) * 0.22; r += v / max(d, 0.05) * sin(q * 15.0) * e * 1.05;
			foam += max(0.0, cos(q * 15.0)) * e * 1.1 * br + 1.5 * p.w * exp(-p.z * 1.5) * (1.0 - smoothstep(0.15, 1.3 * sqrt(p.w), d - wob * 0.4)) * step(0.4, p.w) * (0.15 + br);
		}
		vec3 b = normalize(vec3(r * 0.30, 1.0)); float F = 0.03 + 0.34 * pow(1.0 - max(dot(b, V), 0.0), 4.5); vec3 q = sky(reflect(-V, b));
		vec3 body = pic(UV + r * 0.05).rgb; body = max(mix(vec3(dot(body, vec3(0.33))), body, 1.6), vec3(0.0));
		body = mix(body, vec3(0.93, 0.97, 1.0) * 1.05, clamp(foam * (0.7 + 0.6 * texture(nz, mat2(vec2(0.28, 0.96), vec2(-0.96, 0.28)) * w.xy * 1.3).g), 0.0, 0.92));
		o = mix(horizon(-V.xy), pow(body, vec3(1.7, 1.2, 1.15)) * (0.45 + bright * 0.16) * open_l * (1.0 - F) + q * F + pow(max(dot(reflect(-V, b), sun_to), 0.0), 220.0) * vec3(3.0, 2.5, 1.8) * m_sun * step(0.01, sky_k), exp(-D * haze_k));
	} else {
		vec3 irr = mode == 0 ? turn(pow(texture(lm, vec2(UV2.x, 1.0 - UV2.y)).rgb, vec3(2.2)) * rng) : mode == 1 ? turn(pow(clamp(vc.rgb, 0.0, 1.0), vec3(2.2)) * rng) : vec3(bright) * open_l;
		if (win_k > 0.0 && mode < 2) {      // the glass pattern itself, only where the baked light says the sun gets in
			irr = stained(irr, n, wg);
		}
		if (lamp_n > 0) irr += lamp_light(w, n, 0.0);
		vec3 A = abs(n); vec2 g = A.z > A.x && A.z > A.y ? w.xy : A.x > A.y ? w.yz : w.xz;
		vec4 n1 = texture(nz, g * 0.13), n2 = texture(nz, g * 0.55 + 0.37), n3 = texture(nz, g * 2.3 + 0.11);
		c = tx.rgb * tint; float f = mix(0.84, 1.22, n1.r) * mix(0.86, 1.14, n3.g);
		if (surf == 1) { float st = texture(nz, vec2(g.x * 0.5, w.z * 0.05)).g; if (A.z < 0.6) f *= mix(0.74, 1.10, st); f *= 1.0 - 0.55 * (1.0 - smoothstep(0.0, 0.35, n2.a)) * smoothstep(0.48, 0.62, n1.g); f *= mix(0.9, 1.08, n3.b); }
		if (surf == 3) f *= 0.86 + 0.28 * texture(nz, g * 9.0).b;
		f = mix(f, 1.0, 0.45 * drawn); if (rock > 0.0) { c = rocky(w, n, D); f = 1.0; }
		float rim = 0.0; vec4 cut = vec4(0.0); if (inlaid > 0.5 && A.z > 0.9) { cut = inlay(w.xy, UV, rim); c = cut.rgb; f = 1.0; }
		if (ground == 1) { f = mix(0.93, 1.07, n3.g); c *= lawn_wash(w.xy) * mix(0.74, 1.0, smoothstep(4.0, 16.0, D)); float earth = smoothstep(0.58, 0.69, n2.g * 0.45 + n1.g * 0.45 + n3.r * 0.10 + 0.09 * exp(-abs(lawn_edge(w.xy)) * 0.7)); c = mix(c, vec3(0.235, 0.165, 0.100) * (0.45 + 3.2 * dot(tx.rgb, vec3(0.33))), earth * 0.70); }
		if (ground == 2 && A.z > 0.9 && w.z < 0.12) {
			float d = lawn_edge(w.xy), g0 = creep(w.xy, d), px = fwidth(g0) + 0.004, damp = exp(min(d, 0.0) * 0.9);
			float seam = 1.0 - smoothstep(0.05, 0.16, dot(tx.rgb, vec3(0.34))); c = mix(c, vec3(0.055, 0.105, 0.035), seam * (0.35 + 0.6 * damp) * smoothstep(0.38, 0.55, n2.g + 0.25 * damp));   // moss in the joints
			c *= mix(vec3(1.0), vec3(0.80, 0.84, 0.76), damp * smoothstep(0.4, 0.6, n1.g));
			c *= 1.0 - 0.62 * smoothstep(-0.13, -0.01, g0);                                    // shadow under the overhanging grass
			vec3 t2 = texture(turf_map, w.xy * vec2(0.4, 0.4)).rgb * lawn_wash(w.xy) * mix(1.22, 1.0, smoothstep(0.0, 0.16, g0));
			float on = smoothstep(-px, px, g0); c = mix(c, t2, on); f = mix(f, 1.0, on);
		}
		c *= f;
		if (worn > 0.0 && inlaid < 0.5) {      // every mark stays close to the stone's own value, so walls keep their one light and one shade
			vec4 q1 = texture(grit, g * 0.45), q2 = texture(grit, g * 1.7 + 0.3); float wall = step(A.z, 0.6), dim = 1.0 - smoothstep(0.10, 0.80, dot(irr, vec3(0.33)));
			float run = wall * texture(grit, vec2(g.x * 0.31, -g.y * 0.13 + 0.2)).g * smoothstep(0.36, 0.58, n1.g), foot = wall * exp(-max(w.z, 0.0) * 1.7) * smoothstep(0.30, 0.62, q1.a + 0.25 * n2.g);
			float mark = clamp(0.85 * run + 0.80 * foot + 0.30 * smoothstep(0.50, 0.62, q1.a) * (0.4 + 0.6 * dim), 0.0, 1.0); c = mix(c, c * vec3(0.58, 0.55, 0.52), mark * worn);
			c *= 1.0 + worn * (0.42 * (q1.r - 0.5) + 0.30 * (q2.r - 0.5)); c *= 1.0 - 0.45 * worn * q1.b * smoothstep(0.42, 0.56, n1.r);
		}
		// Light picks out small relief, since the baked light itself is smooth.
		float e = rock > 0.0 || inlaid > 0.5 ? 0.0 : surf == 1 ? 1.0 : surf == 3 ? 0.45 : 0.6, h0 = dot(tx.rgb, vec3(0.299, 0.587, 0.114)) * 0.7 + n3.b * 0.3;
		vec3 dpx = dFdx(w), dpy = dFdy(w); float hx = dFdx(h0), hy = dFdy(h0); vec3 r1 = cross(dpy, n), r2 = cross(n, dpx); float det = dot(dpx, r1);
		vec3 gr = sign(det) * (hx * r1 + hy * r2), b = normalize(n - clamp(gr / max(abs(det), 1e-12), vec3(-60.0), vec3(60.0)) * 0.018 * e);
		irr *= clamp(1.0 + exp(-D * 0.09) * 1.15 * (dot(b, sun_l) - dot(n, sun_l)), 0.45, 1.7);
		if (moss > 0.0 && surf == 1) { float m = smoothstep(0.50, 0.62, n2.r * 0.55 + n1.g * 0.45 + 0.05 * A.z) * (1.0 - smoothstep(0.0, 2.2, w.z) * 0.55); c = mix(c, vec3(0.105, 0.18, 0.036) * (0.7 + 0.7 * n3.g), m * moss); }
		o = c * irr * (1.0 - metal * 0.75);
		if (w.z < 0.3 && lawn > 0.0) o = calm(c, irr * (1.0 - metal * 0.75), smoothstep(27.2, 29.0, w.x) * (1.0 - smoothstep(72.0, 74.0, w.x)) * (1.0 - smoothstep(21.0, 23.0, abs(w.y))) * lawn);
		if (metal > 0.4) { vec3 R = reflect(-V, b); float s = 0.35 + 0.65 * smoothstep(-0.3, 0.9, R.z) + pow(max(dot(R, sun_l), 0.0), 18.0) * 2.5; o += c * s * (irr * 0.75 + bright * 0.35 * open_l); }
		else if (gloss > 0.0) {
			float F = 0.035 + 0.7 * pow(1.0 - max(dot(n, V), 0.0), 4.5);
			if (surf == 2 && A.z > 0.9 && !mirror) {
				float ro = (inlaid > 0.5 ? 1.1 : mix(0.7, 2.8, n2.r)) + (1.0 - gloss) * 4.0; vec2 uv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + (b.xy - n.xy) * 0.05; vec3 q = vec3(0.0);
				for (int i = 0; i < 9; i++) q += min(texture(refl, uv + vec2((float(i % 3) - 1.0) * 0.0016, (float(i) - 4.0) * 0.0028) * ro).rgb, vec3(12.0));
				o += held(vivid(q / 9.0, 1.3), 2.5) * (F + 0.15) * mix(1.2, 0.75, n1.g) * (1.0 - 0.7 * cut.a); o += irr * rim * 0.10;      // the ground edge of each piece catches the light
			} else o += irr * F * gloss * pow(max(dot(reflect(-V, b), sun_l), 0.0), 12.0) * 1.4;
		}
		o = min(fog(o, D), vec3(40.0));
	}
	ALBEDO = o;
}
