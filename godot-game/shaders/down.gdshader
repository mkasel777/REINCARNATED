// One step of the soft glow: smaller and blurrier; the first step keeps only what is bright.
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform float cut = 0.0;
uniform float wide = 2.0;     // how many times smaller this step is
void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * wide * 0.5; vec3 c = vec3(0.0);
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) c += min(texture(TEXTURE, UV + vec2(float(x), float(y)) * px).rgb, vec3(12.0)) * (x == 0 ? 2.0 : 1.0) * (y == 0 ? 2.0 : 1.0);
	c /= 16.0; if (cut > 0.0) c *= smoothstep(cut, cut * 3.0, max(max(c.r, c.g), c.b));
	COLOR = vec4(c, 1.0);
}
