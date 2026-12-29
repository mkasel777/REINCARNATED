// Trees painted in a few flat tones: cool violet shade, muted green, warm gold where the sun lands. Same strokes as the carved stone and the far city.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform int style = 1;
varying vec3 w; varying vec3 n; varying vec3 lit; varying vec2 u; varying vec2 id; varying float d; varying float kind; varying vec3 obj; varying float own;
void vertex() {
	mat3 M = mat3(MODEL_MATRIX); vec3 o = web(MODEL_MATRIX[3].xyz); w = web((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz); vec3 s = vec3(length(M[0]), length(M[1]), length(M[2]));
	n = normalize(web(M * (NORMAL / (s * s)))); u = UV; id = UV2; d = COLOR.r; kind = INSTANCE_CUSTOM.a; obj = VERTEX * s; own = fract(sin(dot(o.xy, vec2(12.9, 78.2))) * 4375.5);
	float leaf = step(UV2.y, 1.5), up = max(w.z - o.z, 0.0); w += vec3(sin(TIME * 0.9 + o.x * 0.7 + o.y), cos(TIME * 0.8 + o.y * 0.8), 0.0) * up * up * 0.0011 + leaf * step(0.5, UV2.y) * n * 0.03 * sin(TIME * 1.9 + UV2.x * 40.0);
	lit = turn(INSTANCE_CUSTOM.rgb) * (1.0 - 0.8 * airy) + airy * vec3(1.0, 1.04, 1.1) * m_amb; lit = lit * 1.15 + open_l * vec3(0.17, 0.19, 0.22) * step(0.01, sky_k) * airy * 5.0; if (lamp_n > 0) lit += lamp_light(w, n, 0.7);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(god(w), 1.0);
}
vec3 pal(float t, float k) {
	vec3 a, b, c, e;
	if (k < 0.5) { a = vec3(0.190, 0.240, 0.350); b = vec3(0.250, 0.400, 0.300); c = vec3(0.530, 0.630, 0.300); e = vec3(0.960, 0.880, 0.500); }          // leaves
	else if (k < 1.5) { a = vec3(0.290, 0.210, 0.420); b = vec3(0.520, 0.360, 0.600); c = vec3(0.790, 0.560, 0.700); e = vec3(1.000, 0.850, 0.760); }     // blossom
	else { a = vec3(0.140, 0.200, 0.310); b = vec3(0.180, 0.330, 0.290); c = vec3(0.400, 0.530, 0.290); e = vec3(0.870, 0.810, 0.440); }                  // cypress
	if (style == 2 && k != 1.0) { a *= vec3(0.85, 0.98, 1.02); b *= vec3(0.86, 1.06, 1.02); c *= vec3(0.94, 1.04, 0.92); }          // deeper pine
	if (style == 3 && k != 1.0) { a = mix(a, vec3(0.30, 0.30, 0.38), 0.5); b = mix(b, vec3(0.43, 0.47, 0.42), 0.55); c = mix(c, vec3(0.66, 0.68, 0.52), 0.55); e = mix(e, vec3(0.95, 0.90, 0.72), 0.5); }     // silver olive
	t = clamp(t, 0.0, 1.0) * 3.0; vec3 q = t < 1.0 ? mix(a, b, smoothstep(0.2, 0.8, t)) : t < 2.0 ? mix(b, c, smoothstep(0.2, 0.8, t - 1.0)) : mix(c, e, smoothstep(0.2, 0.9, t - 2.0)); return pow(q, vec3(2.2));
}
void fragment() {
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u; if (mirror && w.z < 0.03) discard;
	vec3 m = normalize(n), eye = web(CAMERA_POSITION_WORLD); if (mirror) eye.z = -eye.z; if (id.y > 1.5 && dot(m, eye - w) < 0.0) m = -m; float D = distance(eye, w), sun = dot(m, sun_l), t; vec3 c;
	if (id.y > 1.5) {      // bark: long strokes up the stem
		float a = texture(nz, vec2((obj.x + obj.z) * 0.85 + id.x, obj.y * 0.10)).r, b = texture(nz, vec2((obj.x - obj.z) * 2.6, obj.y * 0.34 + id.x)).g; t = 0.34 + 0.42 * smoothstep(-0.1, 0.6, sun) + 0.75 * (a - 0.45) + 0.35 * (b - 0.45) + 0.14 * (id.x - 0.5); t = mix(t, floor(t * 5.0 + 0.5) / 5.0, 0.5);
		c = pow(t < 0.5 ? mix(vec3(0.19, 0.14, 0.21), vec3(0.44, 0.31, 0.27), clamp(t * 2.0, 0.0, 1.0)) : mix(vec3(0.44, 0.31, 0.27), vec3(0.87, 0.69, 0.50), clamp(t * 2.0 - 1.0, 0.0, 1.0)), vec3(2.2)); if (style == 3) c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.05, 1.0, 0.98), 0.45);
	} else {
		float grain = texture(nz, id.y > 0.5 ? vec2(u.x * 0.10 + id.x * 7.0, u.y * 0.55 + id.x * 3.0) : vec2(dot(obj, vec3(0.42, 0.25, 0.18)) + id.x * 5.0, dot(obj, vec3(-0.35, 1.30, 0.6)) + id.x)).r - 0.45;
		if (id.y > 0.5) {      // a brush mark: ragged at the ends, frayed along the sides
			float fray = texture(nz, vec2(u.x * 0.16 + id.x * 11.0, id.x * 5.0 + step(0.0, u.y) * 0.4)).g, tip = texture(nz, vec2(u.y * 0.75 + id.x * 9.0, id.x)).r;
			float lod = clamp(D / 60.0, 0.0, 1.0) * 0.3; if (abs(u.x) > 1.18 - 0.95 * abs(tip - 0.25) + lod || abs(u.y) > 1.12 - 0.62 * fray + lod) discard;
		}
		t = 0.10 + 0.38 * d + 0.50 * smoothstep(-0.10, 0.75, sun) * mix(0.55, 1.0, d) + 0.17 * m.z + 0.55 * grain + 0.17 * (id.x - 0.5);
		if (id.y > 0.5) t += (texture(nz, vec2(u.x * 0.035 + id.x * 13.0, u.y * 1.35 + id.x * 4.0)).g - 0.45) * 0.75 * exp(-D * 0.05);      // hairs of the brush, seen close
		if (id.y < 0.5) {      // a cut plane: thin light along its upper edges
			vec3 q = vec3(u, 1.0 - u.x - u.y); float e = min(q.x, min(q.y, q.z)), line = 1.0 - smoothstep(0.0, max(fwidth(e) * 1.3, 0.022), e + grain * 0.03); if (style == 1) t += line * 0.17 * smoothstep(-0.2, 0.6, m.z + sun * 0.5) * exp(-D * 0.02);
		}
		t = mix(t, floor(t * 6.0 + 0.5) / 6.0, 0.6); c = pal(t, kind); c *= mix(vec3(0.94, 0.99, 1.06), vec3(1.08, 1.0, 0.90), own);
	}
	ALBEDO = fog(c * max(lit, 0.75 * vec3(dot(lit, vec3(0.33)))) * leafy * 1.35, D);
}
