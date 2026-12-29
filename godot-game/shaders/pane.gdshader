// Stained glass you can really see through: what stands behind it shows, bent and tinted by each pane.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_always, shadows_disabled, fog_disabled;
#include "glass.gdshaderinc"
uniform sampler2D seen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
void fragment() {
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u; vec3 w = web(wg), eye = web(CAMERA_POSITION_WORLD); if (mirror) { if (w.z < 0.03) discard; eye.z = -eye.z; }
	vec3 V = eye - w, n = normalize(web(wn) + 1e-5); float D = length(V); V /= D; if (dot(n, V) < 0.0) n = -n; vec2 uv = vec2(UV.x, 1.0 - UV.y); bool open = airy > 0.01;
	vec3 B = vec3(0.0, 0.0, 1.0), T = normalize(cross(B, n) + 1e-4); B = cross(n, T); vec4 q = cell(uv); vec2 lean; vec3 rip = bent(q, uv, vec2(textureSize(lead, 0)) / fine, lean);
	vec3 back;
	if (open) { vec2 s = SCREEN_UV + lean * vec2(0.55, 0.75) / (1.0 + D * 0.22), px = vec2(3.2, 3.2) / VIEWPORT_SIZE / (1.0 + D * 0.05); back = vec3(0.0); for (int i = 0; i < 5; i++) back += textureLod(seen, s + px * (vec2(float(i % 3), float(i / 3)) - vec2(1.0, 0.4)), 1.6).rgb; back = min(back / 5.0, vec3(4.0)); back = back * 1.05 + 0.10; }
	else back = yard(w, normalize(-V + (T * lean.x + B * lean.y) * 1.3), n);
	ALBEDO = min(fog(leaded(uv, w, V, D, n, vec4(back, 1.0), q, rip, lean, T, B, open), D * 0.6), vec3(40.0));
}
