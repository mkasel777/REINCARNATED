// Flying water from a splash: each drop is a clear streak along the way it moves; mist is a soft puff.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D seen : hint_screen_texture, repeat_disable, filter_linear;
#include "world.gdshaderinc"
varying float a; varying vec2 u; varying float long_;
void vertex() {
	u = UV * 2.0 - 1.0; vec3 p = MODEL_MATRIX[3].xyz, v = INSTANCE_CUSTOM.rgb; float m = INSTANCE_CUSTOM.a, r = MODEL_MATRIX[0].x, far_ = distance(p, CAMERA_POSITION_WORLD), len = r;
	vec3 f = (p - CAMERA_POSITION_WORLD) / far_, d = m < 0.0 ? normalize(v + vec3(0.0, 0.001, 0.0)) : vec3(0.0, 1.0, 0.0), s = cross(f, d); float l = length(s); s = l > 0.05 ? s / l : normalize(cross(f, vec3(0.0, 0.7, 0.7))); d = normalize(cross(s, f));
	a = m * smoothstep(0.45, 1.3, far_); long_ = 0.0;
	if (m < 0.0) {
		float px = far_ / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5), thin = min(r * 0.30, far_ * 0.0026); r = max(thin, px * 0.75);      // never a big blob in front of the eye, never thinner than the screen can draw
		len = max(r, thin + length(v) * l * 0.010); long_ = clamp(len / r - 1.0, 0.0, 1.0); a = min(m * smoothstep(0.5, 1.6, far_) * clamp(thin / r, 0.0, 1.0) * mix(1.0, 0.7, long_), -0.001);
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p + s * u.x * r + d * u.y * len, 1.0);
}
void fragment() {
	float d = length(u); if (d > 1.0) discard;
	if (a >= 0.0) { ALBEDO = vec3(0.90, 0.95, 0.98) * open_l; ALPHA = a * (1.0 - d) * (1.0 - d * 0.4); }
	else {
		vec3 through = textureLod(seen, SCREEN_UV + vec2(-u.x, u.y) / VIEWPORT_SIZE * 26.0, 0.0).rgb, sky = open_l * bright;
		float glint = 1.0 - smoothstep(0.0, 0.5, length((u - vec2(-0.3, 0.35)) * vec2(1.0, mix(1.0, 0.45, long_))));
		ALBEDO = min(through * mix(1.12, 0.75, smoothstep(-0.8, 0.7, u.y)) + sky * (0.04 + 0.10 * d * d * d) + sky * glint * 0.55, vec3(6.0));
		ALPHA = -a * smoothstep(0.0, 0.35, 1.0 - d * d) * mix(1.0, smoothstep(1.0, 0.1, abs(u.y)), long_);
	}
}
