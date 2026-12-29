// The heart of a clipped hedge: bulging cushions, in deep shade behind the sprays; far away it carries the whole picture.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
#include "hedge.gdshaderinc"
uniform sampler2D leaves : repeat_enable, filter_linear_mipmap_anisotropic;      // r fold of the leaf, g its own number (tools/shape_paint.gd)
varying vec3 w; varying vec3 n; varying vec3 e;
void vertex() { w = web((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz); n = web(NORMAL); e = falls(UV2, w, n); }
void fragment() {
	vec3 eye = web(CAMERA_POSITION_WORLD); float D = distance(eye, w); vec4 q = texture(leaves, UV / 2.4); float away = smoothstep(NEAR_END - 6.0, FAR_END - 4.0, D);
	float t = COLOR.r + 0.16 * dot(normalize(n), sun_l) + 0.22 * (q.g - 0.5) + 0.05; vec3 c = greens(mix(t * 0.55, t, away)) * mix(0.50 + 0.45 * q.r, 0.62 + 0.62 * q.r, away);
	if (COLOR.g > 0.25 && COLOR.g < 0.75) { float g = texture(nz, UV * 0.9).r, f = step(0.56, texture(nz, UV * 2.3 + 0.4).r); c = pow(mix(mix(vec3(0.165, 0.135, 0.125), vec3(0.265, 0.220, 0.180), smoothstep(0.35, 0.65, g)), vec3(0.20, 0.27, 0.15), f * 0.85), vec3(2.2)) * mix(0.45, 1.0, COLOR.r); }      // earth, mossy, in shade under the leaves
	else if (COLOR.g > 0.5) c = pow(mix(vec3(0.13, 0.10, 0.10), vec3(0.27, 0.21, 0.175), clamp(0.5 + 0.5 * dot(normalize(n), normalize(sun_l + vec3(0.0, 0.0, 0.4))), 0.0, 1.0)), vec3(2.2)) * mix(0.75, 0.35, smoothstep(0.15, 0.45, w.z));      // stems
	ALBEDO = fog(calm(c, e * 1.45, 0.0), D);
}
