// The soft shadow a drape of ivy throws on the wall behind it.
shader_type spatial;
render_mode unshaded, blend_mul, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
varying vec3 w; varying float own;
void vertex() { own = INSTANCE_CUSTOM.a; w = web((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz); }
void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & 2u) == 0u && w.z < 0.03) discard;
	float n = texture(nz, vec2(w.x + w.y, w.z) * 0.45 + own).g - 0.5; vec2 e = vec2(abs(UV.x - 0.5) * 2.0 + n * 0.5, UV.y + n * 0.5);
	float k = smoothstep(1.0, 0.45, e.x) * smoothstep(0.0, 0.10, UV.y) * smoothstep(1.0, 0.45, e.y); ALBEDO = mix(vec3(1.0), vec3(0.42, 0.44, 0.52), k * 0.42);
}
