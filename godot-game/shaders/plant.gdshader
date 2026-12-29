// Full plant models near you, and butterflies.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D ramp : repeat_disable, filter_linear;
uniform bool atlas = false;    // being photographed for the far-away pictures
uniform bool wing = false;
uniform float wide = 1.0;
varying vec3 c; varying vec3 w; varying vec3 wn; varying float tr; varying vec4 X;
void vertex() {
	float rnd = fract(INSTANCE_CUSTOM.a * 0.4999), gd = step(1.0, INSTANCE_CUSTOM.a * 0.4999); rnd *= 2.0;
	vec4 r = textureLod(ramp, vec2(0.06 + 0.88 * clamp(rnd * 0.82 + UV.y * 0.22, 0.0, 1.0), UV.x), 0.0); X = vec4(UV2, COLOR.g, COLOR.b); tr = r.a;
	float ao = COLOR.r, jit = X.w > 0.0 ? 0.90 + 0.20 * X.z : 0.80 + 0.36 * fract(floor(UV.y * 255.0 + 0.5) * 0.137); vec3 col = pow(r.rgb, vec3(2.2)) * jit;
	vec3 rest = VERTEX;
	if (atlas) { vec3 n = web(NORMAL); c = col * mix(0.45, 1.05, ao) * (0.78 + 0.22 * n.z + 0.12 * n.x); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0); }
	else {
		if (wing) {
			X = vec4(length(VERTEX.xz), 0.0, 0.0, 0.0);
			if (abs(VERTEX.x) > 0.004) { float a = 0.15 + 0.95 * sin(TIME * (24.0 + 10.0 * rnd) + rnd * 40.0) * (0.75 + 0.25 * sin(TIME * 1.7 + rnd * 9.0)), s = sign(VERTEX.x), l = length(VERTEX.xy); VERTEX.x = s * l * cos(a); VERTEX.y = l * sin(a); }
		}
		mat3 M = mat3(MODEL_MATRIX); vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 s = vec3(length(M[0]), length(M[1]), length(M[2]));
		wn = web(normalize(M * (NORMAL / max(s * s, vec3(0.0025))))); vec3 o = web(MODEL_MATRIX[3].xyz); float up = min(abs(rest.y * s.y), 1.6);
		w = web(p); if (!wing) { vec2 off = breeze(o.xy) * 0.045 * up; if (o.z < 0.6 || airy < 0.01) off += aside(o, 0.25 * min(s.y, 1.0), 8) * 0.30 * up; w.xy += off; w.z -= dot(off, off) / max(2.0 * up, 0.05); } VERTEX = (VIEW_MATRIX * vec4(god(w), 1.0)).xyz;
		vec3 lit = turn(pow(INSTANCE_CUSTOM.rgb, vec3(2.2))) * (1.0 - 0.8 * airy) + airy * vec3(1.0, 1.04, 1.1) * m_amb; if (lamp_n > 0) lit += lamp_light(w, wn, 0.5);
		c = calm(col, leafy * lit * mix(0.42, 1.08, ao), gd);
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	}
}
float line(float s, float t) { float f = fwidth(s); return (1.0 - smoothstep(t, t + max(f, 0.06), abs(fract(s) - 0.5))) * (1.0 - smoothstep(0.25, 0.6, f)); }
// Petal veins, darker throat, pale rim, leaf ribs, foxglove freckles.
vec3 detail(vec4 x) {
	float u = x.x * 2.0 - 1.0, t = x.y, a = abs(u); if (x.w < 0.25) return vec3(1.0);
	if (x.w < 0.47) { float rib = 1.0 - smoothstep(0.04, 0.04 + max(fwidth(u), 0.05), a); return vec3(mix(0.80, 1.08, t)) * (1.0 - 0.16 * line(t * 7.0 - a * 1.6, 0.07)) * (1.0 + 0.22 * rib) * (1.0 - 0.10 * step(0.0, u)); }
	if (x.w < 0.7) return mix(vec3(0.62, 0.58, 0.70), vec3(1.10), smoothstep(0.0, 0.55, t)) * (1.0 - 0.15 * line(u * (3.0 + 1.5 * t), 0.08) * smoothstep(0.05, 0.3, t)) * (1.0 + 0.14 * smoothstep(0.70, 1.0, a) * t);
	vec2 g = vec2(x.x * 9.0, t * 7.0), q = fract(g) - 0.5; float dt = (1.0 - smoothstep(0.16, 0.30, length(q))) * (1.0 - smoothstep(0.3, 0.7, max(fwidth(g.x), fwidth(g.y)))) * step(0.45, fract(sin(dot(floor(g), vec2(12.9, 78.2))) * 43758.5)) * smoothstep(0.3, 0.5, t) * (1.0 - smoothstep(0.88, 0.98, t));
	return vec3(mix(0.74, 1.14, t)) * mix(vec3(1.0), vec3(0.50, 0.25, 0.42), dt * 0.8);
}
void fragment() {
	vec3 q = wing ? c : c * detail(X);
	if (atlas) ALBEDO = q;
	else {
		vec3 eye = web(CAMERA_POSITION_WORLD); if ((CAMERA_VISIBLE_LAYERS & 2u) == 0u) { if (w.z < 0.03) discard; eye.z = -eye.z; }
		vec3 V = eye - w, n = normalize(wn); float D = length(V); if (dot(n, V) < 0.0) n = -n; float d = dot(n, sun_l), f = max(dot(n, V / D), 0.0);
		vec3 k = q * (0.72 + 0.55 * max(d, 0.0) + tr * 0.85 * max(-d, 0.0) + 0.12 * n.z); if (X.w > 0.47) k *= 1.0 + 0.35 * pow(1.0 - f, 3.0) - 0.10 * f;
		if (wing) { float g = clamp(dot(q, vec3(0.4, 0.4, 0.2)) * 14.0 - 0.25, 0.0, 1.0); k = mix(vec3(0.10, 0.07, 0.04), mix(vec3(0.98, 0.97, 0.93), vec3(1.0, 0.76, 0.20), smoothstep(0.12, 0.80, X.x / wide)), g) * (0.85 + 0.15 * dot(k, vec3(0.33))); }
		ALBEDO = fog(k, D);
	}
}
