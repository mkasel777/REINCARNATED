// The island's trees: painted leaf sprays on real branches. Cool shade inside, silver green, warm where the sun lands and where it shines through.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D sprays : repeat_disable, filter_linear_mipmap_anisotropic;     // tone, each leaf's own number, twig, cover
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
instance uniform vec4 own = vec4(0.4, 0.4, 0.4, 0.0);      // light that falls on this tree; w: 0 leaves, 1 blossom, 2 cypress
varying vec3 w; varying vec3 n; varying vec3 lit; varying vec2 u; varying vec3 id; varying float tint;
void vertex() {
	mat3 M = mat3(MODEL_MATRIX); vec3 o = web(MODEL_MATRIX[3].xyz), s = vec3(length(M[0]), length(M[1]), length(M[2])); w = web((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz); n = normalize(web(M * (NORMAL / (s * s)))); u = UV; id = vec3(UV2, COLOR.r);
	bool leaf = UV2.y > 2.5; if (own.w == 1.0 && leaf && u.y < 0.5) { u.y += 0.5; if (u.x > 0.5) u.x -= 0.5; }
	float up = max(w.z - o.z, 0.0); w += vec3(sin(TIME * 0.9 + o.x * 0.7 + o.y), cos(TIME * 0.8 + o.y * 0.8), 0.0) * up * up * 0.0011; if (leaf) w += (n * sin(TIME * 1.7 + UV2.x * 40.0) + vec3(0.0, 0.0, 0.6) * sin(TIME * 2.6 + UV2.x * 71.0)) * 0.035 * COLOR.g;
	tint = fract(sin(dot(o.xy, vec2(12.9, 78.2))) * 4375.5);
	lit = turn(own.rgb) * (1.0 - 0.8 * airy) + airy * vec3(1.0, 1.04, 1.1) * m_amb; lit = lit * 1.15 + open_l * vec3(0.17, 0.19, 0.22) * step(0.01, sky_k) * airy * 5.0; lit = max(lit, 0.75 * vec3(dot(lit, vec3(0.33)))); if (lamp_n > 0) lit += lamp_light(w, n, 0.7);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(god(w), 1.0);
}
vec3 pal(float t, float k, float g) {
	vec3 a, b, c, e;
	if (k < 0.5) { a = vec3(0.180, 0.215, 0.310); b = vec3(0.285, 0.385, 0.320); c = vec3(0.545, 0.620, 0.400); e = vec3(0.945, 0.895, 0.620); b = mix(b, g < 0.5 ? vec3(0.300, 0.400, 0.390) : vec3(0.370, 0.410, 0.250), 0.5); c = mix(c, g < 0.33 ? vec3(0.600, 0.680, 0.590) : g < 0.85 ? vec3(0.500, 0.620, 0.330) : vec3(0.760, 0.620, 0.330), 0.6); }
	else if (k < 1.5) { a = vec3(0.250, 0.190, 0.390); b = vec3(0.500, 0.360, 0.610); c = vec3(0.780, 0.590, 0.760); e = vec3(1.000, 0.880, 0.840); b = mix(b, vec3(0.42, 0.36, 0.68), g * 0.6); c = mix(c, g < 0.5 ? vec3(0.70, 0.58, 0.86) : vec3(0.90, 0.60, 0.70), 0.5); }
	else { a = vec3(0.140, 0.190, 0.250); b = vec3(0.215, 0.325, 0.245); c = vec3(0.430, 0.520, 0.290); e = vec3(0.880, 0.830, 0.500); b = mix(b, vec3(0.24, 0.33, 0.24), g * 0.5); c = mix(c, g > 0.8 ? vec3(0.58, 0.53, 0.31) : vec3(0.42, 0.54, 0.34), 0.5); }
	t = clamp(t, 0.0, 1.0) * 3.0; vec3 q = t < 1.0 ? mix(a, b, smoothstep(0.1, 0.9, t)) : t < 2.0 ? mix(b, c, smoothstep(0.1, 0.9, t - 1.0)) : mix(c, e, smoothstep(0.1, 0.9, t - 2.0)); return pow(q, vec3(2.2));
}
void fragment() {
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u; if (mirror && w.z < 0.03) discard;
	vec3 m = normalize(n), eye = web(CAMERA_POSITION_WORLD); if (mirror) eye.z = -eye.z; vec3 V = eye - w; float D = length(V), sun = dot(m, sun_l), t; V /= D; vec3 c;
	if (id.y < 2.5) {      // bark
		vec3 b = texture(bark, u).rgb; float l = dot(b, vec3(0.3, 0.59, 0.11)), a = texture(nz, u * vec2(0.23, 0.11) + id.x).r - 0.45; t = 0.36 + 0.40 * smoothstep(-0.35, 0.75, sun) + 0.10 * id.z + 4.2 * (l - textureLod(bark, u, 8.0).r * 0.42) + 0.6 * a;
		c = pow(t < 0.5 ? mix(vec3(0.165, 0.140, 0.205), vec3(0.420, 0.345, 0.325), clamp(t * 2.0, 0.0, 1.0)) : mix(vec3(0.420, 0.345, 0.325), vec3(0.860, 0.760, 0.630), clamp(t * 2.0 - 1.0, 0.0, 1.0)), vec3(2.2)); c = mix(c, c * vec3(0.78, 1.02, 0.72), smoothstep(0.02, 0.16, a) * 0.6);      // a little moss
	} else {
		vec4 q = texture(sprays, u, -0.7); vec2 z = vec2(textureSize(sprays, 0)), a = dFdx(u) * z, b = dFdy(u) * z; float lod = max(0.0, 0.5 * log2(max(dot(a, a), dot(b, b)))); if (q.a * (1.0 + lod * 0.30) < 0.42) discard;
		float d = id.z, through = pow(max(dot(-V, sun_l), 0.0), 3.0) * d; t = 0.09 + 0.27 * d + 0.36 * smoothstep(-0.25, 0.85, sun) * mix(0.45, 1.0, d) + 0.11 * m.z + 0.95 * (q.r - 0.44) + 0.10 * (id.x - 0.5) + 0.16 * through;
		t = mix(t, floor(t * 9.0 + 0.5) / 9.0, 0.30); c = pal(t, own.w, fract(q.g + id.x * 0.35)); c = mix(c, pow(vec3(0.36, 0.29, 0.28), vec3(2.2)), smoothstep(0.5, 0.9, q.b)); c *= mix(vec3(0.93, 0.99, 1.07), vec3(1.08, 1.0, 0.89), tint); c += c * vec3(0.55, 0.42, 0.10) * through;
	}
	ALBEDO = fog(c * lit * leafy * 1.35, D);
}
