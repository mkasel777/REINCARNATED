// Sunlight or moonlight falling in through one window.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D map : source_color, repeat_disable, filter_linear_mipmap;
uniform float arch = 0.45;
uniform float k = 1.0;
varying vec3 wg;
void vertex() { wg = VERTEX; }
void fragment() {
	vec3 w = web(wg); float f = COLOR.r; vec2 u = UV; float x = abs(u.x * 2.0 - 1.0), top = u.y > arch ? length(vec2(x, (u.y - arch) / max(1.0 - arch, 0.01))) : x;
	float e = (1.0 - smoothstep(0.80 - 0.35 * f, 1.0, top)) * smoothstep(0.0, 0.08 + 0.2 * f, u.y);
	vec3 c = textureLod(map, vec2(u.x, 1.0 - u.y), 3.2 + 2.0 * f).rgb; float g = max(max(c.r, c.g), c.b); c = mix(vec3(g), c, 1.45);
	if (m_on > 0.5) c = mix(c * mix(vec3(1.0), m_sun / max(m_sun.r, m_sun.b), 0.6), dye(max(c, vec3(0.0))), m_k.y);
	float d = 0.65 + 0.7 * texture(nz, w.xy * 0.05 + vec2(w.z * 0.07, TIME * 0.006)).r; c = max(c, vec3(0.0));
	ALBEDO = c * c * k * beam_k * e * (1.0 - f) * (1.0 - f * 0.4) * d * smoothstep(0.6, 5.0, distance(CAMERA_POSITION_WORLD, wg));
}
