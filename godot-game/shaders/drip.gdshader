// Drops and mist thrown up where water lands, worked out by the graphics chip: each one flies its arc over and over. Size, seconds aloft and how misty sit in the three sizes of its frame.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
varying float a; varying vec2 u; varying float d_;
void vertex() {
	u = UV * 2.0 - 1.0; float size = MODEL_MATRIX[0].x, life = MODEL_MATRIX[1].y, mist = MODEL_MATRIX[2].z - 1.0, c = TIME / life + INSTANCE_CUSTOM.a, t = fract(c) * life, turn_ = floor(c) * 2.399;
	vec3 v0 = INSTANCE_CUSTOM.rgb; float jig = fract(sin(floor(c) * 12.9 + INSTANCE_CUSTOM.a * 78.2) * 4375.5); v0 *= 0.75 + 0.5 * jig;
	vec3 g = vec3(0.0, mist > 0.5 ? -0.5 : -9.8, 0.0), p = MODEL_MATRIX[3].xyz + v0 * t + 0.5 * g * t * t, v = v0 + g * t; d_ = distance(p, CAMERA_POSITION_WORLD);
	if (mist > 0.5) size *= 0.6 + 1.4 * fract(c);
	vec3 f = normalize(p - CAMERA_POSITION_WORLD), d = mist > 0.5 ? vec3(0.0, 1.0, 0.0) : normalize(v + vec3(0.0, 0.001, 0.0)), s = cross(f, d); float l = length(s); s = l > 0.05 ? s / l : normalize(cross(f, vec3(0.0, 0.7, 0.7))); d = normalize(cross(s, f));
	float k = fract(c); a = mist > 0.5 ? 0.11 * smoothstep(0.0, 0.25, k) * (1.0 - k) * smoothstep(0.5, 2.0, d_) : -(1.0 - smoothstep(16.0, 34.0, d_)); if (p.y < MODEL_MATRIX[3].y - 6.0) size = 0.0;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p + (s * u.x + d * u.y * (mist > 0.5 ? 1.0 : 1.0 + 0.5 * length(v) * l)) * size, 1.0); if (abs(a) < 0.004) POSITION = vec4(0.0, 0.0, -9.0, 1.0);
}
void fragment() {
	float d = length(u); if (d > 1.0) discard; vec3 sun_c = m_on > 0.5 ? m_sun : vec3(1.0, 0.95, 0.86), white = open_l * bright * 0.52 + sun_c * bright * 0.16;
	if (a >= 0.0) { ALBEDO = fog(white, d_); ALPHA = a * (1.0 - d) * (1.0 - d * 0.4); }
	else { float h = 1.0 - smoothstep(0.0, 0.5, length(u - vec2(-0.25, 0.35))); ALBEDO = fog(white * mix(0.75, 1.0, d) + h * 0.7 * white, d_); ALPHA = (0.45 + 0.45 * h) * (1.0 - smoothstep(0.6, 1.0, d)) * -a; }
}
