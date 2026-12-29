// See-through curtains and falling water.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform sampler2D map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D map_edge : source_color, repeat_disable, filter_linear_mipmap;   // the same picture, for windows that must not repeat
uniform sampler2D lm : repeat_disable, filter_linear;
uniform sampler2D refl : repeat_disable, filter_linear, hint_default_transparent;
uniform vec3 tint = vec3(1.0);
uniform int mode = 0;     // 0 light from the map, 1 light from the corners, 2 lit by the sky
uniform int kind = 0;     // 0 solid 2 stained glass 3 glowing 4 water 5 sheer cloth 6 falling water
uniform int surf = 0;     // 0 plain 1 stone 2 polished 3 cloth 4 wood
uniform float edge = 0.0;
uniform float pane = 0.0;
uniform float k = 1.0;
uniform float op = 1.0;
uniform float gloss = 0.0;
uniform float metal = 0.0;
uniform float rng = 12.0;
uniform float lawn = 0.0;
varying vec3 wg; varying vec3 wn; varying vec4 vc;
void vertex() { wg = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = mat3(MODEL_MATRIX) * NORMAL; vc = COLOR; }
vec4 pic(vec2 t) { t.y = 1.0 - t.y; return edge > 0.5 ? texture(map_edge, t) : texture(map, t); }

void fragment() {
	vec3 w = web(wg), eye = web(CAMERA_POSITION_WORLD); if ((CAMERA_VISIBLE_LAYERS & 2u) == 0u) { if (w.z < 0.03) discard; eye.z = -eye.z; }
	vec3 V = eye - w; float D = length(V); vec3 n = normalize(web(wn) + 1e-5); if (dot(n, V) < 0.0) n = -n;
	if (kind == 6) { vec4 f = pic(UV + vec2(0.0, TIME * 0.55)); ALBEDO = fog(f.rgb * vec3(0.50, 0.86, 0.95) * bright * open_l, D); ALPHA = f.a * 0.9; }
	else {
		vec3 irr = mode == 0 ? turn(pow(texture(lm, vec2(UV2.x, 1.0 - UV2.y)).rgb, vec3(2.2)) * rng) : mode == 1 ? turn(pow(clamp(vc.rgb, 0.0, 1.0), vec3(2.2)) * rng) : vec3(bright) * open_l;
		if (lamp_n > 0) irr += lamp_light(w, n, 0.0);
		ALBEDO = fog(tint * irr / max(op, 0.2) * 1.1, D); ALPHA = min(1.0, op * 1.15);
	}
}
