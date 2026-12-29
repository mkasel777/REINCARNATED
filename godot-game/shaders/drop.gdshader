// A drop of clear water. Hanging, it is a small pear; falling, the eye sees it as a thin streak. What stands behind shows through it upside down.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D seen : hint_screen_texture, repeat_disable, filter_linear;
#include "world.gdshaderinc"
varying float a; varying vec2 u; varying float long_; varying float far_;
void vertex() {
	u = UV * 2.0 - 1.0; u.y = -u.y; vec3 p = MODEL_MATRIX[3].xyz, v = INSTANCE_CUSTOM.rgb; float hang = INSTANCE_CUSTOM.a, r = length(MODEL_MATRIX[0].xyz);
	far_ = distance(p, CAMERA_POSITION_WORLD); vec3 f = (p - CAMERA_POSITION_WORLD) / far_, d = normalize(v + vec3(0.0, -0.001, 0.0)), s = cross(f, d); float l = length(s);
	s = l > 0.05 ? s / l : normalize(cross(f, vec3(0.0, 0.7, 0.7))); d = normalize(cross(s, f)); if (dot(d, v) < 0.0) d = -d;
	float px = far_ / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5), wide = max(r, px * 0.75);           // never thinner than the screen can draw, only fainter
	float len = hang > 0.0 ? wide * hang : max(wide, r + length(v) * l * 0.013);                             // as far as it falls while the eye is open
	long_ = hang > 0.0 ? 0.0 : clamp(len / wide - 1.0, 0.0, 1.0);
	a = clamp(r / wide, 0.0, 1.0) * mix(1.0, 0.55, long_) * smoothstep(0.35, 0.8, far_) * (1.0 - smoothstep(14.0, 24.0, far_));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p + s * u.x * wide + d * u.y * len, 1.0);
}
void fragment() {
	float d = length(u); if (d > 1.0) discard;
	float k = 1.0 - d * d; vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 through = textureLod(seen, SCREEN_UV + vec2(-u.x, u.y) * px * 26.0, 0.0).rgb;
	vec3 sky = open_l * bright; float glint = 1.0 - smoothstep(0.0, 0.5, length((u - vec2(-0.3, -0.35)) * vec2(1.0, mix(1.0, 0.45, long_))));
	vec3 c = through * mix(0.72, 1.12, smoothstep(-0.7, 0.8, u.y)) + sky * (0.015 + 0.07 * d * d * d) + sky * glint * 0.45;
	ALBEDO = min(fog(c, far_), vec3(6.0)); ALPHA = a * smoothstep(0.0, 0.35, k) * mix(1.0, smoothstep(1.0, 0.1, abs(u.y)), long_);
}
