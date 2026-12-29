// Open trees: flat leafy branches on limbs that can be followed. Sun comes through the leaves, shade gathers inside the crown.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D boughs : repeat_disable, filter_linear_mipmap_anisotropic;    // photographed branches: light and shade, own number, what it is (0 leaf, .5 wood, 1 flower), cover
uniform sampler2D faces : repeat_disable, filter_linear_mipmap;                   // which way each leaf faces
uniform sampler2D rind : repeat_enable, filter_linear_mipmap_anisotropic;       // tone, lichen, crack
instance uniform vec4 own = vec4(0.4, 0.4, 0.4, 0.0);      // light that falls on this tree; w: 0 leaves, 1 flowers, 2 cypress, 3 willow
varying vec3 w; varying vec3 n; varying vec3 lit; varying vec2 u; varying vec4 id; varying float leaf; varying float tint; varying float UV2_kind;
void vertex() {
	mat3 M = mat3(MODEL_MATRIX); vec3 o = web(MODEL_MATRIX[3].xyz), s = vec3(length(M[0]), length(M[1]), length(M[2])); n = web(normalize(M * (NORMAL / (s * s)))); u = UV; leaf = step(0.0, UV2.y); UV2_kind = UV2.y; id = vec4(UV2.x, COLOR.rgb);
	w = web((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz); float up = max(w.z - o.z, 0.0), l = leaf * COLOR.g; vec2 air = breeze(o.xy); float own_ = UV2.x * 40.0, g = gust(o.xy);
	w.xy += air * up * up * (own.w == 2.0 ? 0.0006 : 0.0011);                                                             // the whole tree
	vec3 flick = vec3(sin(TIME * 1.3 + own_ + w.x), cos(TIME * 1.1 + own_ * 1.5), 0.45 * sin(TIME * 1.7 + own_ * 2.2)) * (0.5 + g);      // each branch on its own
	if (UV2.y > 5.5) w += vec3(air * 0.16 + 0.030 * vec2(sin(TIME * 1.5 + own_ - l * 2.6), cos(TIME * 1.2 + own_ - l * 2.2)), 0.0) * l * (0.4 + 0.6 * l) + 0.018 * flick * l;      // what hangs swings, its end last
	else w += flick * l * l * (own.w == 2.0 ? 0.010 : 0.050);
	tint = fract(sin(dot(o.xy, vec2(12.9, 78.2))) * 4375.5);
	lit = turn(own.rgb) * (1.0 - 0.8 * airy) + airy * vec3(1.0, 1.04, 1.1) * m_amb; lit = lit * 1.15 + open_l * vec3(0.17, 0.19, 0.22) * step(0.01, sky_k) * airy * 5.0; lit = max(lit, 0.75 * vec3(dot(lit, vec3(0.33)))); if (lamp_n > 0) lit += lamp_light(w, n, 0.7);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(god(w), 1.0);
}
vec3 three(vec3 a, vec3 b, vec3 c, float t) { t = clamp(t, 0.0, 1.0) * 2.0; return t < 1.0 ? mix(a, b, smoothstep(0.0, 1.0, t)) : mix(b, c, smoothstep(0.0, 1.0, t - 1.0)); }
void fragment() {
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u; if (mirror && w.z < 0.03) discard;
	vec3 m = normalize(n), eye = web(CAMERA_POSITION_WORLD); if (mirror) eye.z = -eye.z; vec3 V = eye - w; float D = length(V); V /= D; float sun = dot(m, sun_l), t; vec3 c;
	float broad = texture(nz, w.xz * 0.11 + w.y * 0.07).g - 0.5;
	if (leaf < 0.5) {
		vec3 q = texture(rind, vec2(u.x, u.y * 2.0 + id.x)).rgb; float low = smoothstep(0.20, 0.0, id.y), side = dot(m, vec3(-0.7, 0.5, 0.2)), dry = texture(nz, vec2(w.x + w.y, w.z * 1.6) * 0.42).r - 0.5;
		t = 0.42 + 0.34 * smoothstep(-0.45, 0.75, sun + broad * 0.6) + 0.50 * (q.r - 0.52) - 0.14 * smoothstep(0.50, 0.95, id.y) - 0.10 * low;
		c = three(vec3(0.190, 0.165, 0.170), vec3(0.430, 0.375, 0.330), vec3(0.800, 0.730, 0.625), t); c = mix(c, vec3(0.560, 0.590, 0.500) * (0.55 + 0.75 * t), q.g * smoothstep(-0.1, 0.5, side + broad) * 0.5);
		c = mix(c, vec3(0.265, 0.335, 0.160) * (0.45 + 0.95 * t), smoothstep(0.25, 0.75, low + 0.35 * side + dry * 1.6) * 0.65);
	} else {
		vec4 q = texture(boughs, u, -0.6); vec2 z = vec2(textureSize(boughs, 0)), a = dFdx(u) * z, b = dFdy(u) * z; float lod = max(0.0, 0.5 * log2(max(dot(a, a), dot(b, b)))); if (q.a * (1.0 + lod * 0.30) < 0.42) discard;
		vec3 px = dFdx(w), py = dFdy(w), flat_ = normalize(cross(px, py)); vec2 ux = dFdx(u), uy = dFdy(u); if (dot(flat_, V) < 0.0) flat_ = -flat_;      // lay the leaf's own slope on the card it is printed on
		vec3 T = cross(flat_, py) * ux.x + cross(px, flat_) * uy.x, B = cross(flat_, py) * ux.y + cross(px, flat_) * uy.y; float det = dot(px, cross(flat_, py)) < 0.0 ? -1.0 : 1.0; float near = smoothstep(4.0, 1.0, lod); vec3 k = near > 0.02 ? texture(faces, u).rgb * 2.0 - 1.0 : vec3(0.0, 0.0, 1.0);
		vec3 own_n = normalize(normalize(T * det) * k.x - normalize(B * det) * k.y + flat_ * max(k.z, 0.15));
		float crown = smoothstep(-0.45, 0.80, sun + broad * 0.8), leaf_ = dot(own_n, sun_l), g = fract(q.g * 3.7 + id.x), one = q.r - 0.50, through = pow(max(dot(-V, sun_l), 0.0), 2.0) * (1.0 - id.y * 0.3);
		float day_ = crown * mix(0.75, smoothstep(-0.35, 0.85, leaf_), 0.55 * near + 0.15);
		float mass = texture(nz, w.xz * 0.23 + w.y * vec2(0.31, 0.17)).r;
		// Whole boughs take one of three flat tones; single leaves only decide where the line between two tones runs, and a few along it catch the light.
		float v = 0.56 * crown + 0.30 * id.y + 0.08 * id.w + 1.1 * (mass - 0.46) + 0.34 * one + 0.06 * (g - 0.5) + 0.05 * near * leaf_, up1 = smoothstep(0.26, 0.46, v), up2 = smoothstep(0.60, 0.78, v);
		t = 0.15 + 0.27 * up1 + 0.33 * up2 + 0.34 * one + 0.20 * max(one, 0.0) * (1.0 - abs(2.0 * up2 - 1.0)) + 0.22 * through * up1;
		if (false) t = 0.13 + 0.07 * (1.0 - near) + 0.20 * id.y + 0.10 * id.w + 0.46 * day_ * mix(0.60, 1.0, id.y) + 0.05 * m.z + 0.05 * (id.x - 0.5) + one * mix(0.55, 0.85, day_) + 0.05 * (g - 0.5) + 0.20 * through;
		vec3 leafc; if (own.w == 2.0) leafc = three(vec3(0.105, 0.170, 0.170), vec3(0.225, 0.330, 0.235), vec3(0.530, 0.600, 0.390), t - 0.02);
		else if (own.w == 3.0) leafc = three(vec3(0.140, 0.225, 0.215), vec3(0.340, 0.455, 0.290), vec3(0.770, 0.810, 0.550), t);
		else leafc = three(vec3(0.115, 0.190, 0.175), vec3(0.275, 0.410, 0.235), vec3(0.690, 0.755, 0.425), t);
		leafc *= mix(vec3(0.97, 1.0, 1.04), vec3(1.05, 1.01, 0.94), g);
		float hollow = 0.30 + 0.45 * up1 + 0.25 * up2; leafc *= mix(vec3(0.50, 0.58, 0.66), vec3(1.10, 1.07, 1.0), hollow);      // whole boughs fall into shade behind the lit ones
		bool bunch = u.y > 0.5 && u.x < 0.5; c = leafc; if (bunch || q.b > 0.25) {
			vec3 bark = vec3(0.330, 0.275, 0.240) * (0.45 + 1.1 * t); float deep = clamp(q.g + 0.10 * (id.x - 0.5), 0.0, 1.0);      // flowers open pale at the top and deepen towards the tip
			vec3 f = three(mix(vec3(0.960, 0.905, 0.930), vec3(0.725, 0.610, 0.850), clamp(deep * 1.5, 0.0, 1.0)), vec3(0.580, 0.460, 0.770), vec3(0.460, 0.370, 0.700), smoothstep(0.35, 1.0, deep)); if (UV2_kind < 5.5) f = mix(f, vec3(0.900, 0.720, 0.850), 0.45);
			vec3 shade = f * vec3(0.46, 0.44, 0.62), light = mix(f, vec3(1.0, 0.96, 0.95), 0.40); f = three(shade, f * 0.90, light, t + 0.10);
			c = bunch || q.b > 0.60 || (u.y > 0.5 && lod > 1.0) ? f : mix(leafc, bark, smoothstep(0.25, 0.45, q.b)); }
	}
	c = pow(c, vec3(2.2)) * mix(vec3(0.92, 0.99, 1.07), vec3(1.10, 1.0, 0.88), tint);
	ALBEDO = fog(c * lit * leafy * 1.35, D);
}
