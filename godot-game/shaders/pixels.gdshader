// Lies like a thin coat over a person and redraws what is under it in small squares, so skin, hair and outline
// step like pixels while the place behind stays smooth.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float mm = 3.0;        // size of a square on the body, so near and far have equally many
uniform float steps = 0.0;     // how many shades of each colour, 0 for all
varying flat float size;       // the same in dots of the 3D picture
varying flat vec2 hold;        // the squares move along with the person
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 chest = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + vec3(0.0, 1.3, 0.0), 1.0), on = PROJECTION_MATRIX * chest;
	size = max(1.0, mm * 0.001 * PROJECTION_MATRIX[0][0] * VIEWPORT_SIZE.x * 0.5 / max(-chest.z, 0.3));
	hold = on.w > 0.1 ? floor((vec2(on.x, on.y) / on.w * 0.5 + 0.5) * VIEWPORT_SIZE) : vec2(0.0);
	vec4 c = PROJECTION_MATRIX * v, near = PROJECTION_MATRIX * vec4(v.xyz * (1.0 - min(0.05 / length(v.xyz), 0.5)), 1.0);
	vec2 out_ = (PROJECTION_MATRIX * vec4(normalize(MODELVIEW_NORMAL_MATRIX * NORMAL), 0.0)).xy;
	c.xy += out_ / max(length(out_), 0.0001) * size * 2.0 / VIEWPORT_SIZE * c.w;
	c.z = near.z / near.w * c.w;     // a little nearer, so a smile or a blink never pokes through
	POSITION = c;
}
void fragment() {
	vec2 at = floor(floor((FRAGCOORD.xy - hold) / size) * size + size * 0.5 + hold) + 0.5;
	vec3 k = textureLod(screen, at / VIEWPORT_SIZE, 0.0).rgb;
	if (steps > 0.0) { vec3 g = pow(max(k, 0.0), vec3(0.4545)); k = pow(floor(g * steps + 0.5) / steps, vec3(2.2)); }
	ALBEDO = k;
}
