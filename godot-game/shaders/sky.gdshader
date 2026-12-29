// The whole sky, drawn behind everything.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
varying vec3 d;
void vertex() { POSITION = vec4(VERTEX.xy, 1e-7, 1.0); vec4 v = INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 1.0, 1.0); d = mat3(INV_VIEW_MATRIX) * (v.xyz / v.w); }
void fragment() { vec3 e = normalize(web(d)); if ((CAMERA_VISIBLE_LAYERS & 2u) == 0u) e.z = abs(e.z); ALBEDO = mix(sky(vec3(e.xy, max(e.z, 0.002))), haze, 0.35 * exp(-max(e.z, 0.0) * 14.0)); }
