// Skin, cloth and hair. Shade is never flat: sky from above, warm bounce from the floor, a soft edge between light and dark, and a thin rim.
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_schlick_ggx;
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D bump : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_map : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 0.8;
uniform float metal = 0.0;
uniform float skin = 0.0;
uniform float shine = 0.35;
uniform float mosaic = 0.0;      // squares across the cloth and hair picture, 0 for none
uniform float mosaic_mix = 0.7;
instance uniform vec3 up_light = vec3(0.5);
instance uniform vec3 down_light = vec3(0.3);
instance uniform vec3 rim_light = vec3(0.2);
#include "world.gdshaderinc"
#include "window.gdshaderinc"
varying vec3 wg;
void vertex() { wg = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & 2u) == 0u && wg.y < 0.0) discard;
	vec4 t = texture(map, UV);
	if (mosaic > 0.0) {                // uneven patches: some squares are twice as wide as others
		vec2 big = floor(UV * mosaic * 0.5); float h = fract(sin(dot(big, vec2(12.9898, 78.233))) * 43758.5453);
		float n = h < 0.45 ? mosaic * 0.5 : mosaic;
		vec4 q = textureGrad(map, (floor(UV * n) + 0.5) / n, dFdx(UV), dFdy(UV));
		t = mix(t, q, mosaic_mix * smoothstep(0.16, 0.06, distance(sqrt(q.rgb), sqrt(t.rgb))));    // never colour from a neighbouring piece
	}
	t *= tint; vec3 r = texture(rough_map, UV).rgb;
	ALBEDO = t.rgb; ROUGHNESS = clamp(r.g * rough, 0.2, 1.0); METALLIC = r.b * metal; SPECULAR = shine; NORMAL_MAP = texture(bump, UV).xyz;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); if (!FRONT_FACING) n = -n;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0), D = distance(wg, CAMERA_POSITION_WORLD);
	vec3 amb = mix(down_light, up_light, smoothstep(-0.9, 0.8, n.y));
	vec3 e = t.rgb * amb + rim_light * f * (0.25 + 0.75 * smoothstep(-0.4, 0.6, n.y)) * (0.12 + t.rgb);
	// Stained glass falling on them: strongest on the side facing the window, wrapped softly round the rest, glowing through hair and thin edges.
	vec3 win = win_light(wg, 0.6); if (m_on > 0.5) win = mix(win * m_sun, dye(win), m_k.y);
	vec3 way = god(sun_l), bent = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), see = normalize(CAMERA_POSITION_WORLD - wg); if (!FRONT_FACING) bent = -bent;
	float g = dot(bent, way), half_ = pow(g * 0.5 + 0.5, 1.6), through = pow(max(dot(-see, way), 0.0), 2.0), thin = pow(1.0 - clamp(dot(bent, see), 0.0, 1.0), 2.2);
	// First it paints them: skin, cloth and hair take on the hue of the light they stand in, and its opposite sinks away.
	vec3 broad = win_light(wg, 3.0); if (m_on > 0.5) broad = mix(broad * m_sun, dye(broad), m_k.y); float much = max(max(broad.r, broad.g), broad.b);
	vec3 hue = vivid(broad / max(much, 1e-4), 2.6); hue /= max(dot(hue, vec3(0.30, 0.50, 0.20)), 0.25); float paint = (1.0 - exp(-much * 3.6)) * mix(0.55, 0.95, clamp(half_ * 1.3, 0.0, 1.0));
	hue = mix(vec3(1.0), min(hue, vec3(2.5)), paint); e *= hue; ALBEDO = t.rgb * hue; win = vivid(win, 2.0) * 0.85;
	e += t.rgb * win * (0.26 + 1.55 * half_ + 0.12 * max(-n.y, 0.0)) + win * (0.10 + t.rgb) * thin * (0.25 + 1.5 * through) * smoothstep(-0.6, 0.4, g);
	e += win * pow(max(dot(bent, normalize(see + way)), 0.0), mix(50.0, 9.0, r.g)) * 0.22 * step(0.0, g);
	float k = exp(-D * haze_k); EMISSION = e * k + haze * (1.0 - k);
}
void light() {
	float d = dot(NORMAL, LIGHT), w = mix(0.12, 0.30, skin), l = clamp((d + w) / (1.0 + w), 0.0, 1.0);
	vec3 edge = mix(vec3(1.0), vec3(1.25, 0.86, 0.76), skin * smoothstep(0.45, 0.0, l));     // blood shows where light turns to shade
	DIFFUSE_LIGHT += l * l * (3.0 - 2.0 * l) * mix(edge, vec3(1.0), l) * mix(ATTENUATION, 1.0, 0.12) * LIGHT_COLOR / PI;
	vec3 h = normalize(VIEW + LIGHT); float p = mix(90.0, 6.0, ROUGHNESS);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), p) * (1.0 - ROUGHNESS * 0.8) * SPECULAR_AMOUNT * step(0.0, d) * ATTENUATION * LIGHT_COLOR / PI;
}
