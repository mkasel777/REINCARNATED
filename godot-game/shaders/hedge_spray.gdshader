// Sprays of hedge leaves. One spray is one shape: one tone and one light for all its leaves; the leaves themselves only add a fold and a touch of their own.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
#include "hedge.gdshaderinc"
varying vec3 w; varying vec3 e; varying float t; varying flat float own; varying flat float id_;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz, z = normalize(MODEL_MATRIX[2].xyz), V = CAMERA_POSITION_WORLD - o; float D = length(V), id = INSTANCE_CUSTOM.a;
	float k = 1.0 - smoothstep(0.0, 5.0, D - mix(NEAR_END, FAR_END - 5.0, id)); if (dot(z, V / D) < mix(-0.30, -0.72, smoothstep(0.15, 0.55, z.y))) k = 0.0;
	if (k <= 0.0) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); w = vec3(0.0); e = vec3(0.0); t = 0.0; own = 0.0; id_ = 0.0; }      // too far, or on the other side: nothing more to work out
	else {
	id_ = id; vec3 v = VERTEX;
	if (UV.y > -0.5) {      // no two sprays alike: each leaf its own size and lean, some gone
		float s = COLOR.g, h = fract(sin(id * 91.7 + COLOR.r * 47.3) * 4375.5), g = fract(h * 13.7), a = (g - 0.5) * 1.1; vec3 o_ = vec3(0.05 * sin(s * 3.0), s * 0.80, 0.30 * sin(s * 2.2) - 0.20 * s * s), d = v - o_;
		d.xy = vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a)); d.z += (h - 0.5) * 0.7 * length(d.xy); v = o_ + d * (h < 0.10 ? 0.0 : 0.62 + 0.55 * g);
	}
	 v.z += 0.10 * (id - 0.5) * v.y * v.y; vec3 at = o + mat3(MODEL_MATRIX) * v * k; w = web(at);
	vec2 off = breeze(w.xy) * 0.022 * v.y + 0.006 * sin(TIME * 2.1 + id * 40.0) * v.y; w.xy += off;
	vec3 n = normalize(web(z)); e = falls(INSTANCE_CUSTOM.xy, w, n); own = COLOR.r;
	t = INSTANCE_CUSTOM.z + 0.20 * dot(n, sun_l);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(god(w), 1.0);
	}
}
void fragment() {
	float D = distance(web(CAMERA_POSITION_WORLD), w), close = 1.0 - smoothstep(5.0, 20.0, D); vec3 c;
	if (UV.y < -0.5) c = pow(vec3(0.25, 0.23, 0.15), vec3(2.2));      // stem
	else {
		float mine = fract(sin(id_ * 57.1 + own * 83.9) * 2371.3), side_ = step(0.5, UV.x), off = abs(UV.x - 0.5); vec2 p = vec2(UV.x * 0.5, UV.y) * 0.30 + vec2(mine, own) * 7.0;
		c = greens(t + (mine > 0.80 ? 0.13 : mine < 0.22 ? -0.13 : 0.0));      // most leaves keep the spray's colour, some fall a step to either side
		// the leaf's own surface: blotches, grain, veins, a dry rim, a nibble here and there
		float blot = texture(nz, p).r, grain = texture(nz, p * 5.0 + 0.3).r, rim = off / max(0.02, 0.5 * sin(3.1416 * pow(clamp(UV.y, 0.02, 0.98), 0.75))), v_ = fract((UV.y - off * 0.8) * 7.0), px = fwidth(UV.y) * 7.0;
		c *= 1.0 + (0.34 * (blot - 0.5) + 0.42 * (grain - 0.5)) * mix(0.55, 1.0, close); c *= 0.93 + 0.14 * side_;
		c *= 1.0 + close * (0.34 * (1.0 - smoothstep(0.015, 0.050, off)) - 0.24 * (1.0 - smoothstep(0.05, 0.16 + px, min(v_, 1.0 - v_))) * smoothstep(0.02, 0.08, off));
		c = mix(c, c * vec3(1.35, 1.12, 0.72), smoothstep(0.60, 0.72, blot) * 0.55);      // a yellowed patch
		c *= mix(1.0, 0.74, close * smoothstep(0.72, 0.98, rim + 0.35 * (grain - 0.5)));
		if (close > 0.3 && mine > 0.45 && rim > 0.78 && grain > 0.56) discard;
	}
	ALBEDO = fog(calm(c, e * 1.45, 0.0), D);
}
