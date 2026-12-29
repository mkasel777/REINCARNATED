// A person's shadow, laid flat on the floor away from the sun. The stencil keeps overlapping limbs from darkening it twice.
shader_type spatial;
render_mode unshaded, blend_mul, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
stencil_mode read, write, compare_not_equal, 1;
instance uniform vec3 way = vec3(0.3, 1.0, 0.2);
instance uniform float floor_y = 0.0;
instance uniform vec3 shade = vec3(0.6);
varying float up;
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; up = max(0.0, p.y - floor_y); p -= way * (up / max(way.y, 0.35)); p.y = floor_y + 0.012;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() { ALBEDO = mix(shade, vec3(1.0), smoothstep(0.6, 2.2, up) * 0.7); }
