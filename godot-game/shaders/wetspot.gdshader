// A wet spot on the ground: the stone goes darker, its edge is uneven, the sky shows faintly in it, and it dries from the edge in.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform float clock = 0.0;
varying float age; varying float seed; varying vec3 at;
void vertex() { age = (clock - INSTANCE_CUSTOM.r) / INSTANCE_CUSTOM.g; seed = INSTANCE_CUSTOM.b; at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (age < 0.0 || age > 1.0) discard;
	vec2 p = UV * 2.0 - 1.0; float w = atan(p.y, p.x), edge = 0.62 + 0.10 * sin(w * 2.0 + seed) + 0.07 * sin(w * 3.0 + seed * 2.7) + 0.04 * sin(w * 7.0 + seed * 5.1);
	edge *= mix(0.55, 1.0, smoothstep(0.0, 0.03, age)) * (1.0 - 0.45 * smoothstep(0.35, 1.0, age));
	float k = (1.0 - smoothstep(edge - 0.16, edge, length(p))) * (1.0 - smoothstep(0.45, 1.0, age)), D = distance(at, CAMERA_POSITION_WORLD);
	float f = pow(1.0 - abs(normalize(CAMERA_POSITION_WORLD - at).y), 3.0);
	k *= 1.0 - smoothstep(14.0, 24.0, D);
	ALBEDO = open_l * bright * 0.035 * f * k * (1.0 - smoothstep(0.1, 0.6, age)); ALPHA = 0.30 * k;
}
