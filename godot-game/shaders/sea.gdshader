// The sea: wind waves of every length from a swell down to ripples, the sky in them, sunlight glittering on them, and clear shallows with light playing on the sand.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D shore : repeat_disable, filter_linear;      // metres to land, 0 to 64 (tools/heaven.gd)
uniform sampler2D sea : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wg;
void vertex() { wg = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
// Slopes of the water, from one square of wind sea (tools/sea_waves.py) laid at five sizes, turned and moving at the speed waves of that size have.
// What the distance blurs away is handed on as roughness, so far water shimmers softly and never crawls.
vec2 waves(vec2 p, float calm, out float high, out float rough) {
	vec2 s = vec2(0.0); high = 0.0; rough = 0.0; const float SIZE[5] = { 173.0, 61.0, 23.7, 9.1, 3.3 }, STEEP[5] = { 0.050, 0.085, 0.100, 0.085, 0.060 }, TURN[5] = { 0.0, 0.42, -0.35, 0.9, -0.8 };
	for (int i = 0; i < 5; i++) {
		float c = cos(TURN[i]), n = sin(TURN[i]), L = SIZE[i], v = sqrt(9.8 * L / 8.0 / 6.2832) * 0.8; mat2 m = mat2(vec2(c, -n), vec2(n, c)); vec2 q = m * p / L, go = vec2(0.8, 0.6) * TIME * v / L;
		vec4 a = texture(sea, q - go), b = texture(sea, q * 0.83 + vec2(0.37, 0.71) - vec2(go.x - go.y * 0.5, go.y + go.x * 0.5) * 0.83); vec2 g = (a.xy + b.xy) * 0.72; float k = STEEP[i] * (i < 3 ? calm : 1.0);
		s += (g * m) * k; rough += max((a.a - dot(a.xy, a.xy) + b.a - dot(b.xy, b.xy)) * 0.52, 0.0) * k * k * 0.5; high += (a.b + b.b - 1.0) * (i < 3 ? 0.42 : 0.10);
	}
	high = clamp(0.5 + high, 0.0, 1.0); return s;
}
float cells(vec2 p, float t) { vec2 f = floor(p), r = p - f; float d = 9.0; for (int i = 0; i < 9; i++) { vec2 g = vec2(float(i % 3), float(i / 3)) - 1.0, h = fract(sin(vec2(dot(f + g, vec2(127.1, 311.7)), dot(f + g, vec2(269.5, 183.3)))) * 43758.5453), o = g + 0.5 + 0.42 * sin(t + 6.2831 * h) - r; d = min(d, dot(o, o)); } return d; }
float threads(vec2 p, float t) { p += (textureLod(nz, p * 0.055 + t * 0.006, 0.0).rg - 0.5) * 1.5; float a = cells(p * 0.6, t), b = cells(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.85 + 3.7, t * 1.2 + 2.0); return pow(clamp(min(a, b) * 1.75, 0.0, 1.0), 2.0) * 3.2; }
void fragment() {
	vec3 w = web(wg), eye = web(CAMERA_POSITION_WORLD), V = eye - w; float D = length(V); V /= D; vec2 p = w.xy, dx = dFdx(p), dy = dFdy(p); float high, rough, off = textureLod(shore, vec2(p.x, p.y) / 512.0 + 0.5, 0.0).r * 64.0;
	float wind = mix(0.72, 1.18, smoothstep(0.35, 0.65, textureLod(nz, p * 0.0021 + TIME * 0.0016, 0.0).r)); vec2 s = waves(p, mix(0.55, 1.0, smoothstep(0.0, 30.0, off)), high, rough) * wind; rough *= wind * wind;
	vec3 n = normalize(vec3(-s, 1.0)), L = normalize(sun_to), sun_c = m_on > 0.5 ? m_sun : vec3(1.0, 0.95, 0.86); float nv = max(dot(n, V), 0.0) + 0.42 * sqrt(rough); vec3 mist = horizon(-V.xy);
	// ---------- in the water ----------
	float to_ = pow(max(dot(-V.xy, L.xy) / max(length(L.xy) * length(V.xy), 1e-3), 0.0), 2.0); vec3 day = open_l * bright;
	vec3 body = vec3(0.004, 0.040, 0.066) * day * (0.75 + 0.5 * high) + vec3(0.010, 0.085, 0.088) * mix(day, sun_c * bright, 0.4) * smoothstep(0.50, 1.0, high) * (0.35 + 0.9 * to_);
	if (off < 46.0) {      // clear shallows over sand
		vec3 I = refract(-V, n, 0.75); float deep = 0.9 + off * 0.21, t = deep / max(-I.z, 0.25); vec2 b = p + I.xy * t; float a1 = texture(nz, b * 0.11).g, a2 = texture(nz, b * 0.9).r, weed = smoothstep(0.52, 0.66, texture(nz, b * 0.031 + 0.2).r);
		vec3 sand = mix(vec3(0.40, 0.33, 0.22), vec3(0.60, 0.52, 0.38), a1) * (0.86 + 0.28 * a2); sand = mix(sand, vec3(0.055, 0.085, 0.050), weed * 0.7); float net = threads(b, TIME * 0.9) * exp(-deep * 0.16) * (1.0 - smoothstep(0.15, 0.9, length(dx) + length(dy)));
		vec3 keep = exp(-(t + deep) * vec3(0.30, 0.055, 0.045)); vec3 under = sand * (day * 0.34 + sun_c * bright * 0.34 * net) * keep + vec3(0.008, 0.105, 0.130) * day * (1.0 - exp(-(t + deep) * 0.14)) * 0.9; body = mix(under, body, smoothstep(10.0, 46.0, off));
	}
	// ---------- on it ----------
	float F = 0.02 + 0.98 * pow(1.0 - clamp(nv, 0.0, 1.0), 5.0) / (1.0 + 9.0 * rough * 4.0); vec3 R = reflect(-V, n); R.z = abs(R.z) + sqrt(rough) * 0.45 + 0.004; R = normalize(R); vec3 q = min(mix(sky(R), horizon(R.xy), exp(-R.z * 7.0) * 0.75), vec3(5.0));
	vec3 o = body * (1.0 - F) + q * F;
	// ---------- light on it: a road of sparks towards the sun or moon, broken threads of gold, and a pearl film that splits the light into colours ----------
	float px = length(dx) + length(dy), up_ = smoothstep(-0.05, 0.05, L.z) * step(0.01, sky_k), late = dusky(); vec3 lamp = disc * mix(0.30, 0.13, moon) * up_;
	vec3 Lg = normalize(vec3(L.xy / max(length(L.xy), 1e-3), clamp(L.z, 0.10, 0.55))), H = normalize(V + Lg); vec2 go = vec2(0.8, 0.6) * TIME; vec4 f1 = texture(sea, mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)) * p / 1.35 - go * 0.21), f2 = texture(sea, p.yx / 0.62 + go * 0.27); float fine = 1.0 - smoothstep(0.05, 0.6, px);
	vec3 nf = normalize(vec3(-s - (f1.xy + f2.yx) * mix(0.115, 0.07, late), 1.0));      // the finest ripples, which only the lamp shows
	float a2 = 0.0011 + rough * 0.9 + (1.0 - fine) * 0.006, nh = max(dot(nf, H), 0.0), dd = nh * nh * (a2 - 1.0) + 1.0, fh = 0.03 + 0.97 * pow(1.0 - max(dot(V, H), 0.0), 5.0);
	float shine = a2 / (3.1416 * dd * dd) * fh * 0.25 / max(nv, 0.12), road = pow(max(dot(normalize(-V.xy + 1e-5), normalize(L.xy + 1e-5)), 0.0), 9.0);
	float cell = exp2(ceil(log2(max(px * 2.2, 0.05)))); vec2 g = p / cell + s * 1.4, gi = floor(g), gf = g - gi - 0.5; float h1 = fract(sin(dot(gi, vec2(127.1, 311.7))) * 43758.5453), h2 = fract(h1 * 91.37), tw = pow(max(sin(TIME * (1.2 + 2.6 * h2) + h1 * 60.0), 0.0), 7.0);      // sparks: one here and there, coming and going
	float dot_ = 1.0 - smoothstep(0.16, 0.42, length(gf - (vec2(h2, fract(h2 * 57.3)) - 0.5) * 0.4)), spark = dot_ * tw * step(0.55, h1) * smoothstep(0.48, 0.74, high + 0.9 * dot(s, -L.xy));
	o += lamp * min(shine * 1.7, 11.0) + lamp * spark * (0.16 + 1.9 * road) * 2.4;
	float near_ = exp(-D * 0.022), side_ = 0.45 + 0.55 * pow(0.5 + 0.5 * dot(normalize(-V.xy + 1e-5), normalize(L.xy + 1e-5)), 2.0);
	if (near_ > 0.02) {
		float where1 = texture(nz, p * 0.017 + TIME * 0.0015).r, where2 = texture(nz, p * 0.023 - TIME * 0.0012 + 0.37).g; vec2 b = p + s * 2.2;
		float film = texture(nz, b * 0.037 + TIME * 0.004).r * 3.0 + texture(nz, b * 0.13 - TIME * 0.006).g * 0.9 + dot(s, vec2(0.75, -0.6)) + nv * 0.9; vec3 pearl = vec3(0.56, 0.42, 0.62) + vec3(0.44, 0.34, 0.38) * cos(6.2832 * (film + vec3(0.0, 0.40, 0.70)));
		o += (day * 0.55 + sun_c * bright * 0.35) * pearl * smoothstep(0.44, 0.62, where1) * (0.25 + 0.75 * smoothstep(0.38, 0.72, high)) * near_ * side_ * mix(0.33, 0.48, late);
		float net = 0.0; for (int i = 0; i < 2; i++) {      // threads: where one slow noise crosses its middle, a hair wide, broken here and there
			vec2 c = i == 0 ? b * 0.043 + TIME * 0.0035 : b.yx * 0.071 - TIME * 0.004; float v = textureLod(nz, c, 3.2).r + (textureLod(nz, c * 3.1, 2.5).g - 0.5) * 0.12 - 0.5, wide = max(fwidth(v) * 0.9, 0.0035); net += (1.0 - smoothstep(wide * 0.35, wide * 1.5, abs(v))) * 0.0055 / (wide + 0.002); }
		net = min(net, 1.4) * smoothstep(0.42, 0.62, where2) * smoothstep(0.40, 0.60, texture(nz, b * 0.31).r);
		o += mix(sun_c, sun_c * vec3(1.15, 0.80, 0.42), 0.4 + 0.6 * late) * bright * net * near_ * side_ * 1.9;
	}
	// ---------- foam: a few small whitecaps, and what the shore throws back ----------
	float fine_ = length(dx) + length(dy), lace = texture(nz, p * 0.42 + s * 0.5 - TIME * 0.02).g * 0.5 + texture(nz, p * 1.7 - s * 0.6 + TIME * vec2(0.05, -0.03)).g * 0.5, where_ = texture(nz, p * 0.012 + TIME * 0.002).b;
	float foam = smoothstep(0.80, 0.98, high) * smoothstep(0.54, 0.70, lace) * smoothstep(0.54, 0.70, where_) * 0.40 * (1.0 - smoothstep(0.25, 1.2, fine_));
	float edge = max(off - 3.5, 0.0), run = off + 1.6 * (texture(nz, p * 0.05).r - 0.5) * 4.0, swash = pow(0.5 + 0.5 * sin(run * 0.85 + TIME * 0.75), 8.0) * exp(-edge * 0.13) + exp(-edge * 0.55) * 1.1; foam += swash * smoothstep(0.40, 0.60, lace) * 0.75;
	foam = clamp(foam, 0.0, 0.9); o = mix(o, day * vec3(0.40, 0.42, 0.43) + sun_c * bright * 0.08, foam);
	ALBEDO = min(mix(mist, o, exp(-D * haze_k * 0.85)), vec3(12.0));
}
