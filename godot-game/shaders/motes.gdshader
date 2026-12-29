// Specks of dust hanging in the light. They fill a block of air that travels with you, bright where a window's light or a candle reaches them, faint in the rest of a room.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
#include "window.gdshaderinc"
uniform vec3 box = vec3(13.0, 7.0, 13.0);
uniform vec3 mid = vec3(0.0);
uniform float strength = 1.15;
uniform vec3 room = vec3(0.0);      // the light in the open room, away from windows; nothing outdoors
varying vec3 col; varying float blur;
void vertex() {
	vec3 r = INSTANCE_CUSTOM.xyz; float k = INSTANCE_CUSTOM.w, t = TIME;
	vec3 p = r * box + vec3(sin(t * 0.13 + k * 40.0) * 0.5 + t * 0.03, sin(t * 0.17 + k * 70.0) * 0.35 - t * 0.016, cos(t * 0.11 + k * 55.0) * 0.5 + t * 0.02);
	p += 0.05 * vec3(sin(t * 0.9 + k * 90.0), sin(t * 1.1 + k * 30.0), cos(t * 0.8 + k * 60.0));
	p = mid + mod(p - mid + box * 0.5, box) - box * 0.5;                 // leaves on one side, comes in on the other
	vec3 v = p - CAMERA_POSITION_WORLD; float d = length(v); v /= d;
	vec3 e = abs(p - mid) / (box * 0.5); float rim = 1.0 - smoothstep(0.75, 1.0, max(e.x, max(e.y, e.z)));
	vec3 c = win_light(p, 3.0);
	if (m_on > 0.5) c = mix(c * m_sun / max(max(m_sun.r, m_sun.b), 0.01), dye(c), m_k.y) * 0.8;
	c = mix(c, vec3(max(c.r, max(c.g, c.b))), 0.35);                       // a glint is paler than the light it catches
	vec3 r_ = room; if (m_on > 0.5) r_ *= mix(vec3(1.0), m_amb / max(max(m_amb.r, m_amb.g), max(m_amb.b, 0.01)), 0.6); if (lamp_n > 0) r_ += min(lamp_light(web(p), vec3(0.0, 0.0, 1.0), 1.0), vec3(0.8)) * step(0.001, room.r) * 0.5;
	c += r_ * step(0.45, fract(k * 13.7)) * 2.2;      // not every speck: the air between beams stays quieter
	float glint = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(t * (0.5 + k * 1.3) + k * 80.0), 5.0);
	float near = smoothstep(1.6, 0.6, d);                                // very close ones go soft and large, like a lens does
	float size = mix(0.0035, 0.0085, fract(k * 7.31)) * (1.0 + 0.5 * near), least = d * 0.0014; float thin = min(1.0, size / least); size = max(size, least);
	blur = near; col = c * glint * rim * thin * strength * smoothstep(0.55, 1.1, d) * exp(-d * 0.10) * mix(1.0, 0.4, near) * 3.2 * (0.7 + 1.2 * pow(max(dot(v, god(sun_l)), 0.0), 3.0));
	if (p.y < 0.03 || max(col.r, max(col.g, col.b)) < 0.004) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	else { vec3 x = normalize(cross(v, vec3(0.0, 1.0, 0.0))), y = cross(x, v); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p + (x * (UV.x * 2.0 - 1.0) + y * (1.0 - UV.y * 2.0)) * size, 1.0); }
}
void fragment() { float l = length(UV * 2.0 - 1.0); ALBEDO = col * mix(exp(-3.5 * l * l), 1.0 - smoothstep(0.6, 1.0, l), blur) * step(l, 1.0); }
