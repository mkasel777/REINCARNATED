// Stained glass in a wall: a room, or the outdoors, glimmers through it. Drawn with the walls, so water can mirror it.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "glass.gdshaderinc"
void fragment() {
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u; vec3 w = web(wg), eye = web(CAMERA_POSITION_WORLD); if (mirror) { if (w.z < 0.03) discard; eye.z = -eye.z; }
	vec3 V = eye - w, n = normalize(web(wn) + 1e-5); float D = length(V); V /= D; if (dot(n, V) < 0.0) n = -n; vec2 uv = vec2(UV.x, 1.0 - UV.y); bool open = airy > 0.01;
	vec3 B = vec3(0.0, 0.0, 1.0), T = normalize(cross(B, n) + 1e-4); B = cross(n, T); vec4 q = cell(uv); vec2 lean; vec3 rip = bent(q, uv, vec2(textureSize(lead, 0)) / fine, lean), I = normalize(-V + (T * lean.x + B * lean.y) * 1.3), back = room > 0.5 ? inside(w, I, n) : yard(w, I, n);
	ALBEDO = min(fog(leaded(uv, w, V, D, n, vec4(back, 1.0), q, rip, lean, T, B, open), D * 0.6), vec3(40.0));
}
