// Trees: thousands of small real leaves and cracked bark, held together by big shapes of light and shade.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D mass : repeat_disable, filter_linear_mipmap_anisotropic;       // four cut-outs: two boughs, a spray, blossom. tone, leaf's own number, twig, cover
uniform sampler2D rind : repeat_enable, filter_linear_mipmap_anisotropic;       // tone, lichen, crack
instance uniform vec4 own = vec4(0.4, 0.4, 0.4, 0.0);      // light that falls on this tree; w: 0 leaves, 1 blossom, 2 cypress
varying vec3 w; varying vec3 n; varying vec3 lit; varying vec2 u; varying vec3 id; varying float leaf; varying float tint;
void vertex() {
	mat3 M = mat3(MODEL_MATRIX); vec3 o = web(MODEL_MATRIX[3].xyz), s = vec3(length(M[0]), length(M[1]), length(M[2])), at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; n = normalize(M * (NORMAL / (s * s))); u = UV; leaf = step(0.0, UV2.y); id = vec3(UV2.x, COLOR.r, COLOR.g);
	if (leaf > 0.5) {
		vec3 X = INV_VIEW_MATRIX[0].xyz, Y = INV_VIEW_MATRIX[1].xyz; float a = (COLOR.g - 0.5) * 1.6; if (u.x > 0.5) a = atan(-dot(n, X), dot(n, Y) + 0.15) * 0.8 + (COLOR.g - 0.5); vec2 q = (COLOR.ba - 0.5) * 2.0; vec2 e = vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a)); 
		at += X * e.x * UV2.x * (s.x + s.z) * 0.5 + Y * e.y * UV2.y * s.y; n = normalize(n + (X * e.x + Y * e.y) * 0.45);
		if (own.w == 1.0 && u.x < 0.5 && NORMAL.y > -0.05) u.x = u.x < 0.25 ? u.x + 0.75 : u.x + 0.5; else if (own.w == 1.0 && u.x > 0.5 && fract(COLOR.g * 37.0) < 0.6) u.x += 0.25;
	}
	n = web(n); w = web(at); float up = max(w.z - o.z, 0.0); w += vec3(sin(TIME * 0.8 + o.x * 0.7 + o.y), cos(TIME * 0.7 + o.y * 0.8), 0.0) * up * up * 0.0013;
	tint = fract(sin(dot(o.xy, vec2(12.9, 78.2))) * 4375.5);
	lit = turn(own.rgb) * (1.0 - 0.8 * airy) + airy * vec3(1.0, 1.04, 1.1) * m_amb; lit = lit * 1.15 + open_l * vec3(0.17, 0.19, 0.22) * step(0.01, sky_k) * airy * 5.0; lit = max(lit, 0.75 * vec3(dot(lit, vec3(0.33)))); if (lamp_n > 0) lit += lamp_light(w, n, 0.7);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(god(w), 1.0);
}
vec3 three(vec3 a, vec3 b, vec3 c, float t) { t = clamp(t, 0.0, 1.0) * 2.0; return t < 1.0 ? mix(a, b, smoothstep(0.0, 1.0, t)) : mix(b, c, smoothstep(0.0, 1.0, t - 1.0)); }
void fragment() {
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u; if (mirror && w.z < 0.03) discard;
	vec3 m = normalize(n), eye = web(CAMERA_POSITION_WORLD); if (mirror) eye.z = -eye.z; vec3 V = eye - w; float D = length(V); V /= D; float sun = dot(m, sun_l), t; vec3 c;
	float broad = texture(nz, w.xz * 0.11 + w.y * 0.07).g - 0.5, dry = texture(nz, vec2(w.x + w.y, w.z * 1.6) * 0.42).r - 0.5;
	if (leaf < 0.5) {      // bark: long plates, dark cracks, pale lichen on the weather side, moss at the foot
		vec3 q = texture(rind, vec2(u.x, u.y * 2.4 + id.x)).rgb; float low = smoothstep(0.20, 0.0, id.y), side = dot(m, vec3(-0.7, 0.5, 0.2));
		t = 0.40 + 0.34 * smoothstep(-0.45, 0.75, sun + broad * 0.6) + 0.62 * (q.r - 0.52) - 0.20 * smoothstep(0.50, 0.85, id.y) - 0.10 * low;
		c = three(vec3(0.165, 0.140, 0.150), vec3(0.405, 0.345, 0.300), vec3(0.790, 0.715, 0.600), t);
		c = mix(c, vec3(0.560, 0.590, 0.500) * (0.55 + 0.75 * t), q.g * smoothstep(-0.1, 0.5, side + broad) * 0.55); c = mix(c, vec3(0.245, 0.315, 0.150) * (0.45 + 0.95 * t), smoothstep(0.25, 0.75, low + 0.35 * side + dry * 1.6) * 0.75 * (1.0 - 0.5 * q.b));
	} else {
		vec4 q = texture(mass, u, -0.5); vec2 z = vec2(textureSize(mass, 0)), a = dFdx(u) * z, b = dFdy(u) * z; float lod = max(0.0, 0.5 * log2(max(dot(a, a), dot(b, b)))); if (q.a * (1.0 + lod * 0.28) < 0.42) discard;
		float day_ = smoothstep(-0.12, 0.70, sun + broad * 1.3 + dry * 0.8), g = fract(q.g * 3.7 + id.z), one = q.r - 0.46;      // light decides the big shapes; each leaf only leans a little either way
		t = 0.19 + 0.14 * id.y + 0.56 * day_ * mix(0.70, 1.0, id.y) + 0.13 * m.z + one * mix(0.42, 0.72, day_) + 0.05 * (g - 0.5); t += 0.30 * pow(max(dot(-V, sun_l), 0.0), 3.0) * (0.6 + one);
		if (own.w > 1.5) c = three(vec3(0.115, 0.165, 0.155), vec3(0.225, 0.310, 0.205), vec3(0.545, 0.575, 0.335), t);
		else { c = three(vec3(0.150, 0.205, 0.185), vec3(0.290, 0.380, 0.210), vec3(0.690, 0.700, 0.390), t); c = mix(c, c * vec3(1.30, 1.02, 0.72), step(0.90, g) * 0.7); c *= mix(vec3(0.95, 1.0, 1.08), vec3(1.05, 1.0, 0.92), g); }
		if (u.x > 0.75) { vec3 v = three(vec3(0.225, 0.180, 0.330), vec3(0.500, 0.395, 0.640), vec3(0.900, 0.790, 0.880), t + 0.04); c = mix(c, v * mix(vec3(0.94, 0.98, 1.06), vec3(1.08, 0.97, 0.98), g), smoothstep(0.34, 0.42, q.r)); }
		c = mix(c, vec3(0.330, 0.270, 0.235) * (0.5 + t), smoothstep(0.5, 0.9, q.b));
	}
	c = pow(c, vec3(2.2)) * mix(vec3(0.93, 0.99, 1.06), vec3(1.08, 1.0, 0.90), tint);
	ALBEDO = fog(c * lit * leafy * 1.35, D);
}
