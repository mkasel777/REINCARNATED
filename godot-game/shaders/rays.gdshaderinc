#include "world.gdshaderinc"
#include "window.gdshaderinc"
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 ix; uniform vec3 iy; uniform vec3 iz; uniform vec3 at;       // spot inside = (dot(ix, p - at), ...)
uniform float layer = 0.0;
uniform float arch = 0.45;
uniform float k = 1.0;
uniform float far = 13.0;      // how long this beam is, in metres
uniform float dots = 60.0;     // glass picture dots per metre
uniform float which = 0.0;
uniform float fade = 2.5;      // how soon it thins out on its way in; smaller reaches further
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform vec4 who[6];      // feet of the people here, and how tall
uniform int whos = 0;
varying vec3 wg;
void vertex() { wg = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	bool mirror = (CAMERA_VISIBLE_LAYERS & 2u) == 0u;
	vec3 eye = CAMERA_POSITION_WORLD, dir = normalize(wg - eye);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth, SCREEN_UV).r, 1.0);
	float stop = length(v.xyz / v.w);
	vec3 o = eye - at; o = vec3(dot(ix, o), dot(iy, o), dot(iz, o)); vec3 d = vec3(dot(ix, dir), dot(iy, dir), dot(iz, dir));
	d = mix(d, vec3(1e-6), lessThan(abs(d), vec3(1e-6)));
	vec3 a = -o / d, b = (1.0 - o) / d, lo = min(a, b), hi = max(a, b);
	float t0 = max(max(lo.x, lo.y), max(lo.z, 0.05)), t1 = min(min(hi.x, hi.y), min(hi.z, stop));
	if (mirror && dir.y > 0.0) t0 = max(t0, -eye.y / dir.y);       // seen in the floor: nothing from under it
	if (t1 <= t0) discard;
	float over = length(d.xy) * (t1 - t0);      // how much of the glass this line of sight crosses: that decides the steps
	
#ifdef TONE
	int n = mirror ? 5 : int(clamp(over * 20.0, 5.0, 15.0));
#else
	int n = mirror ? 3 : int(clamp(over * 11.0, 4.0, 8.0));
#endif
	 float reach = over / float(n), least = log2(max(reach * 256.0 * 0.55, 1.0)); float len = (t1 - t0) / float(n);
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))), sum_len = 0.0; vec3 sum = vec3(0.0);
	for (int i = 0; i < n; i++) {
		float t = t0 + (float(i) + 0.25 + 0.5 * grain) * len; vec3 q = o + d * t, p = eye + dir * t;
		float e = win_edge(q.xy, arch, max(0.05 + 0.34 * q.z, reach)); if (e <= 0.002) continue;
		vec3 c = win_glass(q.xy, layer, max(win_soft(dots, q.z * far), least));
		// drifting dust: thicker and thinner air
		float m = textureLod(nz, p.xz * 0.09 + vec2(p.y * 0.07, TIME * 0.007 - p.y * 0.05), 0.0).r;
		float shade = 1.0;
		for (int j = 0; j < whos; j++) {
			vec3 f = who[j].xyz - p; float s2 = max(dot(to_sun.xz, to_sun.xz), 0.05), u = dot(f.xz, to_sun.xz) / s2; if (u < 0.0 || u > 14.0) continue;
			float side = length(f.xz - to_sun.xz * u), y = p.y + to_sun.y * u - who[j].y;
			shade *= 1.0 - 0.9 * (1.0 - smoothstep(0.13, 0.30, side)) * smoothstep(-0.05, 0.1, y) * (1.0 - smoothstep(who[j].w - 0.15, who[j].w + 0.05, y)) * exp(-u * 0.10);
		}
		float hot = max(max(c.r, c.g), c.b); sum += c * (0.03 + 1.35 * hot * hot) * e * shade * smoothstep(0.32, 0.68, m) * win_drift(q.xy, which) * 4.0 * exp(-fade * q.z) * smoothstep(0.0, 0.03, q.z) * (1.0 - smoothstep(mix(0.72, 0.5, smoothstep(1.4, 2.5, fade)), 1.0, q.z)) * smoothstep(0.3, 3.0, t);
	}
	sum *= len;
	if (m_on > 0.5) sum = mix(sum * mix(vec3(1.0), m_sun / max(m_sun.r, m_sun.b), 0.6), dye(sum), m_k.y);
	float toward = max(dot(dir, to_sun), 0.0);                     // brightest when you look towards the sun, as in real haze
	sum *= k * beam_k * win_k * (0.50 + 1.1 * pow(toward, 3.0));
	float top = max(max(sum.r, sum.g), sum.b);
#ifdef TONE
	// Colour laid over what stands behind: it takes on the hue of the light, bright things most, while the other colours sink. Nothing turns milky.
	vec3 hue = vivid(sum / max(top, 1e-4), 1.9); hue /= max(dot(hue, vec3(0.30, 0.50, 0.20)), 0.22);
	float deep = 1.0 - exp(-top * 2.9);
	ALBEDO = mix(vec3(1.0), min(hue, vec3(2.8)) * mix(1.0, 1.30, deep), (m_on > 0.5 ? 0.82 : 0.86) * deep);
#else
	ALBEDO = (m_on > 0.5 ? 0.29 : 0.32) * vivid(sum, 1.4) / (1.0 + 0.22 * top);     // only a breath of lit air on top
#endif
}
