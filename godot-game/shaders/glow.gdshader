// Soft light round lamps, butterflies and hiding places. Each one's colour and size come with it.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float soft = 0.0;
varying vec3 col;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz, f = normalize(at - CAMERA_POSITION_WORLD); float r = INSTANCE_CUSTOM.a; col = INSTANCE_CUSTOM.rgb;
	vec3 x = normalize(cross(f, vec3(0.0, 1.0, 0.0))), y = cross(x, f), p = at - f * 0.15 + (x * (UV.x * 2.0 - 1.0) + y * (1.0 - UV.y * 2.0)) * r;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() { float l = length(UV * 2.0 - 1.0), d = max(0.0, 1.0 - l); ALBEDO = col * (soft > 0.0 ? max(0.0, exp(-5.5 * l * l) - 0.0041) : d * d * d); }
