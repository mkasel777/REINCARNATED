// Short standing grass round the viewer. Each tuft finds its own place on a grid that slides along with the camera, so nothing is stored.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
#include "lawn.gdshaderinc"
uniform sampler2D turf_map : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D lm : repeat_disable, filter_linear;
uniform float rng = 2.4;
uniform int across = 80;
uniform float gap = 0.22;      // metres between tufts
uniform float reach = 9.0;     // where they have shrunk away
uniform float inner = 0.0;     // a finer grid covers everything nearer than this
uniform float tall = 1.0;
varying vec3 c; varying vec3 w; varying vec2 u;
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void vertex() {
	vec3 cam = web(CAMERA_POSITION_WORLD); vec2 way = -web(INV_VIEW_MATRIX[2].xyz).xy; way /= max(length(way), 0.2);
	vec2 mid = floor((cam.xy + way * reach * 0.62) / gap), ij = mid + vec2(float(INSTANCE_ID % across), float(INSTANCE_ID / across)) - float(across / 2);
	float r1 = h1(ij), r2 = h1(ij + 71.3), r3 = h1(ij + 19.7); vec2 p = (ij + 0.1 + 0.8 * vec2(r1, r2)) * gap;
	float far = distance(cam, vec3(p, 0.0)), d = lawn_edge(p), open = lawn_open(p), g0 = creep(p, d);
	float patch_ = textureLod(nz, p * 0.17 + 0.5, 0.0).g, k = smoothstep(reach, reach * 0.72, far) * smoothstep(inner * 0.72, inner + 0.01, far) * step(0.5, open);
	float here = drawn_here(p, d), tuft = smoothstep(0.34, 0.66, textureLod(nz, p * 0.62 + 0.2, 0.0).r), h = mix(0.05, 0.10 + 0.10 * patch_, here) * mix(0.55, 1.45, tuft) + 0.06 * exp(-abs(d) * 1.6); k *= step(r2 * 0.8, here);
	if (d < 0.0) { k *= step(0.03, g0); h = 0.05 + 0.12 * smoothstep(0.0, 0.5, g0); }
	h *= (0.60 + 0.9 * r3 * r3) * tall * k;
	if (h < 0.012) { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }
	else {
		float a = r2 * 6.283, t = UV.y; vec3 v = VERTEX; v.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v.xz;
		w = vec3(p + v.xz * h * 1.05, v.y * h - 0.02); w.xy += (breeze(p) * 0.22 + aside(vec3(p, 0.0), 0.0, 2) * 0.75) * h * t * t;
		vec3 irr = turn(pow(textureLod(lm, vec2((p.x + 173.0) / 360.0, 1.0 - (p.y + 175.0) / 360.0), 0.0).rgb, vec3(2.2)) * rng); if (lamp_n > 0) irr += lamp_light(w, vec3(0.0, 0.0, 1.0), 0.6);
		vec3 base = textureLod(turf_map, p * 0.4, 5.0).rgb * lawn_wash(p), low = base * vec3(0.34, 0.44, 0.50), top = base * (tuft > 0.55 && r3 > 0.45 ? vec3(1.66, 1.36, 1.10) : vec3(1.24, 1.15, 1.03));      // two kinds of blade only: the many, and the lit few that stand together
		c = mix(low, top, clamp(pow(t, 0.8) * 0.95 + (UV2.x - 0.5) * 0.18 + (r1 - 0.5) * 0.10, 0.0, 1.0)); c = mix(base, c, smoothstep(reach, reach * 0.45, far) * 0.75 + 0.25);
		float gd = smoothstep(27.2, 29.0, p.x) * (1.0 - smoothstep(72.0, 74.0, p.x)) * (1.0 - smoothstep(21.0, 23.0, abs(p.y))); c = calm(c, irr, gd); u = UV;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(god(w), 1.0);
	}
}
void fragment() { ALBEDO = fog(c * (u.x > 0.5 ? 0.86 : 1.07), distance(web(CAMERA_POSITION_WORLD), w)); }     // one half of each blade is in shade
