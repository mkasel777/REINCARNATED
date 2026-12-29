// Ivy, vine by vine: it comes out over the ledge, hangs or creeps, every leaf its own.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D vines : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D drapes : source_color, repeat_disable, filter_linear_mipmap_anisotropic;      // whole curtains (tools/shape_paint.gd)
uniform float rng = 12.0;
varying vec3 w; varying vec3 c; varying vec2 q; varying flat float cell; varying flat float shade_; varying float depth_;
void vertex() {
	bool sheet = INSTANCE_CUSTOM.a > 19.5;
	// custom a: whole part = strip (6, 7: crowns; +8 creeps on the wall), rest = how far back it hangs
	float a = INSTANCE_CUSTOM.a; float k = floor(a); bool creeps = k > 7.5; cell = creeps ? k - 8.0 : k; shade_ = fract(a);
	float len = length(MODEL_MATRIX[1].xyz), down = 1.0 - UV.y; down = UV.y; vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, out_ = normalize(MODEL_MATRIX[2].xyz);
	bool crown = cell > 5.5; float m = down * len;
	if (sheet) { cell = k; float b = sin(UV.x * 3.1416); at += out_ * (0.04 + 0.12 * b * smoothstep(0.0, 0.2, UV.y) * (1.0 - 0.6 * UV.y) + 0.05 * sin(UV.x * 9.0 + k * 2.0) * UV.y - 0.12 * smoothstep(0.12, 0.0, UV.y)); }
	else if (!crown) at += out_ * (creeps ? 0.02 : 0.10 * (1.0 - exp(-m * 7.0)) - 0.07 + 0.05 * sin(m * 2.6 + a * 40.0) * smoothstep(0.1, 0.8, m));      // bends over the edge, then falls
	q = vec2(UV.x, crown ? UV.y * 0.25 : 0.965 - (1.0 - UV.y) * min(len / 2.0, 0.96)); depth_ = m; if (sheet) q = k < 21.5 ? vec2((k - 20.0 + mix(0.004, 0.996, UV.x)) * 0.5, UV.y * 0.498) : vec2((k - 22.0 + mix(0.006, 0.994, UV.x)) * 0.25, 0.502 + UV.y * 0.497);
	w = web(at); float up = creeps || crown ? 0.10 : min(m, 1.6); vec2 off = breeze(w.xy) * 0.045 * up; w.xy += off;
	vec3 lit = turn(pow(INSTANCE_CUSTOM.rgb, vec3(2.2)) * rng) * (1.0 - 0.8 * airy) + airy * vec3(1.0, 1.04, 1.1) * m_amb; if (lamp_n > 0) lit += lamp_light(w, vec3(0.0, 0.0, 1.0), 1.0);
	c = leafy * lit; POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(god(w), 1.0);
}
void fragment() {
	bool sheet = cell > 19.5;
	vec2 u = sheet ? q : vec2((cell + 0.01 + q.x * 0.98) / 8.0, q.y); vec4 t = sheet ? texture(drapes, u, -0.6) : texture(vines, u, -0.7); vec2 z = vec2(textureSize(vines, 0)), a = dFdx(u) * z, b = dFdy(u) * z; float lod = max(0.0, 0.5 * log2(max(dot(a, a), dot(b, b))));
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u; if (t.a * (1.0 + lod * 0.32) < 0.42 || (mirror && w.z < 0.03)) discard;
	vec3 eye = web(CAMERA_POSITION_WORLD); if (mirror) eye.z = -eye.z;
	ALBEDO = fog(calm(sheet ? t.rgb * mix(1.22, 1.0, shade_) : t.rgb * mix(0.80, 0.40, shade_) * (cell > 5.5 ? 1.0 : mix(0.62, 1.0, smoothstep(0.0, 0.35, depth_))), c * 1.05, 0.0), distance(eye, w));
}
