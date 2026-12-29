shader_type spatial;
render_mode unshaded, blend_mul, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() { float d = length(UV * 2.0 - 1.0); ALBEDO = vec3(1.0) - vec3(0.62, 0.66, 0.6) * pow(max(0.0, 1.0 - d), 1.5); }
