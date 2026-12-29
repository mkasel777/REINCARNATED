// Falling water. UV: metres across, metres fallen. UV2: how far it falls in all, its own number. It speeds up as it falls, so it leaves as a clear smooth sheet with long folds running down it and only opens near the bottom.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "world.gdshaderinc"
uniform float slip = 1.0;      // speed over the edge
uniform float cling = 0.0;     // 1: runs down a wall
uniform sampler2D seen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
varying vec3 wg; varying vec3 wn; varying vec2 far;
void vertex() {
	far = UV2; float k = UV.y / max(UV2.x, 0.1); VERTEX += NORMAL * (0.030 * k * sin(UV.x * 5.0 - TIME * 3.1 + UV.y * 2.0) + 0.018 * k * sin(UV.x * 13.0 + TIME * 5.3)) * (1.0 - cling * 0.8);
	wg = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = mat3(MODEL_MATRIX) * NORMAL;
}
// Long smooth folds in the sheet.
float folds(float x, float t) { return texture(nz, vec2(x * 0.10, t * 0.075)).r * 0.50 + texture(nz, vec2(x * 0.26 + 0.37, t * 0.15)).r * 0.32 + texture(nz, vec2(x * 0.24 + 0.11, t * 0.10)).g * 0.18; }
void fragment() {
	vec3 w = web(wg), eye = web(CAMERA_POSITION_WORLD), V = eye - w; float D = length(V); V /= D; vec3 n = normalize(web(wn)); if (dot(n, V) < 0.0) n = -n;
	float y = UV.y, k = clamp(y / far.x, 0.0, 1.0), t = (sqrt(slip * slip + 19.6 * y) - slip) / 9.8 - TIME, x = UV.x + far.y * 7.3;      // t: when this water left the edge
	x += (texture(nz, vec2(x * 0.05, t * 0.06)).r - 0.5) * 0.35 * k; vec3 side = normalize(cross(n, vec3(0.0, 0.0, 1.0)) + 1e-4), up = vec3(0.0, 0.0, 1.0);
	float h = folds(x, t), hx = (folds(x + 0.02, t) - h) / 0.02, hy = (folds(x, t + 0.02) - h) / 0.02; vec3 b = normalize(n - side * clamp(hx * 0.42, -0.9, 0.9) + up * clamp(hy * 0.16, -0.5, 0.5) + up * 0.12);
	float threads = texture(nz, vec2(x * 0.62, t * 0.20 + 0.6)).g, open = smoothstep(0.45, 1.0, k) * (1.0 - cling * 0.6), body = h * 0.6 + threads * 0.4, cut = mix(0.10, 0.44, open), sheet = smoothstep(cut - 0.05, cut + 0.09, body), foot = smoothstep(far.x - 0.40, far.x, y);
	float F = 0.10 + 0.80 * pow(1.0 - max(dot(b, V), 0.0), 3.0); vec3 R = reflect(-V, b), sun_c = m_on > 0.5 ? m_sun : vec3(1.0, 0.95, 0.86), q = mix(horizon(R.xy) * vec3(0.52, 0.56, 0.50), sky(vec3(R.xy, abs(R.z) + 0.02)), smoothstep(-0.18, 0.22, R.z)); q = min(q, vec3(3.0));
	vec3 white = open_l * bright * 0.40 + sun_c * bright * 0.11 * (0.6 + 0.8 * max(dot(-V, sun_to), 0.0)); if (lamp_n > 0) white += lamp_light(w, n, 0.9) * 0.8;
	float gl = max(dot(R, normalize(sun_to)), 0.0), milk = clamp(0.05 + 0.16 * smoothstep(0.50, 0.72, body) + 0.30 * open * smoothstep(0.42, 0.62, threads) + 0.26 * foot + cling * 0.55 * smoothstep(0.46, 0.60, threads * 0.55 + h * 0.45), 0.0, 0.8);
	vec2 off = vec2(dot(b - n, side), (b - n).z) * vec2(0.10, 0.06) / (1.0 + D * 0.12); vec3 through = min(textureLod(seen, SCREEN_UV + off, 1.0).rgb, vec3(4.0)) * vec3(0.84, 0.94, 0.96);
	vec3 o = mix(through, white * vec3(0.92, 0.98, 1.0), milk) * (1.0 - F) + q * F * 1.15 + (pow(gl, 90.0) * 2.6 + pow(gl, 12.0) * 0.16) * disc * (1.0 - moon) * step(0.01, sky_k); for (int i = 0; i < min(lamp_n, 6); i++) { vec3 v = texelFetch(lamp_t, ivec2(i, 0), 0).xyz - w; o += texelFetch(lamp_t, ivec2(i, 1), 0).rgb * pow(max(dot(R, normalize(v)), 0.0), 30.0) * 0.4 / (1.0 + dot(v, v) * 0.02); }
	float al = sheet * clamp(0.46 + F * 0.55 + milk * 0.6, 0.0, 0.95), broad = h, mid = threads;
	if (cling > 0.5) { vec3 film = vec3(0.13, 0.25, 0.31) * white * (0.85 + 0.5 * broad); float fa = 0.66 + 0.20 * mid; o = mix(film * (1.0 - F) + q * F, o + white * milk * 0.25, al * 0.8); al = fa + al * (1.0 - fa); }      // a skin of water over dark wet stone
	ALBEDO = min(fog(o, D), vec3(12.0)); ALPHA = al * smoothstep(0.0, 0.02, y + 0.01);
}
