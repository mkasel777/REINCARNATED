// Level banks of cloud the far shore stands on, and the light that falls on each gate.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "heaven.gdshaderinc"
void vertex() { vec3 g = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wg = beyond(g, CAMERA_POSITION_WORLD); VERTEX = (inverse(MODEL_MATRIX) * vec4(wg, 1.0)).xyz; }
void fragment() {
	vec3 V = normalize(web(CAMERA_POSITION_WORLD - wg)), mist = horizon(-V.xy); float night = m_on * (1.0 - dusky());
	if (UV2.x > 8.5) { float x = clamp(abs(UV.x - 0.5) * 2.0, 0.0, 1.0), y = clamp(UV.y, 0.0, 1.0); ALBEDO = mist * 1.25 + vec3(0.22, 0.17, 0.08) * (1.0 - 0.6 * night); ALPHA = pow(1.0 - x, 1.5) * exp(-y * 2.2) * (1.0 - smoothstep(0.6, 1.0, y)) * 0.42; }
	else {
		float bank = floor(UV2.y), tall = fract(UV2.y) * 1000.0, t = UV.x / 360.0, drift = TIME * 0.00006 * (1.0 + bank), z = UV.y, top = 0.0, lit = 0.0;
		for (int o = 0; o < 3; o++) {      // heaps of round cloud, large, middling and small
			float n = o == 0 ? 90.0 : o == 1 ? 210.0 : 480.0, r = tall * (o == 0 ? 0.62 : o == 1 ? 0.34 : 0.17), x = fract(t + drift + bank * 0.013) * n, f = floor(x), wide = 6.2832 * (1390.0 + 85.0 * bank) / n;
			for (int j = -1; j < 2; j++) { float i = mod(f + float(j), n), h = fract(sin(i * 91.7 + bank * 13.1 + float(o) * 57.3) * 43758.5), h2 = fract(h * 77.7), m = (x - f - float(j) - 0.2 - 0.6 * h) * wide / (wide * (0.75 + 0.35 * h2)); if (abs(m) < 1.0) top = max(top, (o == 0 ? 0.0 : tall * 0.42 * (1.0 - 0.25 * float(o))) + r * (0.45 + 0.65 * h2) * sqrt(1.0 - m * m)); }
		}
		float soft = 1.6 + bank, e = smoothstep(-soft, soft, top - z); lit = smoothstep(tall * 0.75, 0.0, top - z);
		vec3 c = mix(mist * mix(vec3(0.84, 0.86, 0.94), vec3(0.80, 0.70, 0.80), dusky()), mist * vec3(1.22, 1.18, 1.10), lit * 0.9); ALBEDO = mix(c, mist, clamp(0.12 + 0.17 * bank + (1.0 - smoothstep(-6.0, 9.0, z)), 0.0, 1.0)); ALPHA = e * mix(1.0, 0.9, bank / 3.0);
	}
}
