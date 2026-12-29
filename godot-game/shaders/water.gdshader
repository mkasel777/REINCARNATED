// Real water: moving waves, a bed seen bent through them, light patterns on that bed, reflections of what stands around, and foam where water lands.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_always, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D seen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D rose : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform int body = 0;        // 0 the sea, 1 swimming pool, 2 stone basin, 3 pond, 4 a shallow run of water
uniform vec4 shape;          // middle and half size, x and north
uniform bool round_ = false;
uniform float deep = 1.4;    // how far down the bed is
uniform float chop = 1.0;    // how restless
uniform vec2 drift = vec2(0.0);      // which way it runs, metres a second
uniform vec3 murk = vec3(0.42, 0.11, 0.08);     // how fast each colour is lost with depth
uniform vec3 body_c = vec3(0.03, 0.20, 0.24);   // the colour deep water takes on
// where water lands: ring_ = a curtain falling in a circle (radius) round the middle; jets = that many streams landing at jet_r; edge_y = a sheet landing along a straight line (north, half width)
uniform float ring_ = 0.0; uniform float jets = 0.0; uniform float jet_r = 0.0; uniform vec4 line_ = vec4(0.0);   // x from, x to, north, strength
uniform float lip = 0.0;     // 1: runs over its front edge
uniform sampler2D rip : repeat_disable, filter_linear; uniform float rip_on = 0.0;      // the pool only: how high the water stands, how fast it rises, foam. From ripples.gd
varying vec3 wg;
void vertex() { wg = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

// Slopes of many small waves crossing one another; each bends the next, so no pattern shows. px: size of a dot in metres, waves finer than that are left out.
vec2 waves(vec2 p, float size, float px, out float high) {
	vec2 s = vec2(0.0), q = p; float a = 1.0, f = 1.0 / size, w = 0.0, t = TIME; high = 0.0;
	for (int i = 0; i < 11; i++) {
		float an = float(i) * 2.399 + 0.6, k = f * 6.283, keep = 1.0 - smoothstep(0.18, 0.55, px * f); vec2 d = vec2(cos(an), sin(an));
		if (keep <= 0.0) break;
		float x = dot(d, q) * k - t * sqrt(9.8 * k) * 0.62 + an * 7.0, e = exp(sin(x) - 1.0), g = e * cos(x);
		s += d * g * a * keep; high += e * a; q -= d * g * a * 0.16 / k * 2.0; w += a; a *= 0.80; f *= 1.32;
	}
	w = max(w, 0.01); high /= w; return s / w;
}
// Sunlight gathered into bright moving threads by the waves above.
float cells(vec2 p, float t) {      // distance to the nearest of many wandering points: large along the lines between them
	vec2 f = floor(p), r = p - f; float d = 9.0;
	for (int i = 0; i < 9; i++) { vec2 g = vec2(float(i % 3), float(i / 3)) - 1.0, h = fract(sin(vec2(dot(f + g, vec2(127.1, 311.7)), dot(f + g, vec2(269.5, 183.3)))) * 43758.5453), o = g + 0.5 + 0.42 * sin(t + 6.2831 * h) - r; d = min(d, dot(o, o)); }
	return d;
}
float threads(vec2 p, float t) {
	p += (texture(nz, p * 0.055 + t * 0.006).rg - 0.5) * 1.5 + 0.10 * sin(p.yx * 2.3 + t * vec2(0.9, -0.7)); float a = cells(p * 0.95, t * 1.05), b = cells(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 1.35 + 3.7, t * 1.25 + 2.0);
	return pow(clamp(min(a, b) * 1.75, 0.0, 1.0), 2.0) * 3.4 + pow(a, 2.0) * 0.35;
}
float tiles(vec2 p, float n, float px, out vec2 id) { p *= n; id = floor(p); vec2 g = abs(fract(p) - 0.5); float e = max(g.x, g.y); return mix(1.0 - smoothstep(0.43 - px * n, 0.46 + px * n, e), 0.86, smoothstep(0.25, 0.6, px * n)); }
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 bed(vec3 h, vec3 n, float px) {      // what the bottom and sides look like, dry
	vec2 id; vec2 u = n.z > 0.5 ? h.xy : abs(n.x) > abs(n.y) ? h.yz : h.xz;
	if (body == 1) {
		float g = tiles(u, 5.0, px, id); vec3 c = mix(vec3(0.30, 0.56, 0.62), vec3(0.62, 0.80, 0.80), rnd(id)) * (0.9 + 0.2 * rnd(id + 7.0));
		if (n.z < 0.5 && h.z > -0.36) c = mix(vec3(0.05, 0.16, 0.42), vec3(0.62, 0.40, 0.12), step(0.72, rnd(id + 3.0)));      // a band of blue and gold under the rim
		vec2 m = (h.xy - shape.xy) / 4.15; float r = length(m);
		if (n.z > 0.5) { if (r < 1.0) { c = texture(rose, m * vec2(0.5, -0.5) + 0.5).rgb * 1.25 + 0.02; g = 1.0; } else if (r < 1.05) c = vec3(0.60, 0.38, 0.12); vec2 e = shape.zw - abs(h.xy - shape.xy); if (min(e.x, e.y) < 0.6 && min(e.x, e.y) > 0.4) c = vec3(0.06, 0.20, 0.46); }
		return c * mix(0.62, 1.0, g);
	}
	vec4 a = texture(nz, u * 0.23), b = texture(nz, u * 1.1 + 0.3);
	if (body == 3) {      // silt, weed and round stones
		vec2 q = u * 2.6, f = floor(q); float best = 9.0; vec2 who = f; for (int i = 0; i < 9; i++) { vec2 g = f + vec2(float(i % 3), float(i / 3)) - 1.0, o = g + 0.2 + 0.6 * vec2(rnd(g), rnd(g + 9.0)); float d = distance(q, o) / (0.55 + 0.5 * rnd(g + 4.0)); if (d < best) { best = d; who = g; } }
		vec3 c = mix(vec3(0.115, 0.095, 0.055), vec3(0.20, 0.17, 0.11), b.g); c = mix(c, mix(vec3(0.13, 0.12, 0.10), vec3(0.27, 0.24, 0.19), rnd(who)) * (1.15 - best * 0.8), (1.0 - smoothstep(0.55, 0.68, best)) * step(0.45, rnd(who + 2.0)));
		return mix(c, vec3(0.045, 0.085, 0.025), smoothstep(0.5, 0.66, a.g) * 0.8);
	}
	float g = tiles(u, 2.4, px, id); return mix(vec3(0.34, 0.32, 0.28), vec3(0.52, 0.49, 0.43), b.g) * (0.85 + 0.3 * rnd(id)) * mix(0.74, 1.0, g) * mix(vec3(1.0), vec3(0.62, 0.80, 0.70), smoothstep(0.45, 0.65, a.g));
}
vec3 spot(vec2 uv, sampler2D d, mat4 ip, mat4 iv) { vec4 v = ip * vec4(uv * 2.0 - 1.0, textureLod(d, uv, 0.0).r, 1.0); return (iv * vec4(v.xyz / v.w, 1.0)).xyz; }

void fragment() {
	vec3 w = web(wg), eye = web(CAMERA_POSITION_WORLD), V = eye - w; float D = length(V); V /= D; vec2 p = w.xy, c = p - shape.xy; float up = 1.0; if (V.z < 0.0) up = -1.0;
	float px = length(fwidth(p)), pxs = min(length(dFdx(p)), length(dFdy(p))) + 1e-4, high, foam = 0.0; vec2 s;
	float land = 0.0;        // how near falling water lands
	// ---------- the surface ----------
	vec2 m = p - drift * TIME;
	if (body == 0) { float h2; s = waves(m, 21.0, px * 0.6, high) * 0.95; s += waves(m.yx * 1.03 + 40.0, 2.6, px * 0.6, h2) * 0.42 * (0.55 + 0.9 * texture(nz, p * 0.004 + TIME * 0.0012).r); s *= mix(1.0, 0.45, smoothstep(60.0, 500.0, D)); foam = smoothstep(0.66, 0.80, high) * smoothstep(0.50, 0.62, texture(nz, p * 0.16 + s * 0.2).g) * 0.55 * (1.0 - smoothstep(80.0, 260.0, D)); }
	else {
		float wide = body == 3 ? 1.9 : body == 1 ? 2.3 : 1.35; s = waves(m, wide, px * 0.7, high) * chop * mix(0.7, 1.25, gust(p));
		// rings that run out from wherever water lands
		if (ring_ > 0.0) { float r = length(c), o = abs(r - ring_), side = sign(r - ring_), k = 15.0, on = exp(-o * 1.05); s += c / max(r, 0.05) * side * cos(o * k - TIME * 9.0 + 1.6 * sin(atan(c.y, c.x) * 9.0 + TIME) + 2.5 * texture(nz, p * 0.5).g) * on * 0.26; land = max(land, 1.0 - smoothstep(0.0, 0.42, o)); }
		if (jets > 0.0) { float a = atan(c.y, c.x) / 6.28318 * jets, n = floor(a + 0.5); for (int i = -1; i < 2; i++) { float q = (n + float(i)) / jets * 6.28318; vec2 v = c - vec2(cos(q), sin(q)) * jet_r; float d = length(v); s += v / max(d, 0.04) * cos(d * 19.0 - TIME * 7.5 - float(i) * 2.0 - n) * exp(-d * 1.9) * 0.36; land = max(land, 1.0 - smoothstep(0.05, 0.42, d)); } }
		if (line_.w > 0.0) { float o = line_.z - p.y, in_ = smoothstep(-0.3, 0.2, p.x - line_.x) * smoothstep(-0.3, 0.2, line_.y - p.x); o = abs(o); float dx = max(0.0, max(line_.x - p.x, p.x - line_.y)), d = length(vec2(dx, o)); vec2 way = normalize(vec2(p.x < line_.x ? -dx : p.x > line_.y ? dx : 0.0, sign(p.y - line_.z) * max(o, 0.01))); s += way * cos(d * 17.0 - TIME * 7.0 + 3.0 * texture(nz, p * 0.35).g) * exp(-d * 0.85) * 0.40 * line_.w; land = max(land, in_ * (1.0 - smoothstep(0.02, 0.62, o)) * line_.w); }
	}
	for (int i = 0; i < 8; i++) {      // someone splashing about
		vec4 q = texelFetch(rip_t, ivec2(i, 0), 0); if (q.w <= 0.0) continue;
		vec2 v = p - q.xy; float d = length(v); if (d > 14.0) continue; float r = d - q.z * (1.5 + 0.5 * q.w), e = exp(-r * r * (5.0 / (1.0 + q.z))) * exp(-q.z * 0.95) * q.w * smoothstep(0.0, 0.15, d + q.z);
		float wob = texture(nz, p * 0.9 + q.z * 0.05).g; r += (wob - 0.5) * 0.22; s += v / max(d, 0.05) * sin(r * 15.0) * e * 1.3;
		foam += max(0.0, cos(r * 15.0)) * e * 0.5 * smoothstep(0.42, 0.62, texture(nz, p * 0.7 - q.z * 0.03).g) + 1.4 * q.w * exp(-q.z * 1.5) * (1.0 - smoothstep(0.15, 1.3 * sqrt(q.w), d - wob * 0.4)) * step(0.4, q.w) * smoothstep(0.35, 0.6, texture(nz, p * 0.37).g);
	}
	vec2 rs = 1.0 / (2.0 * shape.zw), re = vec2(0.045);
	if (rip_on > 0.0) {      // the waves people make by moving
		vec2 a = (c + shape.zw) * rs; float l = texture(rip, a - vec2(re.x, 0.0) * rs).x, r = texture(rip, a + vec2(re.x, 0.0) * rs).x, d = texture(rip, a - vec2(0.0, re.y) * rs).x, u = texture(rip, a + vec2(0.0, re.y) * rs).x;
		s += vec2(r - l, u - d) / (2.0 * re) * 2.1 * rip_on; float f = texture(rip, a).z * rip_on; foam += f * smoothstep(0.60 - 0.25 * f, 0.74 - 0.2 * f, texture(nz, p * 1.9 - s * 0.08).g * 0.55 + texture(nz, p * 4.7 + TIME * 0.05).b * 0.45) * 0.8;
	}
	s *= body == 0 ? 0.55 : 0.40; vec3 n = normalize(vec3(-s, 1.0));
	// ---------- what is under it ----------
	vec3 I = refract(-V, n, 0.75); float low = w.z - deep, sunny = bright * 0.5, path = 0.0; vec3 c_under = body_c * open_l * sunny, sun_c = m_on > 0.5 ? m_sun : vec3(1.0, 0.95, 0.86);
	if (body != 0) {
		vec3 bn = vec3(0.0, 0.0, 1.0); float t = deep / max(-I.z, 0.05); vec3 h = w + I * t; vec2 o = h.xy - shape.xy;
		if (round_) {      // sides of a round basin; a pond slopes up to its shore instead
			vec2 a = c / shape.zw, b = I.xy / shape.zw; float A = dot(b, b), B = dot(a, b), C = dot(a, a) - 1.0, q = (-B + sqrt(max(B * B - A * C, 0.0))) / max(A, 1e-5);
			if (body == 3) { float k = 1.0 - smoothstep(0.35, 1.0, length(a + b * t * 0.5)); t *= mix(0.10, 1.0, k); h = w + I * t; }
			else if (q < t) { t = q; h = w + I * t; bn = vec3(-normalize((h.xy - shape.xy) / shape.zw), 0.0); }
		} else if (body == 1) { vec2 q = (sign(I.xy) * shape.zw - c) / (I.xy + vec2(1e-5)); float e = min(max(q.x, 0.0), max(q.y, 0.0)); if (e < t) { t = e; h = w + I * t; bn = q.x < q.y ? vec3(-sign(I.x), 0.0, 0.0) : vec3(0.0, -sign(I.y), 0.0); } }
		vec3 k = bed(h, bn, pxs * 1.1); float down = w.z - h.z, glow = threads(h.xy * (body == 2 ? 2.3 : 1.25) + h.z * 0.7, TIME * (body == 2 ? 1.7 : 1.0)) * exp(-down * 0.25) * (1.0 - smoothstep(0.02, 0.22, px));
		if (rip_on > 0.0) { vec2 a = (o + shape.zw) * rs, e = vec2(0.07); float lap = texture(rip, a - vec2(e.x, 0.0) * rs).x + texture(rip, a + vec2(e.x, 0.0) * rs).x + texture(rip, a - vec2(0.0, e.y) * rs).x + texture(rip, a + vec2(0.0, e.y) * rs).x - 4.0 * texture(rip, a).x; glow = max(0.0, glow * (1.0 - clamp(lap * 25.0, -0.6, 0.8)) - lap * 28.0 * rip_on); }      // each crest gathers the sun into a line on the floor, each hollow leaves shade
		vec3 lit = open_l * sunny * (0.66 + 0.10 * bn.z) + sun_c * bright * (0.05 + 0.46 * glow) * mix(0.55, 1.0, bn.z); if (lamp_n > 0) lit += lamp_light(vec3(h.xy, w.z), vec3(0.0, 0.0, 1.0), 0.8);
		path = t + down * 0.6; vec3 keep = exp(-path * murk); c_under = k * lit * keep + body_c * open_l * bright * (1.0 - exp(-path * vec3(0.55)));
		// people and things standing in the water, bent the same way
		// Right at the surface nothing is bent yet: the bend grows with how far behind it they are. Where the bent look finds only their dry half, the straight one stands in, or a bare band shows round them.
		vec3 g0 = web(spot(SCREEN_UV, depth, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX)); bool wet0 = w.z - g0.z > -0.01 && w.z - g0.z < deep * 0.95 && distance(g0, eye) > D && distance(g0, w) < path * 1.1 + 0.05; if (body == 1) { vec2 e = shape.zw - abs(g0.xy - shape.xy); wet0 = wet0 && min(e.x, e.y) > 0.04; }      // not the pool's own walls
		vec2 uv = SCREEN_UV + vec2(n.x, n.y) * 0.05 / (1.0 + D * 0.12) * (wet0 ? smoothstep(0.0, 0.6, distance(g0, w)) : 1.0); vec3 g = web(spot(uv, depth, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX)); float under = w.z - g.z;
		bool wet = under > 0.03 && under < deep * 0.95 && distance(g, eye) > D && distance(g, w) < path * 1.1; if (!wet && wet0) { wet = true; uv = SCREEN_UV; g = g0; under = w.z - g0.z; }
		if (wet) { float q = distance(g, w) + under * 0.6; c_under = textureLod(seen, uv, 0.0).rgb * exp(-q * murk) * (0.9 + 0.4 * glow) + body_c * open_l * bright * (1.0 - exp(-q * vec3(0.55))); }
	} else { c_under = body_c * open_l * bright * (0.62 + 0.75 * high * max(0.0, 0.3 + dot(V.xy, -sun_to.xy))) ; }
	// ---------- what it mirrors ----------
	float F0 = body == 2 ? 0.13 : 0.022, F = F0 + (1.0 - F0) * pow(1.0 - clamp(dot(n, V) * up, 0.0, 1.0), 5.0); vec3 rn = normalize(vec3(n.xy * mix(1.0, 0.55, smoothstep(0.0, 0.9, 1.0 - V.z)), 1.0)), R = reflect(-V, rn); R.z = abs(R.z) + 0.002; R = normalize(R); vec3 q = sky(R); if (body == 0) { F = min(F, 0.10 + 0.42 * smoothstep(0.10, 0.0, V.z) + 0.25 * F); q = min(mix(q, horizon(R.xy), exp(-R.z * 9.0) * 0.6), horizon(R.xy) * 1.05); }
	if (F > 0.03 && body != 0 && D < 90.0) {
		vec3 a = (VIEW_MATRIX * vec4(wg, 1.0)).xyz, d = mat3(VIEW_MATRIX) * god(R); float t = 0.10 + 0.10 * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))), was = 0.0, hit = 0.0; vec2 uv = vec2(0.0);
		for (int i = 0; i < 26; i++) {
			vec3 b = a + d * t; vec4 e = PROJECTION_MATRIX * vec4(b, 1.0); if (e.w <= 0.0) break; uv = e.xy / e.w * 0.5 + 0.5; if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) break;
			vec4 v = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, textureLod(depth, uv, 0.0).r, 1.0); float gap = v.z / v.w - b.z;
			if (gap > 0.0 && gap < 0.5 + (t - was) * 1.6) {
				float lo = was, hi = t; for (int j = 0; j < 5; j++) { float mid = (lo + hi) * 0.5; b = a + d * mid; e = PROJECTION_MATRIX * vec4(b, 1.0); vec2 u2 = e.xy / e.w * 0.5 + 0.5; v = INV_PROJECTION_MATRIX * vec4(u2 * 2.0 - 1.0, textureLod(depth, u2, 0.0).r, 1.0); if (v.z / v.w > b.z) { hi = mid; uv = u2; } else lo = mid; }
				vec2 k = smoothstep(vec2(0.0), vec2(0.08), uv) * (1.0 - smoothstep(vec2(0.92), vec2(1.0), uv)); hit = k.x * k.y; break;
			}
			was = t; t = t * 1.22 + 0.10;
		}
		if (hit > 0.0) q = mix(q, min(textureLod(seen, uv, 0.0).rgb, vec3(6.0)), hit);
	}
	vec3 o = c_under * (1.0 - F) + q * F; vec3 L = normalize(sun_to); float gl = max(dot(R, L), 0.0); o += (pow(gl, 420.0) * 7.0 + pow(gl, 60.0) * (body == 0 ? 0.05 : 0.22)) * disc * mix(1.0, 0.25, moon) * step(0.01, sky_k);
	for (int i = 0; i < min(lamp_n, 6); i++) { vec4 l = texelFetch(lamp_t, ivec2(i, 0), 0); vec3 v = l.xyz - w; float d2 = dot(v, v); o += texelFetch(lamp_t, ivec2(i, 1), 0).rgb * pow(max(dot(R, v / sqrt(d2)), 0.0), 90.0) * 0.5 / (1.0 + d2 * 0.02); }
	// ---------- foam ----------
	float f1 = texture(nz, m * 0.9 + s * 0.6 - TIME * vec2(0.02, 0.05)).g, f2 = texture(nz, m * 2.3 - s + TIME * vec2(0.07, -0.03)).g, f3 = texture(nz, p * 5.0 + s * 2.0 + TIME * 0.11).b, bub = f1 * 0.45 + f2 * 0.40 + f3 * 0.15;
	foam += smoothstep(0.62 - 0.38 * land, 0.74 - 0.30 * land, bub) * land * (body == 2 ? 0.62 : 1.15) + smoothstep(0.50, 0.70, bub) * land * land * (body == 2 ? 0.35 : 0.6);
	if (body != 1 && D < 160.0) { vec3 g = web(spot(SCREEN_UV, depth, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX)); float near = distance(g, w); float reach = body == 0 ? 2.4 + 1.2 * sin(TIME * 0.7 + p.x * 0.12) : 0.13; if (distance(g, eye) > D && g.z > w.z - reach * 1.2) foam += (1.0 - smoothstep(0.0, reach, near)) * smoothstep(0.36, 0.60, bub) * (body == 0 ? 0.9 * (1.0 - smoothstep(90.0, 160.0, D)) : 0.45); }
	if (lip > 0.0) { float e = p.y - (shape.y - shape.w); foam += (1.0 - smoothstep(0.0, 0.22, e)) * smoothstep(0.42, 0.60, texture(nz, vec2(p.x * 1.4, p.y * 0.25 + TIME * 0.35)).g) * 0.55; }
	foam = clamp(foam, 0.0, 0.94); o = mix(o, vec3(0.90, 0.95, 0.97) * open_l * bright * (0.36 + 0.10 * f3) + sun_c * bright * 0.06, foam);
	o = body == 0 ? mix(horizon(-V.xy), o, exp(-D * haze_k)) : fog(o, D);
	ALBEDO = min(o, vec3(12.0)); if (body == 4) ALPHA = clamp(0.25 + F * 1.5 + foam, 0.0, 1.0);
}
